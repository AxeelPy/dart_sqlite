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
    string, double, integer, boolean, datetime, object, map, list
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

  static String? _validateField(DBTableField field) {
    // if (field.isForeignKey && field.name.substring(field.name.length - 4, field.name.length) != "_ptr") return "a foreign key field needs to end with _ptr";
    if (field.isForeignKey && field.name.substring(0, 2) != "id") return "a foreign key field needs to start with id, since we reference an id (for freezed fromJson compat)";

    if (field.isForeignKey && field.ptr == null) return "If field is a foreign key, you have to specify a pointer";
    
    return null;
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
          String exec = "CREATE TABLE ${table.tableName}(";
          String fields = "";
          String foreignKeys = "";

          for (DBTableField field in table.fields) {
            
            if (field.abstract) continue;

            if (field.isForeignKey && !table.fields.any((elem) => elem.name == field.foreignFieldName)) {
              table.fields.add(
                DBTableField(field.foreignFieldName!, types: [FieldAttrs.object], abstract: true)
              );
            }

            _validateField(field);

            exec += "${field.getSqlField()},";
            if (field.ptr != null) {
              foreignKeys += "${field.getForeignKey()!},";
            }
          }
          exec += fields + foreignKeys;

          // Remove trailing comma and add ending parenthesis
          exec = "${exec.substring(0, exec.length - 1)})";
          logger.d("sql creation command: $exec");

          try {
            await db.execute(exec);
          } on DatabaseException catch (e) {
            continue;
          }
        }
      },

      onConfigure: (db) async {
        await db.execute("PRAGMA foreign_keys = ON");
      },
      version: 1,
    );
  }

  static Future<void> delete() async {
    logger.d("Deleting db at path ${_database.path}");
    await deleteDatabase(_database.path);
  }

  static Future<void> reset() async {
    await delete();
    await init();
  }
}
