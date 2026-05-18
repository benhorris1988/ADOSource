import 'dart:convert';

import 'package:shelf/shelf.dart';

import 'models.dart';
import 'store.dart';

/// OData v4 surface. URL shape mirrors Azure DevOps Analytics:
///
///   /{org}/_odata/v4.0-preview/                         -> service document (org)
///   /{org}/_odata/v4.0-preview/$metadata                -> EDMX 4.0
///   /{org}/_odata/v4.0-preview/<EntitySet>              -> org-scoped collection
///   /{org}/{project}/_odata/v4.0-preview/               -> service document (project)
///   /{org}/{project}/_odata/v4.0-preview/<EntitySet>    -> project- or org-scoped
///
/// Sets visible at the project endpoint are: that project's own sets plus the
/// org-scoped sets, so `$expand` from a project-scoped entity into Iterations
/// or Areas Just Works.
class ODataHandler {
  ODataHandler(this.store);

  final GatewayStore store;

  /// Mounted at the root so this handler sees the full request path.
  Handler get handler => (Request req) async {
        final segs = [...req.url.pathSegments];
        while (segs.isNotEmpty && segs.last.isEmpty) {
          segs.removeLast();
        }
        if (segs.isEmpty) return _notFound('Not found');

        // Find the `_odata` segment to split the URL into prefix vs OData
        // path. The prefix is either `{org}` or `{org}/{project}`.
        final odataIdx = segs.indexOf('_odata');
        if (odataIdx < 1) return _notFound('Not an OData URL');

        final orgName = segs[0];
        final org = store.orgByName(orgName);
        if (org == null) {
          return _notFound('Organization "$orgName" does not exist');
        }

        String? projectName;
        if (odataIdx == 2) {
          projectName = segs[1];
          if (org.projectByName(projectName) == null) {
            return _notFound(
                'Project "$projectName" does not exist in org "$orgName"');
          }
        } else if (odataIdx > 2) {
          return _notFound('Path prefix too deep');
        }

        // Next segment must be the version.
        if (odataIdx + 1 >= segs.length) {
          return _notFound('Missing OData version segment');
        }
        final version = segs[odataIdx + 1];
        if (version != 'v4.0-preview' && version != 'v4.0' && version != 'v4') {
          return _notFound('Unsupported OData version "$version"');
        }

        final tail = segs.sublist(odataIdx + 2);

        if (tail.isEmpty) {
          return _serviceDocument(req, org, projectName);
        }
        if (tail.first == r'$metadata') {
          return _metadata(org);
        }

        final segment = tail.first;
        final keyMatch =
            RegExp(r'^([A-Za-z_][\w]*)\((.*)\)$').firstMatch(segment);
        String entitySetName;
        String? keyExpr;
        if (keyMatch != null) {
          entitySetName = keyMatch.group(1)!;
          keyExpr = keyMatch.group(2);
        } else {
          entitySetName = segment;
        }

        // Resolve which EntitySet — project-scoped first, then org-scoped.
        EntitySet? entitySet;
        if (projectName != null) {
          entitySet =
              org.projectByName(projectName)!.entitySetByName(entitySetName);
        }
        entitySet ??= org.entitySetByName(entitySetName);
        if (entitySet == null) {
          return _notFound('EntitySet "$entitySetName" not found');
        }
        final entityType = org.entityTypeByName(entitySet.entityTypeName);
        if (entityType == null) {
          return _internal(
              'EntityType "${entitySet.entityTypeName}" missing for $entitySetName');
        }

        if (keyExpr != null) {
          return _handleSingle(
              req, org, projectName, entitySet, entityType, keyExpr);
        }
        return _handleCollection(req, org, projectName, entitySet, entityType);
      };

  // ─── Endpoints ────────────────────────────────────────────────────────

  Response _serviceDocument(
      Request req, Organization org, String? projectName) {
    final visible = _visibleSets(org, projectName);
    final ctx = '${_odataBaseUrl(req, org.name, projectName)}/\$metadata';
    final value = visible
        .map((s) => <String, dynamic>{
              'name': s.name,
              'kind': 'EntitySet',
              'url': s.name,
            })
        .toList();
    return _json(<String, dynamic>{
      '@odata.context': ctx,
      'value': value,
    });
  }

  Response _metadata(Organization org) {
    final buf = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="utf-8"?>')
      ..writeln(
          '<edmx:Edmx Version="4.0" xmlns:edmx="http://docs.oasis-open.org/odata/ns/edmx">')
      ..writeln('  <edmx:DataServices>')
      ..writeln(
          '    <Schema Namespace="Default" Alias="Self" xmlns="http://docs.oasis-open.org/odata/ns/edm">');

    for (final t in org.entityTypes) {
      buf.writeln('      <EntityType Name="${t.name}">');
      if (t.keys.isNotEmpty) {
        buf.writeln('        <Key>');
        for (final k in t.keys) {
          buf.writeln('          <PropertyRef Name="$k"/>');
        }
        buf.writeln('        </Key>');
      }
      for (final p in t.properties) {
        final attrs = <String>[
          'Name="${p.name}"',
          'Type="${p.edmType}"',
          'Nullable="${p.nullable}"',
          if (p.maxLength != null) 'MaxLength="${p.maxLength}"',
          if (p.precision != null) 'Precision="${p.precision}"',
          if (p.scale != null) 'Scale="${p.scale}"',
        ];
        if (p.label != null && p.label!.isNotEmpty) {
          buf.writeln('        <Property ${attrs.join(' ')}>');
          buf.writeln(
              '          <Annotation Term="Org.OData.Core.V1.Description" String="${_xml(p.label!)}"/>');
          buf.writeln('        </Property>');
        } else {
          buf.writeln('        <Property ${attrs.join(' ')} />');
        }
      }
      for (final n in t.navigationProperties) {
        final type = n.collection
            ? 'Collection(Default.${n.targetEntityTypeName})'
            : 'Default.${n.targetEntityTypeName}';
        buf.writeln(
            '        <NavigationProperty Name="${n.name}" Type="$type"/>');
      }
      buf.writeln('      </EntityType>');
    }

    // EntityContainer — expose every set in the org (both org-scoped and
    // each project's sets). The OData URL routing decides which set is
    // actually reachable at a given URL.
    buf.writeln(
        '      <EntityContainer Name="Container">');
    final seenSets = <String>{};
    for (final es in org.entitySets) {
      if (!seenSets.add(es.name)) continue;
      _writeEntitySetXml(buf, org, es);
    }
    for (final p in org.projects) {
      for (final es in p.entitySets) {
        if (!seenSets.add(es.name)) continue;
        _writeEntitySetXml(buf, org, es);
      }
    }
    buf
      ..writeln('      </EntityContainer>')
      ..writeln('    </Schema>')
      ..writeln('  </edmx:DataServices>')
      ..writeln('</edmx:Edmx>');

    return Response.ok(buf.toString(), headers: const {
      'content-type': 'application/xml; charset=utf-8',
      'odata-version': '4.0',
    });
  }

  void _writeEntitySetXml(
      StringBuffer buf, Organization org, EntitySet es) {
    buf.writeln(
        '        <EntitySet Name="${es.name}" EntityType="Default.${es.entityTypeName}">');
    final et = org.entityTypeByName(es.entityTypeName);
    if (et != null) {
      for (final n in et.navigationProperties) {
        buf.writeln(
            '          <NavigationPropertyBinding Path="${n.name}" Target="${n.targetEntitySetName}"/>');
      }
    }
    buf.writeln('        </EntitySet>');
  }

  Future<Response> _handleCollection(Request req, Organization org,
      String? projectName, EntitySet es, EntityType et) async {
    switch (req.method) {
      case 'GET':
        return _queryCollection(req, org, projectName, es, et);
      case 'POST':
        final body = jsonDecode(await req.readAsString());
        if (body is! Map<String, dynamic>) {
          return _bad('Body must be a JSON object');
        }
        final keyVals = et.keys
            .map((k) => body[k]?.toString())
            .where((v) => v != null && v.isNotEmpty)
            .toList();
        if (keyVals.length != et.keys.length) {
          return _bad('Missing key field(s): ${et.keys}');
        }
        if (_indexByKeys(es, et, body) >= 0) {
          return _conflict('Entity with that key already exists');
        }
        es.rows.add(Map<String, dynamic>.from(body));
        await store.save();
        return _json(_wrapEntity(req, org, projectName, es, et, body,
            context: _entityContext(req, org, projectName, es)),
            status: 201);
      default:
        return Response(405, body: 'Method not allowed');
    }
  }

  Future<Response> _handleSingle(Request req, Organization org,
      String? projectName, EntitySet es, EntityType et, String keyExpr) async {
    final keys = _parseKeyExpr(keyExpr, et);
    if (keys == null) {
      return _bad('Could not parse key "$keyExpr" for ${es.name}');
    }
    final idx = _indexByKeys(es, et, keys);
    if (idx < 0) return _notFound('Entity not found');

    switch (req.method) {
      case 'GET':
        return _json(_wrapEntity(req, org, projectName, es, et, es.rows[idx],
            context: _entityContext(req, org, projectName, es)));
      case 'PUT':
      case 'PATCH':
        final body = jsonDecode(await req.readAsString());
        if (body is! Map<String, dynamic>) {
          return _bad('Body must be a JSON object');
        }
        es.rows[idx]
          ..addAll(body)
          ..addAll(keys); // keys are immutable
        await store.save();
        return Response(204);
      case 'DELETE':
        es.rows.removeAt(idx);
        await store.save();
        return Response(204);
      default:
        return Response(405, body: 'Method not allowed');
    }
  }

  // ─── $filter / $orderby / paging / $select / $expand / $count ─────────

  Response _queryCollection(Request req, Organization org, String? projectName,
      EntitySet es, EntityType et) {
    final qp = req.url.queryParameters;
    var rows = es.rows.toList();

    // $filter
    final filterExpr = qp['\$filter'];
    if (filterExpr != null && filterExpr.trim().isNotEmpty) {
      try {
        final filter = _FilterParser(filterExpr).parse();
        rows = rows.where((r) => filter.evaluate(r) == true).toList();
      } catch (e) {
        return _bad('Invalid \$filter: $e');
      }
    }

    // $orderby
    final orderBy = qp['\$orderby'];
    if (orderBy != null && orderBy.trim().isNotEmpty) {
      final parts = orderBy.split(',').map((s) => s.trim()).toList();
      rows.sort((a, b) {
        for (final part in parts) {
          final tokens = part.split(RegExp(r'\s+'));
          final field = tokens[0];
          final desc = tokens.length > 1 && tokens[1].toLowerCase() == 'desc';
          final av = a[field];
          final bv = b[field];
          final cmp = _compareValues(av, bv);
          if (cmp != 0) return desc ? -cmp : cmp;
        }
        return 0;
      });
    }

    final totalBeforePaging = rows.length;

    // $skip / $top
    final skip = int.tryParse(qp['\$skip'] ?? '') ?? 0;
    final top = int.tryParse(qp['\$top'] ?? '');
    if (skip > 0) rows = rows.skip(skip).toList();
    if (top != null) rows = rows.take(top).toList();

    // $select
    final selectExpr = qp['\$select'];
    List<String>? selectFields;
    if (selectExpr != null &&
        selectExpr.trim().isNotEmpty &&
        selectExpr.trim() != '*') {
      selectFields = selectExpr.split(',').map((s) => s.trim()).toList();
    }

    // $expand — comma-separated nav prop names, single level only.
    final expandExpr = qp['\$expand'];
    final expandNames = <String>{};
    if (expandExpr != null && expandExpr.trim().isNotEmpty) {
      for (final part in expandExpr.split(',')) {
        final trimmed = part.trim();
        if (trimmed.isEmpty) continue;
        // strip any nested options like Iteration($select=Name)
        final paren = trimmed.indexOf('(');
        expandNames.add(paren > 0 ? trimmed.substring(0, paren) : trimmed);
      }
    }

    final wrapped = rows.map((r) {
      final row = selectFields == null
          ? r
          : <String, dynamic>{
              for (final f in selectFields) f: r[f],
            };
      final entity = _wrapEntity(req, org, projectName, es, et, row);
      for (final navName in expandNames) {
        final nav = et.navByName(navName);
        if (nav == null) continue;
        final expanded = _expandRow(req, org, projectName, nav, r);
        entity[navName] = expanded;
      }
      return entity;
    }).toList();

    final response = <String, dynamic>{
      '@odata.context': _collectionContext(req, org, projectName, es,
          select: selectFields, expand: expandNames),
      'value': wrapped,
    };
    if ((qp['\$count'] ?? '').toLowerCase() == 'true') {
      response['@odata.count'] = totalBeforePaging;
    }
    return _json(response);
  }

  // ─── $expand resolution ───────────────────────────────────────────────

  dynamic _expandRow(Request req, Organization org, String? projectName,
      NavigationProperty nav, Map<String, dynamic> row) {
    final target = _resolveSet(org, projectName, nav.targetEntitySetName);
    if (target == null) return nav.collection ? const [] : null;
    final targetType = org.entityTypeByName(target.entityTypeName);
    if (targetType == null) return nav.collection ? const [] : null;

    final localValue = row[nav.localKey];
    if (localValue == null) return nav.collection ? const [] : null;

    if (nav.collection) {
      return target.rows
          .where((r) => r[nav.targetKey]?.toString() == localValue.toString())
          .map((r) => _wrapEntity(req, org, projectName, target, targetType, r))
          .toList();
    }
    final match = target.rows.firstWhere(
      (r) => r[nav.targetKey]?.toString() == localValue.toString(),
      orElse: () => const <String, dynamic>{},
    );
    if (match.isEmpty) return null;
    return _wrapEntity(req, org, projectName, target, targetType, match);
  }

  EntitySet? _resolveSet(
      Organization org, String? projectName, String setName) {
    if (projectName != null) {
      final inProject =
          org.projectByName(projectName)?.entitySetByName(setName);
      if (inProject != null) return inProject;
    }
    final inOrg = org.entitySetByName(setName);
    if (inOrg != null) return inOrg;
    // Fall back to any project's set with this name (shouldn't usually fire).
    for (final p in org.projects) {
      final s = p.entitySetByName(setName);
      if (s != null) return s;
    }
    return null;
  }

  List<EntitySet> _visibleSets(Organization org, String? projectName) {
    if (projectName == null) return org.entitySets;
    final project = org.projectByName(projectName);
    if (project == null) return org.entitySets;
    final out = <EntitySet>[...project.entitySets, ...org.entitySets];
    return out;
  }

  // ─── Wrapping & URI helpers ───────────────────────────────────────────

  Map<String, dynamic> _wrapEntity(Request req, Organization org,
      String? projectName, EntitySet es, EntityType et, Map<String, dynamic> row,
      {String? context}) {
    final keyPart = _buildKeyForUri(et, row);
    final base = _odataBaseUrl(req, org.name, projectName);
    final id = '$base/${es.name}($keyPart)';
    final out = <String, dynamic>{};
    if (context != null) out['@odata.context'] = context;
    out['@odata.id'] = id;
    out['@odata.editLink'] = id;
    out['@odata.type'] = '#Default.${et.name}';
    for (final p in et.properties) {
      if (row.containsKey(p.name)) out[p.name] = row[p.name];
    }
    // Surface any field the EntityType doesn't yet know about (e.g. right
    // after a property delete) so the admin UI can still see it.
    for (final k in row.keys) {
      if (!out.containsKey(k) && !k.startsWith('@')) out[k] = row[k];
    }
    return out;
  }

  String _buildKeyForUri(EntityType et, Map<String, dynamic> row) {
    if (et.keys.isEmpty) return '';
    if (et.keys.length == 1) {
      return _formatKeyValue(row[et.keys.first]);
    }
    return et.keys.map((k) => '$k=${_formatKeyValue(row[k])}').join(',');
  }

  /// Format an OData v4 key value. Numbers go unquoted, GUIDs go unquoted,
  /// everything else gets single-quoted with `''` escaping.
  String _formatKeyValue(dynamic v) {
    if (v == null) return 'null';
    if (v is num) return v.toString();
    final s = v.toString();
    if (RegExp(r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
            r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$')
        .hasMatch(s)) {
      return s;
    }
    if (RegExp(r'^-?\d+(\.\d+)?$').hasMatch(s)) return s;
    return "'${s.replaceAll("'", "''")}'";
  }

  Map<String, dynamic>? _parseKeyExpr(String expr, EntityType et) {
    final result = <String, dynamic>{};
    if (!expr.contains('=')) {
      if (et.keys.length != 1) return null;
      result[et.keys.first] = _unquote(expr.trim());
      return result;
    }
    for (final segment in _splitTopLevel(expr, ',')) {
      final eq = segment.indexOf('=');
      if (eq < 0) return null;
      final name = segment.substring(0, eq).trim();
      final value = segment.substring(eq + 1).trim();
      result[name] = _unquote(value);
    }
    return result;
  }

  List<String> _splitTopLevel(String s, String sep) {
    final out = <String>[];
    var depth = 0;
    var quoted = false;
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final c = s[i];
      if (c == "'") quoted = !quoted;
      if (!quoted) {
        if (c == '(') depth++;
        if (c == ')') depth--;
        if (depth == 0 && c == sep) {
          out.add(buf.toString());
          buf.clear();
          continue;
        }
      }
      buf.write(c);
    }
    out.add(buf.toString());
    return out;
  }

  dynamic _unquote(String s) {
    final t = s.trim();
    if (t.length >= 2 && t.startsWith("'") && t.endsWith("'")) {
      return t.substring(1, t.length - 1).replaceAll("''", "'");
    }
    return t;
  }

  int _indexByKeys(EntitySet es, EntityType et, Map<String, dynamic> keys) {
    for (var i = 0; i < es.rows.length; i++) {
      var match = true;
      for (final k in et.keys) {
        if (es.rows[i][k]?.toString() != keys[k]?.toString()) {
          match = false;
          break;
        }
      }
      if (match) return i;
    }
    return -1;
  }

  String _baseUrl(Request req) {
    final scheme = req.requestedUri.scheme;
    final host = req.requestedUri.host;
    final port = req.requestedUri.port;
    final defaultPort = (scheme == 'https' && port == 443) ||
        (scheme == 'http' && port == 80) ||
        port == 0;
    return defaultPort ? '$scheme://$host' : '$scheme://$host:$port';
  }

  String _odataBaseUrl(Request req, String org, String? project) {
    final base = _baseUrl(req);
    if (project == null) {
      return '$base/$org/_odata/v4.0-preview';
    }
    return '$base/$org/$project/_odata/v4.0-preview';
  }

  String _entityContext(
      Request req, Organization org, String? projectName, EntitySet es) {
    return '${_odataBaseUrl(req, org.name, projectName)}/\$metadata#${es.name}/\$entity';
  }

  String _collectionContext(Request req, Organization org, String? projectName,
      EntitySet es,
      {List<String>? select, Set<String>? expand}) {
    final ctx = StringBuffer()
      ..write('${_odataBaseUrl(req, org.name, projectName)}/\$metadata#')
      ..write(es.name);
    final parts = <String>[];
    if (select != null && select.isNotEmpty) parts.addAll(select);
    if (expand != null && expand.isNotEmpty) parts.addAll(expand);
    if (parts.isNotEmpty) {
      ctx.write('(${parts.join(',')})');
    }
    return ctx.toString();
  }

  // ─── Response helpers ─────────────────────────────────────────────────

  Response _json(Object body, {int status = 200}) => Response(
        status,
        body: jsonEncode(body),
        headers: const {
          'content-type': 'application/json; charset=utf-8',
          'odata-version': '4.0',
        },
      );

  Response _notFound(String msg) =>
      Response.notFound(jsonEncode(_odataError('404', msg)),
          headers: const {'content-type': 'application/json'});
  Response _bad(String msg) => Response.badRequest(
      body: jsonEncode(_odataError('400', msg)),
      headers: const {'content-type': 'application/json'});
  Response _conflict(String msg) => Response(409,
      body: jsonEncode(_odataError('409', msg)),
      headers: const {'content-type': 'application/json'});
  Response _internal(String msg) => Response.internalServerError(
      body: jsonEncode(_odataError('500', msg)),
      headers: const {'content-type': 'application/json'});

  Map<String, dynamic> _odataError(String code, String msg) => {
        'error': {
          'code': code,
          'message': msg,
        }
      };

  String _xml(String s) => s
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}

// ─── Filter parser ──────────────────────────────────────────────────────

abstract class _FilterNode {
  bool? evaluate(Map<String, dynamic> row);
}

class _BinOp implements _FilterNode {
  _BinOp(this.op, this.left, this.right);
  final String op;
  final _FilterNode left;
  final _FilterNode right;

  @override
  bool? evaluate(Map<String, dynamic> row) {
    if (op == 'and') {
      return (left.evaluate(row) ?? false) && (right.evaluate(row) ?? false);
    }
    if (op == 'or') {
      return (left.evaluate(row) ?? false) || (right.evaluate(row) ?? false);
    }
    final l = (left as _Value).value(row);
    final r = (right as _Value).value(row);
    return _compare(op, l, r);
  }

  static bool _compare(String op, dynamic l, dynamic r) {
    final cmp = _compareValues(l, r);
    switch (op) {
      case 'eq':
        return cmp == 0;
      case 'ne':
        return cmp != 0;
      case 'gt':
        return cmp > 0;
      case 'ge':
        return cmp >= 0;
      case 'lt':
        return cmp < 0;
      case 'le':
        return cmp <= 0;
    }
    return false;
  }
}

abstract class _Value implements _FilterNode {
  dynamic value(Map<String, dynamic> row);
  @override
  bool? evaluate(Map<String, dynamic> row) {
    final v = value(row);
    if (v is bool) return v;
    return null;
  }
}

class _Lit extends _Value {
  _Lit(this.v);
  final dynamic v;
  @override
  dynamic value(Map<String, dynamic> row) => v;
}

class _Field extends _Value {
  _Field(this.name);
  final String name;
  @override
  dynamic value(Map<String, dynamic> row) => row[name];
}

class _Func extends _Value {
  _Func(this.name, this.args);
  final String name;
  final List<_Value> args;
  @override
  dynamic value(Map<String, dynamic> row) {
    String? s(int i) => args[i].value(row)?.toString();
    switch (name) {
      case 'contains':
        return (s(0) ?? '').contains(s(1) ?? '');
      case 'startswith':
        return (s(0) ?? '').startsWith(s(1) ?? '');
      case 'endswith':
        return (s(0) ?? '').endsWith(s(1) ?? '');
      case 'tolower':
        return (s(0) ?? '').toLowerCase();
      case 'toupper':
        return (s(0) ?? '').toUpperCase();
      case 'length':
        return (s(0) ?? '').length;
      case 'trim':
        return (s(0) ?? '').trim();
    }
    return null;
  }

  @override
  bool? evaluate(Map<String, dynamic> row) {
    final v = value(row);
    if (v is bool) return v;
    return null;
  }
}

int _compareValues(dynamic a, dynamic b) {
  if (a == null && b == null) return 0;
  if (a == null) return -1;
  if (b == null) return 1;
  if (a is num && b is num) return a.compareTo(b);
  final an = num.tryParse(a.toString());
  final bn = num.tryParse(b.toString());
  if (an != null && bn != null) return an.compareTo(bn);
  return a.toString().compareTo(b.toString());
}

class _FilterParser {
  _FilterParser(this._src);

  final String _src;
  int _pos = 0;

  _FilterNode parse() {
    final node = _parseOr();
    _skipWs();
    if (_pos != _src.length) {
      throw FormatException('Unexpected trailing input at $_pos');
    }
    return node;
  }

  _FilterNode _parseOr() {
    var left = _parseAnd();
    while (true) {
      _skipWs();
      if (_consumeKeyword('or')) {
        final right = _parseAnd();
        left = _BinOp('or', left, right);
      } else {
        return left;
      }
    }
  }

  _FilterNode _parseAnd() {
    var left = _parseCmp();
    while (true) {
      _skipWs();
      if (_consumeKeyword('and')) {
        final right = _parseCmp();
        left = _BinOp('and', left, right);
      } else {
        return left;
      }
    }
  }

  _FilterNode _parseCmp() {
    final left = _parsePrim();
    _skipWs();
    for (final op in const ['eq', 'ne', 'ge', 'le', 'gt', 'lt']) {
      if (_consumeKeyword(op)) {
        final right = _parsePrim();
        if (left is! _Value || right is! _Value) {
          throw FormatException('Operands of "$op" must be values');
        }
        return _BinOp(op, left, right);
      }
    }
    return left;
  }

  _FilterNode _parsePrim() {
    _skipWs();
    if (_pos >= _src.length) throw const FormatException('Unexpected end');
    final c = _src[_pos];
    if (c == '(') {
      _pos++;
      final inner = _parseOr();
      _skipWs();
      if (_pos >= _src.length || _src[_pos] != ')') {
        throw const FormatException('Missing ")"');
      }
      _pos++;
      return inner;
    }
    if (c == "'") return _parseString();

    // OData v4 unquoted datetime / date / guid literals.
    final dateTime = RegExp(
            r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?(Z|[+\-]\d{2}:\d{2})')
        .matchAsPrefix(_src, _pos);
    if (dateTime != null) {
      _pos = dateTime.end;
      return _Lit(dateTime.group(0));
    }
    final dateOnly = RegExp(r'^\d{4}-\d{2}-\d{2}(?![T\d])').matchAsPrefix(_src, _pos);
    if (dateOnly != null) {
      _pos = dateOnly.end;
      return _Lit(dateOnly.group(0));
    }
    final guid = RegExp(
            r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}')
        .matchAsPrefix(_src, _pos);
    if (guid != null) {
      _pos = guid.end;
      return _Lit(guid.group(0));
    }

    if (RegExp(r'[0-9\-]').hasMatch(c)) return _parseNumber();

    final ident = _parseIdent();
    _skipWs();
    if (_pos < _src.length && _src[_pos] == '(') {
      // function call
      _pos++;
      final args = <_Value>[];
      _skipWs();
      if (_pos < _src.length && _src[_pos] != ')') {
        while (true) {
          final v = _parsePrim();
          if (v is! _Value) {
            throw const FormatException('Function arguments must be values');
          }
          args.add(v);
          _skipWs();
          if (_pos < _src.length && _src[_pos] == ',') {
            _pos++;
            continue;
          }
          break;
        }
      }
      _skipWs();
      if (_pos >= _src.length || _src[_pos] != ')') {
        throw FormatException('Missing ")" after function $ident');
      }
      _pos++;
      return _Func(ident, args);
    }
    if (ident == 'true') return _Lit(true);
    if (ident == 'false') return _Lit(false);
    if (ident == 'null') return _Lit(null);
    return _Field(ident);
  }

  _Value _parseString() {
    final buf = StringBuffer();
    _pos++; // opening quote
    while (_pos < _src.length) {
      final c = _src[_pos];
      if (c == "'") {
        if (_pos + 1 < _src.length && _src[_pos + 1] == "'") {
          buf.write("'");
          _pos += 2;
          continue;
        }
        _pos++;
        return _Lit(buf.toString());
      }
      buf.write(c);
      _pos++;
    }
    throw const FormatException('Unterminated string literal');
  }

  _Value _parseNumber() {
    final m = RegExp(r'-?\d+(\.\d+)?').matchAsPrefix(_src, _pos);
    if (m == null) throw const FormatException('Expected number');
    _pos = m.end;
    final txt = m.group(0)!;
    final n = num.parse(txt);
    // OData v4 allows L / M / d / f suffixes on numeric literals — consume.
    if (_pos < _src.length && 'LMdfDF'.contains(_src[_pos])) _pos++;
    return _Lit(n);
  }

  String _parseIdent() {
    final m = RegExp(r'[A-Za-z_][A-Za-z0-9_]*').matchAsPrefix(_src, _pos);
    if (m == null) {
      throw FormatException('Expected identifier at $_pos in "$_src"');
    }
    _pos = m.end;
    return m.group(0)!;
  }

  bool _consumeKeyword(String kw) {
    _skipWs();
    if (_pos + kw.length > _src.length) return false;
    final slice = _src.substring(_pos, _pos + kw.length).toLowerCase();
    if (slice != kw) return false;
    final next = _pos + kw.length < _src.length ? _src[_pos + kw.length] : ' ';
    if (RegExp(r'[A-Za-z0-9_]').hasMatch(next)) return false;
    _pos += kw.length;
    return true;
  }

  void _skipWs() {
    while (_pos < _src.length && _src[_pos].trim().isEmpty) {
      _pos++;
    }
  }
}
