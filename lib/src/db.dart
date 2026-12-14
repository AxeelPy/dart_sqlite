part of '../dart_sqldb.dart';

enum CRUD {
  create,
  read,
  update,
  delete
}

enum FieldAttrs<T> {
  string,
  double,
  integer,
  primary,
  boolean,
  datetime,
  enumerator,
  /// Input for this type should be [Map] and the model 
  /// needs the [fromJson] method, as well as encode it before sending it
  object,
  list,
  map,
  unique,
  /// Will not have direct value of foreign_key, 
  /// instead it'll get the value from the table
  foreignKey,
  notNull;

  static List<FieldAttrs> get dataTypes => [
    string, double, integer, boolean, datetime, object, map, list, enumerator
  ];

  T parseField(T data) {
    return data;
  }

  String toSqlStatement(String fieldName, {String? references}) {

    // The enum may not evaluate to something meaningful in this switch statement,
    // But it will matter afterwards, check [DBTableField]
    switch (this) {
      case FieldAttrs.string:
      case FieldAttrs.datetime:
      case FieldAttrs.object:
      case FieldAttrs.map:
      case FieldAttrs.list:
        return "TEXT";
      case FieldAttrs.double:
        return "REAL";
      case FieldAttrs.integer:
      case FieldAttrs.foreignKey:
      case FieldAttrs.enumerator:
        return "INTEGER";
      case FieldAttrs.primary:
        return "PRIMARY KEY";
      case FieldAttrs.notNull:
        return "NOT NULL";
      case FieldAttrs.boolean:
        return "INTEGER CHECK($fieldName in (0, 1))";
      case FieldAttrs.unique:
        return "UNIQUE";
    }
  }

  static bool validateTypes(List<FieldAttrs> types) {
    for (final iType in dataTypes) {
      if (types.contains(iType)) {
        return false;
      }
    }
    return true;
  }
}

sealed class DB {
  static Database get database => _database;

  static late Database _database;

  static void _validateField(DBTable table, DBTableField field) {

    final fieldName = "Field ${field.name} in table ${table.tableName}";

    final conditions = [
      (!field.isForeignKey || field.name.startsWith("id"), "$fieldName is a foreign key but doesn't start with 'id'. Please rename the field using this convention."),
      (!field.isForeignKey || field.ptr != null, "$fieldName is foreign key but is missing a 'ptr' attribute."),
      (field.isForeignKey || field.types.any((e) => FieldAttrs.dataTypes.contains(e)), "$fieldName is missing a type attribute. You can add to types any type in 'FieldAttrs.dataTypes' to solve this."),
      (!field.isForeignKey || !field.types.any((e) => FieldAttrs.dataTypes.contains(e)), "$fieldName is a foreign key and contains a datatype. This is unnecessary since its inferred."),
      (!field.isForeignKey || (field.ptr?.attribute.types.any((e) => e == .unique || e == .primary) ?? false), "$fieldName is a foreign key but pointer field isn't unique. Try to make the field ${field.ptr?.attribute.name} in table ${field.ptr?.table.tableName} either unique or use a primary field."),
      (field.isForeignKey || field._genericType == dynamic, "$fieldName has incorrectly placed generic parameters. A foreign field needs a generic parameter that is the model it's parsing, but a normal field should not have a type parameter, it can mess with encoding/decoding.")
    ];

    for (final (cond, errorMsg) in conditions) {
      if (!cond) {
        throw DBInvalidFieldException(errorMsg);
      }
    }

  }

  /// Should be called when creating app, after registering tables
  static Future<void> init([String dbName = "my_database.db"]) async {

    String dbPath;
    if (kIsWeb) {
      dbPath = dbName;
      databaseFactory = databaseFactoryFfiWeb;
    } else if (Platform.isWindows || Platform.isMacOS || Platform.isLinux) {
      dbPath = dbName;
      databaseFactory = databaseFactoryFfi;
    } else {
      dbPath = "${await getDatabasesPath()}/$dbName";
    }

    logger.d("Opening database at path $dbPath || ${await getDatabasesPath()}/$dbName");

    _database = await openDatabase(
      dbPath,

      onCreate: (db, version) async {
        if (kDebugMode) {
          print("Creating DB on version $version, path: $dbPath");
        }

        for (DBTable table in Tables.values) {
          String exec = "CREATE TABLE IF NOT EXISTS ${table.tableName}(";
          String fields = "";
          String foreignKeys = "";

          for (DBTableField field in table.fields) {
            _validateField(table, field);

            exec += "${field.getSqlField()},";
            if (field.isForeignKey) {
              foreignKeys += "${field.getForeignKey()!},";
            }
          }
          exec += fields + foreignKeys;

          // Remove trailing comma and add ending parenthesis
          exec = "${exec.substring(0, exec.length - 1)})";
          // logger.d("sql creation command: $exec");

          await db.execute(exec);

          if (table.useIndex) {
            
            assert(table.primary != null);

            await db.execute("CREATE INDEX IF NOT EXISTS idx_${table.tableName} ON ${table.tableName} (${table.primary!.name})");

          }
        }
      },

      onConfigure: (db) async {
        await db.execute("PRAGMA foreign_keys = ON");
      },
      version: 1,
    );

    BForeignTree.populateTables();
    BTree.populateTables();
    await BTree.populateEntries();
  }

  static Future<void> delete() async {
    logger.d("Deleting db at path ${_database.path}");
    await deleteDatabase(_database.path);
    BForeignTree.wipe();
  }

  static Future<void> reset() async {
    await delete();
    await init();
  }
}
