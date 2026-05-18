# Azure DevOps Analytics Gateway (mock)

A configurable mock of the **Azure DevOps Analytics OData v4 feed**, plus a
Flutter front-end to manage it. Built to give integration platforms (Power
BI, Tableau, Azure Synapse, custom ETL) a real OData endpoint to connect to
without needing an Azure DevOps organization.

Two halves:

- `server/` — Dart `shelf` server exposing OData v4.0-preview endpoints
  shaped like `analytics.dev.azure.com/{org}/{project}/_odata/v4.0-preview/...`
  plus a JSON admin API under `/admin/*`.
- `app/`    — Flutter front-end (web / Android / iOS) to inspect and edit
  organisations, projects, entity types, entity sets, and rows.

## Running the server

```
cd server
dart pub get
dart run bin/server.dart            # listens on :8080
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

```
cd app
flutter create . --platforms=web,android,ios
flutter pub get
flutter run -d chrome    # or any other device
```

Configure the gateway base URL in the Settings tab; it persists via
`shared_preferences`.

## OData v4 surface

Implemented in phase 1:

- `$top`, `$skip`, `$orderby`, `$select`, `$format=json`
- `$count=true` (response `@odata.count`)
- `$filter` with `eq / ne / gt / ge / lt / le`, `and / or`, parentheses,
  `contains(...)`, `startswith(...)`, `endswith(...)`, `tolower / toupper /
  length`
- `$expand=NavProp` (single-level) — e.g. `WorkItems?$expand=Iteration,Area`
- Key-by-URL: `WorkItems(123)` and composite keys `Areas(AreaSK=...,ProjectSK=...)`
- EDMX 4.0 metadata with full schema (`xmlns:edmx="http://docs.oasis-open.org/odata/ns/edmx"`)

Deferred to phase 2:

- `$apply` (Analytics aggregation extension)
- `$batch` / multipart
- Real PAT / OAuth validation
- Change tracking / streaming

## Repository layout

```
azuredevopsgateway/
├── server/
│   ├── bin/server.dart
│   ├── lib/{models,store,seed,odata,admin}.dart
│   └── pubspec.yaml
└── app/
    ├── lib/{main,state,api,models}.dart
    ├── lib/screens/*.dart
    ├── lib/widgets/*.dart
    ├── analysis_options.yaml
    └── pubspec.yaml
```
