part of '../dart_sqldb.dart';

class TreeEntry<T> {
  Map<String, Object?> get value => _value;
  Map<String, Object?> _value;

  TreeEntry(this._value);

  void assign(Map<String, Object?> value) {
    _value = value;
  }

  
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

  static void addEntry(DBTable table, Map<String, Object?> value) {
    final primary = table.primary!;

    tree[table.tableName]!.addAll(
      {value[primary.name] as int: TreeEntry(value)}
    );
  }

  static void addEntries(DBTable table, List<Map<String, Object?>> values) {
    
    tree[table.tableName]!.addAll(
      {
        for (final value in values)
        value[table.primary!.name] as int: TreeEntry(value)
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

    final result = <int>[];
    for (final field in fields.entries) {
      if (matches(field.value.value, filters)) result.add(field.key);
    }
    return result;
  }

  /// Returns `true` if [row] satisfies all [filters]
  static bool matches(Map<String, Object?> row, List<Filter> filters) {
    for (final filter in filters) {
      if (!_FilterEvaluator(filter.sql, row).evaluate()) return false;
    }
    return true;
  }

  static List<Map<String, Object?>> getAllById(DBTable table, List<int> ids) {
    return [
      for (final tableItems in BTree.tree[table.tableName]!.entries)
      if (ids.contains(tableItems.key))
      tableItems.value.value
    ];
  }
  
  static void removeWhere(DBTable table, List<Filter>? filters) {
    final matches = where(table.tableName, filters ?? []);

    tree[table.tableName]!.removeWhere((k, v) => matches.contains(k));
  }

  static void updateWhere(DBTable table, Map<String, Object?> insertValue, List<Filter>? filters) {
    final matches = where(table.tableName, filters ?? []);

    for (final match in matches) {
      tree[table.tableName]![match]!.assign(insertValue);       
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

  static Future<void> populateEntries() async {
    // Querying everything once is enough to autoadd entries
    // to BTree since [_decodeQuery] adds the pointers
    for (final table in Tables.values) {
      await table.query();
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
            if (x.value.value != null)
            x.value.value!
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

    final result = <List<String>>[];
    for (final field in fields.entries) {
      for (final entry in field.value.entries) {
        final value = entry.value.value;
        if (value == null) continue;
        if (matches(value, filters)) result.add([table, field.key, entry.key]);
      }
    }
    return result;
  }

  /// Returns `true` if [row] satisfies all [filters]
  static bool matches(Map<String, Object?> row, List<Filter> filters) {
    for (final filter in filters) {
      if (!_FilterEvaluator(filter.sql, row).evaluate()) return false;
    }
    return true;
  }

}

/// Recursive descent evaluator for the SQL fragments generated by [Filter]
///
/// Grammar:
/// ```
/// expr      := andExpr ( OR andExpr )*
/// andExpr   := notExpr ( ( AND | NOT ) notExpr )*   // "a NOT b" is read as "a AND NOT b"
/// notExpr   := NOT notExpr | primary
/// primary   := '(' expr ')' | predicate
/// predicate := IDENT ( op literal | IS [NOT] NULL | IN '(' list ')' )
/// ```
class _FilterEvaluator {
  final String _src;
  final Map<String, Object?> _row;
  int _pos = 0;

  _FilterEvaluator(this._src, this._row);

  bool evaluate() {
    _skipWs();
    // Filters without SQL (e.g. join, empty any) don't restrict anything
    if (_atEnd) return true;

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

  bool _parseOr() {
    var result = _parseAnd();
    while (_matchKeyword("OR")) {
      final right = _parseAnd();
      result = result || right;
    }
    return result;
  }

  bool _parseAnd() {
    var result = _parseNot();
    while (true) {
      if (_matchKeyword("AND")) {
        final right = _parseNot();
        result = result && right;
      } else if (_matchKeyword("NOT")) {
        final right = !_parseNot();
        result = result && right;
      } else {
        return result;
      }
    }
  }

  bool _parseNot() {
    if (_matchKeyword("NOT")) return !_parseNot();
    return _parsePrimary();
  }

  bool _parsePrimary() {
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

  bool _parsePredicate() {
    final fieldName = _parseIdentifier();
    final fieldValue = _row[fieldName];

    if (_matchKeyword("IS")) {
      final negate = _matchKeyword("NOT");
      if (!_matchKeyword("NULL")) {
        throw FormatException("Expected NULL in filter", _src, _pos);
      }
      return negate ? fieldValue != null : fieldValue == null;
    }

    if (_matchKeyword("IN")) {
      final values = _parseInList();
      if (fieldValue == null) return false;
      return values.any((value) => _equals(fieldValue, value));
    }

    final op = _parseOperator();
    final literal = _parseLiteral();

    // SQL semantics: any comparison with NULL is not true
    if (fieldValue == null || literal == null) return false;

    return switch (op) {
      "=" => _equals(fieldValue, literal),
      "<" => _compare(fieldValue, literal) < 0,
      "<=" => _compare(fieldValue, literal) <= 0,
      ">" => _compare(fieldValue, literal) > 0,
      ">=" => _compare(fieldValue, literal) >= 0,
      _ => throw FormatException("Unsupported operator '$op' in filter", _src, _pos),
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