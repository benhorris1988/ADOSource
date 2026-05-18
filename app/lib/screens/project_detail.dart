import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../api.dart';
import '../models.dart';
import '../state.dart';
import '../widgets/error_banner.dart';
import 'rows.dart';

/// Per-project page: the project-scoped entity sets (WorkItems,
/// WorkItemRevisions, PipelineRuns, …). Entity types are shared at the org
/// level, so we only expose the sets here.
class ProjectDetailScreen extends StatefulWidget {
  const ProjectDetailScreen({
    super.key,
    required this.org,
    required this.projectName,
  });

  final String org;
  final String projectName;

  @override
  State<ProjectDetailScreen> createState() => _ProjectDetailScreenState();
}

class _ProjectDetailScreenState extends State<ProjectDetailScreen> {
  late Future<_ProjectBundle> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_ProjectBundle> _load() async {
    final api = context.read<AppState>().api;
    final sets = api.listProjectEntitySets(widget.org, widget.projectName);
    final types = api.listEntityTypes(widget.org);
    return _ProjectBundle(await sets, await types);
  }

  void _refresh() {
    setState(() => _future = _load());
  }

  Future<void> _add(List<EntityType> types) async {
    if (types.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        content:
            Text('Create an Entity Type at the org level first.'),
      ));
      return;
    }
    final res = await showDialog<_NewSet>(
      context: context,
      builder: (_) => _NewSetDialog(types: types),
    );
    if (res == null) return;
    try {
      await context.read<AppState>().api.createProjectEntitySet(
            widget.org,
            widget.projectName,
            name: res.name,
            entityTypeName: res.typeName,
          );
      _refresh();
    } on GatewayException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _delete(EntitySetSummary s) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Delete ${s.name}?'),
        content: const Text('All rows in this Entity Set will be removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton.tonal(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: Theme.of(ctx).colorScheme.errorContainer),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await context.read<AppState>().api.deleteProjectEntitySet(
            widget.org,
            widget.projectName,
            s.name,
          );
      _refresh();
    } on GatewayException catch (e) {
      _toast(e.message);
    }
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.projectName),
            Text('${widget.org} · project',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontWeight: FontWeight.w400)),
          ],
        ),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: FutureBuilder<_ProjectBundle>(
        future: _future,
        builder: (_, snap) {
          if (!snap.hasData) return const SizedBox.shrink();
          return FloatingActionButton.extended(
            onPressed: () => _add(snap.data!.types),
            icon: const Icon(Icons.add),
            label: const Text('New Entity Set'),
          );
        },
      ),
      body: FutureBuilder<_ProjectBundle>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return ListView(padding: const EdgeInsets.all(16), children: [
              ErrorBanner(message: snap.error.toString()),
            ]);
          }
          final bundle = snap.data!;
          if (bundle.sets.isEmpty) {
            return const Center(child: Text('No project-scoped Entity Sets yet.'));
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
            itemCount: bundle.sets.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (_, i) {
              final s = bundle.sets[i];
              return Card(
                child: ListTile(
                  leading: const CircleAvatar(
                      child: Icon(Icons.table_rows_outlined)),
                  title: Text(s.name,
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text('${s.entityTypeName} · ${s.rowCount} rows'),
                  trailing: PopupMenuButton<String>(
                    onSelected: (v) {
                      if (v == 'delete') _delete(s);
                    },
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'delete', child: Text('Delete')),
                    ],
                  ),
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => RowsScreen(
                        org: widget.org,
                        project: widget.projectName,
                        entitySetName: s.name,
                        entityType: bundle.types.firstWhere(
                            (t) => t.name == s.entityTypeName,
                            orElse: () => EntityType(
                                name: s.entityTypeName,
                                keys: const [],
                                properties: const [])),
                      ),
                    ));
                    _refresh();
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _ProjectBundle {
  _ProjectBundle(this.sets, this.types);
  final List<EntitySetSummary> sets;
  final List<EntityType> types;
}

class _NewSet {
  _NewSet(this.name, this.typeName);
  final String name;
  final String typeName;
}

class _NewSetDialog extends StatefulWidget {
  const _NewSetDialog({required this.types});
  final List<EntityType> types;

  @override
  State<_NewSetDialog> createState() => _NewSetDialogState();
}

class _NewSetDialogState extends State<_NewSetDialog> {
  final _name = TextEditingController();
  String? _type;

  @override
  void initState() {
    super.initState();
    _type = widget.types.isNotEmpty ? widget.types.first.name : null;
  }

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('New Entity Set'),
      content: SizedBox(
        width: 420,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _name,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'EntitySet name',
                hintText: 'WorkItems',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _type,
              decoration: const InputDecoration(
                labelText: 'Entity Type',
                border: OutlineInputBorder(),
              ),
              items: [
                for (final t in widget.types)
                  DropdownMenuItem(value: t.name, child: Text(t.name)),
              ],
              onChanged: (v) => setState(() => _type = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
          onPressed: () {
            final n = _name.text.trim();
            if (n.isEmpty || _type == null) return;
            Navigator.pop(context, _NewSet(n, _type!));
          },
          child: const Text('Create'),
        ),
      ],
    );
  }
}
