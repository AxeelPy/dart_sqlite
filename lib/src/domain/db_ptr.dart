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

  /// This does following in the table: `REFERENCES [reference]`\
  /// e.g.: `REFERENCES Bovinos(id)`
  const DBPtr(this.table, this.attribute);
}
