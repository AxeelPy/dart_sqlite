part of '../../dart_sqldb.dart';

abstract class DBTable<T> {
  /// How much time the DB has been doing operations, in ms
  static double timeRunning = 0;
  static int queries = 0;

  String get tableName;
  
  /// All fields of the table in a variable
  /// 
  /// The fields that you add here will be added to the Database, otherwise they'll be ignored
  List<DBTableField> get fields;

  /// Field of table that has a [FieldAttrs.primary] type
  DBTableField? get primary =>
    fields.firstWhere((e) => e.types.contains(FieldAttrs.primary));
  

  DBTableField? getFieldByName(String fieldName) => 
    fields.where((elem) => elem.name == fieldName).firstOrNull 
    ?? fields.where((elem) => elem.foreignFieldName == fieldName).firstOrNull;

  /// Used internally to parse query results directly when calling .query
  /// 
  /// Can be simply `fromJson` factory constructor of model
  FutureOr<T> Function(Map<String, Object?> json) get modelFromJson ;

  const DBTable();

  Future<List<Map<String, Object?>>> Function(String table, {
    bool? distinct, 
    int? limit, 
    String? where, 
    List<Object?>? whereArgs
  }) get _query => DB.database.query;

  /// This method takes a raw result from a query to this specific [DBTable] and parses the results to the given objects
  /// 
  /// It also resolves any relations (foreign keys), these are NOT loaded lazily
  Future<List<T>> _modelsFromQueryResult(List<Map<String, Object?>> entries) async {

    Future<void> resolveForeignField(DBTableField field, Object? ptrValue, Map<String, dynamic> activeMapReference) async {
        
        if (!field.isForeignKey) return;

        assert(field.ptr != null, "DBTableField.ptr cannot be null if field is a foreign_key");
        final ptrResult = await field.ptr!.table._queryWithRawResult(
          where: [
            field.ptr!.attribute.equalTo(ptrValue)
          ]
        );

        final ptrResultValue = ptrResult.isEmpty ? null : ptrResult.first;

        final ptrDecodedEntry = ptrResult.isEmpty ? null : field.ptr!.table._decodeQuery(ptrResult.first);
        activeMapReference.addAll({field.foreignFieldName!: ptrDecodedEntry});

        if (ptrResultValue != null) {
          for (final field in field.ptr!.table.fields) {
            Object? value = ptrResultValue[field.name];

            await resolveForeignField(field, value, ptrDecodedEntry!);
          }
        }        
    }

    final List<T> results = [];
    
    for (Map<String, Object?> entry in entries) {
      entry = _decodeQuery(entry);

      final Map<String, dynamic> t = {};

      for (final field in fields) {

        Object? value = entry[field.name];
        await resolveForeignField(field, value, t);
        
        t.addAll({field.name: value});
      }
      results.add(await modelFromJson(t));
    }
    return results;
  }

  /// Concatenate SQL filters
  String? _parseFilters(List<Filter>? where) {
    var val = where?.map((a) => a.sql).reduce((a, b) => "($a) AND ($b)");
    val = val?.replaceAll("AND ()", ""); // Can happen if expression returned is empty
    return val?.isEmpty ?? true ? null : val;
  }

  Future<List<T>> query({
    bool? distinct, 
    int? limit, 
    List<Filter>? where,
  }) async {
    final sql = _parseFilters(where);
    final q = await _query(tableName, where: sql, distinct: distinct, limit: limit);
    final result = await _modelsFromQueryResult(q);
    await _hook(sql, CRUD.read, result);
    return result;
  }

  Future<List<Map<String, Object?>>> _queryWithRawResult({
    bool? distinct, 
    int? limit, 
    List<Filter>? where,
  }) async {
    final whereParams = where?.map((a) => a.sql).reduce((a, b) => "($a) AND ($b)");
    final q = await _query(tableName, where: whereParams, distinct: distinct, limit: limit);
    return q;
  }

  /// Not bound to table, so you also have to `select * from table`
  Future<List<dynamic>> rawQuery(
    String sql, [
    List<Object?>? arguments,
  ]) async {
    final result = await DB.database.rawQuery(sql, arguments);
    // await _hook(sql, CRUD.read);
    return result;
  }

  Future<int> insert(
    Map<String, Object?> values, {
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
    bool existOk = true,
  }) async {

    // Remove any unrelated keys
    for (final key in Map.from(values).keys) {
      if (!fields.any((field) => field.isForeignKey ? field.foreignFieldName == key : field.name == key)) {
        // logger.w("Key $key is being removed from insert");
        values.remove(key);
      }
    }

    await _addPtrs(this, values, existOk: existOk);
    final insertValues = _encodeInserts(values);

    final value = await _invokeMethod(
      DB.database.insert, 
      [tableName, insertValues], 
      positionalArgs: {#nullColumnHack: nullColumnHack, #conflictAlgorithm: conflictAlgorithm},
      safe: existOk
    );
    final ab = await _modelsFromQueryResult([insertValues]);
    // final b = await _modelsFromQueryResult([a]);
    await _hook(values.toString(), CRUD.create, ab);
    return value ?? -1;
  }

  Future<void> bulkInsert(
    Iterable<Map<String, Object?>> values, {
    FutureOr<bool> Function(T)? whereFunc,
    String? nullColumnHack,
    ConflictAlgorithm? conflictAlgorithm,
    bool autoAddPointers = true,
    bool existOk = true,
  }
  ) async {

    final List<Map<String, Object?>> inserts = [];
    final batch = DB.database.batch();

    for (final value in values) {

      if (whereFunc != null) {
        final model = await modelFromJson(value);
        if (!await whereFunc(model)) continue;
      }

      if (autoAddPointers) {
        await _addPtrs(this, value, existOk: existOk);
      }
      
      // Remove any unrelated keys
      for (final key in Map.from(value).keys) {
        if (!fields.any((field) => field.isForeignKey ? field.foreignFieldName == key : field.name == key)) {
          // logger.w("Key $key is being removed from insert");
          value.remove(key);
        }
      }

      final insertValues = _encodeInserts(value);
      inserts.add(insertValues);
      batch.insert(tableName, insertValues, conflictAlgorithm: conflictAlgorithm, nullColumnHack: nullColumnHack);
    }

    await batch.commit(noResult: true, continueOnError: existOk);

    final ab = await _modelsFromQueryResult(inserts);
    // final b = await _modelsFromQueryResult([a]);
    await _hook(values.toString(), CRUD.create, ab);
  }

  /// Adds missing ptr references to avoid FOREIGN KEY CONSTRAINT errors
  Future<void> _addPtrs(DBTable table, Map<String, Object?> valuesObj, {bool existOk = true}) async {
    final Map<String, Object?> values = Map.from(valuesObj);
    for (final key in Map.from(values).keys) {

      final field = table.getFieldByName(key);

      if (field == null) continue;

      if (!field.isForeignKey) continue;
      if (values[key] == null || values[key] is int) continue;

      // final newKey = "${field.name.substring(0, 1)}${field.name.substring(1)}";
        
      final encoder = field.encoder;
      final dynamic newVal;
      final Map<String, Object?> valueMap;
      if (encoder != null) {
        valueMap = jsonDecode(encoder([values[key]]).toString());
        newVal = valueMap[field.ptr!.attribute.name];
      } else {
        if (values[key] is Map) {
          valueMap = (values[key]! as dynamic);
          newVal = valueMap[field.ptr!.attribute.name];
        } else {
          valueMap = (values[key]! as dynamic).toJson();
          newVal = valueMap[field.ptr!.attribute.name];
        }
      }

      final ptrExists = await field.ptr!.table.exists([
        field.ptr!.attribute.equalTo(newVal)
      ], field.ptr!.attribute);

      if (!ptrExists) {
        try {
          await field.ptr!.table.insert(
            valueMap
          );
          await _addPtrs(field.ptr!.table, valueMap); // fors nested references
        } on DatabaseException catch (e) {
          if (e.isUniqueConstraintError() && existOk) return;
          rethrow;
          // logger.e("[SQLDB] Caught exception trying to add ptr references: $e");
        }
      }

    }
  }

  Map<String, Object?> _encodeInserts(Map<String, Object?> valuesObj) {
    final Map<String, Object?> values = Map.from(valuesObj);
    for (final key in Map.from(values).keys) {

      final field = getFieldByName(key);

      if (field == null) continue;

      if (field.isForeignKey && values[key] == null) {
        // final newKey = "${field.name.substring(0, 1)}${field.name.substring(1)}";
        // values.addAll({newKey: null});
        values.remove(key);
        continue;
      }

      values[key] = switch (values[key]) {
        (true) => 1,
        (false) => 0,
        (_) => values[key]
      };
  
      if (values[key] is Enum) {
        values[key] = (values[key] as Enum).index;
        continue;
      }

      // If [field.encoder] is defined, we use that method when isJsonField is true
      // Else we just use `jsonEncode`
      if (field.isJsonField) {
        final encoder = field.encoder;
        if (encoder != null) {
          values[key] = encoder(values[key]);
        } else {
          values[key] = jsonEncode(values[key]);
        }
      }

      if (field.isForeignKey) {
        final newKey = "${field.name.substring(0, 1)}${field.name.substring(1)}";
        
        final encoder = field.encoder;
        final dynamic newVal;
        if (encoder != null) {
          final encodedValue = encoder([values[key]]);
          newVal = jsonDecode(encodedValue.toString())[field.ptr!.attribute.name];
        } else {
          if (values[key] is Map) {
            newVal = (values[key]! as dynamic)[field.ptr!.attribute.name];
          } else if (values[key] is int) {
            newVal = values[key];
          } else {
            newVal = (values[key]! as dynamic).toJson()[field.ptr!.attribute.name];
          }
        }
        
        values.addAll({newKey: newVal});
        values.remove(key);
      }
    }
    return values;
  }

  Future<bool> exists(List<Filter> where, [DBTableField? field]) async {
    final t = await DB.database.rawQuery("SELECT ${field?.name ?? '*'} FROM $tableName WHERE ${_parseFilters(where)} LIMIT 1");
    // final q = await rawQuery(
    //   "SELECT ${field?.name ?? '*'} FROM $tableName WHERE ? LIMIT 1", [
    //     _parseFilters(where)
    //   ]);
    return t.isNotEmpty;
  }

  Map<String, Object?> _decodeQuery(Map<String, Object?> valuesObj) {
    final Map<String, Object?> values = Map.from(valuesObj);
    try {

      for (final key in values.keys) {
        
        final field = getFieldByName(key);

        if (field == null || values[key] == null) continue;

        if (values[key] == "null") {
          values[key] = null;
          continue;
        }

        if (field.decoder != null) {
          values[key] = field.decoder!(values[key]);
          continue;
        }

        values[key] = switch(field.type) {
          (const (bool)) => values[key] == 1 ? true : false,
          (const (Map) || const (List)) => jsonDecode(values[key] as String),
          (const (Enum)) => throw Exception("You have to define a decoder for an enum because DBTable can't access the Enum constructor. You can just add as a decoder `(value) => MyEnum.values[int.parse(value)]`"),
          (_) => values[key]
        };
      }
    } catch (e) {
      logger.e(e);
      rethrow;
    }
    return values;
  }


  Future<B> transaction<B>(
    Future<B> Function(Transaction txn) action, {
    bool? exclusive,
  }) async {
    return await DB.database.transaction(action, exclusive: exclusive);
  }

  /// Try to update, but insert if it doesn't exist\
  /// [where] is only relevant for update
  Future<int?> put(
    Map<String, Object?> values, {
    required List<Filter>? where,
    // List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
    bool existOk = true,
  }) async {
    final updates = await update(values, where: where, conflictAlgorithm: conflictAlgorithm, existOk: existOk);
    if (updates == 0) {
      return await insert(values, conflictAlgorithm: conflictAlgorithm, existOk: existOk);
    }
    return null;
  }

  Future<void> bulkPut(
    Iterable<Map<String, Object?>> values, {
      FutureOr<bool> Function(T)? whereFunc,
      ConflictAlgorithm? conflictAlgorithm,
      bool existOk = true,
    }) async {

      if (values.isEmpty) return;

      // for (final value in values) {
      //   await _addPtrs(this, value);
      // }

      final targetField = fields.where((elem) => elem.types.contains(FieldAttrs.primary)).firstOrNull;

      if (targetField == null) {
        throw Exception("bulkPut needs a primary field to update corresponding rows");
      }

      final insertBatch = DB.database.batch();
      final insertObjects = [];

      for (final value in values) {

        if (whereFunc != null) {
          final model = await modelFromJson(value);
          if (!await whereFunc(model)) continue;
        }

        await _addPtrs(this, value, existOk: existOk);

        // Remove any unrelated keys
        for (final key in Map.from(value).keys) {
          if (!fields.any((field) => field.isForeignKey ? field.foreignFieldName == key : field.name == key)) {
            logger.w("Key $key is being removed from insert");
            value.remove(key);
          }
        }

        final insertValues = _encodeInserts(value);
        // inserts.add(insertValues);
        insertObjects.add(insertValues);
        insertBatch.insert(tableName, insertValues, conflictAlgorithm: conflictAlgorithm);
      }

      final results = await insertBatch.commit(continueOnError: true);

      final updateBatch = DB.database.batch();
      for (var i = 0; i < results.length; i++) {
        if (results[i] is! DatabaseException) continue;
        
        updateBatch.update(tableName, insertObjects[i], 
        where: _parseFilters([
          targetField.equalTo(insertObjects[i][targetField.name])
        ]));
      }

      await updateBatch.commit(noResult: true, continueOnError: true);
    }

  /// Returns number of changes made
  Future<int> update(
    Map<String, Object?> values, {
    List<Filter>? where,
    // List<Object?>? whereArgs,
    ConflictAlgorithm? conflictAlgorithm,
    bool existOk = true,
  }) async {

    // Remove any unrelated keys
    for (final key in Map.from(values).keys) {
      if (!fields.any((field) => field.isForeignKey ? field.foreignFieldName == key : field.name == key)) {
        logger.w("Key $key is being removed from insert");
        values.remove(key);
      }
    }

    await _addPtrs(this, values, existOk: existOk);
    final insertValues = _encodeInserts(values);

    final sql = _parseFilters(where);
    final result = await DB.database.update(
      tableName,
      insertValues,
      where: sql,
      // whereArgs: whereArgs,
      conflictAlgorithm: conflictAlgorithm,
    );
    await _hook(sql, CRUD.update);
    
    return result;
  }

  Future<int> delete({
    List<Filter>? where, 
    // List<Object?>? whereArgs
  }) async {

    final sql = _parseFilters(where);
    final result = await DB.database.delete(
      tableName,
      where: sql,
      // whereArgs: whereArgs,
    );
    await _hook(sql, CRUD.delete);
    return result;
  }

  /// Gets next logical id going from last primary key
  Future<int> nextId() async {
    final primaries = fields.where((e) => e.types.contains(FieldAttrs.primary));
    if (primaries.isEmpty) {
      throw Exception("No primary key");
    }

    final primary = primaries.first;

    final a = await rawQuery("SELECT * FROM $tableName ORDER BY ${primary.name} DESC LIMIT 1");

    return a.isEmpty ? 0 : (a.first[primary.name] as int) + 1;
  }

  /// Gets lowest primary id - 1 
  Future<int> backId() async {
    final primaries = fields.where((e) => e.types.contains(FieldAttrs.primary));
    if (primaries.isEmpty) {
      throw Exception("No primary key");
    }

    final primary = primaries.first;

    final a = await rawQuery("SELECT * FROM $tableName ORDER BY ${primary.name} ASC LIMIT 1");

    return a.isEmpty ? 0 : (a.first[primary.name] as int) - 1;
  }

  /// Override a [_hook] in a [DBTable] to add a custom behaviour after any CRUD operation takes place, right before the method returns the result.\
  /// It can be used to update a state, notify the UI of a change, call a network request etc.
  FutureOr hook(CRUD operation, [List<T>? items]) async => null;
  
  FutureOr _hook(String? sql, CRUD operation, [List<T>? items]) {
    DBRegistry.add(operation, this, sql);

    return hook(operation, items);
  }

  /// Internal method invoke function with optional safe method
  FutureOr<R?> _invokeMethod<B, R>(
    Function func, 
    List<dynamic> args, {
    Map<Symbol, dynamic>? positionalArgs,
    bool safe = false, 
    int retries = 3,
    }) async {
    
    assert(retries >= 0, "`retries` has to be 0 or greater");

    int tries = 0;
    while (tries <= retries) {
      try {
        return await Function.apply(func, args, positionalArgs);
      } on DatabaseException catch (e) {
        if (!safe) rethrow;

        if (e.isDatabaseClosedError()) {
          logger.f("Database is closed");
        } else if (e.isDuplicateColumnError()) {
          logger.e("Duplicate column error");
        } else if (e.isNoSuchTableError()) {
          logger.e("No such table error");
        } else if (e.isNotNullConstraintError()) {
          logger.e("Is not null constraint error");
        } else if (e.isOpenFailedError()) {
          logger.e("Open failed error");
        } else if (e.isReadOnlyError()) {
          logger.e("Read only error");
        } else if (e.isSyntaxError()) {
          logger.e("Syntax error");
        } else if (e.isUniqueConstraintError()) {
          logger.w(e.result);
          logger.e("Unique Constraint Error");
        }
      }
      tries++;
    }
    return null;
  }

  @override
  String toString() {
    return tableName;
  }
}