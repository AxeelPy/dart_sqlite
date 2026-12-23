import 'dart:async';
import 'dart:convert';

import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  runApp(const DevToolsExtension(child: BTreeViewer()));
}

/// Must match `_DevTools.getBTreeMethod` in package:dart_sqldb
const _getBTreeMethod = 'ext.dart_sqldb.getBTree';

class BTreeTable {
  BTreeTable({
    required this.name,
    required this.primary,
    required this.columns,
    required this.rows,
  });

  final String name;
  final String? primary;
  final List<String> columns;

  /// Each row holds the BTree key under `key` and the stored map under `value`
  final List<({int key, Map<String, Object?> value})> rows;

  factory BTreeTable.fromJson(String name, Map<String, Object?> json) {
    final rows = [
      for (final row in (json['rows'] as List? ?? []).cast<Map>())
        (
          key: row['key'] as int,
          value: Map<String, Object?>.from(row['value'] as Map),
        ),
    ];

    // Registered fields first, then any extra keys present in the stored rows
    final columns = <String>{
      ...(json['fields'] as List? ?? []).cast<String>(),
      for (final row in rows) ...row.value.keys,
    }.toList();

    return BTreeTable(
      name: name,
      primary: json['primary'] as String?,
      columns: columns,
      rows: rows,
    );
  }
}

class BTreeViewer extends StatefulWidget {
  const BTreeViewer({super.key});

  @override
  State<BTreeViewer> createState() => _BTreeViewerState();
}

class _BTreeViewerState extends State<BTreeViewer> {
  List<BTreeTable> _tables = [];
  String? _selected;
  String? _error;
  bool _loading = false;
  String _search = '';
  Timer? refreshTimer;

  @override
  void initState() {
    super.initState();
    serviceManager.connectedState.addListener(_onConnectionChanged);
    _onConnectionChanged();
    refreshTimer = Timer(
      Duration(seconds: 1), 
      () => _refresh(),
    );
  }

  @override
  void dispose() {
    serviceManager.connectedState.removeListener(_onConnectionChanged);
    refreshTimer?.cancel();
    super.dispose();
  }

  void _onConnectionChanged() {
    if (serviceManager.connectedState.value.connected) _refresh();
  }

  Future<void> _refresh() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await serviceManager.onServiceAvailable;
      final response =
          await serviceManager.callServiceExtensionOnMainIsolate(_getBTreeMethod);
      final tablesJson =
          (response.json?['tables'] as Map? ?? {}).cast<String, Object?>();

      final tables = [
        for (final MapEntry(:key, :value) in tablesJson.entries)
          BTreeTable.fromJson(key, (value as Map).cast<String, Object?>()),
      ]..sort((a, b) => a.name.compareTo(b.name));

      setState(() {
        _tables = tables;
        if (!tables.any((t) => t.name == _selected)) {
          _selected = tables.firstOrNull?.name;
        }
      });
    } catch (e) {
      setState(() {
        _error = 'Could not read the BTree. Make sure the app runs in debug '
            'mode and DB.init() has completed.\n\n$e';
      });
    } finally {
      setState(() => _loading = false);
    }
    
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Toolbar(
            loading: _loading,
            onRefresh: _refresh,
            onSearch: (value) => setState(() => _search = value),
          ),
          const Divider(height: 1),
          Expanded(child: _buildBody(context)),
        ],
      ),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: SelectableText(_error!, textAlign: TextAlign.center),
        ),
      );
    }
    if (_tables.isEmpty) {
      return Center(
        child: Text(_loading ? 'Loading…' : 'The BTree contains no tables.'),
      );
    }

    final table = _tables.firstWhere((t) => t.name == _selected);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          width: 220,
          child: ListView(
            children: [
              for (final t in _tables)
                ListTile(
                  dense: true,
                  selected: t.name == _selected,
                  title: Text(t.name),
                  trailing: Text('${t.rows.length}'),
                  onTap: () => setState(() => _selected = t.name),
                ),
            ],
          ),
        ),
        const VerticalDivider(width: 1),
        Expanded(child: _TableView(table: table, search: _search)),
      ],
    );
  }
}

class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.loading,
    required this.onRefresh,
    required this.onSearch,
  });

  final bool loading;
  final VoidCallback onRefresh;
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: loading ? null : onRefresh,
            icon: const Icon(Icons.refresh),
          ),
          const SizedBox(width: 8),
          SizedBox(
            width: 280,
            child: TextField(
              decoration: const InputDecoration(
                isDense: true,
                prefixIcon: Icon(Icons.search, size: 18),
                hintText: 'Filter rows',
              ),
              onChanged: onSearch,
            ),
          ),
          const Spacer(),
          if (loading)
            const SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
        ],
      ),
    );
  }
}

class _TableView extends StatelessWidget {
  const _TableView({required this.table, required this.search});

  final BTreeTable table;
  final String search;

  static String _format(Object? value) => switch (value) {
        null => 'NULL',
        Map() || List() => jsonEncode(value),
        _ => value.toString(),
      };

  @override
  Widget build(BuildContext context) {
    final query = search.trim().toLowerCase();
    final rows = query.isEmpty
        ? table.rows
        : table.rows.where((row) {
            if ('${row.key}'.contains(query)) return true;
            return row.value.values
                .any((v) => _format(v).toLowerCase().contains(query));
          }).toList();

    if (rows.isEmpty) {
      return Center(
        child: Text(table.rows.isEmpty
            ? '${table.name} has no entries in the BTree.'
            : 'No rows match the filter.'),
      );
    }

    final mono = Theme.of(context)
        .textTheme
        .bodySmall
        ?.copyWith(fontFamily: 'monospace');

    return LayoutBuilder(
      builder: (context, constraints) {
        return SizedBox(
          width: constraints.maxWidth,
          height: constraints.maxHeight,
          child: SingleChildScrollView(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 32,
                dataRowMinHeight: 24,
                dataRowMaxHeight: 32,
                columnSpacing: 40,
                columns: [
                  const DataColumn(
                    label: Text('BTree key',
                        style: TextStyle(fontStyle: FontStyle.italic)),
                    numeric: true,
                  ),
                  for (final column in table.columns)
                    DataColumn(
                      label: Row(
                        children: [
                          if (column == table.primary)
                            const Padding(
                              padding: EdgeInsets.only(right: 4),
                              child: Icon(Icons.key, size: 14),
                            ),
                          Text(column),
                        ],
                      ),
                    ),
                ],
                rows: [
                  for (final row in rows)
                    DataRow(
                      cells: [
                        DataCell(Text('${row.key}', style: mono)),
                        for (final column in table.columns)
                          DataCell(
                            SelectableText(
                              row.value.containsKey(column)
                                  ? _format(row.value[column])
                                  : '—',
                              style: mono,
                              maxLines: 1,
                            ),
                          ),
                      ],
                    ),
                ],
              ),
            ),
          ),
        );
      }
    );
  }
}
