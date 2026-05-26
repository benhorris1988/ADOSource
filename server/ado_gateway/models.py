"""Domain models for the Azure DevOps Analytics mock.

JSON-serialisable so the same shapes are shared with the Flutter admin
client. Shape mirrors the Analytics OData v4 surface:

  Organization
    ├─ entityTypes (schema definitions shared across the org)
    ├─ entitySets  (org-scoped: Projects, Users, Processes, Teams, Areas, Iterations)
    └─ projects
         └─ entitySets (project-scoped: WorkItems, WorkItemRevisions,
                        PipelineRuns, PipelineJobs, PipelineTasks, …)
"""
from __future__ import annotations

from dataclasses import dataclass, field
from typing import Any


@dataclass
class Property:
    """One column on an EntityType.

    `edm_type` is an OData v4 EDM primitive type — `Edm.String`,
    `Edm.Int32`, `Edm.Int64`, `Edm.Decimal`, `Edm.Double`, `Edm.Boolean`,
    `Edm.DateTimeOffset`, `Edm.Date`, `Edm.Duration`, `Edm.Guid`.
    """

    name: str
    edm_type: str
    nullable: bool = True
    max_length: int | None = None
    precision: int | None = None
    scale: int | None = None
    label: str | None = None

    def to_json(self) -> dict[str, Any]:
        out: dict[str, Any] = {
            "name": self.name,
            "edmType": self.edm_type,
            "nullable": self.nullable,
        }
        if self.max_length is not None:
            out["maxLength"] = self.max_length
        if self.precision is not None:
            out["precision"] = self.precision
        if self.scale is not None:
            out["scale"] = self.scale
        if self.label is not None:
            out["label"] = self.label
        return out

    @classmethod
    def from_json(cls, j: dict[str, Any]) -> "Property":
        return cls(
            name=j["name"],
            edm_type=j["edmType"],
            nullable=j.get("nullable", True),
            max_length=j.get("maxLength"),
            precision=j.get("precision"),
            scale=j.get("scale"),
            label=j.get("label"),
        )


@dataclass
class NavigationProperty:
    """A relationship between two entity types — `WorkItem.Iteration` ⟶
    `Iteration` (single) or a collection. The mock resolves a nav by
    looking up the target row whose `target_key` equals the source row's
    `local_key`."""

    name: str
    target_entity_type_name: str
    target_entity_set_name: str
    local_key: str
    target_key: str
    collection: bool = False

    def to_json(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "targetEntityTypeName": self.target_entity_type_name,
            "targetEntitySetName": self.target_entity_set_name,
            "localKey": self.local_key,
            "targetKey": self.target_key,
            "collection": self.collection,
        }

    @classmethod
    def from_json(cls, j: dict[str, Any]) -> "NavigationProperty":
        return cls(
            name=j["name"],
            target_entity_type_name=j["targetEntityTypeName"],
            target_entity_set_name=j["targetEntitySetName"],
            local_key=j["localKey"],
            target_key=j["targetKey"],
            collection=j.get("collection", False),
        )


@dataclass
class EntityType:
    name: str
    keys: list[str] = field(default_factory=list)
    properties: list[Property] = field(default_factory=list)
    navigation_properties: list[NavigationProperty] = field(default_factory=list)

    def property_by_name(self, name: str) -> Property | None:
        return next((p for p in self.properties if p.name == name), None)

    def nav_by_name(self, name: str) -> NavigationProperty | None:
        return next((n for n in self.navigation_properties if n.name == name), None)

    def to_json(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "keys": list(self.keys),
            "properties": [p.to_json() for p in self.properties],
            "navigationProperties": [n.to_json() for n in self.navigation_properties],
        }

    @classmethod
    def from_json(cls, j: dict[str, Any]) -> "EntityType":
        return cls(
            name=j["name"],
            keys=list(j.get("keys", [])),
            properties=[Property.from_json(p) for p in j.get("properties", [])],
            navigation_properties=[
                NavigationProperty.from_json(n)
                for n in j.get("navigationProperties", [])
            ],
        )


@dataclass
class EntitySet:
    name: str
    entity_type_name: str
    rows: list[dict[str, Any]] = field(default_factory=list)

    def to_json(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "entityTypeName": self.entity_type_name,
            "rows": self.rows,
        }

    @classmethod
    def from_json(cls, j: dict[str, Any]) -> "EntitySet":
        return cls(
            name=j["name"],
            entity_type_name=j["entityTypeName"],
            rows=[dict(r) for r in j.get("rows", [])],
        )


@dataclass
class Project:
    name: str
    project_id: str = ""
    entity_sets: list[EntitySet] = field(default_factory=list)

    def entity_set_by_name(self, name: str) -> EntitySet | None:
        return next((s for s in self.entity_sets if s.name == name), None)

    def to_json(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "projectId": self.project_id,
            "entitySets": [s.to_json() for s in self.entity_sets],
        }

    @classmethod
    def from_json(cls, j: dict[str, Any]) -> "Project":
        return cls(
            name=j["name"],
            project_id=j.get("projectId", ""),
            entity_sets=[EntitySet.from_json(s) for s in j.get("entitySets", [])],
        )


@dataclass
class Organization:
    name: str
    description: str = ""
    entity_types: list[EntityType] = field(default_factory=list)
    entity_sets: list[EntitySet] = field(default_factory=list)
    projects: list[Project] = field(default_factory=list)

    def entity_type_by_name(self, name: str) -> EntityType | None:
        return next((t for t in self.entity_types if t.name == name), None)

    def entity_set_by_name(self, name: str) -> EntitySet | None:
        return next((s for s in self.entity_sets if s.name == name), None)

    def project_by_name(self, name: str) -> Project | None:
        return next((p for p in self.projects if p.name == name), None)

    def to_json(self) -> dict[str, Any]:
        return {
            "name": self.name,
            "description": self.description,
            "entityTypes": [t.to_json() for t in self.entity_types],
            "entitySets": [s.to_json() for s in self.entity_sets],
            "projects": [p.to_json() for p in self.projects],
        }

    @classmethod
    def from_json(cls, j: dict[str, Any]) -> "Organization":
        return cls(
            name=j["name"],
            description=j.get("description", ""),
            entity_types=[
                EntityType.from_json(t) for t in j.get("entityTypes", [])
            ],
            entity_sets=[EntitySet.from_json(s) for s in j.get("entitySets", [])],
            projects=[Project.from_json(p) for p in j.get("projects", [])],
        )
