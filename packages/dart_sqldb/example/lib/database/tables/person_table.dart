import 'package:dart_sqldb/dart_sqldb.dart';
import 'package:example/database/domain/driver.dart';
import 'package:example/database/domain/person.dart';
import 'package:example/database/tables/driver_table.dart';

final iPerson = _IPerson();

/// Person Database Table
/// 
/// See [Person] model for more info
class _IPerson extends DBTable<Person> {
  
  final id = DBTableField("id", types: [FieldAttrs.primary, FieldAttrs.integer]);
  final name = DBTableField("name", types: [FieldAttrs.string, FieldAttrs.notNull]);

  /// The input of [DBTableField.encoder] will be of type [List<String>], so should the output of [DBTableField.decoder] be.
  /// ```
  ///           encoder | decoder
  ///        ----------------------
  ///  input |    T     | dynamic |
  /// output |  dynamic |    T    |
  ///        ----------------------
  /// ```
  /// NOTE: [Person.toJson] already produces a `List<String>`, for that reason we don't work with a datetime here. Allthough it is valid to have datetime objects,
  /// the encoder has to take in the values from [Person.toJson], and equally, [Person.fromJson] has to be able to take the values from the decoder. It's important to keep
  /// those symmetric relationships to avoid unexpected behaviour
  final crashHistory = DBTableField(
    "crashHistory", 
    types: [FieldAttrs.list],
  );

  /// An enum becomes its name when calling [toJson]
  final gender = DBTableField(
    "gender", 
    types: [FieldAttrs.enumerator], 
  );

  /// Usage of a foreign key. Note the convention, 'idMyModel', this is necessary for the foreign key to work as expected.\
  /// Also note that the name of the field should be the same as of the attribute being references, in this case `idDriver`.\
  /// If you don't specify an [fkEncoder], the table will try to call [.toJson()] to serialize the object.
  final driver = DBTableField<Driver>(
    "idDriver", 
    types: [FieldAttrs.foreignKey, FieldAttrs.notNull],
    ptr: DBPtr(iDriver, iDriver.idDriver),
  );
  
  @override
  List<DBTableField<dynamic>> get fields => [id, name, driver, crashHistory, gender];

  @override
  get modelFromJson => Person.fromJson;

  @override
  String get tableName => "Person";
}