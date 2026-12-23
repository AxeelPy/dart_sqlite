part of '../../dart_sqldb.dart';

/// Value of field when read and parsed from DB shold be of type T\
/// T has to be defined when using [FieldAttrs.object]
class DBTableField<B> {
  final String name;

  /// Use as:
  /// ```dart
  /// type = [
  ///   FieldAttrs.integer,
  ///   FieldAttrs.not_null,
  ///   FieldAttrs.primary,
  /// ]
  /// ```
  final List<FieldAttrs> types;

  /// Turn an object to a map
  /// 
  /// This is usable when you have one of [FieldAttrs.list], [FieldAttrs.foreignKey] or [FieldAttrs.map]
  /// 
  /// NOTE: If [_encoder] is `null` but type is a Foreign Key, the auto parser will try to use a `.toJson()` method on the model, 
  /// this is because the model needs to be converted into a map to access the pointer attribute
  // ignore: prefer_function_declarations_over_variables
  late dynamic Function(B value) _encoder; 
  late B? Function(dynamic value) _decoder;
  Map<String, dynamic> Function(B value)? _fkEncoder;

  dynamic encoder(Object? value) => _encoder(value as B);
    Map<String, Object?> fkEncoder(Object? value) {
    if (_fkEncoder == null) {
      if (value is Map) {
        return value as Map<String, Object?>;
      }
      return (value as dynamic).toJson();
    }
    return _fkEncoder!(value as B);
  }

  B? decoder(dynamic value) => _decoder(value);

  dynamic _defaultEncoder(B value) {

    if (value == null) return null;

    final newValue = switch (type) {
      (List || Map) => jsonEncode(value),
      (int || double) => value,
      (bool) => value == true ? 1 : 0,
      (Enum) => value,
      (DateTime) => value,
      (_) => value
    };

    return newValue;
  }

  B? _defaultDecoder(dynamic value) {

    if (value == null) throw StateError("'value' is null at decoder.");

    final newValue = switch (type) {
      (List || Map) => jsonDecode(value.toString()),
      (int) => int.parse(value.toString()),
      (double) => double.parse(value.toString()),
      (bool) => value == 1 ? true : false,
      (Enum) => value,
      (DateTime) => value,
      (_) => value
    };

    return newValue;
  }


  bool get isJsonField => types.any((elem) => elem == FieldAttrs.list || elem == FieldAttrs.object || elem == FieldAttrs.map);
  bool get isForeignKey => types.any((elem) => elem == FieldAttrs.foreignKey);

  String? get foreignFieldName {
    if (!isForeignKey) return null;

    String newName = name.substring(2);
    return newName[0].toLowerCase() + newName.substring(1);
  }

  /// doesn't work!
  DBTable? get foreignFieldTable {
    if (!isForeignKey) return null;

    final tableName = "I${foreignFieldName![0].toUpperCase()}${foreignFieldName!.substring(1)}";
    return Tables.values.where((elem) => elem.tableName == tableName).firstOrNull;
  }

  DBTable<B> reference() {
    assert(isForeignKey, "Can't get a reference if field is not a foreign_key");

    final result = Tables.values.firstWhere((elem) => elem.tableName == name);

    return result as DBTable<B>;
  }

  Type get _genericType => B;

  /// Type of [Object] means it's a complex object that needs a parser
  Type get type {
    if (B != dynamic) return B;

    final tType = types.firstWhere((elem) => FieldAttrs.dataTypes.contains(elem));

    switch (tType) {
      case .string:
        return String;
      case .double:
        return double;
      case .integer:
        return int;
      case .boolean:
        return bool;
      case .datetime:
        return DateTime;
      case .list:
        return List;
      case .enumerator:
        return Enum;
      case .foreignKey:
        throw "If you define the type as foreignKey, you have to add a type parameter of what type it maps to";
      case .object:
        // should be impossible since T is at least implied if parser is not null
        return Object;
      case .map:
        return Map;
      default: throw Exception();
    }
  }

  String get sqlType {
    // If primary is present, it has to go after the type
    if (types.contains(FieldAttrs.primary)) {
      
      assert(types.length == 2, "If you use the FieldAttrs.primary, you may only add one more FieldAttrs to types, with it being a datatype");

      types.remove(FieldAttrs.primary);
      types.add(FieldAttrs.primary);
    }

    if (types.contains(FieldAttrs.notNull)) {
      types.remove(FieldAttrs.notNull);
      types.add(.notNull);
    }
    return types.map((elem) => elem.toSqlStatement(name)).reduce((a, b) => "$a $b");
  }
  /// Pointer to another table, this will add a `FOREIGN_KEY` to the database
  final DBPtr? ptr;

  String getSqlField() {
    return "$name $sqlType";
  }

  String? getForeignKey() {
    if (ptr == null) {
      return null;
    }

    return "FOREIGN KEY($name) REFERENCES ${ptr!.reference} ON DELETE ${ptr!.onDelete} ON UPDATE ${ptr!.onUpdate}";
  }

  @override
  String toString() {
    return name;
  }

  // Filter related stuff
  final Filter? filter;
  Filter get filterOrDefault => filter ?? Filter.values(this);

  DBTableField(this.name, {
    required this.types, 
    this.ptr, 
    dynamic Function(B value)? encoder, 
    B? Function(dynamic value)? decoder, 
    Map<String, dynamic> Function(B value)? fkEncoder,
    this.filter, 
  }) {
    _fkEncoder = fkEncoder;
    _encoder = encoder ?? _defaultEncoder;
    _decoder = decoder ?? _defaultDecoder;
  }
}