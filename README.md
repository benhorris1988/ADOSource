# Azure DevOps Analytics Gateway (mock)

A configurable mock of the **Azure DevOps Analytics OData v4 feed**, plus a
Flutter front-end to manage it. Built to give integration platforms (Power
BI, Tableau, Azure Synapse, custom ETL) a real OData endpoint to connect to
without needing an Azure DevOps organization.

Two halves:

- `server/` — Python **FastAPI** service exposing OData v4.0-preview
  endpoints shaped like `analytics.dev.azure.com/{org}/{project}/_odata/v4.0-preview/...`
  plus a JSON admin API under `/admin/*`.
- `app/`    — Flutter front-end (web / Android / iOS) to inspect and edit
  organisations, projects, entity types, entity sets, and rows.

The Flutter app talks to the backend over plain HTTP/JSON, so the choice
of Python on the server side is invisible to the front end — the API
shapes haven't changed.

## Running the server

Either pip or conda works. Conda is what most offline / air-gapped boxes
have:

```bash
cd server
conda env create -f environment.yml
conda activate ado-gateway
python -m ado_gateway.app          # listens on :8080
```

Or with pip:

```bash
cd server
pip install -r requirements.txt
python -m ado_gateway.app
```

Optional flags:

```bash
python -m ado_gateway.app --host 0.0.0.0 --port 8080 --data data/runtime.json
python -m ado_gateway.app --reload      # dev autoreload
```

URLs of interest:

```
http://localhost:8080/                                                 — landing page
http://localhost:8080/fabrikam/_odata/v4.0-preview/                    — org service doc
http://localhost:8080/fabrikam/_odata/v4.0-preview/$metadata           — EDMX 4.0
http://localhost:8080/fabrikam/Phoenix/_odata/v4.0-preview/WorkItems?$count=true&$top=5
http://localhost:8080/admin/organizations                              — admin API
```

The server accepts (and ignores) any `Authorization` header, so a Power BI
"OData feed" connector configured for Basic / Bearer / PAT will connect
cleanly to the mock with any dummy credential.

State persists to `server/data/runtime.json`. Delete that file (or
`POST /admin/reset`) to restore the seed.

## Running the app

The repository ships only the cross-platform Dart sources. Generate
platform folders on first checkout:

```bash
cd app
flutter create . --platforms=web,android,ios
flutter pub get
flutter run -d chrome
```

For deployment to an air-gapped box, build a static web bundle on a
connected machine and copy the output:

```bash
flutter build web --release        # produces build/web/
# Copy build/web/ to the offline server and serve with any static
# HTTP server — python -m http.server, nginx, caddy, etc. No Dart or
# Flutter SDK is needed at runtime.
```

Configure the gateway base URL in the Settings tab; it persists via
`shared_preferences`.

## OData v4 surface

Implemented in phase 1:

- `$top`, `$skip`, `$orderby`, `$select`, `$format=json`
- `$count=true` (response `@odata.count`)
- `$filter` with `eq / ne / gt / ge / lt / le`, `and / or`, parentheses,
  `contains(...)`, `startswith(...)`, `endswith(...)`, `tolower / toupper
  / length / trim`
- `$expand=NavProp` (single-level) — e.g. `WorkItems?$expand=Iteration,Area`
- Key-by-URL: `WorkItems(123)` and composite keys `Areas(AreaSK=...,ProjectSK=...)`
- EDMX 4.0 metadata with full schema (`xmlns:edmx="http://docs.oasis-open.org/odata/ns/edmx"`)

Deferred to phase 2:

- `$apply` (Analytics aggregation extension)
- `$batch` / multipart
- Real PAT / OAuth validation
- Change tracking / streaming

## Air-gapped / offline deployment

Both halves are designed to run with no external network at runtime:

- **Backend**: `fastapi` and `uvicorn` are on conda-forge, so a mirrored
  conda channel covers it. No outbound HTTP at runtime. State lives in
  `server/data/runtime.json`.
- **Frontend**: `flutter build web` emits a static bundle (HTML + JS +
  CanvasKit). Any static HTTP server can serve it — including Python's
  built-in `http.server` on the same box that runs the backend. No
  Dart/Flutter SDK is needed at runtime.

## Repository layout

```
azuredevopsgateway/
├── server/
│   ├── ado_gateway/
│   │   ├── __init__.py
│   │   ├── app.py             FastAPI factory + CLI entry point
│   │   ├── admin.py           JSON admin API (/admin/*)
│   │   ├── odata.py           OData v4 surface + EDMX 4.0 metadata
│   │   ├── filter_parser.py   $filter expression parser
│   │   ├── models.py          Organization / Project / EntityType / …
│   │   ├── seed.py            fabrikam + Phoenix + Atlas seed data
│   │   └── store.py           JSON-file-backed in-memory store
│   ├── environment.yml        conda env (conda-forge)
│   ├── requirements.txt       pip equivalent
│   └── pyproject.toml
└── app/
    ├── lib/{main,state,api,models}.dart
    ├── lib/screens/*.dart
    ├── lib/widgets/*.dart
    ├── analysis_options.yaml
    └── pubspec.yaml
```
