"""FastAPI application factory.

The OData surface lives at dynamic paths (``/{org}/_odata/...`` and
``/{org}/{project}/_odata/...``) so it's wired as a single catch-all
fallback route. Static routes — landing page, healthz, ``/admin/*`` —
are registered first and win by ordering.
"""
from __future__ import annotations

import logging
import sys
from pathlib import Path

from fastapi import FastAPI, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import HTMLResponse, RedirectResponse, Response

from .admin import build_admin_router
from .odata import ODataHandler
from .store import GatewayStore


log = logging.getLogger("ado_gateway")


_LANDING = """<!doctype html>
<html><head><meta charset="utf-8"><title>Azure DevOps Analytics Gateway (mock)</title>
<style>
  body { font: 14px/1.5 system-ui, sans-serif; max-width: 720px; margin: 40px auto; color: #1d1d1f; }
  code { background: #f4f4f5; padding: 2px 6px; border-radius: 4px; }
  pre  { background: #0f172a; color: #f1f5f9; padding: 12px 16px; border-radius: 6px; overflow:auto; }
</style></head><body>
<h1>Azure DevOps Analytics Gateway (mock)</h1>
<p>OData v4.0-preview surface, configurable through the Flutter admin app or
the <code>/admin/*</code> JSON API. Any <code>Authorization</code> header is
accepted, so Power BI &amp; co. can connect with any dummy PAT.</p>
<ul>
  <li><a href="/fabrikam/_odata/v4.0-preview/">/fabrikam/_odata/v4.0-preview/</a> &mdash; org service document</li>
  <li><a href="/fabrikam/_odata/v4.0-preview/$metadata">/fabrikam/_odata/v4.0-preview/$metadata</a> &mdash; EDMX 4.0</li>
  <li><a href="/fabrikam/Phoenix/_odata/v4.0-preview/">/fabrikam/Phoenix/_odata/v4.0-preview/</a> &mdash; project service document</li>
  <li><a href="/fabrikam/Phoenix/_odata/v4.0-preview/WorkItems?$count=true&$top=5">WorkItems?$count=true&amp;$top=5</a></li>
  <li><a href="/admin/organizations">/admin/organizations</a> &mdash; admin API</li>
</ul>
<pre>curl 'http://localhost:8080/fabrikam/Phoenix/_odata/v4.0-preview/WorkItems?$filter=State%20eq%20%27Active%27%20and%20WorkItemType%20eq%20%27User%20Story%27&$expand=Iteration,Area'</pre>
</body></html>
"""


def create_app(data_path: str | Path = "data/runtime.json") -> FastAPI:
    store = GatewayStore(persistence_path=data_path)
    store.load()

    app = FastAPI(
        title="Azure DevOps Analytics Gateway (mock)",
        version="0.1.0",
        docs_url=None,
        redoc_url=None,
        openapi_url=None,
    )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=["*"],
        allow_methods=["GET", "POST", "PUT", "PATCH", "DELETE", "OPTIONS"],
        allow_headers=[
            "content-type",
            "authorization",
            "accept",
            "odata-version",
            "odata-maxversion",
            "prefer",
            "x-requested-with",
        ],
        expose_headers=["odata-version", "content-length", "content-type"],
    )

    @app.middleware("http")
    async def accept_any_auth(request: Request, call_next):
        # Accept and ignore any Authorization header — Power BI / PAT
        # clients can connect with any dummy credential. Log the scheme
        # so it's visible the mock saw something.
        auth = request.headers.get("authorization")
        if auth:
            scheme = auth.split(" ", 1)[0]
            log.info("auth: presented scheme=%s (accepted)", scheme)
        return await call_next(request)

    @app.get("/", response_class=HTMLResponse)
    def landing():
        return _LANDING

    @app.get("/healthz")
    def healthz():
        return Response("ok", media_type="text/plain")

    @app.get("/admin")
    def admin_root():
        return RedirectResponse("/admin/organizations", status_code=301)

    app.include_router(build_admin_router(store), prefix="/admin")

    odata = ODataHandler(store)

    @app.api_route(
        "/{full_path:path}",
        methods=["GET", "POST", "PUT", "PATCH", "DELETE"],
    )
    async def odata_fallback(full_path: str, request: Request):
        return await odata.handle(request, full_path)

    return app


def main(argv: list[str] | None = None) -> None:
    import argparse

    parser = argparse.ArgumentParser(
        description="Mock Azure DevOps Analytics OData v4 gateway."
    )
    parser.add_argument("--host", default="0.0.0.0")
    parser.add_argument("--port", type=int, default=8080)
    parser.add_argument(
        "--data",
        default="data/runtime.json",
        help="Path used to persist the configured gateway state.",
    )
    parser.add_argument("--reload", action="store_true", help="Dev autoreload")
    args = parser.parse_args(argv)

    logging.basicConfig(
        level=logging.INFO,
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
        stream=sys.stdout,
    )

    import uvicorn

    if args.reload:
        # Reload mode needs an import path, not a live app object.
        import os

        os.environ["ADO_GATEWAY_DATA"] = str(args.data)
        uvicorn.run(
            "ado_gateway.app:_reloadable_app",
            host=args.host,
            port=args.port,
            reload=True,
            factory=True,
        )
    else:
        app = create_app(args.data)
        log.info(
            "Azure DevOps Analytics gateway mock listening on http://%s:%d",
            args.host,
            args.port,
        )
        log.info("  OData org    : http://%s:%d/<org>/_odata/v4.0-preview/", args.host, args.port)
        log.info("  OData project: http://%s:%d/<org>/<project>/_odata/v4.0-preview/", args.host, args.port)
        log.info("  Admin API    : http://%s:%d/admin/organizations", args.host, args.port)
        uvicorn.run(app, host=args.host, port=args.port)


def _reloadable_app() -> FastAPI:
    """Factory used in --reload mode so uvicorn can recreate the app on
    each module reload while honouring the --data CLI arg via env var."""
    import os

    return create_app(os.environ.get("ADO_GATEWAY_DATA", "data/runtime.json"))


if __name__ == "__main__":
    main()
