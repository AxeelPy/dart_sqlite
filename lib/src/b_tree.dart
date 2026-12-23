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

/// Parallel database in memory for quicker SELECT queries
sealed class BTree {
  static Map<String, Map<int, TreeEntry>> tree = {};


  static void populateTables() {
    for (final table in Tables.values) {
      if (table.primary == null) continue;

      tree[table.tableName] = {};
    }
  }

  static void wipe() {
    tree = {};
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
      {value[primary.name] as int? ?? (value[primary.foreignFieldName!] as Map<String, Object?>)[primary.name] as int: TreeEntry(value)}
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

    void searchAndDeleteKey(DBTable originTable, dynamic keyToDelete) {
      for (final currentTable in Tables.values) {
        if (!tree.containsKey(originTable.tableName)) continue;

        for (final field in currentTable.fields) {
          if (field.isForeignKey && field.ptr!.table == originTable) {
            for (final MapEntry(key: key, value: value) in Map.from(tree[currentTable.tableName]!).entries) {
              if (keyToDelete == value.value[field.name]) {
                logger.d("${table.tableName} | Removing foreign field $key from table ${currentTable.tableName}");
                tree[currentTable.tableName]!.remove(key);
              }
            }
          }
        }
      }
    }

    for (final currentTable in Tables.values) {
      if (!tree.containsKey(currentTable.tableName)) continue;
      // if (currentTable.primary == null) continue;

      for (final field in currentTable.fields) {
        if (field.isForeignKey && field.ptr!.table == table) {
          for (final MapEntry(key: key, value: value) in Map.from(tree[currentTable.tableName]!).entries) {
            if (matches.contains(value.value[field.ptr!.attribute.name])) {
              logger.d("${table.tableName} | Removing foreign field $key from table ${currentTable.tableName}");
              tree[currentTable.tableName]!.remove(key);
              searchAndDeleteKey(currentTable, key);
            }
          }
        }
      }
    }
  }

  static void updateWhere(DBTable table, Map<String, Object?> insertValue, List<Filter>? filters) {
    if (table.primary == null) return;
    final matches = where(table.tableName, filters ?? []);

    final oldIds = <dynamic>{};
    for (final match in matches) {
      oldIds.add(tree[table.tableName]![match]!.value[table.primary!.name]);
      tree[table.tableName]!.remove(match);
      tree[table.tableName]![insertValue[table.primary!.name] as int] = TreeEntry(insertValue);
    }

    // ID wasn't changed, so references stay the same
    if (oldIds.length == 1 && oldIds.first == insertValue[table.primary!.name]) return;

    for (final currentTable in Tables.values) {
      if (!tree.containsKey(currentTable.tableName)) continue;

      for (final field in currentTable.fields) {
        if (field.isForeignKey && field.ptr!.table == table) {
          for (final MapEntry(key: key, value: value) in Map.from(tree[currentTable.tableName]!).entries) {
            if (oldIds.contains(value.value[field.ptr!.attribute.name])) {
              logger.d("${table.tableName} | Updating foreign field $key in table ${currentTable.tableName}");
              tree[currentTable.tableName]![key]!.assign({
                ...tree[currentTable.tableName]![key]!.value,
                table.primary!.name: insertValue[table.primary!.name]
              });
            }
          }
        }
      }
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
