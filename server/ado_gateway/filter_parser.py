"""OData v4 ``$filter`` expression parser & evaluator.

Supports ``eq / ne / gt / ge / lt / le``, ``and / or``, parens, and the
v4 string functions ``contains / startswith / endswith / tolower /
toupper / length / trim``. Date / datetime / GUID literals can be
unquoted (v4 style) or single-quoted (string style); both are accepted.
"""
from __future__ import annotations

import re
from dataclasses import dataclass
from typing import Any, Callable


# ─── AST nodes ─────────────────────────────────────────────────────────


@dataclass
class _Lit:
    v: Any

    def value(self, row: dict[str, Any]) -> Any:
        return self.v

    def evaluate(self, row: dict[str, Any]) -> bool | None:
        return self.v if isinstance(self.v, bool) else None


@dataclass
class _Field:
    name: str

    def value(self, row: dict[str, Any]) -> Any:
        return row.get(self.name)

    def evaluate(self, row: dict[str, Any]) -> bool | None:
        v = self.value(row)
        return v if isinstance(v, bool) else None


@dataclass
class _Func:
    name: str
    args: list[Any]

    def value(self, row: dict[str, Any]) -> Any:
        def s(i: int) -> str:
            v = self.args[i].value(row)
            return "" if v is None else str(v)

        match self.name:
            case "contains":
                return s(1) in s(0)
            case "startswith":
                return s(0).startswith(s(1))
            case "endswith":
                return s(0).endswith(s(1))
            case "tolower":
                return s(0).lower()
            case "toupper":
                return s(0).upper()
            case "length":
                return len(s(0))
            case "trim":
                return s(0).strip()
        return None

    def evaluate(self, row: dict[str, Any]) -> bool | None:
        v = self.value(row)
        return v if isinstance(v, bool) else None


@dataclass
class _BinOp:
    op: str
    left: Any
    right: Any

    def evaluate(self, row: dict[str, Any]) -> bool | None:
        if self.op == "and":
            return bool(self.left.evaluate(row)) and bool(self.right.evaluate(row))
        if self.op == "or":
            return bool(self.left.evaluate(row)) or bool(self.right.evaluate(row))
        l = self.left.value(row)
        r = self.right.value(row)
        cmp = _compare_values(l, r)
        return {
            "eq": cmp == 0,
            "ne": cmp != 0,
            "gt": cmp > 0,
            "ge": cmp >= 0,
            "lt": cmp < 0,
            "le": cmp <= 0,
        }[self.op]


def _compare_values(a: Any, b: Any) -> int:
    if a is None and b is None:
        return 0
    if a is None:
        return -1
    if b is None:
        return 1
    if isinstance(a, (int, float)) and isinstance(b, (int, float)) and not isinstance(a, bool) and not isinstance(b, bool):
        return (a > b) - (a < b)
    try:
        an, bn = float(a), float(b)
        return (an > bn) - (an < bn)
    except (TypeError, ValueError):
        pass
    sa, sb = str(a), str(b)
    return (sa > sb) - (sa < sb)


# ─── Parser ────────────────────────────────────────────────────────────


_DATETIME_RE = re.compile(
    r"\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+\-]\d{2}:\d{2})"
)
_DATE_RE = re.compile(r"\d{4}-\d{2}-\d{2}(?![T\d])")
_GUID_RE = re.compile(
    r"[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-"
    r"[0-9a-fA-F]{4}-[0-9a-fA-F]{12}"
)
_NUMBER_RE = re.compile(r"-?\d+(\.\d+)?")
_IDENT_RE = re.compile(r"[A-Za-z_][A-Za-z0-9_]*")
_WORDCHAR_RE = re.compile(r"[A-Za-z0-9_]")


class FilterParser:
    def __init__(self, src: str) -> None:
        self._src = src
        self._pos = 0

    def parse(self):
        node = self._parse_or()
        self._skip_ws()
        if self._pos != len(self._src):
            raise ValueError(f"Unexpected trailing input at {self._pos}")
        return node

    def _parse_or(self):
        left = self._parse_and()
        while True:
            self._skip_ws()
            if self._consume_keyword("or"):
                right = self._parse_and()
                left = _BinOp("or", left, right)
            else:
                return left

    def _parse_and(self):
        left = self._parse_cmp()
        while True:
            self._skip_ws()
            if self._consume_keyword("and"):
                right = self._parse_cmp()
                left = _BinOp("and", left, right)
            else:
                return left

    def _parse_cmp(self):
        left = self._parse_prim()
        self._skip_ws()
        for op in ("eq", "ne", "ge", "le", "gt", "lt"):
            if self._consume_keyword(op):
                right = self._parse_prim()
                return _BinOp(op, left, right)
        return left

    def _parse_prim(self):
        self._skip_ws()
        if self._pos >= len(self._src):
            raise ValueError("Unexpected end")
        c = self._src[self._pos]
        if c == "(":
            self._pos += 1
            inner = self._parse_or()
            self._skip_ws()
            if self._pos >= len(self._src) or self._src[self._pos] != ")":
                raise ValueError('Missing ")"')
            self._pos += 1
            return inner
        if c == "'":
            return self._parse_string()

        # Unquoted v4 datetime / date / guid literals.
        m = _DATETIME_RE.match(self._src, self._pos)
        if m:
            self._pos = m.end()
            return _Lit(m.group(0))
        m = _DATE_RE.match(self._src, self._pos)
        if m:
            self._pos = m.end()
            return _Lit(m.group(0))
        m = _GUID_RE.match(self._src, self._pos)
        if m:
            self._pos = m.end()
            return _Lit(m.group(0))

        if c.isdigit() or c == "-":
            return self._parse_number()

        ident = self._parse_ident()
        self._skip_ws()
        if self._pos < len(self._src) and self._src[self._pos] == "(":
            # function call
            self._pos += 1
            args: list[Any] = []
            self._skip_ws()
            if self._pos < len(self._src) and self._src[self._pos] != ")":
                while True:
                    args.append(self._parse_prim())
                    self._skip_ws()
                    if self._pos < len(self._src) and self._src[self._pos] == ",":
                        self._pos += 1
                        continue
                    break
            self._skip_ws()
            if self._pos >= len(self._src) or self._src[self._pos] != ")":
                raise ValueError(f'Missing ")" after function {ident}')
            self._pos += 1
            return _Func(ident, args)

        if ident == "true":
            return _Lit(True)
        if ident == "false":
            return _Lit(False)
        if ident == "null":
            return _Lit(None)
        return _Field(ident)

    def _parse_string(self) -> _Lit:
        buf: list[str] = []
        self._pos += 1  # opening quote
        while self._pos < len(self._src):
            c = self._src[self._pos]
            if c == "'":
                if self._pos + 1 < len(self._src) and self._src[self._pos + 1] == "'":
                    buf.append("'")
                    self._pos += 2
                    continue
                self._pos += 1
                return _Lit("".join(buf))
            buf.append(c)
            self._pos += 1
        raise ValueError("Unterminated string literal")

    def _parse_number(self) -> _Lit:
        m = _NUMBER_RE.match(self._src, self._pos)
        if not m:
            raise ValueError("Expected number")
        self._pos = m.end()
        txt = m.group(0)
        n: Any = float(txt) if "." in txt else int(txt)
        # OData v4 numeric suffixes (L / M / d / f) — consume and ignore.
        if self._pos < len(self._src) and self._src[self._pos] in "LMdfDF":
            self._pos += 1
        return _Lit(n)

    def _parse_ident(self) -> str:
        m = _IDENT_RE.match(self._src, self._pos)
        if not m:
            raise ValueError(f'Expected identifier at {self._pos} in "{self._src}"')
        self._pos = m.end()
        return m.group(0)

    def _consume_keyword(self, kw: str) -> bool:
        self._skip_ws()
        end = self._pos + len(kw)
        if end > len(self._src):
            return False
        if self._src[self._pos : end].lower() != kw:
            return False
        next_char = self._src[end] if end < len(self._src) else " "
        if _WORDCHAR_RE.match(next_char):
            return False
        self._pos = end
        return True

    def _skip_ws(self) -> None:
        while self._pos < len(self._src) and self._src[self._pos].isspace():
            self._pos += 1


def evaluate_filter(src: str) -> Callable[[dict[str, Any]], bool]:
    """Compile a $filter expression into a row predicate."""
    ast = FilterParser(src).parse()

    def predicate(row: dict[str, Any]) -> bool:
        return bool(ast.evaluate(row))

    return predicate
