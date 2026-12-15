part of '../dart_sqldb.dart';

class TreeEntry<T> {
  Map<String, Object?> get value => _value;
  Map<String, Object?> _value;

  TreeEntry(this._value);

  void assign(Map<String, Object?> value) {
    _value = value;
  }

  Map<String, Object> toJson() => {
    "value": value.map((k,v) => MapEntry(k.toString(), Map.from(value)))
  };
  factory TreeEntry.fromJson(Map<String, Object?> json) => TreeEntry(json["value"] as Map<String, Object?>);
}

class TreeForeignEntry<T> extends TreeEntry<T> {
  final List<List<String>> refs;
  TreeForeignEntry(this.refs, super._value);

  void addRef(List<String> ref) {
    assert(ref.length == 3, "BTree reference has to have length of 3, table, field and field value respectively");

    refs.add(ref);
  }

  void removeRef(List<String> ref) {
    assert(ref.length == 3, "BTree reference has to have length of 3, table, field and field value respectively");

    if (!refs.remove(ref)) throw Exception("Pointer $ref was not found");
  }
  
  factory TreeForeignEntry.fromJson(Map<String, Object?> json) => TreeForeignEntry(
    json["refs"] as List<List<String>>,
    json["value"] as Map<String, Object?>
  );
}

/// Parallel database in memory for quicker SELECT queries
sealed class BTree {
  static Map<String, Map<int, TreeEntry>> tree = {};


  static void populateTables() {
    for (final table in Tables.values) {
      if (table.primary == null) continue;

      tree[table.tableName] = {};
    }
  }

  static Future<void> populateEntries() async {
    for (final table in Tables.values) {
      final entries = await table.rawQuery("SELECT * FROM ${table.tableName}");
      addEntries(table, entries);
    }
  }

  static void addEntry(DBTable table, Map<String, Object?> value) {
    if (table.primary == null) return;
    final primary = table.primary!;

    if (tree[table.tableName]!.containsKey(value[primary.name])) return;

    tree[table.tableName]!.addAll(
      {value[primary.name] as int: TreeEntry(value)}
    );
  }

  static void addEntries(DBTable table, List<Map<String, Object?>> values) {
    if (table.primary == null) return;

    tree[table.tableName]!.addAll(
      {
        for (final value in values)
        if (!tree[table.tableName]!.containsKey(value[table.primary!.name]))
        value[table.primary!.name] as int: TreeEntry(Map.from(value))
      }
    );
  }

  static bool exists(DBTable table, int entry) {
    if (tree.containsKey(table.tableName)) {
      if (tree[table.tableName]!.containsKey(entry)) {
        return true;
      }
    }
    return false;
  }

  static List<int> where(String table, List<Filter> filters) {
    final fields = tree[table];
    if (fields == null) return [];

    if (filters.isEmpty) {
      final List<int> data = [];
      for (final field in fields.entries) {
        data.add(field.key);
      }
      return data;
    }

    // Compile once, then run the compiled predicate on every row
    final predicate = _compileFilters(filters);
    final result = <int>[];
    for (final field in fields.entries) {
      if (predicate(field.value.value)) result.add(field.key);
    }
    return result;
  }

  /// Returns `true` if [row] satisfies all [filters]
  ///
  /// Compiles [filters] on every call; when testing many rows,
  /// compile once with [_compileFilters] and reuse the predicate instead
  static bool matches(Map<String, Object?> row, List<Filter> filters) {
    return _compileFilters(filters)(row);
  }

  /// Returns the rows for [ids], in the order of [ids], skipping ids not in the tree
  static List<Map<String, Object?>> getAllById(DBTable table, List<int> ids) {
    if (table.primary == null) return [];
    final entries = tree[table.tableName]!;
    return [
      for (final id in ids)
      if (entries[id] case final entry?)
      entry.value
    ];
  }

  /// Direct lookup of a single row by primary key, `null` if not present
  static Map<String, Object?>? getById(DBTable table, int id) {
    return tree[table.tableName]?[id]?.value;
  }

  static void removeWhere(DBTable table, List<Filter>? filters) {
    if (table.primary == null) return;
    final matches = where(table.tableName, filters ?? []).toSet();

    tree[table.tableName]!.removeWhere((k, v) => matches.contains(k));
  }

  static void updateWhere(DBTable table, Map<String, Object?> insertValue, List<Filter>? filters) {
    if (table.primary == null) return;
    final matches = where(table.tableName, filters ?? []);

    for (final match in matches) {
      tree[table.tableName]![match]!.assign(insertValue);       
    }
  }

  static void save() async {
    final path = await getApplicationCacheDirectory();
    final file = File("${path.path}/btree.json");
    await file.writeAsString(
        jsonEncode(
        tree.map(
          (k, v) => MapEntry(k, v.map(
            (k, v) => MapEntry(k.toString(), v.toJson())
          ))
        )
    ));
  }

  static void load() async {
    final path = await getApplicationCacheDirectory();
    final file = File("${path.path}/btree.json");
    if (await file.exists()) {
      tree = (jsonDecode(await file.readAsString()) as Map<String, Map<String, Map<String, Object?>>>).map(
        (k, v) => MapEntry(k, v.map(
          (key, value) => MapEntry(
            int.parse(key), TreeEntry.fromJson(value)
          )
        ))
      );
    } else {
      logger.i("btree.json file does not exist. Starting off without cache");
    }
  }
}

/// This table contains a reference from a table to a field, in a way to be easily queriable from the original table\
/// If you are in Table A, and this table references Table B on idB, the tree is queriable as `tree[Table A]["idB"][id value]`
sealed class BForeignTree {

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
  static Map<String, Map<String, Map<String, TreeForeignEntry>>> tree = {};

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

  static void addEntry(List<String> path, Map<String, Object?> value, [List<String> ref = const []]) {
    assert(path.length == 3);

    final entry = getField(path)[path.last];
    if (entry != null) {
      if (!entry.refs.contains(path)) {
        entry.refs.add(path);
      }
    } else {
      getField(path)[path.last] = TreeForeignEntry([ref], value);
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

  /// Delete all BForeignTree entries
  static void wipe() {
    tree.clear();
  }


  static Map<String, TreeForeignEntry> getField(List<String> path) {
    return tree[path.first]![path[1]]!;
  }

  static TreeForeignEntry? getEntry(List<String> path) {
    if (tree.containsKey(path.first)) {
      if (tree[path.first]!.containsKey(path[1])) {
        if (tree[path.first]![path[1]]!.containsKey(path[2])) {
          return tree[path.first]![path[1]]![path[2]];
        }
      }
    }
    return null;
  }

  static void removeWhere(DBTable table, List<Filter>? filters) {
    final matches = where(table.tableName, filters ?? []);

    for (final match in matches) {
      tree[match[0]]![match[1]]!.remove(match[2]);
    } 
  }

  static void updateWhere(DBTable table, Map<String, Object?> insertValue, List<Filter>? filters) {
    final matches = where(table.tableName, filters ?? []);

    for (final match in matches) {
      if (tree[match[0]]![match[1]]!.containsKey(match[2])) {
        tree[match[0]]![match[1]]![match[2]]!.assign(insertValue);
      } else {
        tree[match[0]]![match[1]]![match[2]] = TreeForeignEntry([], insertValue);
      }
    }
  }

  static List<Map<String, Object?>> findFieldReferences(String field) {
    List<Map<String, Object?>> fields = [];
    for (final table in Tables.values) {

      if (tree[table.tableName]!.containsKey(field)) {
        final values = tree[table.tableName]![field]!;
        fields = [
          ...fields, 
          ...[
            for (final x in values.entries)
            x.value.value
          ]
        ];
      }
    }
    return fields;
  }

  /// In-memory equivalent of a SQL `WHERE` clause over the BTree.
  ///
  /// Evaluates every [TreeForeignEntry] stored for [table] (across all of its foreign
  /// fields) and returns the path (`[table, field, entry key]`) of each entry
  /// whose [TreeForeignEntry.value] satisfies every filter in [filters]. Filters in
  /// the list are combined with `AND`, as [DBTable._parseFilters] does for SQL.
  ///
  /// Each [Filter.sql] is parsed and evaluated against the entry value, so the
  /// supported grammar is the one generated by [Filters]: `=`, `<`, `<=`, `>`,
  /// `>=`, `IS NULL`, `IS NOT NULL`, `IN (...)`, `AND`, `OR`, `NOT` and
  /// parentheses, with SQL precedence (`NOT` > `AND` > `OR`).
  ///
  /// Entries without a value are skipped. An empty filter list matches every
  /// entry that has a value.
  static List<List<String>> where(String table, List<Filter> filters) {
    final fields = tree[table];
    if (fields == null) return [];

    if (filters.isEmpty) {
      final List<List<String>> data = [];
      for (final field in fields.entries) {
        for (final entry in field.value.entries) {
          data.add([table, field.key, entry.key]);
        }
      }
      return data;
    }

    final predicate = _compileFilters(filters);
    final result = <List<String>>[];
    for (final field in fields.entries) {
      for (final entry in field.value.entries) {
        final value = entry.value.value;
        if (predicate(value)) result.add([table, field.key, entry.key]);
      }
    }
    return result;
  }

  /// Returns `true` if [row] satisfies all [filters]
  static bool matches(Map<String, Object?> row, List<Filter> filters) {
    return _compileFilters(filters)(row);
  }

  static void save() async {
    final path = await getApplicationCacheDirectory();
    final file = File("${path.path}\\bforeigntree.json");
    await file.writeAsString(
        jsonEncode(
        tree.map(
          (k, v) => MapEntry(k, v.map(
            (k, v) => MapEntry(k, v.map(
              (k, v) => MapEntry(k, v.toJson())
            ))
          ))
        )
    ));
  }

  static void load() async {
    final path = await getApplicationCacheDirectory();
    final file = File("${path.path}\\bforeigntree.json");
    if (await file.exists()) {
      tree = (jsonDecode(await file.readAsString()) as Map<String, Map<String, Map<String, Map<String, Object?>>>>).map(
        (k, v) => MapEntry(k, v.map(
          (key, value) => MapEntry(key, value.map(
            (ke, va) => MapEntry(ke, TreeForeignEntry.fromJson(va))
          ))
        ))
      );
    } else {
      logger.i("bforeigntree.json file does not exist. Starting off without cache");
    }
  }
}

/// A compiled filter: tests a single row
typedef _RowPredicate = bool Function(Map<String, Object?> row);

/// Compiles [filters] into a single predicate, combining them with `AND`
/// as [DBTable._parseFilters] does for SQL. Each [Filter.sql] is parsed once.
_RowPredicate _compileFilters(List<Filter> filters) {
  final predicates = [
    for (final filter in filters) _FilterCompiler(filter.sql).compile()
  ];

  return switch (predicates.length) {
    0 => (_) => true,
    1 => predicates.first,
    _ => (row) {
      for (final predicate in predicates) {
        if (!predicate(row)) return false;
      }
      return true;
    },
  };
}

/// Recursive descent compiler for the SQL fragments generated by [Filter]
///
/// Parses the SQL once and builds a tree of closures ([_RowPredicate]),
/// so evaluating a row doesn't involve any string parsing.
///
/// Grammar:
/// ```
/// expr      := andExpr ( OR andExpr )*
/// andExpr   := notExpr ( ( AND | NOT ) notExpr )*   // "a NOT b" is read as "a AND NOT b"
/// notExpr   := NOT notExpr | primary
/// primary   := '(' expr ')' | predicate
/// predicate := IDENT ( op literal | IS [NOT] NULL | IN '(' list ')' )
/// ```
class _FilterCompiler {
  final String _src;
  int _pos = 0;

  _FilterCompiler(this._src);

  _RowPredicate compile() {
    _skipWs();
    // Filters without SQL (e.g. join, empty any) don't restrict anything
    if (_atEnd) return (_) => true;

    final result = _parseOr();
    _skipWs();
    if (!_atEnd) {
      throw FormatException("Unexpected input in filter", _src, _pos);
    }
    return result;
  }

  bool get _atEnd => _pos >= _src.length;

  void _skipWs() {
    while (!_atEnd && _src.codeUnitAt(_pos) <= 0x20) {
      _pos++;
    }
  }

  /// Consumes [keyword] (case-insensitive, whole word) if it is next
  bool _matchKeyword(String keyword) {
    _skipWs();
    final end = _pos + keyword.length;
    if (end > _src.length) return false;
    if (_src.substring(_pos, end).toUpperCase() != keyword) return false;
    if (end < _src.length && _isIdentChar(_src.codeUnitAt(end))) return false;
    _pos = end;
    return true;
  }

  bool _matchChar(String char) {
    _skipWs();
    if (!_atEnd && _src[_pos] == char) {
      _pos++;
      return true;
    }
    return false;
  }

  void _expectChar(String char) {
    if (!_matchChar(char)) {
      throw FormatException("Expected '$char' in filter", _src, _pos);
    }
  }

  static bool _isIdentChar(int c) =>
      (c >= 0x30 && c <= 0x39) || // 0-9
      (c >= 0x41 && c <= 0x5A) || // A-Z
      (c >= 0x61 && c <= 0x7A) || // a-z
      c == 0x5F;                  // _

  _RowPredicate _parseOr() {
    var result = _parseAnd();
    while (_matchKeyword("OR")) {
      final left = result;
      final right = _parseAnd();
      result = (row) => left(row) || right(row);
    }
    return result;
  }

  _RowPredicate _parseAnd() {
    var result = _parseNot();
    while (true) {
      if (_matchKeyword("AND")) {
        final left = result;
        final right = _parseNot();
        result = (row) => left(row) && right(row);
      } else if (_matchKeyword("NOT")) {
        final left = result;
        final right = _parseNot();
        result = (row) => left(row) && !right(row);
      } else {
        return result;
      }
    }
  }

  _RowPredicate _parseNot() {
    if (_matchKeyword("NOT")) {
      final inner = _parseNot();
      return (row) => !inner(row);
    }
    return _parsePrimary();
  }

  _RowPredicate _parsePrimary() {
    if (_matchChar("(")) {
      final result = _parseOr();
      _expectChar(")");
      return result;
    }
    return _parsePredicate();
  }

  String _parseIdentifier() {
    _skipWs();
    final start = _pos;
    while (!_atEnd && _isIdentChar(_src.codeUnitAt(_pos))) {
      _pos++;
    }
    if (start == _pos) {
      throw FormatException("Expected field name in filter", _src, _pos);
    }
    return _src.substring(start, _pos);
  }

  _RowPredicate _parsePredicate() {
    final fieldName = _parseIdentifier();

    if (_matchKeyword("IS")) {
      final negate = _matchKeyword("NOT");
      if (!_matchKeyword("NULL")) {
        throw FormatException("Expected NULL in filter", _src, _pos);
      }
      return negate
          ? (row) => row[fieldName] != null
          : (row) => row[fieldName] == null;
    }

    if (_matchKeyword("IN")) {
      final values = _parseInList();
      return (row) {
        final fieldValue = row[fieldName];
        if (fieldValue == null) return false;
        return values.any((value) => _equals(fieldValue, value));
      };
    }

    final op = _parseOperator();
    final literal = _parseLiteral();

    // SQL semantics: any comparison with NULL is not true
    if (literal == null) return (_) => false;

    final bool Function(Object fieldValue) test = switch (op) {
      "=" => (v) => _equals(v, literal),
      "<" => (v) => _compare(v, literal) < 0,
      "<=" => (v) => _compare(v, literal) <= 0,
      ">" => (v) => _compare(v, literal) > 0,
      ">=" => (v) => _compare(v, literal) >= 0,
      _ => throw FormatException("Unsupported operator '$op' in filter", _src, _pos),
    };

    return (row) {
      final fieldValue = row[fieldName];
      if (fieldValue == null) return false;
      return test(fieldValue);
    };
  }

  String _parseOperator() {
    _skipWs();
    for (final op in const ["<=", ">=", "<", ">", "="]) {
      if (_src.startsWith(op, _pos)) {
        _pos += op.length;
        return op;
      }
    }
    throw FormatException("Expected comparison operator in filter", _src, _pos);
  }

  /// Parses a quoted string (`'abc'`, with `''` as escaped quote) or a bare
  /// token (number, `NULL`, unquoted word)
  Object? _parseLiteral() {
    _skipWs();
    if (_matchChar("'")) {
      final buffer = StringBuffer();
      while (true) {
        if (_atEnd) {
          throw FormatException("Unterminated string in filter", _src, _pos);
        }
        final char = _src[_pos++];
        if (char == "'") {
          if (!_atEnd && _src[_pos] == "'") {
            buffer.write("'");
            _pos++;
            continue;
          }
          return buffer.toString();
        }
        buffer.write(char);
      }
    }

    final start = _pos;
    while (!_atEnd) {
      final char = _src[_pos];
      if (char.trim().isEmpty || char == ',' || char == ')' || char == '(') break;
      _pos++;
    }
    if (start == _pos) {
      throw FormatException("Expected value in filter", _src, _pos);
    }
    final token = _src.substring(start, _pos);
    if (token.toUpperCase() == "NULL") return null;
    return num.tryParse(token) ?? token;
  }

  List<Object?> _parseInList() {
    _expectChar("(");
    final values = <Object?>[];
    if (_matchChar(")")) return values;
    do {
      values.add(_parseLiteral());
    } while (_matchChar(","));
    _expectChar(")");
    return values;
  }

  /// Numeric view of a value, mirroring how SQLite stores bools and numbers
  static num? _asNum(Object? value) => switch (value) {
    num n => n,
    bool b => b ? 1 : 0,
    String s => num.tryParse(s),
    _ => null,
  };

  static bool _equals(Object? a, Object? b) {
    final numA = _asNum(a);
    final numB = _asNum(b);
    if (numA != null && numB != null) return numA == numB;
    return a.toString() == b.toString();
  }

  static int _compare(Object? a, Object? b) {
    final numA = _asNum(a);
    final numB = _asNum(b);
    if (numA != null && numB != null) return numA.compareTo(numB);
    return a.toString().compareTo(b.toString());
  }
}

// enum _whereOperator {
//   and,
//   or,
//   not
// }