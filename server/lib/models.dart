// Domain model for the Azure DevOps Analytics mock. Everything is
// JSON-serialisable so the same shapes are shared with the Flutter admin
// client.
//
// Shape mirrors the Analytics OData v4 surface:
//
//   Organization
//     ├─ entityTypes (schema definitions shared across the org)
//     ├─ entitySets  (org-scoped: Projects, Users, Processes, Teams, Areas, Iterations)
//     └─ projects
//          └─ entitySets (project-scoped: WorkItems, WorkItemRevisions,
//                         PipelineRuns, PipelineJobs, PipelineTasks, …)

class Organization {
  Organization({
    required this.name,
    this.description = '',
    List<EntityType>? entityTypes,
    List<EntitySet>? entitySets,
    List<Project>? projects,
  })  : entityTypes = entityTypes ?? <EntityType>[],
        entitySets = entitySets ?? <EntitySet>[],
        projects = projects ?? <Project>[];

  String name;
  String description;
  final List<EntityType> entityTypes;
  final List<EntitySet> entitySets;
  final List<Project> projects;

  EntityType? entityTypeByName(String name) {
    for (final t in entityTypes) {
      if (t.name == name) return t;
    }
    return null;
  }

  EntitySet? entitySetByName(String name) {
    for (final s in entitySets) {
      if (s.name == name) return s;
    }
    return null;
  }

  Project? projectByName(String name) {
    for (final p in projects) {
      if (p.name == name) return p;
    }
    return null;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'description': description,
        'entityTypes': entityTypes.map((e) => e.toJson()).toList(),
        'entitySets': entitySets.map((e) => e.toJson()).toList(),
        'projects': projects.map((p) => p.toJson()).toList(),
      };

  factory Organization.fromJson(Map<String, dynamic> json) => Organization(
        name: json['name'] as String,
        description: (json['description'] as String?) ?? '',
        entityTypes: ((json['entityTypes'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(EntityType.fromJson)
            .toList(),
        entitySets: ((json['entitySets'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(EntitySet.fromJson)
            .toList(),
        projects: ((json['projects'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(Project.fromJson)
            .toList(),
      );
}

class Project {
  Project({
    required this.name,
    this.projectId = '',
    List<EntitySet>? entitySets,
  }) : entitySets = entitySets ?? <EntitySet>[];

  String name;
  String projectId;
  final List<EntitySet> entitySets;

  EntitySet? entitySetByName(String name) {
    for (final s in entitySets) {
      if (s.name == name) return s;
    }
    return null;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'projectId': projectId,
        'entitySets': entitySets.map((e) => e.toJson()).toList(),
      };

  factory Project.fromJson(Map<String, dynamic> json) => Project(
        name: json['name'] as String,
        projectId: (json['projectId'] as String?) ?? '',
        entitySets: ((json['entitySets'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(EntitySet.fromJson)
            .toList(),
      );
}

class EntityType {
  EntityType({
    required this.name,
    List<Property>? properties,
    List<String>? keys,
    List<NavigationProperty>? navigationProperties,
  })  : properties = properties ?? <Property>[],
        keys = keys ?? <String>[],
        navigationProperties =
            navigationProperties ?? <NavigationProperty>[];

  String name;
  final List<Property> properties;
  final List<String> keys;
  final List<NavigationProperty> navigationProperties;

  Property? propertyByName(String name) {
    for (final p in properties) {
      if (p.name == name) return p;
    }
    return null;
  }

  NavigationProperty? navByName(String name) {
    for (final n in navigationProperties) {
      if (n.name == name) return n;
    }
    return null;
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'keys': keys,
        'properties': properties.map((p) => p.toJson()).toList(),
        'navigationProperties':
            navigationProperties.map((n) => n.toJson()).toList(),
      };

  factory EntityType.fromJson(Map<String, dynamic> json) => EntityType(
        name: json['name'] as String,
        keys: ((json['keys'] as List?) ?? const []).cast<String>(),
        properties: ((json['properties'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(Property.fromJson)
            .toList(),
        navigationProperties:
            ((json['navigationProperties'] as List?) ?? const [])
                .cast<Map<String, dynamic>>()
                .map(NavigationProperty.fromJson)
                .toList(),
      );
}

/// One column on an EntityType. `edmType` is an OData v4 EDM primitive type
/// (`Edm.String`, `Edm.Int32`, `Edm.Int64`, `Edm.Decimal`, `Edm.Double`,
/// `Edm.Boolean`, `Edm.DateTimeOffset`, `Edm.Date`, `Edm.Duration`,
/// `Edm.Guid`).
class Property {
  Property({
    required this.name,
    required this.edmType,
    this.nullable = true,
    this.maxLength,
    this.precision,
    this.scale,
    this.label,
  });

  String name;
  String edmType;
  bool nullable;
  int? maxLength;
  int? precision;
  int? scale;
  String? label;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'edmType': edmType,
        'nullable': nullable,
        if (maxLength != null) 'maxLength': maxLength,
        if (precision != null) 'precision': precision,
        if (scale != null) 'scale': scale,
        if (label != null) 'label': label,
      };

  factory Property.fromJson(Map<String, dynamic> json) => Property(
        name: json['name'] as String,
        edmType: json['edmType'] as String,
        nullable: (json['nullable'] as bool?) ?? true,
        maxLength: json['maxLength'] as int?,
        precision: json['precision'] as int?,
        scale: json['scale'] as int?,
        label: json['label'] as String?,
      );
}

/// A relationship between two entity types — `WorkItem.Iteration` ⟶
/// `Iteration` (single) or `WorkItem.Revisions` ⟶ collection. The mock
/// resolves a nav by looking up the target row whose [targetKey] equals
/// the source row's [localKey].
class NavigationProperty {
  NavigationProperty({
    required this.name,
    required this.targetEntityTypeName,
    required this.targetEntitySetName,
    required this.localKey,
    required this.targetKey,
    this.collection = false,
  });

  String name;
  String targetEntityTypeName;
  String targetEntitySetName;
  String localKey;
  String targetKey;
  bool collection;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'targetEntityTypeName': targetEntityTypeName,
        'targetEntitySetName': targetEntitySetName,
        'localKey': localKey,
        'targetKey': targetKey,
        'collection': collection,
      };

  factory NavigationProperty.fromJson(Map<String, dynamic> json) =>
      NavigationProperty(
        name: json['name'] as String,
        targetEntityTypeName: json['targetEntityTypeName'] as String,
        targetEntitySetName: json['targetEntitySetName'] as String,
        localKey: json['localKey'] as String,
        targetKey: json['targetKey'] as String,
        collection: (json['collection'] as bool?) ?? false,
      );
}

class EntitySet {
  EntitySet({
    required this.name,
    required this.entityTypeName,
    List<Map<String, dynamic>>? rows,
  }) : rows = rows ?? <Map<String, dynamic>>[];

  String name;
  String entityTypeName;
  final List<Map<String, dynamic>> rows;

  Map<String, dynamic> toJson() => <String, dynamic>{
        'name': name,
        'entityTypeName': entityTypeName,
        'rows': rows,
      };

  factory EntitySet.fromJson(Map<String, dynamic> json) => EntitySet(
        name: json['name'] as String,
        entityTypeName: json['entityTypeName'] as String,
        rows: ((json['rows'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map((m) => Map<String, dynamic>.from(m))
            .toList(),
      );
}
