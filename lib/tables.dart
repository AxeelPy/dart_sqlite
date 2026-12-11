part of 'dart_sqldb.dart';

void registerTable(DBTable table) {
  Tables._values.add(table);
}

void registerTables(List<DBTable> tables) {
    Tables._values.addAll(tables);
    
  }

/// Here you register your [DBTable] objects before calling [DB.init]
sealed class Tables {
  
  @Deprecated("Use `registerTable` method directly")
  static void registerTable(DBTable table) {
    _values.add(table);
  }

  @Deprecated("Use `registerTables` method directly")
  static void registerTables(List<DBTable> tables) {
    for (final table in tables) {
      _values.add(table);
    }
  }

  static DBTable? get(String tableName) {
    return _values.where((elem) => elem.tableName == tableName).firstOrNull;
  }

  static final List<DBTable> _values = [];
  static List<DBTable> get values => List.unmodifiable(_values);
}