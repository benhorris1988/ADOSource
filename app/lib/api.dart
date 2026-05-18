import 'dart:convert';

import 'package:http/http.dart' as http;

import 'models.dart';

/// HTTP client for the gateway's admin API. Throws [GatewayException] on any
/// non-2xx response so the UI can surface a single failure path.
class GatewayApi {
  GatewayApi(this.baseUrl);

  /// e.g. http://localhost:8080
  String baseUrl;

  Uri _u(String path) => Uri.parse('$baseUrl$path');

  // ─── Organizations ──────────────────────────────────────────────────
  Future<List<OrganizationSummary>> listOrganizations() async {
    final res = await http.get(_u('/admin/organizations'));
    _check(res);
    return (jsonDecode(res.body) as List)
        .cast<Map<String, dynamic>>()
        .map(OrganizationSummary.fromJson)
        .toList();
  }

  Future<void> createOrganization({
    required String name,
    String description = '',
  }) async {
    final res = await http.post(
      _u('/admin/organizations'),
      headers: _jsonHeader,
      body: jsonEncode({'name': name, 'description': description}),
    );
    _check(res);
  }

  Future<void> updateOrganization(
    String org, {
    String? name,
    String? description,
  }) async {
    final res = await http.patch(
      _u('/admin/organizations/$org'),
      headers: _jsonHeader,
      body: jsonEncode({
        if (name != null) 'name': name,
        if (description != null) 'description': description,
      }),
    );
    _check(res);
  }

  Future<void> deleteOrganization(String org) async {
    _check(await http.delete(_u('/admin/organizations/$org')));
  }

  // ─── Projects ───────────────────────────────────────────────────────
  Future<List<ProjectSummary>> listProjects(String org) async {
    final res = await http.get(_u('/admin/organizations/$org/projects'));
    _check(res);
    return (jsonDecode(res.body) as List)
        .cast<Map<String, dynamic>>()
        .map(ProjectSummary.fromJson)
        .toList();
  }

  Future<void> createProject(
    String org, {
    required String name,
    String projectId = '',
  }) async {
    final res = await http.post(
      _u('/admin/organizations/$org/projects'),
      headers: _jsonHeader,
      body: jsonEncode({'name': name, 'projectId': projectId}),
    );
    _check(res);
  }

  Future<void> deleteProject(String org, String project) async {
    _check(await http
        .delete(_u('/admin/organizations/$org/projects/$project')));
  }

  // ─── Entity types ───────────────────────────────────────────────────
  Future<List<EntityType>> listEntityTypes(String org) async {
    final res =
        await http.get(_u('/admin/organizations/$org/entity-types'));
    _check(res);
    return (jsonDecode(res.body) as List)
        .cast<Map<String, dynamic>>()
        .map(EntityType.fromJson)
        .toList();
  }

  Future<void> createEntityType(
    String org, {
    required String name,
    required List<String> keys,
    List<Property> properties = const [],
  }) async {
    final res = await http.post(
      _u('/admin/organizations/$org/entity-types'),
      headers: _jsonHeader,
      body: jsonEncode({
        'name': name,
        'keys': keys,
        'properties': properties.map((p) => p.toJson()).toList(),
      }),
    );
    _check(res);
  }

  Future<void> updateEntityType(
    String org,
    String et, {
    String? name,
    List<String>? keys,
  }) async {
    final res = await http.patch(
      _u('/admin/organizations/$org/entity-types/$et'),
      headers: _jsonHeader,
      body: jsonEncode({
        if (name != null) 'name': name,
        if (keys != null) 'keys': keys,
      }),
    );
    _check(res);
  }

  Future<void> deleteEntityType(String org, String et) async {
    _check(await http
        .delete(_u('/admin/organizations/$org/entity-types/$et')));
  }

  // ─── Properties ─────────────────────────────────────────────────────
  Future<void> addProperty(String org, String et, Property prop) async {
    final res = await http.post(
      _u('/admin/organizations/$org/entity-types/$et/properties'),
      headers: _jsonHeader,
      body: jsonEncode(prop.toJson()),
    );
    _check(res);
  }

  Future<void> updateProperty(
      String org, String et, String prop, Property updated) async {
    final res = await http.patch(
      _u('/admin/organizations/$org/entity-types/$et/properties/$prop'),
      headers: _jsonHeader,
      body: jsonEncode(updated.toJson()),
    );
    _check(res);
  }

  Future<void> deleteProperty(String org, String et, String prop) async {
    _check(await http.delete(
        _u('/admin/organizations/$org/entity-types/$et/properties/$prop')));
  }

  // ─── Entity sets (org-scoped) ───────────────────────────────────────
  Future<List<EntitySetSummary>> listOrgEntitySets(String org) async {
    final res = await http.get(_u('/admin/organizations/$org/entity-sets'));
    _check(res);
    return (jsonDecode(res.body) as List)
        .cast<Map<String, dynamic>>()
        .map(EntitySetSummary.fromJson)
        .toList();
  }

  Future<void> createOrgEntitySet(
    String org, {
    required String name,
    required String entityTypeName,
  }) async {
    final res = await http.post(
      _u('/admin/organizations/$org/entity-sets'),
      headers: _jsonHeader,
      body: jsonEncode({'name': name, 'entityTypeName': entityTypeName}),
    );
    _check(res);
  }

  Future<void> deleteOrgEntitySet(String org, String es) async {
    _check(await http
        .delete(_u('/admin/organizations/$org/entity-sets/$es')));
  }

  // ─── Entity sets (project-scoped) ───────────────────────────────────
  Future<List<EntitySetSummary>> listProjectEntitySets(
      String org, String project) async {
    final res = await http.get(
        _u('/admin/organizations/$org/projects/$project/entity-sets'));
    _check(res);
    return (jsonDecode(res.body) as List)
        .cast<Map<String, dynamic>>()
        .map(EntitySetSummary.fromJson)
        .toList();
  }

  Future<void> createProjectEntitySet(
    String org,
    String project, {
    required String name,
    required String entityTypeName,
  }) async {
    final res = await http.post(
      _u('/admin/organizations/$org/projects/$project/entity-sets'),
      headers: _jsonHeader,
      body: jsonEncode({'name': name, 'entityTypeName': entityTypeName}),
    );
    _check(res);
  }

  Future<void> deleteProjectEntitySet(
      String org, String project, String es) async {
    _check(await http.delete(_u(
        '/admin/organizations/$org/projects/$project/entity-sets/$es')));
  }

  // ─── Rows ───────────────────────────────────────────────────────────
  Future<List<Map<String, dynamic>>> listRows(
    String org,
    String es, {
    String? project,
  }) async {
    final res = await http.get(_u(_rowsPath(org, es, project)));
    _check(res);
    return (jsonDecode(res.body) as List)
        .cast<Map<String, dynamic>>()
        .map((m) => Map<String, dynamic>.from(m))
        .toList();
  }

  Future<void> addRow(
    String org,
    String es,
    Map<String, dynamic> row, {
    String? project,
  }) async {
    final res = await http.post(
      _u(_rowsPath(org, es, project)),
      headers: _jsonHeader,
      body: jsonEncode(row),
    );
    _check(res);
  }

  Future<void> updateRow(
    String org,
    String es,
    int index,
    Map<String, dynamic> row, {
    String? project,
  }) async {
    final res = await http.put(
      _u('${_rowsPath(org, es, project)}/$index'),
      headers: _jsonHeader,
      body: jsonEncode(row),
    );
    _check(res);
  }

  Future<void> deleteRow(
    String org,
    String es,
    int index, {
    String? project,
  }) async {
    _check(await http.delete(_u('${_rowsPath(org, es, project)}/$index')));
  }

  String _rowsPath(String org, String es, String? project) {
    if (project == null) {
      return '/admin/organizations/$org/entity-sets/$es/rows';
    }
    return '/admin/organizations/$org/projects/$project/entity-sets/$es/rows';
  }

  Future<void> resetToSeed() async {
    _check(await http.post(_u('/admin/reset')));
  }

  static const Map<String, String> _jsonHeader = {
    'content-type': 'application/json',
  };

  void _check(http.Response res) {
    if (res.statusCode >= 200 && res.statusCode < 300) return;
    String message;
    try {
      final decoded = jsonDecode(res.body);
      if (decoded is Map && decoded['error'] != null) {
        message = decoded['error'].toString();
      } else {
        message = res.body;
      }
    } catch (_) {
      message = res.body.isEmpty ? 'HTTP ${res.statusCode}' : res.body;
    }
    throw GatewayException(res.statusCode, message);
  }
}

class GatewayException implements Exception {
  GatewayException(this.statusCode, this.message);
  final int statusCode;
  final String message;
  @override
  String toString() => 'Gateway error $statusCode: $message';
}
