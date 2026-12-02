import 'package:dart_sqldb/dart_sqldb.dart';
import 'package:example/database/domain/driver.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'person.freezed.dart';
part 'person.g.dart';

enum Gender {
  man,
  woman
}

/// Person model
/// 
/// crashHistory has a @JsonKey that override the [fromJson] method to only cast the variable, since fetching from the DB already parses the variable\
/// You can also create a custom .fromJson that does parse it, if a network request for example returns a string list to be converted to datetime
@freezed
sealed class Person with _$Person {

  const factory Person({
    required int id,
    required String name,
    required Driver driver,  
    @JsonKey(fromJson: immutableJson<Gender>, toJson: immutableJson<Gender>) required Gender gender,
    @JsonKey(fromJson: immutableJson<List<DateTime>>) required List<DateTime> crashHistory
  }) = _Person;

  factory Person.fromJson(Map<String, Object?> json) => _$PersonFromJson(json);

}