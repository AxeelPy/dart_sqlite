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
    final results = await table._queryWithRawResult(
      where: [
        attribute.equalTo(key)
      ]
    );
    return results.firstOrNull;
  }

  /// This does following in the table: `REFERENCES [reference]`\
  /// e.g.: `REFERENCES Bovinos(id)`
  const DBPtr(this.table, this.attribute);
}
