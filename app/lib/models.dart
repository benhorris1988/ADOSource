/// Client-side mirrors of the server models. Kept intentionally simple — the
/// admin API returns flat JSON shapes that map straight through.

class OrganizationSummary {
  OrganizationSummary({
    required this.name,
    required this.description,
    required this.entityTypeCount,
    required this.entitySetCount,
    required this.projectCount,
    required this.rowCount,
  });

  final String name;
  final String description;
  final int entityTypeCount;
  final int entitySetCount;
  final int projectCount;
  final int rowCount;

  factory OrganizationSummary.fromJson(Map<String, dynamic> json) =>
      OrganizationSummary(
        name: json['name'] as String,
        description: (json['description'] as String?) ?? '',
        entityTypeCount: (json['entityTypeCount'] as int?) ?? 0,
        entitySetCount: (json['entitySetCount'] as int?) ?? 0,
        projectCount: (json['projectCount'] as int?) ?? 0,
        rowCount: (json['rowCount'] as int?) ?? 0,
      );
}

class ProjectSummary {
  ProjectSummary({
    required this.name,
    required this.projectId,
    required this.entitySetCount,
    required this.rowCount,
  });

  final String name;
  final String projectId;
  final int entitySetCount;
  final int rowCount;

  factory ProjectSummary.fromJson(Map<String, dynamic> json) => ProjectSummary(
        name: json['name'] as String,
        projectId: (json['projectId'] as String?) ?? '',
        entitySetCount: (json['entitySetCount'] as int?) ?? 0,
        rowCount: (json['rowCount'] as int?) ?? 0,
      );
}

class EntityType {
  EntityType({
    required this.name,
    required this.keys,
    required this.properties,
    this.navigationProperties = const [],
  });

  String name;
  List<String> keys;
  List<Property> properties;
  List<NavigationProperty> navigationProperties;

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

  Map<String, dynamic> toJson() => {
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

  /// All OData v4 EDM primitive types we surface in the picker.
  static const List<String> edmTypes = [
    'Edm.String',
    'Edm.Boolean',
    'Edm.Int16',
    'Edm.Int32',
    'Edm.Int64',
    'Edm.Decimal',
    'Edm.Double',
    'Edm.Single',
    'Edm.Byte',
    'Edm.SByte',
    'Edm.DateTimeOffset',
    'Edm.Date',
    'Edm.TimeOfDay',
    'Edm.Duration',
    'Edm.Guid',
    'Edm.Binary',
  ];
}

class NavigationProperty {
  NavigationProperty({
    required this.name,
    required this.targetEntityTypeName,
    required this.targetEntitySetName,
    required this.localKey,
    required this.targetKey,
    this.collection = false,
  });

  final String name;
  final String targetEntityTypeName;
  final String targetEntitySetName;
  final String localKey;
  final String targetKey;
  final bool collection;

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

class EntitySetSummary {
  EntitySetSummary({
    required this.name,
    required this.entityTypeName,
    required this.rowCount,
  });

  final String name;
  final String entityTypeName;
  final int rowCount;

  factory EntitySetSummary.fromJson(Map<String, dynamic> json) =>
      EntitySetSummary(
        name: json['name'] as String,
        entityTypeName: json['entityTypeName'] as String,
        rowCount: (json['rowCount'] as int?) ?? 0,
      );
}
