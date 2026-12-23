import 'package:example/database/domain/municipality.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'driver.freezed.dart';
part 'driver.g.dart';

@freezed
sealed class Driver with _$Driver {
  const factory Driver({
    @JsonKey(name: "idDriver") required int driverId,
    required Municipality municipality,
    required String licensePlate,
    required bool hasRegistry,
  }) = _Driver;

  factory Driver.fromJson(Map<String, dynamic> json) => _$DriverFromJson(json);

}