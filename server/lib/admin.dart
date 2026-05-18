import 'dart:convert';

import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';

import 'models.dart';
import 'store.dart';

/// JSON CRUD API used by the Flutter management UI.
///
/// Routes are mounted under `/admin/`.
class AdminHandler {
  AdminHandler(this.store);

  final GatewayStore store;

  Router get router {
    final r = Router();

    // ─── Organizations ────────────────────────────────────────────────
    r.get('/organizations', (Request _) {
      return _ok(store.organizations.map(_orgSummary).toList());
    });

    r.post('/organizations', (Request req) async {
      final body = await _readJson(req);
      final name = body?['name'] as String?;
      if (name == null || name.isEmpty) return _bad('name required');
      if (store.orgByName(name) != null) return _conflict('exists');
      final o = Organization(
        name: name,
        description: (body?['description'] as String?) ?? '',
      );
      store.organizations.add(o);
      await store.save();
      return _ok(o.toJson(), status: 201);
    });

    r.get('/organizations/<org>', (Request _, String org) {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      return _ok(o.toJson());
    });

    r.patch('/organizations/<org>', (Request req, String org) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final body = await _readJson(req) ?? const {};
      if (body['name'] is String) o.name = body['name'] as String;
      if (body['description'] is String) {
        o.description = body['description'] as String;
      }
      await store.save();
      return _ok(o.toJson());
    });

    r.delete('/organizations/<org>', (Request _, String org) async {
      store.organizations.removeWhere((o) => o.name == org);
      await store.save();
      return Response(204);
    });

    // ─── Projects ─────────────────────────────────────────────────────
    r.get('/organizations/<org>/projects', (Request _, String org) {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      return _ok(o.projects.map(_projectSummary).toList());
    });

    r.post('/organizations/<org>/projects', (Request req, String org) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final body = await _readJson(req);
      final name = body?['name'] as String?;
      if (name == null || name.isEmpty) return _bad('name required');
      if (o.projectByName(name) != null) return _conflict('exists');
      final p = Project(
        name: name,
        projectId: (body?['projectId'] as String?) ?? '',
      );
      o.projects.add(p);
      await store.save();
      return _ok(p.toJson(), status: 201);
    });

    r.patch('/organizations/<org>/projects/<proj>',
        (Request req, String org, String proj) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final p = o.projectByName(proj);
      if (p == null) return _nf();
      final body = await _readJson(req) ?? const {};
      if (body['name'] is String) p.name = body['name'] as String;
      if (body['projectId'] is String) {
        p.projectId = body['projectId'] as String;
      }
      await store.save();
      return _ok(p.toJson());
    });

    r.delete('/organizations/<org>/projects/<proj>',
        (Request _, String org, String proj) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      o.projects.removeWhere((p) => p.name == proj);
      await store.save();
      return Response(204);
    });

    // ─── Entity types (org-level) ─────────────────────────────────────
    r.get('/organizations/<org>/entity-types', (Request _, String org) {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      return _ok(o.entityTypes.map((e) => e.toJson()).toList());
    });

    r.post('/organizations/<org>/entity-types',
        (Request req, String org) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final body = await _readJson(req);
      final name = body?['name'] as String?;
      if (name == null || name.isEmpty) return _bad('name required');
      if (o.entityTypeByName(name) != null) return _conflict('exists');
      final et = EntityType(
        name: name,
        keys: ((body?['keys'] as List?) ?? const []).cast<String>(),
        properties: ((body?['properties'] as List?) ?? const [])
            .cast<Map<String, dynamic>>()
            .map(Property.fromJson)
            .toList(),
        navigationProperties:
            ((body?['navigationProperties'] as List?) ?? const [])
                .cast<Map<String, dynamic>>()
                .map(NavigationProperty.fromJson)
                .toList(),
      );
      o.entityTypes.add(et);
      await store.save();
      return _ok(et.toJson(), status: 201);
    });

    r.patch('/organizations/<org>/entity-types/<et>',
        (Request req, String org, String et) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final t = o.entityTypeByName(et);
      if (t == null) return _nf();
      final body = await _readJson(req) ?? const {};
      if (body['name'] is String) {
        final newName = body['name'] as String;
        if (newName != t.name && o.entityTypeByName(newName) != null) {
          return _conflict('name in use');
        }
        for (final es in _allEntitySets(o)) {
          if (es.entityTypeName == t.name) es.entityTypeName = newName;
        }
        t.name = newName;
      }
      if (body['keys'] is List) {
        t.keys
          ..clear()
          ..addAll((body['keys'] as List).cast<String>());
      }
      await store.save();
      return _ok(t.toJson());
    });

    r.delete('/organizations/<org>/entity-types/<et>',
        (Request _, String org, String et) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      o.entitySets.removeWhere((e) => e.entityTypeName == et);
      for (final p in o.projects) {
        p.entitySets.removeWhere((e) => e.entityTypeName == et);
      }
      o.entityTypes.removeWhere((t) => t.name == et);
      await store.save();
      return Response(204);
    });

    // ─── Properties (columns) ─────────────────────────────────────────
    r.post('/organizations/<org>/entity-types/<et>/properties',
        (Request req, String org, String et) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final t = o.entityTypeByName(et);
      if (t == null) return _nf();
      final body = await _readJson(req);
      if (body == null) return _bad('body required');
      final p = Property.fromJson(body);
      if (t.propertyByName(p.name) != null) return _conflict('exists');
      t.properties.add(p);
      await store.save();
      return _ok(p.toJson(), status: 201);
    });

    r.patch('/organizations/<org>/entity-types/<et>/properties/<prop>',
        (Request req, String org, String et, String prop) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final t = o.entityTypeByName(et);
      if (t == null) return _nf();
      final p = t.propertyByName(prop);
      if (p == null) return _nf();
      final body = await _readJson(req) ?? const {};
      if (body['name'] is String) {
        final newName = body['name'] as String;
        if (newName != p.name && t.propertyByName(newName) != null) {
          return _conflict('name in use');
        }
        if (newName != p.name) {
          for (final es in _allEntitySets(o)) {
            if (es.entityTypeName != t.name) continue;
            for (final row in es.rows) {
              if (row.containsKey(p.name)) {
                row[newName] = row.remove(p.name);
              }
            }
          }
          if (t.keys.contains(p.name)) {
            final idx = t.keys.indexOf(p.name);
            t.keys[idx] = newName;
          }
          p.name = newName;
        }
      }
      if (body['edmType'] is String) p.edmType = body['edmType'] as String;
      if (body['nullable'] is bool) p.nullable = body['nullable'] as bool;
      if (body.containsKey('maxLength')) {
        p.maxLength = body['maxLength'] as int?;
      }
      if (body.containsKey('precision')) {
        p.precision = body['precision'] as int?;
      }
      if (body.containsKey('scale')) p.scale = body['scale'] as int?;
      if (body.containsKey('label')) p.label = body['label'] as String?;
      await store.save();
      return _ok(p.toJson());
    });

    r.delete('/organizations/<org>/entity-types/<et>/properties/<prop>',
        (Request _, String org, String et, String prop) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final t = o.entityTypeByName(et);
      if (t == null) return _nf();
      t.properties.removeWhere((p) => p.name == prop);
      t.keys.remove(prop);
      for (final es in _allEntitySets(o)) {
        if (es.entityTypeName != t.name) continue;
        for (final row in es.rows) {
          row.remove(prop);
        }
      }
      await store.save();
      return Response(204);
    });

    // ─── Org-scoped entity sets ───────────────────────────────────────
    r.get('/organizations/<org>/entity-sets', (Request _, String org) {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      return _ok(o.entitySets.map(_entitySetSummary).toList());
    });

    r.post('/organizations/<org>/entity-sets',
        (Request req, String org) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final body = await _readJson(req);
      final name = body?['name'] as String?;
      final etName = body?['entityTypeName'] as String?;
      if (name == null || etName == null) {
        return _bad('name and entityTypeName required');
      }
      if (o.entitySetByName(name) != null) return _conflict('exists');
      if (o.entityTypeByName(etName) == null) {
        return _bad('Unknown entityType: $etName');
      }
      final es = EntitySet(name: name, entityTypeName: etName);
      o.entitySets.add(es);
      await store.save();
      return _ok(es.toJson(), status: 201);
    });

    r.delete('/organizations/<org>/entity-sets/<es>',
        (Request _, String org, String es) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      o.entitySets.removeWhere((e) => e.name == es);
      await store.save();
      return Response(204);
    });

    // ─── Org-scoped rows ──────────────────────────────────────────────
    _registerRowRoutes(
      r,
      basePath: '/organizations/<org>/entity-sets/<es>/rows',
      resolveSet: (String org, String es) {
        final o = store.orgByName(org);
        return o?.entitySetByName(es);
      },
    );

    // ─── Project-scoped entity sets & rows ────────────────────────────
    r.get('/organizations/<org>/projects/<proj>/entity-sets',
        (Request _, String org, String proj) {
      final p = store.orgByName(org)?.projectByName(proj);
      if (p == null) return _nf();
      return _ok(p.entitySets.map(_entitySetSummary).toList());
    });

    r.post('/organizations/<org>/projects/<proj>/entity-sets',
        (Request req, String org, String proj) async {
      final o = store.orgByName(org);
      if (o == null) return _nf();
      final p = o.projectByName(proj);
      if (p == null) return _nf();
      final body = await _readJson(req);
      final name = body?['name'] as String?;
      final etName = body?['entityTypeName'] as String?;
      if (name == null || etName == null) {
        return _bad('name and entityTypeName required');
      }
      if (p.entitySetByName(name) != null) return _conflict('exists');
      if (o.entityTypeByName(etName) == null) {
        return _bad('Unknown entityType: $etName');
      }
      final es = EntitySet(name: name, entityTypeName: etName);
      p.entitySets.add(es);
      await store.save();
      return _ok(es.toJson(), status: 201);
    });

    r.delete('/organizations/<org>/projects/<proj>/entity-sets/<es>',
        (Request _, String org, String proj, String es) async {
      final p = store.orgByName(org)?.projectByName(proj);
      if (p == null) return _nf();
      p.entitySets.removeWhere((e) => e.name == es);
      await store.save();
      return Response(204);
    });

    _registerRowRoutesProject(r, store);

    // ─── Misc ────────────────────────────────────────────────────────
    r.post('/reset', (Request _) async {
      await store.reset();
      return _ok({'ok': true});
    });

    return r;
  }

  void _registerRowRoutes(
    Router r, {
    required String basePath,
    required EntitySet? Function(String org, String es) resolveSet,
  }) {
    r.get(basePath, (Request _, String org, String es) {
      final set = resolveSet(org, es);
      if (set == null) return _nf();
      return _ok(set.rows);
    });

    r.post(basePath, (Request req, String org, String es) async {
      final set = resolveSet(org, es);
      if (set == null) return _nf();
      final body = await _readJson(req);
      if (body == null) return _bad('body required');
      set.rows.add(Map<String, dynamic>.from(body));
      await store.save();
      return _ok(body, status: 201);
    });

    r.put('$basePath/<idx>',
        (Request req, String org, String es, String idx) async {
      final set = resolveSet(org, es);
      if (set == null) return _nf();
      final i = int.tryParse(idx);
      if (i == null || i < 0 || i >= set.rows.length) return _nf();
      final body = await _readJson(req);
      if (body == null) return _bad('body required');
      set.rows[i] = Map<String, dynamic>.from(body);
      await store.save();
      return _ok(set.rows[i]);
    });

    r.delete('$basePath/<idx>',
        (Request _, String org, String es, String idx) async {
      final set = resolveSet(org, es);
      if (set == null) return _nf();
      final i = int.tryParse(idx);
      if (i == null || i < 0 || i >= set.rows.length) return _nf();
      set.rows.removeAt(i);
      await store.save();
      return Response(204);
    });
  }

  /// Project-scoped row routes use a 4-segment path so register them
  /// separately — shelf_router stores closures keyed by exact argument
  /// arity.
  void _registerRowRoutesProject(Router r, GatewayStore store) {
    const base = '/organizations/<org>/projects/<proj>/entity-sets/<es>/rows';

    r.get(base, (Request _, String org, String proj, String es) {
      final set = store.orgByName(org)?.projectByName(proj)?.entitySetByName(es);
      if (set == null) return _nf();
      return _ok(set.rows);
    });

    r.post(base,
        (Request req, String org, String proj, String es) async {
      final set = store.orgByName(org)?.projectByName(proj)?.entitySetByName(es);
      if (set == null) return _nf();
      final body = await _readJson(req);
      if (body == null) return _bad('body required');
      set.rows.add(Map<String, dynamic>.from(body));
      await store.save();
      return _ok(body, status: 201);
    });

    r.put('$base/<idx>',
        (Request req, String org, String proj, String es, String idx) async {
      final set = store.orgByName(org)?.projectByName(proj)?.entitySetByName(es);
      if (set == null) return _nf();
      final i = int.tryParse(idx);
      if (i == null || i < 0 || i >= set.rows.length) return _nf();
      final body = await _readJson(req);
      if (body == null) return _bad('body required');
      set.rows[i] = Map<String, dynamic>.from(body);
      await store.save();
      return _ok(set.rows[i]);
    });

    r.delete('$base/<idx>',
        (Request _, String org, String proj, String es, String idx) async {
      final set = store.orgByName(org)?.projectByName(proj)?.entitySetByName(es);
      if (set == null) return _nf();
      final i = int.tryParse(idx);
      if (i == null || i < 0 || i >= set.rows.length) return _nf();
      set.rows.removeAt(i);
      await store.save();
      return Response(204);
    });
  }

  // ─── Summaries ──────────────────────────────────────────────────────
  Iterable<EntitySet> _allEntitySets(Organization o) sync* {
    yield* o.entitySets;
    for (final p in o.projects) {
      yield* p.entitySets;
    }
  }

  Map<String, dynamic> _orgSummary(Organization o) => {
        'name': o.name,
        'description': o.description,
        'entityTypeCount': o.entityTypes.length,
        'entitySetCount': o.entitySets.length,
        'projectCount': o.projects.length,
        'rowCount': _allEntitySets(o).fold<int>(0, (a, e) => a + e.rows.length),
      };

  Map<String, dynamic> _projectSummary(Project p) => {
        'name': p.name,
        'projectId': p.projectId,
        'entitySetCount': p.entitySets.length,
        'rowCount': p.entitySets.fold<int>(0, (a, e) => a + e.rows.length),
      };

  Map<String, dynamic> _entitySetSummary(EntitySet e) => {
        'name': e.name,
        'entityTypeName': e.entityTypeName,
        'rowCount': e.rows.length,
      };

  // ─── helpers ────────────────────────────────────────────────────────
  Future<Map<String, dynamic>?> _readJson(Request req) async {
    final raw = await req.readAsString();
    if (raw.isEmpty) return null;
    final decoded = jsonDecode(raw);
    return decoded is Map<String, dynamic> ? decoded : null;
  }

  Response _ok(Object body, {int status = 200}) => Response(
        status,
        body: jsonEncode(body),
        headers: const {'content-type': 'application/json; charset=utf-8'},
      );

  Response _bad(String msg) =>
      Response.badRequest(body: jsonEncode({'error': msg}), headers: _ct);
  Response _nf() =>
      Response.notFound(jsonEncode({'error': 'not_found'}), headers: _ct);
  Response _conflict(String msg) =>
      Response(409, body: jsonEncode({'error': msg}), headers: _ct);

  static const _ct = {'content-type': 'application/json; charset=utf-8'};
}
