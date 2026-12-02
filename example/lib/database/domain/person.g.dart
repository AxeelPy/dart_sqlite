// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'person.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Person _$PersonFromJson(Map<String, dynamic> json) => _Person(
  id: (json['id'] as num).toInt(),
  name: json['name'] as String,
  driver: Driver.fromJson(json['driver'] as Map<String, dynamic>),
  gender: immutableJson(json['gender']),
  crashHistory: immutableJson(json['crashHistory']),
);

Map<String, dynamic> _$PersonToJson(_Person instance) => <String, dynamic>{
  'id': instance.id,
  'name': instance.name,
  'driver': instance.driver,
  'gender': immutableJson(instance.gender),
  'crashHistory': instance.crashHistory
      .map((e) => e.toIso8601String())
      .toList(),
};
