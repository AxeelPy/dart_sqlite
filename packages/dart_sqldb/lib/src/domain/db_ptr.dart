part of '../../dart_sqldb.dart';

class DBPtr<T> {
  final String onDelete = "CASCADE";
  final String onUpdate = "CASCADE";

  /// Keyword after REFERENCES when creating Foreign Key
  ///
  /// e.g. `Bovines(caravana)` or `Ubicaciones(id)`
  String get reference => "${table.tableName}(${attribute.name})";

  final DBTable table;
  final DBTableField<T> attribute;

  /// Queries from [table] the selected [attribute] that matches [key].\s
  /// Since this field represents a foreign key, there will be either 1 or 0 results.
  Future<Map<String, Object?>?> resolveRawPointer(dynamic key) async {
    // Pointer to the primary key: the BTree is keyed by it, so look the row
    // up directly instead of scanning the whole table with a filter.
    // Same source as the scan below, which also reads from the BTree
    // when the table has a primary key.
    final primary = table.primary;
    if (primary != null && primary.name == attribute.name) {
      final id = key is int ? key : int.tryParse(key.toString());
      if (id != null) {
        final item = BTree.getById(table, id);
        if (item != null) return item;
      }
    }

    final results = await table.rawQuery(
      "SELECT * FROM ${table.tableName} WHERE ${attribute.name} = ?", [key]
    );
    return results.firstOrNull;
  }

  /// This does following in the table: `REFERENCES [reference]`\
  /// e.g.: `REFERENCES Bovinos(id)`
  const DBPtr(this.table, this.attribute);
}
