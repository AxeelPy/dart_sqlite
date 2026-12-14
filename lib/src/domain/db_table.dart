part of '../../dart_sqldb.dart';

abstract class DBTable<T> {

  /// If table should have an index\
  /// Index will automatically use primary key field\
  /// https://www.sqlitetutorial.net/sqlite-index/
  bool useIndex;

  bool hasLoadedBTree = false;

  DBTable([this.useIndex = false]);

  static final Object _parsePathKey = Object();

  String _parseIdentity(Map<String, Object?> row) {
    final primaryField = primary;

    if (primaryField != null && row[primaryField.name] != null) {
      return '$tableName.${primaryField.name}=${row[primaryField.name]}';
    }

    // Fallback for tables without a primary key.
    final entries = row.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    return '$tableName:${entries.map((e) => '${e.key}=${e.value}').join(',')}';
  }

  /// How much time the DB has been doing operations, in ms
  static double timeRunning = 0;
  static int queries = 0;

  String get tableName;
  
  /// All fields of the table in a variable
  /// 
  /// The fields that you add here will be added to the Database, otherwise they'll be ignored
  List<DBTableField> get fields;

  // The schema is static, so field lookups are computed once on first use
  // instead of scanning [fields] on every call

  /// Field of table that has a [FieldAttrs.primary] type
  DBTableField? get primary => _primary;
  late final DBTableField? _primary =
    fields.where((e) => e.types.contains(FieldAttrs.primary)).firstOrNull;

  DBTableField? getFieldByName(String fieldName) => _fieldsByName[fieldName];

  /// Lookup by [DBTableField.name] first, then by [DBTableField.foreignFieldName].
  /// On duplicate keys the first matching field wins.
  late final Map<String, DBTableField> _fieldsByName = () {
    final map = <String, DBTableField>{};
    for (final field in fields) {
      map.putIfAbsent(field.name, () => field);
    }
    for (final field in fields) {
      final foreignName = field.foreignFieldName;
      if (foreignName != null) map.putIfAbsent(foreignName, () => field);
    }
    return map;
  }();

  /// Keys accepted in insert/update input maps, see [_remvoveUnrelatedKeys]
  late final Set<String> _inputKeys = {
    for (final field in fields)
    field.isForeignKey ? field.foreignFieldName! : field.name
  };

  /// Used internally to parse query results directly when calling .query
  /// 
  /// Can be simply `fromJson` factory constructor of model
  FutureOr<T> Function(Map<String, Object?> json) get modelFromJson;

  Future<List<Map<String, Object?>>> Function(String table, {
    bool? distinct, 
    int? limit, 
    List<Filter>? where, 
    List<Object?>? whereArgs
  }) get _query {
    
    if (primary == null) {
      return (String table, {
        bool? distinct, 
        int? limit, 
        List<Filter>? where, 
        List<Object?>? whereArgs
      }) async {
        if (!hasLoadedBTree) await _loadBTree();
        return DB.database.query(table, distinct: distinct, where: _parseFilters(where), whereArgs: whereArgs);
      };
    }
    
    return (String table, {
      bool? distinct, 
      int? limit, 
      List<Filter>? where, 
      List<Object?>? whereArgs
    }) async {
      if (!hasLoadedBTree) await _loadBTree();
      final values = BTree.where(tableName, where ?? []);
      return BTree.getAllById(this, values);
    };
  }

  Future<void> _loadBTree() async {
    final values = await rawQuery("SELECT * FROM $tableName");
    BTree.addEntries(this, values);

    hasLoadedBTree = true;
  }


  List<String> _circularDependencyCheck(Map<String, Object?> entry) {
    final path = Zone.current[_parsePathKey] as List<String>? ?? const [];

    final identity = _parseIdentity(entry);
    final cycleStart = path.indexOf(identity);

    if (cycleStart != -1) {
      final cycle = [...path.sublist(cycleStart), identity];
      throw StateError('Circular querying detected: ${cycle.join(' -> ')}');
    }

    return List<String>.unmodifiable([...path, identity]);
  }

  /// Calls [_decodeQuery] and [modelFromJson] on a list of entries and returns the results
  Future<List<T>> _modelsFromQueryResult(List<Map<String, Object?>> entries) async {

    final List<T> results = [];

    for (Map<String, Object?> entry in entries) {
      entry = await _decodeQuery(entry);

      final nextPath = _circularDependencyCheck(entry);

      results.add(await runZoned<FutureOr<T>>(
        () => modelFromJson(entry),
        zoneValues: {_parsePathKey: nextPath},
      ));
      // results.add(await modelFromJson(entry));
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
    final q = await _query(tableName, where: where, distinct: distinct, limit: limit);
    final result = await _modelsFromQueryResult(q);
    await _hook(sql, CRUD.read, result);
    return result;
  }

  Future<List<Map<String, Object?>>> _queryWithRawResult({
    bool? distinct, 
    int? limit, 
    List<Filter>? where,
  }) async {
    final q = await _query(tableName, where: where, distinct: distinct, limit: limit);
    return q;
  }

  /// Not bound to table, so you also have to `select * from table`
  Future<List<Map<String, Object?>>> rawQuery(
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

    _remvoveUnrelatedKeys(values);

    await _addPtrs(this, values, existOk: existOk);
    final insertValues = _encodeInserts(values);

    final value = await _invokeMethod(
      DB.database.insert, 
      [tableName, insertValues], 
      positionalArgs: {#nullColumnHack: nullColumnHack, #conflictAlgorithm: conflictAlgorithm},
      safe: existOk
    );
    BTree.addEntry(this, insertValues);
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
    bool ignoreErrors = true,
  }) async {

    final List<Map<String, Object?>> inserts = [];
    final batch = DB.database.batch();

    for (final value in values) {

      if (whereFunc != null) {
        final model = await modelFromJson(await _decodeQuery(_encodeInserts(value)));
        if (!await whereFunc(model)) continue;
      }

      if (autoAddPointers) {
        await _addPtrs(this, value, existOk: ignoreErrors);
      }
      
      _remvoveUnrelatedKeys(value);

      final insertValues = _encodeInserts(value);
      inserts.add(insertValues);
      batch.insert(tableName, insertValues, conflictAlgorithm: conflictAlgorithm, nullColumnHack: nullColumnHack);
    }

    await batch.commit(noResult: true, continueOnError: ignoreErrors);
    BTree.addEntries(this, inserts);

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

      Map<String, Object?> valueMap = field.fkEncoder(values[key]);

      final ptrExists = BTree.exists(field.ptr!.table, valueMap[field.ptr!.attribute.name] as int);
      if (ptrExists) continue;

      values[key] = field.ptr!.table._encodeInserts(valueMap);

      try {
        final nextPath = _circularDependencyCheck(values[key] as Map<String, Object?>);

        await runZoned<FutureOr<int>>(
          () => field.ptr!.table.insert(valueMap),
          zoneValues: {_parsePathKey: nextPath},
        );

      } on DatabaseException catch (e) {
        if (e.isUniqueConstraintError() && existOk) return;
        rethrow;
      }

    }
  }

  /// This function should return an object cleaned at the point it can be inserted into the database
  /// That means encoding fields and disregarding any foreign fields, just keeping their id to the other table
  Map<String, Object?> _encodeInserts(Map<String, Object?> valuesObj) {
    final Map<String, Object?> values = Map.from(valuesObj);
    for (final key in Map.from(values).keys) {

      final field = getFieldByName(key);

      if (field == null) continue;

      if (field.isForeignKey && values[key] == null) {
        values.remove(key);
        continue;
      }

      if (field.isForeignKey) {
        values[key] = field.fkEncoder(values[key]);
        values[key] = field.ptr!.table._encodeInserts(values[key] as Map<String, Object?>);
      } else {
        values[key] = field.encoder(values[key]);
      }

      /// For a foreignKey the field should be a map, because the encoder
      /// just encoded the table values
      if (field.isForeignKey) {
        
        final dynamic newVal;
        if (values[key] is Map) {
          newVal = (values[key]! as dynamic)[field.ptr!.attribute.name];
        } else if (values[key] is int) {
          newVal = values[key];
        } else {
          throw StateError("""\
            Foreign field ${field.name} was encoded into an unsupported type.
            You can return either a Map or an int representing the ID of the foreign field
          """);
        }
        
        values.addAll({
          field.name: newVal,
        });
        values.remove(key);
      }
    }
    return values;
  }

  Future<bool> exists(List<Filter> where, [DBTableField? field]) async {
    final t = await DB.database.rawQuery("SELECT ${field?.name ?? '*'} FROM $tableName WHERE ${_parseFilters(where)} LIMIT 1");
    return t.isNotEmpty;
  }

  /// Symmetrical inverted method to [_encodeInserts]
  Future<Map<String, Object?>> _decodeQuery(Map<String, Object?> valuesObj) async {
    final Map<String, Object?> values = Map.of(valuesObj);

    for (final key in valuesObj.keys) {
      
      final field = getFieldByName(key);

      if (field == null || values[key] == null) continue;

      if (values[key] == "null") {
        values[key] = null;
        continue;
      }

      if (field.isForeignKey) {

        final bTreeRes = primary == null ? null : BForeignTree.getEntry(
          [tableName, field.name, values[primary!.name].toString()],
        );

        final Map<String, Object?>? foreignKeyValue;
        if (bTreeRes != null) {
          logger.i("Found pointer in BTree, using that");
          foreignKeyValue = bTreeRes.value;

        } else {
          var ptrResult = await field.ptr!.resolveRawPointer(values[key]);

          if (ptrResult != null) {

            foreignKeyValue = await field.ptr!.table._decodeQuery(ptrResult);

            if (primary != null) {
              logger.i("Adding pointer to BTree");
              BForeignTree.addEntry(
                [tableName, field.name, values[primary!.name].toString()],
                foreignKeyValue,
                [field.ptr!.table.tableName, field.ptr!.attribute.name, ptrResult[field.ptr!.table.primary!.name].toString()]
              );
            }
          } else {
            foreignKeyValue = null;
          }
        }

        values[field.foreignFieldName!] = foreignKeyValue;
        values.remove(key);
      } else {
        values[key] = field.decoder(values[key]);
      }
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
    final updates = await update(values, where: where, conflictAlgorithm: conflictAlgorithm, ignoreErrors: existOk);
    if (updates == 0) {
      return await insert(values, conflictAlgorithm: conflictAlgorithm, existOk: existOk);
    }
    return null;
  }

  Future<void> bulkPut(
    Iterable<Map<String, Object?>> values, {
      FutureOr<bool> Function(T)? whereFunc,
      ConflictAlgorithm? conflictAlgorithm,
      bool ignoreErrors = true,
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
          final model = await modelFromJson(await _decodeQuery(_encodeInserts(value)));
          if (!await whereFunc(model)) continue;
        }

        await _addPtrs(this, value, existOk: ignoreErrors);

        _remvoveUnrelatedKeys(value);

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
    bool ignoreErrors = true,
  }) async {

    _remvoveUnrelatedKeys(values);

    await _addPtrs(this, values, existOk: ignoreErrors);
    final insertValues = _encodeInserts(values);

    final sql = _parseFilters(where);
    final result = await DB.database.update(
      tableName,
      insertValues,
      where: sql,
      // whereArgs: whereArgs,
      conflictAlgorithm: conflictAlgorithm,
    );
    BTree.updateWhere(this, values, where);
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
    BTree.removeWhere(this, where);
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

  /// Override a [hook] in a [DBTable] to add a custom behaviour after any CRUD operation takes place, right before the method returns the result.\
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
    int retries = 0,
    }) async {
    
    assert(retries >= 0, "`retries` has to be 0 or greater");

    int tries = 0;
    while (tries <= retries) {
      try {
        return await Function.apply(func, args, positionalArgs);
      } on DatabaseException catch (e) {
        if (!safe) rethrow;

        if (e.isDatabaseClosedError()) {
          logger.f("$tableName - Database is closed");
        } else if (e.isDuplicateColumnError()) {
          logger.e("$tableName - Duplicate column error");
        } else if (e.isNoSuchTableError()) {
          logger.e("$tableName - No such table error");
        } else if (e.isNotNullConstraintError()) {
          logger.e("$tableName - Is not null constraint error");
        } else if (e.isOpenFailedError()) {
          logger.e("$tableName - Open failed error");
        } else if (e.isReadOnlyError()) {
          logger.e("$tableName - Read only error");
        } else if (e.isSyntaxError()) {
          logger.e("$tableName - Syntax error");
        } else if (e.isUniqueConstraintError()) {
          logger.e("$tableName - Unique Constraint Error");
        }
      }
      tries++;
    }
    return null;
  }

  void _remvoveUnrelatedKeys(Map<String, Object?> values) {
    values.removeWhere((key, _) => !_inputKeys.contains(key));
  }

  @override
  String toString() {
    return tableName;
  }
}