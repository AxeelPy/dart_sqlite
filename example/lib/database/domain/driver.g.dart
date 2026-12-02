// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'driver.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_Driver _$DriverFromJson(Map<String, dynamic> json) => _Driver(
  driverId: (json['idDriver'] as num).toInt(),
  municipality: Municipality.fromJson(
    json['municipality'] as Map<String, dynamic>,
  ),
  licensePlate: json['licensePlate'] as String,
  hasRegistry: json['hasRegistry'] as bool,
);

Map<String, dynamic> _$DriverToJson(_Driver instance) => <String, dynamic>{
  'idDriver': instance.driverId,
  'municipality': instance.municipality,
  'licensePlate': instance.licensePlate,
  'hasRegistry': instance.hasRegistry,
};
