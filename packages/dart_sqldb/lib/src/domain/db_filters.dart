part of '../../dart_sqldb.dart';

extension Filters on DBTableField {

  Filter lessThanOrEqual(num value) => _LessThanOrEqualFilter(filterOrDefault, value);  
  Filter lessThan(num value) => _LessThanFilter(filterOrDefault, value);
  Filter greaterThan(num value) => _GreaterThanFilter(filterOrDefault, value);
  Filter equalTo(dynamic value) => _EqualToFilter(filterOrDefault, value);
  /// [lowerBound] is inclusive, [upperBound] exclusive
  Filter between(num lowerBound, num upperBound) => _BetweenFilter(filterOrDefault, lowerBound, upperBound);
  Filter greaterThanOrEqual(num value) => _GreaterThanOrEqualFilter(filterOrDefault, value);
  Filter isNotNull() => _IsNotNullFilter(filterOrDefault);
  Filter isNull() => _IsNullFilter(filterOrDefault);

  /// Logical `and` operator. It's implied if no operator given
  Filter and() => _And(filterOrDefault);
  /// `Or` operator between left and right side
  Filter or() => _Or(filterOrDefault);
  Filter not() => _Not(filterOrDefault);
  Filter join<T>(List<Filter> Function(DBTable<T> foreignTable) joinFunc) => _Join<T>(filterOrDefault, joinFunc);
  /// Returns all entries that have one of the values in their field
  Filter any(List<dynamic> values) => _Any(filterOrDefault, values);
}

/// [DBTableField] has to be of supported type
/// 
/// [DBTableField.type] property is evaluated and checked if it is compatible with filter comparator.
/// 
/// This check is mainly used to avoid unexpected behaviour in queries, since it doesn't throw that easily
class _ThrowIf {
  static void notANumber(Type type) => type != double && type != int && type != num ? throw Exception("This field isn't a number field!") : null;
  // ignore: unused_element
  static void notAString(Type type) => type != String ? throw Exception("This field isn't a string field!") : null;
}

class _LessThanFilter extends Filter {
  final num value;
  _LessThanFilter(super.filter, this.value) {
    _ThrowIf.notANumber(field.type);
    sql = "$_connector${field.name} < $value";
  }
}

class _LessThanOrEqualFilter extends Filter {
  final num value;
  _LessThanOrEqualFilter(super.filter, this.value) {
    _ThrowIf.notANumber(field.type);
    sql = "$_connector${field.name} <= $value";
  }
}

class _GreaterThanFilter extends Filter {
  final num value;
  _GreaterThanFilter(super.filter, this.value) {
    _ThrowIf.notANumber(field.type);
    sql = "$_connector${field.name} > $value";
  }
}

class _GreaterThanOrEqualFilter extends Filter {
  final num value;
  _GreaterThanOrEqualFilter(super.filter, this.value) {
    _ThrowIf.notANumber(field.type);
    sql = "$_connector${field.name} >= $value";
  }
}

class _EqualToFilter extends Filter {
  final Object? value;
  _EqualToFilter(super.filter, this.value) {
    if (double.tryParse(value.toString()) != null) {
      sql = "$_connector${field.name} = $value";
    } else {
      sql = "$_connector${field.name} = '$value'";
    }
  }
}

/// Inclusive on lower bound, exclusive on upper
class _BetweenFilter extends Filter {
  final num lowerBound;
  final num upperBound;
  _BetweenFilter(super.filter, this.lowerBound, this.upperBound) {
    _ThrowIf.notANumber(field.type);
    sql = "$_connector${field.name} >= $lowerBound AND ${field.name} < $upperBound";
  }
}

class _IsNullFilter extends Filter {
  _IsNullFilter(super.filter) {
    sql = "$_connector${field.name} IS NULL";
  }
}

class _IsNotNullFilter extends Filter {
  _IsNotNullFilter(super.filter) {
    sql = "$_connector${field.name} IS NOT NULL";
  }
}

class _And extends Filter {
  _And(super.filter) {
    nextConnectorToUse = "AND";
  }
}

class _Or extends Filter {
  _Or(super.filter) {
    nextConnectorToUse = "OR";
  }
}

class _Not extends Filter {
  _Not(super.filter) {
    nextConnectorToUse = "NOT";
  }
}

class _Any extends Filter {
  List<dynamic> values;
  _Any(super.filter, this.values) {
    if (values.isEmpty) {
      // logger.w("'values' is empty in any()");
      return;
    }
    sql = "$_connector${field.name} IN (${values.sublist(1).fold('${values.first}', (elem, value) => '$elem, $value')})";
  }
}

class _Join<T> extends Filter {
  List<Filter> Function(DBTable<T> foreignTable) func;
  _Join(super.filter, this.func) {
    assert(field.isForeignKey, "You can only join a foreign key field to another table");
    assert(field.foreignFieldTable != null);
    
    func(field.foreignFieldTable! as DBTable<T>);
  }
}

class Filter {

  late final DBTable table;

  late final DBTableField _field;
  DBTableField get field => _field;

  late String? _sql = _filter?.sql;
  String get sql => _sql ?? '';
  set sql(String value) {
    _sql = value;
  }
  
  late String? _nextConnectorToUse = _filter?._nextConnectorToUse;
  String get nextConnectorToUse => _nextConnectorToUse ?? "AND";
  set nextConnectorToUse(String value) {
    _nextConnectorToUse = value;
  }

  String get _connector {
    final String result;
    if (sql.isEmpty) {
      if (nextConnectorToUse == "NOT") {
        result = "$nextConnectorToUse ";
      } else {
        result = '';
      }
    } else {
      result = "$sql $nextConnectorToUse ";
    }
    _nextConnectorToUse = null;
    return result;
  }


  // child filter
  late final Filter? _filter;
  Filter get filter => Filter.values(field, sql, nextConnectorToUse);

  Filter([this._filter]) {
    _field = _filter?.field ?? DBTableField('', types: []);
  }

  Filter.values(
    DBTableField field,
    [
      String? sql,
      String? nextConnectorToUse,
    ]
  ) {
    _filter = null;
    _field = field;
    _sql = sql;
    _nextConnectorToUse = nextConnectorToUse;
  }

  Filter lessThanOrEqual(num value) => _LessThanOrEqualFilter(filter, value);  
  Filter lessThan(num value) => _LessThanFilter(filter, value);
  Filter greaterThan(num value) => _GreaterThanFilter(filter, value);
  Filter equalTo(dynamic value) => _EqualToFilter(filter, value);
  Filter between(num lowerBound, num upperBound) => _BetweenFilter(filter, lowerBound, upperBound);
  Filter greaterThanOrEqual(num value) => _GreaterThanOrEqualFilter(filter, value);
  Filter isNotNull() => _IsNotNullFilter(filter);
  Filter isNull() => _IsNullFilter(filter);
  Filter and() => _And(filter);
  Filter or() => _Or(filter);
  Filter not() => _Not(filter);
  Filter any(List<dynamic> values) => _Any(filter, values);

}