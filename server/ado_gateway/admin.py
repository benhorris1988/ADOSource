"""JSON CRUD API used by the Flutter management UI.

Routes are mounted under ``/admin/``. Shapes match the Dart implementation
1:1 so the Flutter app needs zero changes.
"""
from __future__ import annotations

from typing import Any

from fastapi import APIRouter, HTTPException, Request, Response

from .models import (
    EntitySet,
    EntityType,
    NavigationProperty,
    Organization,
    Project,
    Property,
)
from .store import GatewayStore


def build_admin_router(store: GatewayStore) -> APIRouter:
    r = APIRouter()

    # ─── Organizations ────────────────────────────────────────────────
    @r.get("/organizations")
    def list_orgs():
        return [_org_summary(o) for o in store.organizations]

    @r.post("/organizations", status_code=201)
    async def create_org(request: Request):
        body = await _read_json(request)
        name = body.get("name")
        if not name:
            raise HTTPException(400, "name required")
        if store.org_by_name(name) is not None:
            raise HTTPException(409, "exists")
        o = Organization(name=name, description=body.get("description", ""))
        store.organizations.append(o)
        store.save()
        return o.to_json()

    @r.get("/organizations/{org}")
    def get_org(org: str):
        o = _require_org(store, org)
        return o.to_json()

    @r.patch("/organizations/{org}")
    async def patch_org(org: str, request: Request):
        o = _require_org(store, org)
        body = await _read_json(request)
        if isinstance(body.get("name"), str):
            o.name = body["name"]
        if isinstance(body.get("description"), str):
            o.description = body["description"]
        store.save()
        return o.to_json()

    @r.delete("/organizations/{org}", status_code=204)
    def delete_org(org: str):
        store.organizations[:] = [o for o in store.organizations if o.name != org]
        store.save()
        return Response(status_code=204)

    # ─── Projects ─────────────────────────────────────────────────────
    @r.get("/organizations/{org}/projects")
    def list_projects(org: str):
        o = _require_org(store, org)
        return [_project_summary(p) for p in o.projects]

    @r.post("/organizations/{org}/projects", status_code=201)
    async def create_project(org: str, request: Request):
        o = _require_org(store, org)
        body = await _read_json(request)
        name = body.get("name")
        if not name:
            raise HTTPException(400, "name required")
        if o.project_by_name(name) is not None:
            raise HTTPException(409, "exists")
        p = Project(name=name, project_id=body.get("projectId", ""))
        o.projects.append(p)
        store.save()
        return p.to_json()

    @r.patch("/organizations/{org}/projects/{proj}")
    async def patch_project(org: str, proj: str, request: Request):
        o = _require_org(store, org)
        p = _require_project(o, proj)
        body = await _read_json(request)
        if isinstance(body.get("name"), str):
            p.name = body["name"]
        if isinstance(body.get("projectId"), str):
            p.project_id = body["projectId"]
        store.save()
        return p.to_json()

    @r.delete("/organizations/{org}/projects/{proj}", status_code=204)
    def delete_project(org: str, proj: str):
        o = _require_org(store, org)
        o.projects[:] = [p for p in o.projects if p.name != proj]
        store.save()
        return Response(status_code=204)

    # ─── Entity types ─────────────────────────────────────────────────
    @r.get("/organizations/{org}/entity-types")
    def list_entity_types(org: str):
        o = _require_org(store, org)
        return [t.to_json() for t in o.entity_types]

    @r.post("/organizations/{org}/entity-types", status_code=201)
    async def create_entity_type(org: str, request: Request):
        o = _require_org(store, org)
        body = await _read_json(request)
        name = body.get("name")
        if not name:
            raise HTTPException(400, "name required")
        if o.entity_type_by_name(name) is not None:
            raise HTTPException(409, "exists")
        et = EntityType(
            name=name,
            keys=list(body.get("keys", [])),
            properties=[Property.from_json(p) for p in body.get("properties", [])],
            navigation_properties=[
                NavigationProperty.from_json(n)
                for n in body.get("navigationProperties", [])
            ],
        )
        o.entity_types.append(et)
        store.save()
        return et.to_json()

    @r.patch("/organizations/{org}/entity-types/{et}")
    async def patch_entity_type(org: str, et: str, request: Request):
        o = _require_org(store, org)
        t = _require_entity_type(o, et)
        body = await _read_json(request)
        if isinstance(body.get("name"), str):
            new_name = body["name"]
            if new_name != t.name and o.entity_type_by_name(new_name) is not None:
                raise HTTPException(409, "name in use")
            for es in _all_entity_sets(o):
                if es.entity_type_name == t.name:
                    es.entity_type_name = new_name
            t.name = new_name
        if isinstance(body.get("keys"), list):
            t.keys = list(body["keys"])
        store.save()
        return t.to_json()

    @r.delete("/organizations/{org}/entity-types/{et}", status_code=204)
    def delete_entity_type(org: str, et: str):
        o = _require_org(store, org)
        o.entity_sets[:] = [e for e in o.entity_sets if e.entity_type_name != et]
        for p in o.projects:
            p.entity_sets[:] = [
                e for e in p.entity_sets if e.entity_type_name != et
            ]
        o.entity_types[:] = [t for t in o.entity_types if t.name != et]
        store.save()
        return Response(status_code=204)

    # ─── Properties (columns) ─────────────────────────────────────────
    @r.post("/organizations/{org}/entity-types/{et}/properties", status_code=201)
    async def add_property(org: str, et: str, request: Request):
        o = _require_org(store, org)
        t = _require_entity_type(o, et)
        body = await _read_json(request)
        p = Property.from_json(body)
        if t.property_by_name(p.name) is not None:
            raise HTTPException(409, "exists")
        t.properties.append(p)
        store.save()
        return p.to_json()

    @r.patch("/organizations/{org}/entity-types/{et}/properties/{prop}")
    async def update_property(org: str, et: str, prop: str, request: Request):
        o = _require_org(store, org)
        t = _require_entity_type(o, et)
        p = t.property_by_name(prop)
        if p is None:
            raise HTTPException(404, "not_found")
        body = await _read_json(request)

        if isinstance(body.get("name"), str):
            new_name = body["name"]
            if new_name != p.name and t.property_by_name(new_name) is not None:
                raise HTTPException(409, "name in use")
            if new_name != p.name:
                for es in _all_entity_sets(o):
                    if es.entity_type_name != t.name:
                        continue
                    for row in es.rows:
                        if p.name in row:
                            row[new_name] = row.pop(p.name)
                if p.name in t.keys:
                    t.keys[t.keys.index(p.name)] = new_name
                p.name = new_name
        if isinstance(body.get("edmType"), str):
            p.edm_type = body["edmType"]
        if isinstance(body.get("nullable"), bool):
            p.nullable = body["nullable"]
        if "maxLength" in body:
            p.max_length = body["maxLength"]
        if "precision" in body:
            p.precision = body["precision"]
        if "scale" in body:
            p.scale = body["scale"]
        if "label" in body:
            p.label = body["label"]
        store.save()
        return p.to_json()

    @r.delete(
        "/organizations/{org}/entity-types/{et}/properties/{prop}",
        status_code=204,
    )
    def delete_property(org: str, et: str, prop: str):
        o = _require_org(store, org)
        t = _require_entity_type(o, et)
        t.properties[:] = [p for p in t.properties if p.name != prop]
        if prop in t.keys:
            t.keys.remove(prop)
        for es in _all_entity_sets(o):
            if es.entity_type_name != t.name:
                continue
            for row in es.rows:
                row.pop(prop, None)
        store.save()
        return Response(status_code=204)

    # ─── Org-scoped entity sets ───────────────────────────────────────
    @r.get("/organizations/{org}/entity-sets")
    def list_org_entity_sets(org: str):
        o = _require_org(store, org)
        return [_entity_set_summary(e) for e in o.entity_sets]

    @r.post("/organizations/{org}/entity-sets", status_code=201)
    async def create_org_entity_set(org: str, request: Request):
        o = _require_org(store, org)
        body = await _read_json(request)
        name = body.get("name")
        et_name = body.get("entityTypeName")
        if not name or not et_name:
            raise HTTPException(400, "name and entityTypeName required")
        if o.entity_set_by_name(name) is not None:
            raise HTTPException(409, "exists")
        if o.entity_type_by_name(et_name) is None:
            raise HTTPException(400, f"Unknown entityType: {et_name}")
        es = EntitySet(name=name, entity_type_name=et_name)
        o.entity_sets.append(es)
        store.save()
        return es.to_json()

    @r.delete("/organizations/{org}/entity-sets/{es}", status_code=204)
    def delete_org_entity_set(org: str, es: str):
        o = _require_org(store, org)
        o.entity_sets[:] = [e for e in o.entity_sets if e.name != es]
        store.save()
        return Response(status_code=204)

    # ─── Org-scoped rows ──────────────────────────────────────────────
    @r.get("/organizations/{org}/entity-sets/{es}/rows")
    def list_org_rows(org: str, es: str):
        o = _require_org(store, org)
        s = o.entity_set_by_name(es)
        if s is None:
            raise HTTPException(404, "not_found")
        return s.rows

    @r.post("/organizations/{org}/entity-sets/{es}/rows", status_code=201)
    async def add_org_row(org: str, es: str, request: Request):
        o = _require_org(store, org)
        s = o.entity_set_by_name(es)
        if s is None:
            raise HTTPException(404, "not_found")
        body = await _read_json(request)
        if not body:
            raise HTTPException(400, "body required")
        s.rows.append(dict(body))
        store.save()
        return body

    @r.put("/organizations/{org}/entity-sets/{es}/rows/{idx}")
    async def update_org_row(org: str, es: str, idx: int, request: Request):
        o = _require_org(store, org)
        s = o.entity_set_by_name(es)
        if s is None or idx < 0 or idx >= len(s.rows):
            raise HTTPException(404, "not_found")
        body = await _read_json(request)
        if not body:
            raise HTTPException(400, "body required")
        s.rows[idx] = dict(body)
        store.save()
        return s.rows[idx]

    @r.delete(
        "/organizations/{org}/entity-sets/{es}/rows/{idx}", status_code=204
    )
    def delete_org_row(org: str, es: str, idx: int):
        o = _require_org(store, org)
        s = o.entity_set_by_name(es)
        if s is None or idx < 0 or idx >= len(s.rows):
            raise HTTPException(404, "not_found")
        del s.rows[idx]
        store.save()
        return Response(status_code=204)

    # ─── Project-scoped entity sets & rows ────────────────────────────
    @r.get("/organizations/{org}/projects/{proj}/entity-sets")
    def list_project_entity_sets(org: str, proj: str):
        o = _require_org(store, org)
        p = _require_project(o, proj)
        return [_entity_set_summary(e) for e in p.entity_sets]

    @r.post(
        "/organizations/{org}/projects/{proj}/entity-sets", status_code=201
    )
    async def create_project_entity_set(org: str, proj: str, request: Request):
        o = _require_org(store, org)
        p = _require_project(o, proj)
        body = await _read_json(request)
        name = body.get("name")
        et_name = body.get("entityTypeName")
        if not name or not et_name:
            raise HTTPException(400, "name and entityTypeName required")
        if p.entity_set_by_name(name) is not None:
            raise HTTPException(409, "exists")
        if o.entity_type_by_name(et_name) is None:
            raise HTTPException(400, f"Unknown entityType: {et_name}")
        es = EntitySet(name=name, entity_type_name=et_name)
        p.entity_sets.append(es)
        store.save()
        return es.to_json()

    @r.delete(
        "/organizations/{org}/projects/{proj}/entity-sets/{es}",
        status_code=204,
    )
    def delete_project_entity_set(org: str, proj: str, es: str):
        o = _require_org(store, org)
        p = _require_project(o, proj)
        p.entity_sets[:] = [e for e in p.entity_sets if e.name != es]
        store.save()
        return Response(status_code=204)

    @r.get("/organizations/{org}/projects/{proj}/entity-sets/{es}/rows")
    def list_project_rows(org: str, proj: str, es: str):
        o = _require_org(store, org)
        p = _require_project(o, proj)
        s = p.entity_set_by_name(es)
        if s is None:
            raise HTTPException(404, "not_found")
        return s.rows

    @r.post(
        "/organizations/{org}/projects/{proj}/entity-sets/{es}/rows",
        status_code=201,
    )
    async def add_project_row(
        org: str, proj: str, es: str, request: Request
    ):
        o = _require_org(store, org)
        p = _require_project(o, proj)
        s = p.entity_set_by_name(es)
        if s is None:
            raise HTTPException(404, "not_found")
        body = await _read_json(request)
        if not body:
            raise HTTPException(400, "body required")
        s.rows.append(dict(body))
        store.save()
        return body

    @r.put(
        "/organizations/{org}/projects/{proj}/entity-sets/{es}/rows/{idx}"
    )
    async def update_project_row(
        org: str, proj: str, es: str, idx: int, request: Request
    ):
        o = _require_org(store, org)
        p = _require_project(o, proj)
        s = p.entity_set_by_name(es)
        if s is None or idx < 0 or idx >= len(s.rows):
            raise HTTPException(404, "not_found")
        body = await _read_json(request)
        if not body:
            raise HTTPException(400, "body required")
        s.rows[idx] = dict(body)
        store.save()
        return s.rows[idx]

    @r.delete(
        "/organizations/{org}/projects/{proj}/entity-sets/{es}/rows/{idx}",
        status_code=204,
    )
    def delete_project_row(org: str, proj: str, es: str, idx: int):
        o = _require_org(store, org)
        p = _require_project(o, proj)
        s = p.entity_set_by_name(es)
        if s is None or idx < 0 or idx >= len(s.rows):
            raise HTTPException(404, "not_found")
        del s.rows[idx]
        store.save()
        return Response(status_code=204)

    # ─── Misc ────────────────────────────────────────────────────────
    @r.post("/reset")
    def reset():
        store.reset()
        return {"ok": True}

    return r


# ─── Helpers ──────────────────────────────────────────────────────────


def _all_entity_sets(o: Organization):
    yield from o.entity_sets
    for p in o.projects:
        yield from p.entity_sets


def _org_summary(o: Organization) -> dict[str, Any]:
    row_count = sum(len(e.rows) for e in _all_entity_sets(o))
    return {
        "name": o.name,
        "description": o.description,
        "entityTypeCount": len(o.entity_types),
        "entitySetCount": len(o.entity_sets),
        "projectCount": len(o.projects),
        "rowCount": row_count,
    }


def _project_summary(p: Project) -> dict[str, Any]:
    return {
        "name": p.name,
        "projectId": p.project_id,
        "entitySetCount": len(p.entity_sets),
        "rowCount": sum(len(e.rows) for e in p.entity_sets),
    }


def _entity_set_summary(e: EntitySet) -> dict[str, Any]:
    return {
        "name": e.name,
        "entityTypeName": e.entity_type_name,
        "rowCount": len(e.rows),
    }


def _require_org(store: GatewayStore, name: str) -> Organization:
    o = store.org_by_name(name)
    if o is None:
        raise HTTPException(404, "not_found")
    return o


def _require_project(org: Organization, name: str) -> Project:
    p = org.project_by_name(name)
    if p is None:
        raise HTTPException(404, "not_found")
    return p


def _require_entity_type(org: Organization, name: str) -> EntityType:
    t = org.entity_type_by_name(name)
    if t is None:
        raise HTTPException(404, "not_found")
    return t


async def _read_json(request: Request) -> dict[str, Any]:
    try:
        body = await request.json()
    except Exception:
        return {}
    return body if isinstance(body, dict) else {}
