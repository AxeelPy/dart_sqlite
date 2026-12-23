import 'package:freezed_annotation/freezed_annotation.dart';

part 'municipality.freezed.dart';
part 'municipality.g.dart';

@freezed
sealed class Municipality with _$Municipality {
  const factory Municipality({
    required int id,
    required String name,
  }) = _Municipality;

  factory Municipality.fromJson(Map<String, Object?> json) => _$MunicipalityFromJson(json);
}