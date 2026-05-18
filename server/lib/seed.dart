import 'models.dart';

// Azure DevOps Analytics-style seed.
//
// Shape, key names, and relationships mirror the real Analytics OData v4
// schema documented at
// learn.microsoft.com/azure/devops/report/extend-analytics/data-model-analytics-service.
//
// One organization (`fabrikam`) with two projects (`Phoenix`, `Atlas`),
// full org-scoped reference data, and a believable spread of work items,
// iterations, areas, teams, and pipeline runs.

List<Organization> buildSeed() {
  return [_fabrikam()];
}

Organization _fabrikam() {
  // ─── Entity types ────────────────────────────────────────────────────────
  final projectType = EntityType(
    name: 'Project',
    keys: ['ProjectSK'],
    properties: [
      Property(
          name: 'ProjectSK',
          edmType: 'Edm.Guid',
          nullable: false,
          label: 'Project Surrogate Key'),
      Property(
          name: 'ProjectId',
          edmType: 'Edm.Guid',
          nullable: false,
          label: 'Project Id'),
      Property(
          name: 'ProjectName',
          edmType: 'Edm.String',
          maxLength: 256,
          nullable: false,
          label: 'Project Name'),
      Property(
          name: 'ProjectState',
          edmType: 'Edm.String',
          maxLength: 32,
          label: 'Project State'),
    ],
  );

  final userType = EntityType(
    name: 'User',
    keys: ['UserSK'],
    properties: [
      Property(
          name: 'UserSK',
          edmType: 'Edm.Guid',
          nullable: false,
          label: 'User Surrogate Key'),
      Property(
          name: 'UserId',
          edmType: 'Edm.Guid',
          nullable: false,
          label: 'User Id'),
      Property(
          name: 'UserName',
          edmType: 'Edm.String',
          maxLength: 256,
          label: 'Display Name'),
      Property(
          name: 'UserEmail',
          edmType: 'Edm.String',
          maxLength: 256,
          label: 'Email'),
    ],
  );

  final processType = EntityType(
    name: 'Process',
    keys: ['ProcessSK'],
    properties: [
      Property(
          name: 'ProcessSK', edmType: 'Edm.Guid', nullable: false),
      Property(
          name: 'ProcessName',
          edmType: 'Edm.String',
          maxLength: 64,
          label: 'Process Name'),
    ],
  );

  final teamType = EntityType(
    name: 'Team',
    keys: ['TeamSK'],
    properties: [
      Property(name: 'TeamSK', edmType: 'Edm.Guid', nullable: false),
      Property(name: 'TeamId', edmType: 'Edm.Guid', nullable: false),
      Property(
          name: 'TeamName',
          edmType: 'Edm.String',
          maxLength: 256,
          label: 'Team Name'),
      Property(name: 'ProjectSK', edmType: 'Edm.Guid', nullable: false),
    ],
  );

  final areaType = EntityType(
    name: 'Area',
    keys: ['AreaSK', 'ProjectSK'],
    properties: [
      Property(name: 'AreaSK', edmType: 'Edm.Guid', nullable: false),
      Property(name: 'AreaId', edmType: 'Edm.Int32', nullable: false),
      Property(
          name: 'AreaPath',
          edmType: 'Edm.String',
          maxLength: 1024,
          label: 'Area Path'),
      Property(name: 'ProjectSK', edmType: 'Edm.Guid', nullable: false),
    ],
  );

  final iterationType = EntityType(
    name: 'Iteration',
    keys: ['IterationSK'],
    properties: [
      Property(name: 'IterationSK', edmType: 'Edm.Guid', nullable: false),
      Property(name: 'IterationId', edmType: 'Edm.Int32', nullable: false),
      Property(
          name: 'IterationPath',
          edmType: 'Edm.String',
          maxLength: 1024,
          label: 'Iteration Path'),
      Property(name: 'StartDate', edmType: 'Edm.DateTimeOffset'),
      Property(name: 'EndDate', edmType: 'Edm.DateTimeOffset'),
      Property(name: 'ProjectSK', edmType: 'Edm.Guid', nullable: false),
    ],
  );

  final workItemType = EntityType(
    name: 'WorkItem',
    keys: ['WorkItemId'],
    properties: [
      Property(
          name: 'WorkItemId',
          edmType: 'Edm.Int32',
          nullable: false,
          label: 'Work Item Id'),
      Property(name: 'Title', edmType: 'Edm.String', maxLength: 512),
      Property(
          name: 'WorkItemType',
          edmType: 'Edm.String',
          maxLength: 64,
          label: 'Work Item Type'),
      Property(
          name: 'State', edmType: 'Edm.String', maxLength: 64, label: 'State'),
      Property(
          name: 'AssignedTo',
          edmType: 'Edm.String',
          maxLength: 256,
          label: 'Assigned To'),
      Property(name: 'AreaSK', edmType: 'Edm.Guid'),
      Property(name: 'IterationSK', edmType: 'Edm.Guid'),
      Property(name: 'CreatedDate', edmType: 'Edm.DateTimeOffset'),
      Property(name: 'ChangedDate', edmType: 'Edm.DateTimeOffset'),
      Property(
          name: 'StoryPoints',
          edmType: 'Edm.Double',
          label: 'Story Points'),
      Property(
          name: 'Priority',
          edmType: 'Edm.Int32',
          label: 'Priority'),
      Property(name: 'Tags', edmType: 'Edm.String', maxLength: 1024),
    ],
    navigationProperties: [
      NavigationProperty(
        name: 'Iteration',
        targetEntityTypeName: 'Iteration',
        targetEntitySetName: 'Iterations',
        localKey: 'IterationSK',
        targetKey: 'IterationSK',
      ),
      NavigationProperty(
        name: 'Area',
        targetEntityTypeName: 'Area',
        targetEntitySetName: 'Areas',
        localKey: 'AreaSK',
        targetKey: 'AreaSK',
      ),
    ],
  );

  final workItemRevisionType = EntityType(
    name: 'WorkItemRevision',
    keys: ['WorkItemRevisionSK'],
    properties: [
      Property(
          name: 'WorkItemRevisionSK', edmType: 'Edm.Guid', nullable: false),
      Property(name: 'WorkItemId', edmType: 'Edm.Int32', nullable: false),
      Property(name: 'RevisedDate', edmType: 'Edm.DateTimeOffset'),
      Property(name: 'State', edmType: 'Edm.String', maxLength: 64),
      Property(name: 'Title', edmType: 'Edm.String', maxLength: 512),
    ],
  );

  final workItemSnapshotType = EntityType(
    name: 'WorkItemSnapshot',
    keys: ['WorkItemId', 'DateSK'],
    properties: [
      Property(name: 'WorkItemId', edmType: 'Edm.Int32', nullable: false),
      Property(name: 'DateSK', edmType: 'Edm.Int32', nullable: false),
      Property(name: 'DateValue', edmType: 'Edm.Date'),
      Property(name: 'State', edmType: 'Edm.String', maxLength: 64),
      Property(name: 'StoryPoints', edmType: 'Edm.Double'),
      Property(name: 'IterationSK', edmType: 'Edm.Guid'),
    ],
  );

  final workItemBoardSnapshotType = EntityType(
    name: 'WorkItemBoardSnapshot',
    keys: ['WorkItemId', 'DateSK'],
    properties: [
      Property(name: 'WorkItemId', edmType: 'Edm.Int32', nullable: false),
      Property(name: 'DateSK', edmType: 'Edm.Int32', nullable: false),
      Property(name: 'DateValue', edmType: 'Edm.Date'),
      Property(name: 'BoardColumn', edmType: 'Edm.String', maxLength: 256),
      Property(name: 'BoardColumnDone', edmType: 'Edm.Boolean'),
    ],
  );

  final pipelineRunType = EntityType(
    name: 'PipelineRun',
    keys: ['PipelineRunSK'],
    properties: [
      Property(name: 'PipelineRunSK', edmType: 'Edm.Guid', nullable: false),
      Property(
          name: 'PipelineName', edmType: 'Edm.String', maxLength: 256),
      Property(name: 'RunNumber', edmType: 'Edm.Int64'),
      Property(name: 'Result', edmType: 'Edm.String', maxLength: 32),
      Property(name: 'StartTime', edmType: 'Edm.DateTimeOffset'),
      Property(name: 'FinishTime', edmType: 'Edm.DateTimeOffset'),
      Property(name: 'Reason', edmType: 'Edm.String', maxLength: 64),
    ],
  );

  final pipelineJobType = EntityType(
    name: 'PipelineJob',
    keys: ['PipelineJobSK'],
    properties: [
      Property(name: 'PipelineJobSK', edmType: 'Edm.Guid', nullable: false),
      Property(name: 'PipelineRunSK', edmType: 'Edm.Guid', nullable: false),
      Property(name: 'JobName', edmType: 'Edm.String', maxLength: 256),
      Property(name: 'Result', edmType: 'Edm.String', maxLength: 32),
      Property(name: 'Duration', edmType: 'Edm.Duration'),
    ],
  );

  final pipelineTaskType = EntityType(
    name: 'PipelineTask',
    keys: ['PipelineTaskSK'],
    properties: [
      Property(name: 'PipelineTaskSK', edmType: 'Edm.Guid', nullable: false),
      Property(name: 'PipelineJobSK', edmType: 'Edm.Guid', nullable: false),
      Property(name: 'TaskName', edmType: 'Edm.String', maxLength: 256),
      Property(name: 'Result', edmType: 'Edm.String', maxLength: 32),
      Property(name: 'Duration', edmType: 'Edm.Duration'),
    ],
  );

  // ─── Seed data ──────────────────────────────────────────────────────────
  const phoenixSk = '11111111-1111-4111-8111-111111111111';
  const atlasSk = '22222222-2222-4222-8222-222222222222';

  const aliceSk = 'a0000000-0000-4000-8000-000000000001';
  const bobSk = 'a0000000-0000-4000-8000-000000000002';
  const carolSk = 'a0000000-0000-4000-8000-000000000003';
  const danSk = 'a0000000-0000-4000-8000-000000000004';
  const eveSk = 'a0000000-0000-4000-8000-000000000005';

  const agileSk = 'c0000000-0000-4000-8000-000000000001';
  const scrumSk = 'c0000000-0000-4000-8000-000000000002';
  const basicSk = 'c0000000-0000-4000-8000-000000000003';

  // Iterations — three sprints per project, spanning the last few weeks.
  const phS1 = 'd0000000-0000-4000-8000-000000000011';
  const phS2 = 'd0000000-0000-4000-8000-000000000012';
  const phS3 = 'd0000000-0000-4000-8000-000000000013';
  const atS1 = 'd0000000-0000-4000-8000-000000000021';
  const atS2 = 'd0000000-0000-4000-8000-000000000022';
  const atS3 = 'd0000000-0000-4000-8000-000000000023';

  // Areas
  const phWeb = 'e0000000-0000-4000-8000-000000000011';
  const phApi = 'e0000000-0000-4000-8000-000000000012';
  const phInfra = 'e0000000-0000-4000-8000-000000000013';
  const atCore = 'e0000000-0000-4000-8000-000000000021';
  const atUx = 'e0000000-0000-4000-8000-000000000022';

  final org = Organization(
    name: 'fabrikam',
    description: 'Sample Azure DevOps Analytics organization',
    entityTypes: [
      projectType,
      userType,
      processType,
      teamType,
      areaType,
      iterationType,
      workItemType,
      workItemRevisionType,
      workItemSnapshotType,
      workItemBoardSnapshotType,
      pipelineRunType,
      pipelineJobType,
      pipelineTaskType,
    ],
    entitySets: [
      EntitySet(
        name: 'Projects',
        entityTypeName: 'Project',
        rows: [
          {
            'ProjectSK': phoenixSk,
            'ProjectId': phoenixSk,
            'ProjectName': 'Phoenix',
            'ProjectState': 'WellFormed',
          },
          {
            'ProjectSK': atlasSk,
            'ProjectId': atlasSk,
            'ProjectName': 'Atlas',
            'ProjectState': 'WellFormed',
          },
        ],
      ),
      EntitySet(
        name: 'Users',
        entityTypeName: 'User',
        rows: [
          {
            'UserSK': aliceSk,
            'UserId': aliceSk,
            'UserName': 'Alice Anderson',
            'UserEmail': 'alice@fabrikam.com',
          },
          {
            'UserSK': bobSk,
            'UserId': bobSk,
            'UserName': 'Bob Brown',
            'UserEmail': 'bob@fabrikam.com',
          },
          {
            'UserSK': carolSk,
            'UserId': carolSk,
            'UserName': 'Carol Carter',
            'UserEmail': 'carol@fabrikam.com',
          },
          {
            'UserSK': danSk,
            'UserId': danSk,
            'UserName': 'Dan Davis',
            'UserEmail': 'dan@fabrikam.com',
          },
          {
            'UserSK': eveSk,
            'UserId': eveSk,
            'UserName': 'Eve Edwards',
            'UserEmail': 'eve@fabrikam.com',
          },
        ],
      ),
      EntitySet(
        name: 'Processes',
        entityTypeName: 'Process',
        rows: [
          {'ProcessSK': agileSk, 'ProcessName': 'Agile'},
          {'ProcessSK': scrumSk, 'ProcessName': 'Scrum'},
          {'ProcessSK': basicSk, 'ProcessName': 'Basic'},
        ],
      ),
      EntitySet(
        name: 'Teams',
        entityTypeName: 'Team',
        rows: [
          {
            'TeamSK': 'f0000000-0000-4000-8000-000000000011',
            'TeamId': 'f0000000-0000-4000-8000-000000000011',
            'TeamName': 'Phoenix Team',
            'ProjectSK': phoenixSk,
          },
          {
            'TeamSK': 'f0000000-0000-4000-8000-000000000012',
            'TeamId': 'f0000000-0000-4000-8000-000000000012',
            'TeamName': 'Phoenix Platform',
            'ProjectSK': phoenixSk,
          },
          {
            'TeamSK': 'f0000000-0000-4000-8000-000000000021',
            'TeamId': 'f0000000-0000-4000-8000-000000000021',
            'TeamName': 'Atlas Team',
            'ProjectSK': atlasSk,
          },
        ],
      ),
      EntitySet(
        name: 'Areas',
        entityTypeName: 'Area',
        rows: [
          {
            'AreaSK': phWeb,
            'AreaId': 101,
            'AreaPath': 'Phoenix\\Web',
            'ProjectSK': phoenixSk,
          },
          {
            'AreaSK': phApi,
            'AreaId': 102,
            'AreaPath': 'Phoenix\\API',
            'ProjectSK': phoenixSk,
          },
          {
            'AreaSK': phInfra,
            'AreaId': 103,
            'AreaPath': 'Phoenix\\Infra',
            'ProjectSK': phoenixSk,
          },
          {
            'AreaSK': atCore,
            'AreaId': 201,
            'AreaPath': 'Atlas\\Core',
            'ProjectSK': atlasSk,
          },
          {
            'AreaSK': atUx,
            'AreaId': 202,
            'AreaPath': 'Atlas\\UX',
            'ProjectSK': atlasSk,
          },
        ],
      ),
      EntitySet(
        name: 'Iterations',
        entityTypeName: 'Iteration',
        rows: [
          {
            'IterationSK': phS1,
            'IterationId': 1101,
            'IterationPath': 'Phoenix\\Sprint 1',
            'StartDate': '2026-03-30T00:00:00Z',
            'EndDate': '2026-04-12T23:59:59Z',
            'ProjectSK': phoenixSk,
          },
          {
            'IterationSK': phS2,
            'IterationId': 1102,
            'IterationPath': 'Phoenix\\Sprint 2',
            'StartDate': '2026-04-13T00:00:00Z',
            'EndDate': '2026-04-26T23:59:59Z',
            'ProjectSK': phoenixSk,
          },
          {
            'IterationSK': phS3,
            'IterationId': 1103,
            'IterationPath': 'Phoenix\\Sprint 3',
            'StartDate': '2026-04-27T00:00:00Z',
            'EndDate': '2026-05-10T23:59:59Z',
            'ProjectSK': phoenixSk,
          },
          {
            'IterationSK': atS1,
            'IterationId': 2101,
            'IterationPath': 'Atlas\\Sprint 1',
            'StartDate': '2026-04-06T00:00:00Z',
            'EndDate': '2026-04-19T23:59:59Z',
            'ProjectSK': atlasSk,
          },
          {
            'IterationSK': atS2,
            'IterationId': 2102,
            'IterationPath': 'Atlas\\Sprint 2',
            'StartDate': '2026-04-20T00:00:00Z',
            'EndDate': '2026-05-03T23:59:59Z',
            'ProjectSK': atlasSk,
          },
          {
            'IterationSK': atS3,
            'IterationId': 2103,
            'IterationPath': 'Atlas\\Sprint 3',
            'StartDate': '2026-05-04T00:00:00Z',
            'EndDate': '2026-05-17T23:59:59Z',
            'ProjectSK': atlasSk,
          },
        ],
      ),
    ],
    projects: [
      _phoenixProject(phWeb, phApi, phInfra, phS1, phS2, phS3),
      _atlasProject(atCore, atUx, atS1, atS2, atS3),
    ],
  );

  return org;
}

Project _phoenixProject(String phWeb, String phApi, String phInfra,
    String phS1, String phS2, String phS3) {
  return Project(
    name: 'Phoenix',
    projectId: '11111111-1111-4111-8111-111111111111',
    entitySets: [
      EntitySet(
        name: 'WorkItems',
        entityTypeName: 'WorkItem',
        rows: [
          {
            'WorkItemId': 1001,
            'Title': 'Customer can sign in with SSO',
            'WorkItemType': 'User Story',
            'State': 'Active',
            'AssignedTo': 'Alice Anderson',
            'AreaSK': phWeb,
            'IterationSK': phS2,
            'CreatedDate': '2026-04-05T10:00:00Z',
            'ChangedDate': '2026-04-20T14:32:00Z',
            'StoryPoints': 5.0,
            'Priority': 2,
            'Tags': 'auth;identity',
          },
          {
            'WorkItemId': 1002,
            'Title': 'Login page returns 500 on empty password',
            'WorkItemType': 'Bug',
            'State': 'Resolved',
            'AssignedTo': 'Bob Brown',
            'AreaSK': phWeb,
            'IterationSK': phS2,
            'CreatedDate': '2026-04-14T09:11:00Z',
            'ChangedDate': '2026-04-21T16:00:00Z',
            'StoryPoints': null,
            'Priority': 1,
            'Tags': 'auth;regression',
          },
          {
            'WorkItemId': 1003,
            'Title': 'Add OData connector docs',
            'WorkItemType': 'Task',
            'State': 'Closed',
            'AssignedTo': 'Carol Carter',
            'AreaSK': phApi,
            'IterationSK': phS1,
            'CreatedDate': '2026-03-31T12:00:00Z',
            'ChangedDate': '2026-04-08T11:30:00Z',
            'StoryPoints': null,
            'Priority': 3,
            'Tags': 'docs',
          },
          {
            'WorkItemId': 1004,
            'Title': 'Audit log retention policy',
            'WorkItemType': 'User Story',
            'State': 'New',
            'AssignedTo': 'Dan Davis',
            'AreaSK': phInfra,
            'IterationSK': phS3,
            'CreatedDate': '2026-04-28T08:00:00Z',
            'ChangedDate': '2026-04-28T08:00:00Z',
            'StoryPoints': 8.0,
            'Priority': 2,
            'Tags': 'security;compliance',
          },
          {
            'WorkItemId': 1005,
            'Title': 'Migrate to .NET 9',
            'WorkItemType': 'User Story',
            'State': 'Active',
            'AssignedTo': 'Eve Edwards',
            'AreaSK': phApi,
            'IterationSK': phS3,
            'CreatedDate': '2026-04-27T09:00:00Z',
            'ChangedDate': '2026-05-02T11:00:00Z',
            'StoryPoints': 13.0,
            'Priority': 2,
            'Tags': 'tech-debt',
          },
          {
            'WorkItemId': 1006,
            'Title': 'Memory leak in worker pool',
            'WorkItemType': 'Bug',
            'State': 'Active',
            'AssignedTo': 'Alice Anderson',
            'AreaSK': phInfra,
            'IterationSK': phS3,
            'CreatedDate': '2026-04-30T15:30:00Z',
            'ChangedDate': '2026-05-05T10:00:00Z',
            'StoryPoints': null,
            'Priority': 1,
            'Tags': 'reliability',
          },
          {
            'WorkItemId': 1007,
            'Title': 'Wire up Application Insights traces',
            'WorkItemType': 'Task',
            'State': 'New',
            'AssignedTo': 'Bob Brown',
            'AreaSK': phInfra,
            'IterationSK': phS3,
            'CreatedDate': '2026-05-01T09:00:00Z',
            'ChangedDate': '2026-05-01T09:00:00Z',
            'StoryPoints': null,
            'Priority': 3,
            'Tags': 'observability',
          },
        ],
      ),
      EntitySet(
        name: 'WorkItemRevisions',
        entityTypeName: 'WorkItemRevision',
        rows: [
          {
            'WorkItemRevisionSK': 'b0000000-0000-4000-8000-000000001001',
            'WorkItemId': 1001,
            'RevisedDate': '2026-04-05T10:00:00Z',
            'State': 'New',
            'Title': 'Customer can sign in with SSO',
          },
          {
            'WorkItemRevisionSK': 'b0000000-0000-4000-8000-000000001002',
            'WorkItemId': 1001,
            'RevisedDate': '2026-04-13T15:00:00Z',
            'State': 'Active',
            'Title': 'Customer can sign in with SSO',
          },
          {
            'WorkItemRevisionSK': 'b0000000-0000-4000-8000-000000001003',
            'WorkItemId': 1002,
            'RevisedDate': '2026-04-14T09:11:00Z',
            'State': 'New',
            'Title': 'Login page returns 500 on empty password',
          },
          {
            'WorkItemRevisionSK': 'b0000000-0000-4000-8000-000000001004',
            'WorkItemId': 1002,
            'RevisedDate': '2026-04-21T16:00:00Z',
            'State': 'Resolved',
            'Title': 'Login page returns 500 on empty password',
          },
        ],
      ),
      EntitySet(
        name: 'WorkItemSnapshot',
        entityTypeName: 'WorkItemSnapshot',
        rows: [
          {
            'WorkItemId': 1001,
            'DateSK': 20260405,
            'DateValue': '2026-04-05',
            'State': 'New',
            'StoryPoints': 5.0,
            'IterationSK': phS2,
          },
          {
            'WorkItemId': 1001,
            'DateSK': 20260415,
            'DateValue': '2026-04-15',
            'State': 'Active',
            'StoryPoints': 5.0,
            'IterationSK': phS2,
          },
          {
            'WorkItemId': 1002,
            'DateSK': 20260414,
            'DateValue': '2026-04-14',
            'State': 'New',
            'StoryPoints': null,
            'IterationSK': phS2,
          },
          {
            'WorkItemId': 1002,
            'DateSK': 20260421,
            'DateValue': '2026-04-21',
            'State': 'Resolved',
            'StoryPoints': null,
            'IterationSK': phS2,
          },
        ],
      ),
      EntitySet(
        name: 'WorkItemBoardSnapshot',
        entityTypeName: 'WorkItemBoardSnapshot',
        rows: [
          {
            'WorkItemId': 1001,
            'DateSK': 20260405,
            'DateValue': '2026-04-05',
            'BoardColumn': 'New',
            'BoardColumnDone': false,
          },
          {
            'WorkItemId': 1001,
            'DateSK': 20260415,
            'DateValue': '2026-04-15',
            'BoardColumn': 'Active',
            'BoardColumnDone': false,
          },
          {
            'WorkItemId': 1003,
            'DateSK': 20260408,
            'DateValue': '2026-04-08',
            'BoardColumn': 'Closed',
            'BoardColumnDone': true,
          },
        ],
      ),
      EntitySet(
        name: 'PipelineRuns',
        entityTypeName: 'PipelineRun',
        rows: [
          {
            'PipelineRunSK': '70000000-0000-4000-8000-000000000101',
            'PipelineName': 'phoenix-web-ci',
            'RunNumber': 4501,
            'Result': 'Succeeded',
            'StartTime': '2026-05-05T09:00:00Z',
            'FinishTime': '2026-05-05T09:12:31Z',
            'Reason': 'individualCI',
          },
          {
            'PipelineRunSK': '70000000-0000-4000-8000-000000000102',
            'PipelineName': 'phoenix-api-ci',
            'RunNumber': 4502,
            'Result': 'Failed',
            'StartTime': '2026-05-05T11:00:00Z',
            'FinishTime': '2026-05-05T11:07:14Z',
            'Reason': 'individualCI',
          },
          {
            'PipelineRunSK': '70000000-0000-4000-8000-000000000103',
            'PipelineName': 'phoenix-web-ci',
            'RunNumber': 4503,
            'Result': 'Succeeded',
            'StartTime': '2026-05-06T08:00:00Z',
            'FinishTime': '2026-05-06T08:11:48Z',
            'Reason': 'pullRequest',
          },
        ],
      ),
      EntitySet(
        name: 'PipelineJobs',
        entityTypeName: 'PipelineJob',
        rows: [
          {
            'PipelineJobSK': '80000000-0000-4000-8000-000000000101',
            'PipelineRunSK': '70000000-0000-4000-8000-000000000101',
            'JobName': 'build',
            'Result': 'Succeeded',
            'Duration': 'PT8M12S',
          },
          {
            'PipelineJobSK': '80000000-0000-4000-8000-000000000102',
            'PipelineRunSK': '70000000-0000-4000-8000-000000000101',
            'JobName': 'test',
            'Result': 'Succeeded',
            'Duration': 'PT4M19S',
          },
          {
            'PipelineJobSK': '80000000-0000-4000-8000-000000000103',
            'PipelineRunSK': '70000000-0000-4000-8000-000000000102',
            'JobName': 'build',
            'Result': 'Failed',
            'Duration': 'PT7M14S',
          },
        ],
      ),
      EntitySet(
        name: 'PipelineTasks',
        entityTypeName: 'PipelineTask',
        rows: [
          {
            'PipelineTaskSK': '90000000-0000-4000-8000-000000000101',
            'PipelineJobSK': '80000000-0000-4000-8000-000000000101',
            'TaskName': 'Restore',
            'Result': 'Succeeded',
            'Duration': 'PT1M02S',
          },
          {
            'PipelineTaskSK': '90000000-0000-4000-8000-000000000102',
            'PipelineJobSK': '80000000-0000-4000-8000-000000000101',
            'TaskName': 'Build',
            'Result': 'Succeeded',
            'Duration': 'PT5M48S',
          },
          {
            'PipelineTaskSK': '90000000-0000-4000-8000-000000000103',
            'PipelineJobSK': '80000000-0000-4000-8000-000000000103',
            'TaskName': 'Build',
            'Result': 'Failed',
            'Duration': 'PT6M58S',
          },
        ],
      ),
    ],
  );
}

Project _atlasProject(
    String atCore, String atUx, String atS1, String atS2, String atS3) {
  return Project(
    name: 'Atlas',
    projectId: '22222222-2222-4222-8222-222222222222',
    entitySets: [
      EntitySet(
        name: 'WorkItems',
        entityTypeName: 'WorkItem',
        rows: [
          {
            'WorkItemId': 2001,
            'Title': 'Redesign onboarding flow',
            'WorkItemType': 'User Story',
            'State': 'Active',
            'AssignedTo': 'Carol Carter',
            'AreaSK': atUx,
            'IterationSK': atS2,
            'CreatedDate': '2026-04-18T10:00:00Z',
            'ChangedDate': '2026-04-25T13:15:00Z',
            'StoryPoints': 8.0,
            'Priority': 1,
            'Tags': 'ux;activation',
          },
          {
            'WorkItemId': 2002,
            'Title': 'Search returns stale results',
            'WorkItemType': 'Bug',
            'State': 'Active',
            'AssignedTo': 'Dan Davis',
            'AreaSK': atCore,
            'IterationSK': atS2,
            'CreatedDate': '2026-04-22T11:00:00Z',
            'ChangedDate': '2026-04-26T09:00:00Z',
            'StoryPoints': null,
            'Priority': 2,
            'Tags': 'search',
          },
          {
            'WorkItemId': 2003,
            'Title': 'Add CSV export',
            'WorkItemType': 'User Story',
            'State': 'Closed',
            'AssignedTo': 'Eve Edwards',
            'AreaSK': atCore,
            'IterationSK': atS1,
            'CreatedDate': '2026-04-06T08:00:00Z',
            'ChangedDate': '2026-04-19T16:30:00Z',
            'StoryPoints': 3.0,
            'Priority': 3,
            'Tags': 'export',
          },
          {
            'WorkItemId': 2004,
            'Title': 'Empty state illustrations',
            'WorkItemType': 'Task',
            'State': 'New',
            'AssignedTo': 'Carol Carter',
            'AreaSK': atUx,
            'IterationSK': atS3,
            'CreatedDate': '2026-05-04T09:00:00Z',
            'ChangedDate': '2026-05-04T09:00:00Z',
            'StoryPoints': null,
            'Priority': 4,
            'Tags': 'design',
          },
        ],
      ),
      EntitySet(
        name: 'WorkItemRevisions',
        entityTypeName: 'WorkItemRevision',
        rows: [
          {
            'WorkItemRevisionSK': 'b0000000-0000-4000-8000-000000002001',
            'WorkItemId': 2001,
            'RevisedDate': '2026-04-18T10:00:00Z',
            'State': 'New',
            'Title': 'Redesign onboarding flow',
          },
          {
            'WorkItemRevisionSK': 'b0000000-0000-4000-8000-000000002002',
            'WorkItemId': 2001,
            'RevisedDate': '2026-04-25T13:15:00Z',
            'State': 'Active',
            'Title': 'Redesign onboarding flow',
          },
        ],
      ),
      EntitySet(
        name: 'WorkItemSnapshot',
        entityTypeName: 'WorkItemSnapshot',
        rows: [
          {
            'WorkItemId': 2001,
            'DateSK': 20260418,
            'DateValue': '2026-04-18',
            'State': 'New',
            'StoryPoints': 8.0,
            'IterationSK': atS2,
          },
          {
            'WorkItemId': 2001,
            'DateSK': 20260425,
            'DateValue': '2026-04-25',
            'State': 'Active',
            'StoryPoints': 8.0,
            'IterationSK': atS2,
          },
        ],
      ),
      EntitySet(
        name: 'WorkItemBoardSnapshot',
        entityTypeName: 'WorkItemBoardSnapshot',
        rows: [
          {
            'WorkItemId': 2003,
            'DateSK': 20260419,
            'DateValue': '2026-04-19',
            'BoardColumn': 'Closed',
            'BoardColumnDone': true,
          },
        ],
      ),
      EntitySet(
        name: 'PipelineRuns',
        entityTypeName: 'PipelineRun',
        rows: [
          {
            'PipelineRunSK': '70000000-0000-4000-8000-000000000201',
            'PipelineName': 'atlas-ci',
            'RunNumber': 1208,
            'Result': 'Succeeded',
            'StartTime': '2026-05-07T07:30:00Z',
            'FinishTime': '2026-05-07T07:42:55Z',
            'Reason': 'schedule',
          },
          {
            'PipelineRunSK': '70000000-0000-4000-8000-000000000202',
            'PipelineName': 'atlas-ci',
            'RunNumber': 1209,
            'Result': 'PartiallySucceeded',
            'StartTime': '2026-05-07T15:00:00Z',
            'FinishTime': '2026-05-07T15:14:02Z',
            'Reason': 'individualCI',
          },
        ],
      ),
      EntitySet(
        name: 'PipelineJobs',
        entityTypeName: 'PipelineJob',
        rows: [
          {
            'PipelineJobSK': '80000000-0000-4000-8000-000000000201',
            'PipelineRunSK': '70000000-0000-4000-8000-000000000201',
            'JobName': 'build_and_test',
            'Result': 'Succeeded',
            'Duration': 'PT12M55S',
          },
        ],
      ),
      EntitySet(
        name: 'PipelineTasks',
        entityTypeName: 'PipelineTask',
        rows: [
          {
            'PipelineTaskSK': '90000000-0000-4000-8000-000000000201',
            'PipelineJobSK': '80000000-0000-4000-8000-000000000201',
            'TaskName': 'Test',
            'Result': 'Succeeded',
            'Duration': 'PT7M00S',
          },
        ],
      ),
    ],
  );
}
