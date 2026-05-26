"""OData v4 surface — mirrors Azure DevOps Analytics URL shapes.

  /{org}/_odata/v4.0-preview/                       -> service document (org)
  /{org}/_odata/v4.0-preview/$metadata              -> EDMX 4.0
  /{org}/_odata/v4.0-preview/<EntitySet>            -> org-scoped collection
  /{org}/{project}/_odata/v4.0-preview/             -> service document (project)
  /{org}/{project}/_odata/v4.0-preview/<EntitySet>  -> project- or org-scoped

Sets visible at the project endpoint are: that project's own sets plus
the org-scoped sets, so ``$expand`` from a project-scoped entity into
``Iterations`` or ``Areas`` Just Works.
"""
from __future__ import annotations

import re
from typing import Any
from xml.sax.saxutils import escape as xml_escape

from fastapi import Request
from fastapi.responses import JSONResponse, Response

from .filter_parser import FilterParser
from .models import (
    EntitySet,
    EntityType,
    NavigationProperty,
    Organization,
    Project,
)
from .store import GatewayStore


_GUID_RE = re.compile(
    r"^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-"
    r"[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$"
)
_KEY_RE = re.compile(r"^([A-Za-z_][\w]*)\((.*)\)$")
_NUM_RE = re.compile(r"^-?\d+(\.\d+)?$")


def _json_response(body: Any, status: int = 200) -> JSONResponse:
    return JSONResponse(
        body,
        status_code=status,
        headers={"odata-version": "4.0"},
    )


def _odata_error(code: str, message: str, status: int) -> JSONResponse:
    return _json_response({"error": {"code": code, "message": message}}, status)


class ODataHandler:
    def __init__(self, store: GatewayStore) -> None:
        self.store = store

    async def handle(self, request: Request, full_path: str) -> Response:
        segs = [s for s in full_path.split("/") if s]
        if not segs:
            return _odata_error("404", "Not found", 404)

        try:
            odata_idx = segs.index("_odata")
        except ValueError:
            return _odata_error("404", "Not an OData URL", 404)

        if odata_idx < 1:
            return _odata_error("404", "Not an OData URL", 404)

        org_name = segs[0]
        org = self.store.org_by_name(org_name)
        if org is None:
            return _odata_error(
                "404", f'Organization "{org_name}" does not exist', 404
            )

        project_name: str | None = None
        if odata_idx == 2:
            project_name = segs[1]
            if org.project_by_name(project_name) is None:
                return _odata_error(
                    "404",
                    f'Project "{project_name}" does not exist in org "{org_name}"',
                    404,
                )
        elif odata_idx > 2:
            return _odata_error("404", "Path prefix too deep", 404)

        if odata_idx + 1 >= len(segs):
            return _odata_error("404", "Missing OData version segment", 404)
        version = segs[odata_idx + 1]
        if version not in ("v4.0-preview", "v4.0", "v4"):
            return _odata_error(
                "404", f'Unsupported OData version "{version}"', 404
            )

        tail = segs[odata_idx + 2 :]

        if not tail:
            return self._service_document(request, org, project_name)
        if tail[0] == "$metadata":
            return self._metadata(org)

        segment = tail[0]
        m = _KEY_RE.match(segment)
        if m:
            entity_set_name = m.group(1)
            key_expr: str | None = m.group(2)
        else:
            entity_set_name = segment
            key_expr = None

        entity_set: EntitySet | None = None
        if project_name is not None:
            project = org.project_by_name(project_name)
            if project is not None:
                entity_set = project.entity_set_by_name(entity_set_name)
        if entity_set is None:
            entity_set = org.entity_set_by_name(entity_set_name)
        if entity_set is None:
            return _odata_error(
                "404", f'EntitySet "{entity_set_name}" not found', 404
            )

        entity_type = org.entity_type_by_name(entity_set.entity_type_name)
        if entity_type is None:
            return _odata_error(
                "500",
                f'EntityType "{entity_set.entity_type_name}" missing for {entity_set_name}',
                500,
            )

        if key_expr is not None:
            return await self._handle_single(
                request, org, project_name, entity_set, entity_type, key_expr
            )
        return await self._handle_collection(
            request, org, project_name, entity_set, entity_type
        )

    # ─── Endpoints ────────────────────────────────────────────────────

    def _service_document(
        self, request: Request, org: Organization, project_name: str | None
    ) -> Response:
        visible = self._visible_sets(org, project_name)
        ctx = f"{self._odata_base_url(request, org.name, project_name)}/$metadata"
        value = [
            {"name": s.name, "kind": "EntitySet", "url": s.name} for s in visible
        ]
        return _json_response({"@odata.context": ctx, "value": value})

    def _metadata(self, org: Organization) -> Response:
        lines: list[str] = [
            '<?xml version="1.0" encoding="utf-8"?>',
            '<edmx:Edmx Version="4.0" xmlns:edmx="http://docs.oasis-open.org/odata/ns/edmx">',
            "  <edmx:DataServices>",
            '    <Schema Namespace="Default" Alias="Self" xmlns="http://docs.oasis-open.org/odata/ns/edm">',
        ]

        for t in org.entity_types:
            lines.append(f'      <EntityType Name="{t.name}">')
            if t.keys:
                lines.append("        <Key>")
                for k in t.keys:
                    lines.append(f'          <PropertyRef Name="{k}"/>')
                lines.append("        </Key>")
            for p in t.properties:
                attrs = [
                    f'Name="{p.name}"',
                    f'Type="{p.edm_type}"',
                    f'Nullable="{"true" if p.nullable else "false"}"',
                ]
                if p.max_length is not None:
                    attrs.append(f'MaxLength="{p.max_length}"')
                if p.precision is not None:
                    attrs.append(f'Precision="{p.precision}"')
                if p.scale is not None:
                    attrs.append(f'Scale="{p.scale}"')
                if p.label:
                    lines.append(f'        <Property {" ".join(attrs)}>')
                    lines.append(
                        '          <Annotation Term="Org.OData.Core.V1.Description" '
                        f'String="{xml_escape(p.label)}"/>'
                    )
                    lines.append("        </Property>")
                else:
                    lines.append(f'        <Property {" ".join(attrs)} />')
            for n in t.navigation_properties:
                type_attr = (
                    f"Collection(Default.{n.target_entity_type_name})"
                    if n.collection
                    else f"Default.{n.target_entity_type_name}"
                )
                lines.append(
                    f'        <NavigationProperty Name="{n.name}" Type="{type_attr}"/>'
                )
            lines.append("      </EntityType>")

        lines.append('      <EntityContainer Name="Container">')
        seen: set[str] = set()
        for es in org.entity_sets:
            if es.name in seen:
                continue
            seen.add(es.name)
            self._write_entity_set_xml(lines, org, es)
        for p in org.projects:
            for es in p.entity_sets:
                if es.name in seen:
                    continue
                seen.add(es.name)
                self._write_entity_set_xml(lines, org, es)
        lines.append("      </EntityContainer>")
        lines.append("    </Schema>")
        lines.append("  </edmx:DataServices>")
        lines.append("</edmx:Edmx>")

        return Response(
            content="\n".join(lines),
            media_type="application/xml; charset=utf-8",
            headers={"odata-version": "4.0"},
        )

    def _write_entity_set_xml(
        self, lines: list[str], org: Organization, es: EntitySet
    ) -> None:
        lines.append(
            f'        <EntitySet Name="{es.name}" EntityType="Default.{es.entity_type_name}">'
        )
        et = org.entity_type_by_name(es.entity_type_name)
        if et is not None:
            for n in et.navigation_properties:
                lines.append(
                    f'          <NavigationPropertyBinding Path="{n.name}" '
                    f'Target="{n.target_entity_set_name}"/>'
                )
        lines.append("        </EntitySet>")

    async def _handle_collection(
        self,
        request: Request,
        org: Organization,
        project_name: str | None,
        es: EntitySet,
        et: EntityType,
    ) -> Response:
        if request.method == "GET":
            return self._query_collection(request, org, project_name, es, et)
        if request.method == "POST":
            body = await self._read_json(request)
            if not isinstance(body, dict):
                return _odata_error("400", "Body must be a JSON object", 400)
            missing = [k for k in et.keys if not str(body.get(k, "")).strip()]
            if missing:
                return _odata_error("400", f"Missing key field(s): {et.keys}", 400)
            if self._index_by_keys(es, et, body) >= 0:
                return _odata_error("409", "Entity with that key already exists", 409)
            es.rows.append(dict(body))
            self.store.save()
            return _json_response(
                self._wrap_entity(
                    request,
                    org,
                    project_name,
                    es,
                    et,
                    body,
                    context=self._entity_context(request, org, project_name, es),
                ),
                status=201,
            )
        return _odata_error("405", "Method not allowed", 405)

    async def _handle_single(
        self,
        request: Request,
        org: Organization,
        project_name: str | None,
        es: EntitySet,
        et: EntityType,
        key_expr: str,
    ) -> Response:
        keys = self._parse_key_expr(key_expr, et)
        if keys is None:
            return _odata_error(
                "400", f'Could not parse key "{key_expr}" for {es.name}', 400
            )
        idx = self._index_by_keys(es, et, keys)
        if idx < 0:
            return _odata_error("404", "Entity not found", 404)

        if request.method == "GET":
            return _json_response(
                self._wrap_entity(
                    request,
                    org,
                    project_name,
                    es,
                    et,
                    es.rows[idx],
                    context=self._entity_context(request, org, project_name, es),
                )
            )
        if request.method in ("PUT", "PATCH"):
            body = await self._read_json(request)
            if not isinstance(body, dict):
                return _odata_error("400", "Body must be a JSON object", 400)
            es.rows[idx].update(body)
            es.rows[idx].update(keys)  # keys are immutable
            self.store.save()
            return Response(status_code=204)
        if request.method == "DELETE":
            del es.rows[idx]
            self.store.save()
            return Response(status_code=204)
        return _odata_error("405", "Method not allowed", 405)

    # ─── $filter / $orderby / paging / $select / $expand / $count ─────

    def _query_collection(
        self,
        request: Request,
        org: Organization,
        project_name: str | None,
        es: EntitySet,
        et: EntityType,
    ) -> Response:
        qp = request.query_params
        rows = list(es.rows)

        # $filter
        filter_expr = qp.get("$filter")
        if filter_expr and filter_expr.strip():
            try:
                ast = FilterParser(filter_expr).parse()
            except (ValueError, IndexError) as e:
                return _odata_error("400", f"Invalid $filter: {e}", 400)
            rows = [r for r in rows if ast.evaluate(r)]

        # $orderby
        order_by = qp.get("$orderby")
        if order_by and order_by.strip():
            specs: list[tuple[str, bool]] = []
            for part in order_by.split(","):
                tokens = part.strip().split()
                if not tokens:
                    continue
                field_name = tokens[0]
                desc = len(tokens) > 1 and tokens[1].lower() == "desc"
                specs.append((field_name, desc))

            def sort_key(row: dict[str, Any]) -> tuple:
                # Sort each field in turn; emit (is_none, normalized_value)
                # to push nulls to the front consistent with the Dart impl.
                out: list[Any] = []
                for field_name, desc in specs:
                    v = row.get(field_name)
                    out.append((v is None, _normalize_for_sort(v)))
                return tuple(out)

            # Multi-key sort with mixed directions: sort by reversed specs,
            # stably, applying `reverse` per-key.
            for field_name, desc in reversed(specs):
                rows.sort(
                    key=lambda r, fn=field_name: (
                        r.get(fn) is None,
                        _normalize_for_sort(r.get(fn)),
                    ),
                    reverse=desc,
                )

        total_before_paging = len(rows)

        # $skip / $top
        skip = _safe_int(qp.get("$skip"))
        top = _safe_int(qp.get("$top"))
        if skip and skip > 0:
            rows = rows[skip:]
        if top is not None:
            rows = rows[:top]

        # $select
        select_expr = qp.get("$select")
        select_fields: list[str] | None = None
        if select_expr and select_expr.strip() and select_expr.strip() != "*":
            select_fields = [s.strip() for s in select_expr.split(",")]

        # $expand
        expand_expr = qp.get("$expand")
        expand_names: set[str] = set()
        if expand_expr and expand_expr.strip():
            for part in expand_expr.split(","):
                t = part.strip()
                if not t:
                    continue
                paren = t.find("(")
                expand_names.add(t[:paren] if paren > 0 else t)

        wrapped: list[dict[str, Any]] = []
        for r in rows:
            row = (
                {f: r.get(f) for f in select_fields}
                if select_fields is not None
                else r
            )
            entity = self._wrap_entity(request, org, project_name, es, et, row)
            for nav_name in expand_names:
                nav = et.nav_by_name(nav_name)
                if nav is None:
                    continue
                entity[nav_name] = self._expand_row(
                    request, org, project_name, nav, r
                )
            wrapped.append(entity)

        response: dict[str, Any] = {
            "@odata.context": self._collection_context(
                request,
                org,
                project_name,
                es,
                select=select_fields,
                expand=expand_names,
            ),
            "value": wrapped,
        }
        if (qp.get("$count") or "").lower() == "true":
            response["@odata.count"] = total_before_paging
        return _json_response(response)

    # ─── $expand resolution ───────────────────────────────────────────

    def _expand_row(
        self,
        request: Request,
        org: Organization,
        project_name: str | None,
        nav: NavigationProperty,
        row: dict[str, Any],
    ):
        target = self._resolve_set(org, project_name, nav.target_entity_set_name)
        if target is None:
            return [] if nav.collection else None
        target_type = org.entity_type_by_name(target.entity_type_name)
        if target_type is None:
            return [] if nav.collection else None

        local_value = row.get(nav.local_key)
        if local_value is None:
            return [] if nav.collection else None

        if nav.collection:
            matches = [
                self._wrap_entity(request, org, project_name, target, target_type, r)
                for r in target.rows
                if str(r.get(nav.target_key)) == str(local_value)
            ]
            return matches

        for r in target.rows:
            if str(r.get(nav.target_key)) == str(local_value):
                return self._wrap_entity(
                    request, org, project_name, target, target_type, r
                )
        return None

    def _resolve_set(
        self, org: Organization, project_name: str | None, set_name: str
    ) -> EntitySet | None:
        if project_name is not None:
            p = org.project_by_name(project_name)
            if p is not None:
                s = p.entity_set_by_name(set_name)
                if s is not None:
                    return s
        s = org.entity_set_by_name(set_name)
        if s is not None:
            return s
        for p in org.projects:
            s = p.entity_set_by_name(set_name)
            if s is not None:
                return s
        return None

    def _visible_sets(
        self, org: Organization, project_name: str | None
    ) -> list[EntitySet]:
        if project_name is None:
            return list(org.entity_sets)
        project = org.project_by_name(project_name)
        if project is None:
            return list(org.entity_sets)
        return list(project.entity_sets) + list(org.entity_sets)

    # ─── Wrapping & URI helpers ───────────────────────────────────────

    def _wrap_entity(
        self,
        request: Request,
        org: Organization,
        project_name: str | None,
        es: EntitySet,
        et: EntityType,
        row: dict[str, Any],
        context: str | None = None,
    ) -> dict[str, Any]:
        key_part = self._build_key_for_uri(et, row)
        base = self._odata_base_url(request, org.name, project_name)
        id_url = f"{base}/{es.name}({key_part})"
        out: dict[str, Any] = {}
        if context is not None:
            out["@odata.context"] = context
        out["@odata.id"] = id_url
        out["@odata.editLink"] = id_url
        out["@odata.type"] = f"#Default.{et.name}"
        for p in et.properties:
            if p.name in row:
                out[p.name] = row[p.name]
        for k, v in row.items():
            if k not in out and not k.startswith("@"):
                out[k] = v
        return out

    def _build_key_for_uri(self, et: EntityType, row: dict[str, Any]) -> str:
        if not et.keys:
            return ""
        if len(et.keys) == 1:
            return self._format_key_value(row.get(et.keys[0]))
        return ",".join(
            f"{k}={self._format_key_value(row.get(k))}" for k in et.keys
        )

    def _format_key_value(self, v: Any) -> str:
        if v is None:
            return "null"
        if isinstance(v, bool):
            return "true" if v else "false"
        if isinstance(v, (int, float)):
            return str(v)
        s = str(v)
        if _GUID_RE.match(s):
            return s
        if _NUM_RE.match(s):
            return s
        return "'" + s.replace("'", "''") + "'"

    def _parse_key_expr(
        self, expr: str, et: EntityType
    ) -> dict[str, Any] | None:
        if "=" not in expr:
            if len(et.keys) != 1:
                return None
            return {et.keys[0]: _unquote(expr.strip())}
        out: dict[str, Any] = {}
        for segment in _split_top_level(expr, ","):
            eq = segment.find("=")
            if eq < 0:
                return None
            name = segment[:eq].strip()
            value = segment[eq + 1 :].strip()
            out[name] = _unquote(value)
        return out

    def _index_by_keys(
        self, es: EntitySet, et: EntityType, keys: dict[str, Any]
    ) -> int:
        for i, r in enumerate(es.rows):
            if all(str(r.get(k)) == str(keys.get(k)) for k in et.keys):
                return i
        return -1

    def _base_url(self, request: Request) -> str:
        url = request.url
        scheme = url.scheme
        host = url.hostname or "localhost"
        port = url.port
        default = (scheme == "https" and port == 443) or (
            scheme == "http" and port == 80
        ) or port is None
        return f"{scheme}://{host}" if default else f"{scheme}://{host}:{port}"

    def _odata_base_url(
        self, request: Request, org: str, project: str | None
    ) -> str:
        base = self._base_url(request)
        if project is None:
            return f"{base}/{org}/_odata/v4.0-preview"
        return f"{base}/{org}/{project}/_odata/v4.0-preview"

    def _entity_context(
        self,
        request: Request,
        org: Organization,
        project_name: str | None,
        es: EntitySet,
    ) -> str:
        return (
            f"{self._odata_base_url(request, org.name, project_name)}"
            f"/$metadata#{es.name}/$entity"
        )

    def _collection_context(
        self,
        request: Request,
        org: Organization,
        project_name: str | None,
        es: EntitySet,
        select: list[str] | None = None,
        expand: set[str] | None = None,
    ) -> str:
        ctx = (
            f"{self._odata_base_url(request, org.name, project_name)}"
            f"/$metadata#{es.name}"
        )
        parts: list[str] = []
        if select:
            parts.extend(select)
        if expand:
            parts.extend(sorted(expand))
        if parts:
            ctx += f"({','.join(parts)})"
        return ctx

    async def _read_json(self, request: Request) -> Any:
        try:
            return await request.json()
        except Exception:
            return None


def _split_top_level(s: str, sep: str) -> list[str]:
    out: list[str] = []
    depth = 0
    quoted = False
    buf: list[str] = []
    for c in s:
        if c == "'":
            quoted = not quoted
        if not quoted:
            if c == "(":
                depth += 1
            elif c == ")":
                depth -= 1
            elif depth == 0 and c == sep:
                out.append("".join(buf))
                buf = []
                continue
        buf.append(c)
    out.append("".join(buf))
    return out


def _unquote(s: str) -> Any:
    t = s.strip()
    if len(t) >= 2 and t.startswith("'") and t.endswith("'"):
        return t[1:-1].replace("''", "'")
    return t


def _safe_int(s: Any) -> int | None:
    if s is None:
        return None
    try:
        return int(s)
    except (TypeError, ValueError):
        return None


def _normalize_for_sort(v: Any):
    """Sort key helper — coerce strings to numbers when possible so
    `$orderby StoryPoints` works even if the value is stored as a string."""
    if v is None:
        return ""
    if isinstance(v, bool):
        return int(v)
    if isinstance(v, (int, float)):
        return v
    try:
        return float(v)
    except (TypeError, ValueError):
        return str(v)
