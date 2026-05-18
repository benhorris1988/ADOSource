"""In-memory store with optional JSON persistence.

Single-process; the FastAPI event loop is cooperative so no extra locking
is needed for the file writes — `save()` is called from inside the same
request handler that mutated state.
"""
from __future__ import annotations

import json
from pathlib import Path

from .models import Organization
from .seed import build_seed


class GatewayStore:
    def __init__(self, persistence_path: str | Path | None = "data/runtime.json"):
        self.persistence_path: Path | None = (
            Path(persistence_path) if persistence_path else None
        )
        self.organizations: list[Organization] = []

    def load(self) -> None:
        if self.persistence_path and self.persistence_path.exists():
            decoded = json.loads(self.persistence_path.read_text())
            self.organizations = [
                Organization.from_json(o) for o in decoded["organizations"]
            ]
            return
        self.organizations = build_seed()
        self.save()

    def save(self) -> None:
        if not self.persistence_path:
            return
        self.persistence_path.parent.mkdir(parents=True, exist_ok=True)
        payload = {
            "organizations": [o.to_json() for o in self.organizations],
        }
        self.persistence_path.write_text(json.dumps(payload, indent=2))

    def reset(self) -> None:
        self.organizations = build_seed()
        self.save()

    def org_by_name(self, name: str) -> Organization | None:
        return next((o for o in self.organizations if o.name == name), None)
