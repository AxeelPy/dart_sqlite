part of '../../dart_sqldb.dart';

/// Value of field when read and parsed from DB shold be of type T\
/// T has to be defined when using [FieldAttrs.object]
class DBTableField<T> {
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

  /// An abstract field is not directly used in the DB, just to mark a reference
  /// 
  /// e.g., a foreignKey always has a prefix of id `idObject`, so we can store the value in an abstract `object`\
  /// that eventhough it doesn't exist in this table it does exist somewhere in the DB
  final bool abstract;

  /// Turn a ForeignKey object to a string
  /// 
  /// This is usable when you have one of [FieldAttrs.list], [FieldAttrs.foreignKey] or [FieldAttrs.map]
  /// 
  /// NOTE: If [encoder] is `null` but type is a Foreign Key, the auto parser will try to use a `.toJson()` method on the model, 
  /// this is because the model needs to be converted into a map to access the pointer attribute
  final String Function(dynamic value)? encoder;
  /// Parse string to object of type [T]
  /// 
  /// This is usable when you have one of [FieldAttrs.list], [FieldAttrs.foreignKey] or [FieldAttrs.map]
  final dynamic Function(dynamic value)? decoder;

  bool get isJsonField => types.any((elem) => elem == FieldAttrs.list || elem == FieldAttrs.object || elem == FieldAttrs.map);
  bool get isForeignKey => types.any((elem) => elem == FieldAttrs.foreignKey);

  String? get foreignFieldName {
    if (!isForeignKey) return null;

    String newName = name.substring(2);
    return newName[0].toLowerCase() + newName.substring(1);
  }

  DBTable? get foreignFieldTable {
    if (!isForeignKey) return null;

    final tableName = "I${foreignFieldName![0].toUpperCase()}${foreignFieldName!.substring(1)}";
    return Tables.values.where((elem) => elem.tableName == tableName).firstOrNull;
  }

  DBTable<T> reference() {
    assert(isForeignKey, "Can't get a reference if field is not a foreign_key");

    final result = Tables.values.firstWhere((elem) => elem.tableName == name);

    return result as DBTable<T>;
  }

  /// Type of [Object] means it's a complex object that needs a parser
  Type get type {
    if (T != dynamic) return T;

    final tType = types.firstWhere((elem) => FieldAttrs.dataTypes.contains(elem));

    switch (tType) {
      case FieldAttrs.string:
        return String;
      case FieldAttrs.double:
        return double;
      case FieldAttrs.integer:
        return int;
      case FieldAttrs.boolean:
        return bool;
      case FieldAttrs.datetime:
        return DateTime;
      case FieldAttrs.list:
        return List;
      case FieldAttrs.foreignKey:
        throw "If you define the type as foreignKey, you have to add a type parameter of what type it maps to";
      case FieldAttrs.object:
        // should be impossible since T is at least implied if parser is not null
        return Object;
      case FieldAttrs.map:
        return Map;
      default: throw Exception();
    }
  }

  String get sqlType {
    // If primary is present, it has to go after the type
    if (types.contains(FieldAttrs.primary)) {
      
      assert(types.length == 2, "If you use the FieldAttrs.primary, you may only additionally add one datatype to types");

      types.remove(FieldAttrs.primary);
      types.add(FieldAttrs.primary);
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

  const DBTableField(this.name, {required this.types, this.ptr, this.encoder, this.decoder, this.filter, this.abstract = false});
}