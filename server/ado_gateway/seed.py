"""Azure DevOps Analytics-style seed.

Shape, key names, and relationships mirror the real Analytics OData v4
schema documented at
learn.microsoft.com/azure/devops/report/extend-analytics/data-model-analytics-service.

One organisation (`fabrikam`) with two projects (`Phoenix`, `Atlas`),
full org-scoped reference data, and a believable spread of work items,
iterations, areas, teams, and pipeline runs.
"""
from __future__ import annotations

from .models import (
    EntitySet,
    EntityType,
    NavigationProperty,
    Organization,
    Project,
    Property,
)


def build_seed() -> list[Organization]:
    return [_fabrikam()]


def _fabrikam() -> Organization:
    # ─── Entity types ───────────────────────────────────────────────────
    project_type = EntityType(
        name="Project",
        keys=["ProjectSK"],
        properties=[
            Property("ProjectSK", "Edm.Guid", nullable=False, label="Project Surrogate Key"),
            Property("ProjectId", "Edm.Guid", nullable=False, label="Project Id"),
            Property("ProjectName", "Edm.String", max_length=256, nullable=False, label="Project Name"),
            Property("ProjectState", "Edm.String", max_length=32, label="Project State"),
        ],
    )

    user_type = EntityType(
        name="User",
        keys=["UserSK"],
        properties=[
            Property("UserSK", "Edm.Guid", nullable=False, label="User Surrogate Key"),
            Property("UserId", "Edm.Guid", nullable=False, label="User Id"),
            Property("UserName", "Edm.String", max_length=256, label="Display Name"),
            Property("UserEmail", "Edm.String", max_length=256, label="Email"),
        ],
    )

    process_type = EntityType(
        name="Process",
        keys=["ProcessSK"],
        properties=[
            Property("ProcessSK", "Edm.Guid", nullable=False),
            Property("ProcessName", "Edm.String", max_length=64, label="Process Name"),
        ],
    )

    team_type = EntityType(
        name="Team",
        keys=["TeamSK"],
        properties=[
            Property("TeamSK", "Edm.Guid", nullable=False),
            Property("TeamId", "Edm.Guid", nullable=False),
            Property("TeamName", "Edm.String", max_length=256, label="Team Name"),
            Property("ProjectSK", "Edm.Guid", nullable=False),
        ],
    )

    area_type = EntityType(
        name="Area",
        keys=["AreaSK", "ProjectSK"],
        properties=[
            Property("AreaSK", "Edm.Guid", nullable=False),
            Property("AreaId", "Edm.Int32", nullable=False),
            Property("AreaPath", "Edm.String", max_length=1024, label="Area Path"),
            Property("ProjectSK", "Edm.Guid", nullable=False),
        ],
    )

    iteration_type = EntityType(
        name="Iteration",
        keys=["IterationSK"],
        properties=[
            Property("IterationSK", "Edm.Guid", nullable=False),
            Property("IterationId", "Edm.Int32", nullable=False),
            Property("IterationPath", "Edm.String", max_length=1024, label="Iteration Path"),
            Property("StartDate", "Edm.DateTimeOffset"),
            Property("EndDate", "Edm.DateTimeOffset"),
            Property("ProjectSK", "Edm.Guid", nullable=False),
        ],
    )

    work_item_type = EntityType(
        name="WorkItem",
        keys=["WorkItemId"],
        properties=[
            Property("WorkItemId", "Edm.Int32", nullable=False, label="Work Item Id"),
            Property("Title", "Edm.String", max_length=512),
            Property("WorkItemType", "Edm.String", max_length=64, label="Work Item Type"),
            Property("State", "Edm.String", max_length=64, label="State"),
            Property("AssignedTo", "Edm.String", max_length=256, label="Assigned To"),
            Property("AreaSK", "Edm.Guid"),
            Property("IterationSK", "Edm.Guid"),
            Property("CreatedDate", "Edm.DateTimeOffset"),
            Property("ChangedDate", "Edm.DateTimeOffset"),
            Property("StoryPoints", "Edm.Double", label="Story Points"),
            Property("Priority", "Edm.Int32", label="Priority"),
            Property("Tags", "Edm.String", max_length=1024),
        ],
        navigation_properties=[
            NavigationProperty(
                name="Iteration",
                target_entity_type_name="Iteration",
                target_entity_set_name="Iterations",
                local_key="IterationSK",
                target_key="IterationSK",
            ),
            NavigationProperty(
                name="Area",
                target_entity_type_name="Area",
                target_entity_set_name="Areas",
                local_key="AreaSK",
                target_key="AreaSK",
            ),
        ],
    )

    work_item_revision_type = EntityType(
        name="WorkItemRevision",
        keys=["WorkItemRevisionSK"],
        properties=[
            Property("WorkItemRevisionSK", "Edm.Guid", nullable=False),
            Property("WorkItemId", "Edm.Int32", nullable=False),
            Property("RevisedDate", "Edm.DateTimeOffset"),
            Property("State", "Edm.String", max_length=64),
            Property("Title", "Edm.String", max_length=512),
        ],
    )

    work_item_snapshot_type = EntityType(
        name="WorkItemSnapshot",
        keys=["WorkItemId", "DateSK"],
        properties=[
            Property("WorkItemId", "Edm.Int32", nullable=False),
            Property("DateSK", "Edm.Int32", nullable=False),
            Property("DateValue", "Edm.Date"),
            Property("State", "Edm.String", max_length=64),
            Property("StoryPoints", "Edm.Double"),
            Property("IterationSK", "Edm.Guid"),
        ],
    )

    work_item_board_snapshot_type = EntityType(
        name="WorkItemBoardSnapshot",
        keys=["WorkItemId", "DateSK"],
        properties=[
            Property("WorkItemId", "Edm.Int32", nullable=False),
            Property("DateSK", "Edm.Int32", nullable=False),
            Property("DateValue", "Edm.Date"),
            Property("BoardColumn", "Edm.String", max_length=256),
            Property("BoardColumnDone", "Edm.Boolean"),
        ],
    )

    pipeline_run_type = EntityType(
        name="PipelineRun",
        keys=["PipelineRunSK"],
        properties=[
            Property("PipelineRunSK", "Edm.Guid", nullable=False),
            Property("PipelineName", "Edm.String", max_length=256),
            Property("RunNumber", "Edm.Int64"),
            Property("Result", "Edm.String", max_length=32),
            Property("StartTime", "Edm.DateTimeOffset"),
            Property("FinishTime", "Edm.DateTimeOffset"),
            Property("Reason", "Edm.String", max_length=64),
        ],
    )

    pipeline_job_type = EntityType(
        name="PipelineJob",
        keys=["PipelineJobSK"],
        properties=[
            Property("PipelineJobSK", "Edm.Guid", nullable=False),
            Property("PipelineRunSK", "Edm.Guid", nullable=False),
            Property("JobName", "Edm.String", max_length=256),
            Property("Result", "Edm.String", max_length=32),
            Property("Duration", "Edm.Duration"),
        ],
    )

    pipeline_task_type = EntityType(
        name="PipelineTask",
        keys=["PipelineTaskSK"],
        properties=[
            Property("PipelineTaskSK", "Edm.Guid", nullable=False),
            Property("PipelineJobSK", "Edm.Guid", nullable=False),
            Property("TaskName", "Edm.String", max_length=256),
            Property("Result", "Edm.String", max_length=32),
            Property("Duration", "Edm.Duration"),
        ],
    )

    # ─── Seed data ──────────────────────────────────────────────────────
    phoenix_sk = "11111111-1111-4111-8111-111111111111"
    atlas_sk = "22222222-2222-4222-8222-222222222222"

    alice_sk = "a0000000-0000-4000-8000-000000000001"
    bob_sk = "a0000000-0000-4000-8000-000000000002"
    carol_sk = "a0000000-0000-4000-8000-000000000003"
    dan_sk = "a0000000-0000-4000-8000-000000000004"
    eve_sk = "a0000000-0000-4000-8000-000000000005"

    agile_sk = "c0000000-0000-4000-8000-000000000001"
    scrum_sk = "c0000000-0000-4000-8000-000000000002"
    basic_sk = "c0000000-0000-4000-8000-000000000003"

    ph_s1 = "d0000000-0000-4000-8000-000000000011"
    ph_s2 = "d0000000-0000-4000-8000-000000000012"
    ph_s3 = "d0000000-0000-4000-8000-000000000013"
    at_s1 = "d0000000-0000-4000-8000-000000000021"
    at_s2 = "d0000000-0000-4000-8000-000000000022"
    at_s3 = "d0000000-0000-4000-8000-000000000023"

    ph_web = "e0000000-0000-4000-8000-000000000011"
    ph_api = "e0000000-0000-4000-8000-000000000012"
    ph_infra = "e0000000-0000-4000-8000-000000000013"
    at_core = "e0000000-0000-4000-8000-000000000021"
    at_ux = "e0000000-0000-4000-8000-000000000022"

    return Organization(
        name="fabrikam",
        description="Sample Azure DevOps Analytics organization",
        entity_types=[
            project_type,
            user_type,
            process_type,
            team_type,
            area_type,
            iteration_type,
            work_item_type,
            work_item_revision_type,
            work_item_snapshot_type,
            work_item_board_snapshot_type,
            pipeline_run_type,
            pipeline_job_type,
            pipeline_task_type,
        ],
        entity_sets=[
            EntitySet(
                name="Projects",
                entity_type_name="Project",
                rows=[
                    {"ProjectSK": phoenix_sk, "ProjectId": phoenix_sk, "ProjectName": "Phoenix", "ProjectState": "WellFormed"},
                    {"ProjectSK": atlas_sk, "ProjectId": atlas_sk, "ProjectName": "Atlas", "ProjectState": "WellFormed"},
                ],
            ),
            EntitySet(
                name="Users",
                entity_type_name="User",
                rows=[
                    {"UserSK": alice_sk, "UserId": alice_sk, "UserName": "Alice Anderson", "UserEmail": "alice@fabrikam.com"},
                    {"UserSK": bob_sk, "UserId": bob_sk, "UserName": "Bob Brown", "UserEmail": "bob@fabrikam.com"},
                    {"UserSK": carol_sk, "UserId": carol_sk, "UserName": "Carol Carter", "UserEmail": "carol@fabrikam.com"},
                    {"UserSK": dan_sk, "UserId": dan_sk, "UserName": "Dan Davis", "UserEmail": "dan@fabrikam.com"},
                    {"UserSK": eve_sk, "UserId": eve_sk, "UserName": "Eve Edwards", "UserEmail": "eve@fabrikam.com"},
                ],
            ),
            EntitySet(
                name="Processes",
                entity_type_name="Process",
                rows=[
                    {"ProcessSK": agile_sk, "ProcessName": "Agile"},
                    {"ProcessSK": scrum_sk, "ProcessName": "Scrum"},
                    {"ProcessSK": basic_sk, "ProcessName": "Basic"},
                ],
            ),
            EntitySet(
                name="Teams",
                entity_type_name="Team",
                rows=[
                    {"TeamSK": "f0000000-0000-4000-8000-000000000011", "TeamId": "f0000000-0000-4000-8000-000000000011", "TeamName": "Phoenix Team", "ProjectSK": phoenix_sk},
                    {"TeamSK": "f0000000-0000-4000-8000-000000000012", "TeamId": "f0000000-0000-4000-8000-000000000012", "TeamName": "Phoenix Platform", "ProjectSK": phoenix_sk},
                    {"TeamSK": "f0000000-0000-4000-8000-000000000021", "TeamId": "f0000000-0000-4000-8000-000000000021", "TeamName": "Atlas Team", "ProjectSK": atlas_sk},
                ],
            ),
            EntitySet(
                name="Areas",
                entity_type_name="Area",
                rows=[
                    {"AreaSK": ph_web, "AreaId": 101, "AreaPath": "Phoenix\\Web", "ProjectSK": phoenix_sk},
                    {"AreaSK": ph_api, "AreaId": 102, "AreaPath": "Phoenix\\API", "ProjectSK": phoenix_sk},
                    {"AreaSK": ph_infra, "AreaId": 103, "AreaPath": "Phoenix\\Infra", "ProjectSK": phoenix_sk},
                    {"AreaSK": at_core, "AreaId": 201, "AreaPath": "Atlas\\Core", "ProjectSK": atlas_sk},
                    {"AreaSK": at_ux, "AreaId": 202, "AreaPath": "Atlas\\UX", "ProjectSK": atlas_sk},
                ],
            ),
            EntitySet(
                name="Iterations",
                entity_type_name="Iteration",
                rows=[
                    {"IterationSK": ph_s1, "IterationId": 1101, "IterationPath": "Phoenix\\Sprint 1", "StartDate": "2026-03-30T00:00:00Z", "EndDate": "2026-04-12T23:59:59Z", "ProjectSK": phoenix_sk},
                    {"IterationSK": ph_s2, "IterationId": 1102, "IterationPath": "Phoenix\\Sprint 2", "StartDate": "2026-04-13T00:00:00Z", "EndDate": "2026-04-26T23:59:59Z", "ProjectSK": phoenix_sk},
                    {"IterationSK": ph_s3, "IterationId": 1103, "IterationPath": "Phoenix\\Sprint 3", "StartDate": "2026-04-27T00:00:00Z", "EndDate": "2026-05-10T23:59:59Z", "ProjectSK": phoenix_sk},
                    {"IterationSK": at_s1, "IterationId": 2101, "IterationPath": "Atlas\\Sprint 1", "StartDate": "2026-04-06T00:00:00Z", "EndDate": "2026-04-19T23:59:59Z", "ProjectSK": atlas_sk},
                    {"IterationSK": at_s2, "IterationId": 2102, "IterationPath": "Atlas\\Sprint 2", "StartDate": "2026-04-20T00:00:00Z", "EndDate": "2026-05-03T23:59:59Z", "ProjectSK": atlas_sk},
                    {"IterationSK": at_s3, "IterationId": 2103, "IterationPath": "Atlas\\Sprint 3", "StartDate": "2026-05-04T00:00:00Z", "EndDate": "2026-05-17T23:59:59Z", "ProjectSK": atlas_sk},
                ],
            ),
        ],
        projects=[
            _phoenix_project(ph_web, ph_api, ph_infra, ph_s1, ph_s2, ph_s3),
            _atlas_project(at_core, at_ux, at_s1, at_s2, at_s3),
        ],
    )


def _phoenix_project(ph_web, ph_api, ph_infra, ph_s1, ph_s2, ph_s3) -> Project:
    return Project(
        name="Phoenix",
        project_id="11111111-1111-4111-8111-111111111111",
        entity_sets=[
            EntitySet(
                name="WorkItems",
                entity_type_name="WorkItem",
                rows=[
                    {"WorkItemId": 1001, "Title": "Customer can sign in with SSO", "WorkItemType": "User Story", "State": "Active", "AssignedTo": "Alice Anderson", "AreaSK": ph_web, "IterationSK": ph_s2, "CreatedDate": "2026-04-05T10:00:00Z", "ChangedDate": "2026-04-20T14:32:00Z", "StoryPoints": 5.0, "Priority": 2, "Tags": "auth;identity"},
                    {"WorkItemId": 1002, "Title": "Login page returns 500 on empty password", "WorkItemType": "Bug", "State": "Resolved", "AssignedTo": "Bob Brown", "AreaSK": ph_web, "IterationSK": ph_s2, "CreatedDate": "2026-04-14T09:11:00Z", "ChangedDate": "2026-04-21T16:00:00Z", "StoryPoints": None, "Priority": 1, "Tags": "auth;regression"},
                    {"WorkItemId": 1003, "Title": "Add OData connector docs", "WorkItemType": "Task", "State": "Closed", "AssignedTo": "Carol Carter", "AreaSK": ph_api, "IterationSK": ph_s1, "CreatedDate": "2026-03-31T12:00:00Z", "ChangedDate": "2026-04-08T11:30:00Z", "StoryPoints": None, "Priority": 3, "Tags": "docs"},
                    {"WorkItemId": 1004, "Title": "Audit log retention policy", "WorkItemType": "User Story", "State": "New", "AssignedTo": "Dan Davis", "AreaSK": ph_infra, "IterationSK": ph_s3, "CreatedDate": "2026-04-28T08:00:00Z", "ChangedDate": "2026-04-28T08:00:00Z", "StoryPoints": 8.0, "Priority": 2, "Tags": "security;compliance"},
                    {"WorkItemId": 1005, "Title": "Migrate to .NET 9", "WorkItemType": "User Story", "State": "Active", "AssignedTo": "Eve Edwards", "AreaSK": ph_api, "IterationSK": ph_s3, "CreatedDate": "2026-04-27T09:00:00Z", "ChangedDate": "2026-05-02T11:00:00Z", "StoryPoints": 13.0, "Priority": 2, "Tags": "tech-debt"},
                    {"WorkItemId": 1006, "Title": "Memory leak in worker pool", "WorkItemType": "Bug", "State": "Active", "AssignedTo": "Alice Anderson", "AreaSK": ph_infra, "IterationSK": ph_s3, "CreatedDate": "2026-04-30T15:30:00Z", "ChangedDate": "2026-05-05T10:00:00Z", "StoryPoints": None, "Priority": 1, "Tags": "reliability"},
                    {"WorkItemId": 1007, "Title": "Wire up Application Insights traces", "WorkItemType": "Task", "State": "New", "AssignedTo": "Bob Brown", "AreaSK": ph_infra, "IterationSK": ph_s3, "CreatedDate": "2026-05-01T09:00:00Z", "ChangedDate": "2026-05-01T09:00:00Z", "StoryPoints": None, "Priority": 3, "Tags": "observability"},
                ],
            ),
            EntitySet(
                name="WorkItemRevisions",
                entity_type_name="WorkItemRevision",
                rows=[
                    {"WorkItemRevisionSK": "b0000000-0000-4000-8000-000000001001", "WorkItemId": 1001, "RevisedDate": "2026-04-05T10:00:00Z", "State": "New", "Title": "Customer can sign in with SSO"},
                    {"WorkItemRevisionSK": "b0000000-0000-4000-8000-000000001002", "WorkItemId": 1001, "RevisedDate": "2026-04-13T15:00:00Z", "State": "Active", "Title": "Customer can sign in with SSO"},
                    {"WorkItemRevisionSK": "b0000000-0000-4000-8000-000000001003", "WorkItemId": 1002, "RevisedDate": "2026-04-14T09:11:00Z", "State": "New", "Title": "Login page returns 500 on empty password"},
                    {"WorkItemRevisionSK": "b0000000-0000-4000-8000-000000001004", "WorkItemId": 1002, "RevisedDate": "2026-04-21T16:00:00Z", "State": "Resolved", "Title": "Login page returns 500 on empty password"},
                ],
            ),
            EntitySet(
                name="WorkItemSnapshot",
                entity_type_name="WorkItemSnapshot",
                rows=[
                    {"WorkItemId": 1001, "DateSK": 20260405, "DateValue": "2026-04-05", "State": "New", "StoryPoints": 5.0, "IterationSK": ph_s2},
                    {"WorkItemId": 1001, "DateSK": 20260415, "DateValue": "2026-04-15", "State": "Active", "StoryPoints": 5.0, "IterationSK": ph_s2},
                    {"WorkItemId": 1002, "DateSK": 20260414, "DateValue": "2026-04-14", "State": "New", "StoryPoints": None, "IterationSK": ph_s2},
                    {"WorkItemId": 1002, "DateSK": 20260421, "DateValue": "2026-04-21", "State": "Resolved", "StoryPoints": None, "IterationSK": ph_s2},
                ],
            ),
            EntitySet(
                name="WorkItemBoardSnapshot",
                entity_type_name="WorkItemBoardSnapshot",
                rows=[
                    {"WorkItemId": 1001, "DateSK": 20260405, "DateValue": "2026-04-05", "BoardColumn": "New", "BoardColumnDone": False},
                    {"WorkItemId": 1001, "DateSK": 20260415, "DateValue": "2026-04-15", "BoardColumn": "Active", "BoardColumnDone": False},
                    {"WorkItemId": 1003, "DateSK": 20260408, "DateValue": "2026-04-08", "BoardColumn": "Closed", "BoardColumnDone": True},
                ],
            ),
            EntitySet(
                name="PipelineRuns",
                entity_type_name="PipelineRun",
                rows=[
                    {"PipelineRunSK": "70000000-0000-4000-8000-000000000101", "PipelineName": "phoenix-web-ci", "RunNumber": 4501, "Result": "Succeeded", "StartTime": "2026-05-05T09:00:00Z", "FinishTime": "2026-05-05T09:12:31Z", "Reason": "individualCI"},
                    {"PipelineRunSK": "70000000-0000-4000-8000-000000000102", "PipelineName": "phoenix-api-ci", "RunNumber": 4502, "Result": "Failed", "StartTime": "2026-05-05T11:00:00Z", "FinishTime": "2026-05-05T11:07:14Z", "Reason": "individualCI"},
                    {"PipelineRunSK": "70000000-0000-4000-8000-000000000103", "PipelineName": "phoenix-web-ci", "RunNumber": 4503, "Result": "Succeeded", "StartTime": "2026-05-06T08:00:00Z", "FinishTime": "2026-05-06T08:11:48Z", "Reason": "pullRequest"},
                ],
            ),
            EntitySet(
                name="PipelineJobs",
                entity_type_name="PipelineJob",
                rows=[
                    {"PipelineJobSK": "80000000-0000-4000-8000-000000000101", "PipelineRunSK": "70000000-0000-4000-8000-000000000101", "JobName": "build", "Result": "Succeeded", "Duration": "PT8M12S"},
                    {"PipelineJobSK": "80000000-0000-4000-8000-000000000102", "PipelineRunSK": "70000000-0000-4000-8000-000000000101", "JobName": "test", "Result": "Succeeded", "Duration": "PT4M19S"},
                    {"PipelineJobSK": "80000000-0000-4000-8000-000000000103", "PipelineRunSK": "70000000-0000-4000-8000-000000000102", "JobName": "build", "Result": "Failed", "Duration": "PT7M14S"},
                ],
            ),
            EntitySet(
                name="PipelineTasks",
                entity_type_name="PipelineTask",
                rows=[
                    {"PipelineTaskSK": "90000000-0000-4000-8000-000000000101", "PipelineJobSK": "80000000-0000-4000-8000-000000000101", "TaskName": "Restore", "Result": "Succeeded", "Duration": "PT1M02S"},
                    {"PipelineTaskSK": "90000000-0000-4000-8000-000000000102", "PipelineJobSK": "80000000-0000-4000-8000-000000000101", "TaskName": "Build", "Result": "Succeeded", "Duration": "PT5M48S"},
                    {"PipelineTaskSK": "90000000-0000-4000-8000-000000000103", "PipelineJobSK": "80000000-0000-4000-8000-000000000103", "TaskName": "Build", "Result": "Failed", "Duration": "PT6M58S"},
                ],
            ),
        ],
    )


def _atlas_project(at_core, at_ux, at_s1, at_s2, at_s3) -> Project:
    return Project(
        name="Atlas",
        project_id="22222222-2222-4222-8222-222222222222",
        entity_sets=[
            EntitySet(
                name="WorkItems",
                entity_type_name="WorkItem",
                rows=[
                    {"WorkItemId": 2001, "Title": "Redesign onboarding flow", "WorkItemType": "User Story", "State": "Active", "AssignedTo": "Carol Carter", "AreaSK": at_ux, "IterationSK": at_s2, "CreatedDate": "2026-04-18T10:00:00Z", "ChangedDate": "2026-04-25T13:15:00Z", "StoryPoints": 8.0, "Priority": 1, "Tags": "ux;activation"},
                    {"WorkItemId": 2002, "Title": "Search returns stale results", "WorkItemType": "Bug", "State": "Active", "AssignedTo": "Dan Davis", "AreaSK": at_core, "IterationSK": at_s2, "CreatedDate": "2026-04-22T11:00:00Z", "ChangedDate": "2026-04-26T09:00:00Z", "StoryPoints": None, "Priority": 2, "Tags": "search"},
                    {"WorkItemId": 2003, "Title": "Add CSV export", "WorkItemType": "User Story", "State": "Closed", "AssignedTo": "Eve Edwards", "AreaSK": at_core, "IterationSK": at_s1, "CreatedDate": "2026-04-06T08:00:00Z", "ChangedDate": "2026-04-19T16:30:00Z", "StoryPoints": 3.0, "Priority": 3, "Tags": "export"},
                    {"WorkItemId": 2004, "Title": "Empty state illustrations", "WorkItemType": "Task", "State": "New", "AssignedTo": "Carol Carter", "AreaSK": at_ux, "IterationSK": at_s3, "CreatedDate": "2026-05-04T09:00:00Z", "ChangedDate": "2026-05-04T09:00:00Z", "StoryPoints": None, "Priority": 4, "Tags": "design"},
                ],
            ),
            EntitySet(
                name="WorkItemRevisions",
                entity_type_name="WorkItemRevision",
                rows=[
                    {"WorkItemRevisionSK": "b0000000-0000-4000-8000-000000002001", "WorkItemId": 2001, "RevisedDate": "2026-04-18T10:00:00Z", "State": "New", "Title": "Redesign onboarding flow"},
                    {"WorkItemRevisionSK": "b0000000-0000-4000-8000-000000002002", "WorkItemId": 2001, "RevisedDate": "2026-04-25T13:15:00Z", "State": "Active", "Title": "Redesign onboarding flow"},
                ],
            ),
            EntitySet(
                name="WorkItemSnapshot",
                entity_type_name="WorkItemSnapshot",
                rows=[
                    {"WorkItemId": 2001, "DateSK": 20260418, "DateValue": "2026-04-18", "State": "New", "StoryPoints": 8.0, "IterationSK": at_s2},
                    {"WorkItemId": 2001, "DateSK": 20260425, "DateValue": "2026-04-25", "State": "Active", "StoryPoints": 8.0, "IterationSK": at_s2},
                ],
            ),
            EntitySet(
                name="WorkItemBoardSnapshot",
                entity_type_name="WorkItemBoardSnapshot",
                rows=[
                    {"WorkItemId": 2003, "DateSK": 20260419, "DateValue": "2026-04-19", "BoardColumn": "Closed", "BoardColumnDone": True},
                ],
            ),
            EntitySet(
                name="PipelineRuns",
                entity_type_name="PipelineRun",
                rows=[
                    {"PipelineRunSK": "70000000-0000-4000-8000-000000000201", "PipelineName": "atlas-ci", "RunNumber": 1208, "Result": "Succeeded", "StartTime": "2026-05-07T07:30:00Z", "FinishTime": "2026-05-07T07:42:55Z", "Reason": "schedule"},
                    {"PipelineRunSK": "70000000-0000-4000-8000-000000000202", "PipelineName": "atlas-ci", "RunNumber": 1209, "Result": "PartiallySucceeded", "StartTime": "2026-05-07T15:00:00Z", "FinishTime": "2026-05-07T15:14:02Z", "Reason": "individualCI"},
                ],
            ),
            EntitySet(
                name="PipelineJobs",
                entity_type_name="PipelineJob",
                rows=[
                    {"PipelineJobSK": "80000000-0000-4000-8000-000000000201", "PipelineRunSK": "70000000-0000-4000-8000-000000000201", "JobName": "build_and_test", "Result": "Succeeded", "Duration": "PT12M55S"},
                ],
            ),
            EntitySet(
                name="PipelineTasks",
                entity_type_name="PipelineTask",
                rows=[
                    {"PipelineTaskSK": "90000000-0000-4000-8000-000000000201", "PipelineJobSK": "80000000-0000-4000-8000-000000000201", "TaskName": "Test", "Result": "Succeeded", "Duration": "PT7M00S"},
                ],
            ),
        ],
    )
