import 'package:dart_sqldb/dart_sqldb.dart';
import 'package:example/database/domain/municipality.dart';

class IMunicipality extends DBTable<Municipality> {
  final id = DBTableField("id", types: [FieldAttrs.integer, FieldAttrs.primary]);
  final name = DBTableField("name", types: [FieldAttrs.string, FieldAttrs.unique]);

  @override
  get fields => [
    id,
    name,
  ];

  @override
  get modelFromJson => Municipality.fromJson;

  @override
  String get tableName => "Municipality";
}