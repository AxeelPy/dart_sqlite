import 'dart:convert';

import 'package:dart_sqldb/dart_sqldb.dart';
import 'package:example/database/domain/person.dart';
import 'package:example/database/tables/driver_table.dart';

/// Person Database Table
/// 
/// See [Person] model for more info
class IPerson extends DBTable<Person> {
  
  final id = DBTableField("id", types: [FieldAttrs.primary, FieldAttrs.integer]);
  final name = DBTableField("name", types: [FieldAttrs.string, FieldAttrs.notNull]);

  /// The input of [DBTableField.encoder] will be of type [List<DateTime>], so should the output of [DBTableField.decoder] be.
  /// ```
  ///           encoder | decoder
  ///        ----------------------
  ///  input |    T     | String  |
  /// output |  String  |    T    |
  ///        ----------------------
  /// ```
  /// NOTE: Since your output is [T], directly [Person.fromJson] would fail, since it'll expect a [List<dynamic>], check the solution in `person.dart`.
  /// This only occurs in JSON fields, other fields aren't subject to this weird behaviour
  final crashHistory = DBTableField<List<DateTime>>(
    "crashHistory", 
    types: [FieldAttrs.list],
    encoder: (value) => jsonEncode(value),
    decoder: (value) => (jsonDecode(value) as List).map((elem) => DateTime.parse(elem)).toList()
  );

  final gender = DBTableField<Gender>(
    "gender", 
    types: [FieldAttrs.object], 
    decoder: (value) => Gender.values[int.parse(value.toString())]
  );

  final driver = DBTableField<Person>(
    "idDriver", 
    types: [FieldAttrs.foreignKey, FieldAttrs.notNull],
    ptr: DBPtr(IDriver(), IDriver().idDriver)
  );
  
  @override
  List<DBTableField<dynamic>> get fields => [id, name, driver, crashHistory, gender];

  @override
  get modelFromJson => Person.fromJson;

  @override
  String get tableName => "Person";
}