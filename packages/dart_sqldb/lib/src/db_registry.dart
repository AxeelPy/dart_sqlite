part of '../dart_sqldb.dart';

sealed class DBRegistry {
  DBRegistry._();

  static final _registry = [];
  static final StreamController<DBRgyEntry> _registryStream = StreamController<DBRgyEntry>();

  static List get registry => List.unmodifiable(_registry);
  static Stream<DBRgyEntry> get stream => _registryStream.stream;

  static void add(CRUD type, DBTable table, String? sql) {
    final elem = DBRgyEntry(DateTime.now(), type, table, sql);
    _registry.add(elem);
    _registryStream.add(elem);
  }

  /// Write down current registry
  static Future<void> save() async {
    final tempDir = await getTemporaryDirectory();
    final path = "${tempDir.path}/db_registry.txt";
    final file = File(path);
    logger.d("Stored Database Registry at $path");

    final f = file.openWrite();
    for (DBRgyEntry entry in _registry) {
      f.writeln(entry.format());
    }
    await f.close();
  }
}