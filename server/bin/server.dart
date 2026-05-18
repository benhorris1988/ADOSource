import 'dart:io';

import 'package:args/args.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as shelf_io;
import 'package:shelf_router/shelf_router.dart';

import 'package:ado_gateway_server/admin.dart';
import 'package:ado_gateway_server/odata.dart';
import 'package:ado_gateway_server/store.dart';

Future<void> main(List<String> args) async {
  final parser = ArgParser()
    ..addOption('host', defaultsTo: '0.0.0.0')
    ..addOption('port', defaultsTo: '8080')
    ..addOption('data',
        defaultsTo: 'data/runtime.json',
        help: 'Path used to persist the configured gateway state.');
  final opts = parser.parse(args);

  final store = GatewayStore(persistencePath: opts['data'] as String);
  await store.load();

  final odata = ODataHandler(store);
  final admin = AdminHandler(store);

  // The OData surface lives at /<org>/_odata/... and /<org>/<project>/_odata/...
  // — there's no static prefix to mount, so the OData handler is the
  // fallback when none of the static routes match. Cascade tries the
  // static router first and falls through to the OData handler on 404.
  final staticRouter = Router()
    ..get(
        '/',
        (Request _) => Response.ok(_landing,
            headers: const {'content-type': 'text/html; charset=utf-8'}))
    ..get('/healthz', (Request _) => Response.ok('ok'))
    ..get('/admin',
        (Request _) => Response.movedPermanently('/admin/organizations'))
    ..mount('/admin/', admin.router.call);

  final cascade = Cascade()
      .add(staticRouter.call)
      .add(odata.handler)
      .handler;

  final pipeline = const Pipeline()
      .addMiddleware(_logRequests)
      .addMiddleware(_acceptAnyAuth)
      .addMiddleware(_cors)
      .addHandler(cascade);

  final port = int.parse(opts['port'] as String);
  final host = opts['host'] as String;
  final server = await shelf_io.serve(pipeline, host, port);
  stdout.writeln(
      'Azure DevOps Analytics gateway mock listening on http://$host:${server.port}');
  stdout.writeln(
      '  OData org   : http://$host:${server.port}/<org>/_odata/v4.0-preview/');
  stdout.writeln(
      '  OData project: http://$host:${server.port}/<org>/<project>/_odata/v4.0-preview/');
  stdout
      .writeln('  Admin API   : http://$host:${server.port}/admin/organizations');
}

Middleware get _cors => (inner) => (req) async {
      if (req.method == 'OPTIONS') {
        return Response.ok('', headers: _corsHeaders);
      }
      final res = await inner(req);
      return res.change(headers: {...res.headers, ..._corsHeaders});
    };

const _corsHeaders = {
  'access-control-allow-origin': '*',
  'access-control-allow-methods': 'GET,POST,PUT,PATCH,DELETE,OPTIONS',
  'access-control-allow-headers':
      'content-type,authorization,accept,odata-version,odata-maxversion,prefer,x-requested-with',
  'access-control-expose-headers':
      'odata-version,content-length,content-type',
};

/// Accept (and ignore) any `Authorization` header so integration platforms
/// configured for PAT / Bearer / OAuth connect cleanly. The scheme is logged
/// so the mock matches Azure DevOps' "any token works in the mock" stance.
Middleware get _acceptAnyAuth => (inner) => (req) async {
      final auth = req.headers['authorization'];
      if (auth != null && auth.isNotEmpty) {
        final scheme = auth.split(' ').first;
        stdout.writeln('  auth: presented scheme=$scheme (accepted)');
      }
      return await inner(req);
    };

Middleware get _logRequests => (inner) => (req) async {
      final sw = Stopwatch()..start();
      final res = await inner(req);
      sw.stop();
      stdout.writeln(
          '${req.method.padRight(6)} ${res.statusCode} ${sw.elapsedMilliseconds}ms  /${req.url}');
      return res;
    };

const _landing = '''
<!doctype html>
<html><head><meta charset="utf-8"><title>Azure DevOps Analytics Gateway (mock)</title>
<style>
  body { font: 14px/1.5 system-ui, sans-serif; max-width: 720px; margin: 40px auto; color: #1d1d1f; }
  code { background: #f4f4f5; padding: 2px 6px; border-radius: 4px; }
  pre  { background: #0f172a; color: #f1f5f9; padding: 12px 16px; border-radius: 6px; overflow:auto; }
</style></head><body>
<h1>Azure DevOps Analytics Gateway (mock)</h1>
<p>OData v4.0-preview surface, configurable through the Flutter admin app or
the <code>/admin/*</code> JSON API. Any <code>Authorization</code> header is
accepted, so Power BI &amp; co. can connect with any dummy PAT.</p>
<ul>
  <li><a href="/fabrikam/_odata/v4.0-preview/">/fabrikam/_odata/v4.0-preview/</a> &mdash; org service document</li>
  <li><a href="/fabrikam/_odata/v4.0-preview/\$metadata">/fabrikam/_odata/v4.0-preview/\$metadata</a> &mdash; EDMX 4.0</li>
  <li><a href="/fabrikam/Phoenix/_odata/v4.0-preview/">/fabrikam/Phoenix/_odata/v4.0-preview/</a> &mdash; project service document</li>
  <li><a href="/fabrikam/Phoenix/_odata/v4.0-preview/WorkItems?\$count=true&\$top=5">WorkItems?\$count=true&\$top=5</a></li>
  <li><a href="/admin/organizations">/admin/organizations</a> &mdash; admin API</li>
</ul>
<pre>curl 'http://localhost:8080/fabrikam/Phoenix/_odata/v4.0-preview/WorkItems?\$filter=State%20eq%20%27Active%27%20and%20WorkItemType%20eq%20%27User%20Story%27&\$expand=Iteration,Area'</pre>
</body></html>
''';
