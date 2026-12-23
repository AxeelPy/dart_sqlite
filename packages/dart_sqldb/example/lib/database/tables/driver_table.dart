import 'package:dart_sqldb/dart_sqldb.dart';
import 'package:example/database/domain/driver.dart';
import 'package:example/database/domain/municipality.dart';
import 'package:example/database/tables/municipality_table.dart';

final iDriver = _IDriver();

class _IDriver extends DBTable<Driver> {
  final idDriver = DBTableField("idDriver", types: [FieldAttrs.primary, FieldAttrs.integer]);
  final licensePlate = DBTableField("licensePlate", types: [FieldAttrs.string, FieldAttrs.notNull]);
  final hasRegistry = DBTableField("hasRegistry", types: [FieldAttrs.boolean, FieldAttrs.notNull]);
  
  final municipality = DBTableField<Municipality>("idMunicipality", 
    types: [FieldAttrs.foreignKey, FieldAttrs.notNull],
    ptr: DBPtr(iMunicipality, iMunicipality.id),
  );
  
  @override
  List<DBTableField<dynamic>> get fields => [idDriver, licensePlate, hasRegistry, municipality];
  
  @override
  Driver Function(Map<String, Object?> json) get modelFromJson => Driver.fromJson;

  @override
  String get tableName => "Driver";
}