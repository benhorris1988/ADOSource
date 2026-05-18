import 'dart:convert';
import 'dart:io';

import 'models.dart';
import 'seed.dart';

/// In-memory store with optional JSON persistence. Single-process — protected
/// by Dart's single-isolate semantics, no extra locking needed.
class GatewayStore {
  GatewayStore({this.persistencePath});

  final String? persistencePath;
  final List<Organization> organizations = <Organization>[];

  Future<void> load() async {
    if (persistencePath != null) {
      final file = File(persistencePath!);
      if (await file.exists()) {
        final raw = await file.readAsString();
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final list =
            (decoded['organizations'] as List).cast<Map<String, dynamic>>();
        organizations
          ..clear()
          ..addAll(list.map(Organization.fromJson));
        return;
      }
    }
    organizations
      ..clear()
      ..addAll(buildSeed());
    await save();
  }

  Future<void> save() async {
    if (persistencePath == null) return;
    final file = File(persistencePath!);
    await file.parent.create(recursive: true);
    await file.writeAsString(
      const JsonEncoder.withIndent('  ').convert(<String, dynamic>{
        'organizations': organizations.map((o) => o.toJson()).toList(),
      }),
    );
  }

  Future<void> reset() async {
    organizations
      ..clear()
      ..addAll(buildSeed());
    await save();
  }

  Organization? orgByName(String name) {
    for (final o in organizations) {
      if (o.name == name) return o;
    }
    return null;
  }
}
