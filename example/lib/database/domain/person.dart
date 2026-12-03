import 'package:example/database/domain/driver.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'person.freezed.dart';
part 'person.g.dart';

enum Gender {
  man,
  woman
}

/// Person model
@freezed
sealed class Person with _$Person {

  const factory Person({
    required int id,
    required String name,
    required Driver driver,  
    required Gender gender,
    required List<DateTime> crashHistory
  }) = _Person;

  factory Person.fromJson(Map<String, Object?> json) => _$PersonFromJson(json);

}