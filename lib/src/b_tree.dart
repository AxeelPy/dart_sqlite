part of '../dart_sqldb.dart';

class TreeEntry {
  final List<List<String>> refs;

  const TreeEntry(this.refs);

  void addRef(List<String> ref) {
    assert(ref.length == 3, "BTree reference has to have length of 3, table, field and field value respectively");

    refs.add(ref);
  }

  void removeRef(List<String> ref) {
    assert(ref.length == 3, "BTree reference has to have length of 3, table, field and field value respectively");

    if (!refs.remove(ref)) throw Exception("Pointer $ref was not found");
  }
}

/// Parallel database in memory for quicker SELECT queries
sealed class BTree {

  ///```json
  /// {
  ///   "[table name]": {
  ///     "[foreign field]": {
  ///       "[entry primary key]": <TreeEntry>{
  ///         "refs": [
  ///           ["[table 1]", "[field 1]", "[entry id 1]"],
  ///           ["[table 2]", "[field 2]", "[entry id 2]"],
  ///         ]
  ///       }
  ///     }
  ///   }
  /// }
  /// ```
  static Map<String, Map<String, Map<String, TreeEntry>>> tree = {};

  /// Populates tables from [Tables.values]
  static void populateTables() {
    for (final table in Tables.values) {
      tree[table.tableName] = {
        for (final field in table.fields)
        if (field.isForeignKey)
        field.name: {}
      };
    }
  }

  static Future<void> populateEntries() async {
    // Querying everything once is enough to autoadd entries
    // to BTree since [_decodeQuery] adds the pointers
    for (final table in Tables.values) {
      await table.query();
    }
  }

  static void addEntry(List<String> path, [List<String> ref = const []]) {
    assert(path.length == 3);

    final entry = getField(path)[path.last];
    if (entry != null) {
      if (!entry.refs.contains(path)) {
        entry.refs.add(path);
      }
    } else {
      getField(path)[path.last] = TreeEntry([ref]);
    }
  }

  static bool exists(DBTable table, DBTableField field, String entry) {
    if (tree.containsKey(table.tableName)) {
      if (tree[table.tableName]!.containsKey(field.name)) { 
        return tree[table.tableName]![field.name]!.containsKey(entry);
      }
    }
    return false;
  }

  /// Delete all BTree entries
  static void wipe() {
    tree.clear();
  }


  static Map<String, TreeEntry> getField(List<String> path) {
    return tree[path.first]![path[1]]!;
  }

  static TreeEntry getEntry(List<String> path) {
    return tree[path.first]![path[1]]![path[2]]!;
  }


}