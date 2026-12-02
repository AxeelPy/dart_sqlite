// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'person.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Person {

 int get id; String get name; Driver get driver;@JsonKey(fromJson: immutableJson<Gender>, toJson: immutableJson<Gender>) Gender get gender;@JsonKey(fromJson: immutableJson<List<DateTime>>) List<DateTime> get crashHistory;
/// Create a copy of Person
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PersonCopyWith<Person> get copyWith => _$PersonCopyWithImpl<Person>(this as Person, _$identity);

  /// Serializes this Person to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Person&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.driver, driver) || other.driver == driver)&&(identical(other.gender, gender) || other.gender == gender)&&const DeepCollectionEquality().equals(other.crashHistory, crashHistory));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,driver,gender,const DeepCollectionEquality().hash(crashHistory));

@override
String toString() {
  return 'Person(id: $id, name: $name, driver: $driver, gender: $gender, crashHistory: $crashHistory)';
}


}

/// @nodoc
abstract mixin class $PersonCopyWith<$Res>  {
  factory $PersonCopyWith(Person value, $Res Function(Person) _then) = _$PersonCopyWithImpl;
@useResult
$Res call({
 int id, String name, Driver driver,@JsonKey(fromJson: immutableJson<Gender>, toJson: immutableJson<Gender>) Gender gender,@JsonKey(fromJson: immutableJson<List<DateTime>>) List<DateTime> crashHistory
});


$DriverCopyWith<$Res> get driver;

}
/// @nodoc
class _$PersonCopyWithImpl<$Res>
    implements $PersonCopyWith<$Res> {
  _$PersonCopyWithImpl(this._self, this._then);

  final Person _self;
  final $Res Function(Person) _then;

/// Create a copy of Person
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? driver = null,Object? gender = null,Object? crashHistory = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,driver: null == driver ? _self.driver : driver // ignore: cast_nullable_to_non_nullable
as Driver,gender: null == gender ? _self.gender : gender // ignore: cast_nullable_to_non_nullable
as Gender,crashHistory: null == crashHistory ? _self.crashHistory : crashHistory // ignore: cast_nullable_to_non_nullable
as List<DateTime>,
  ));
}
/// Create a copy of Person
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DriverCopyWith<$Res> get driver {
  
  return $DriverCopyWith<$Res>(_self.driver, (value) {
    return _then(_self.copyWith(driver: value));
  });
}
}


/// Adds pattern-matching-related methods to [Person].
extension PersonPatterns on Person {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Person value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Person() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Person value)  $default,){
final _that = this;
switch (_that) {
case _Person():
return $default(_that);}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Person value)?  $default,){
final _that = this;
switch (_that) {
case _Person() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  String name,  Driver driver, @JsonKey(fromJson: immutableJson<Gender>, toJson: immutableJson<Gender>)  Gender gender, @JsonKey(fromJson: immutableJson<List<DateTime>>)  List<DateTime> crashHistory)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Person() when $default != null:
return $default(_that.id,_that.name,_that.driver,_that.gender,_that.crashHistory);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  String name,  Driver driver, @JsonKey(fromJson: immutableJson<Gender>, toJson: immutableJson<Gender>)  Gender gender, @JsonKey(fromJson: immutableJson<List<DateTime>>)  List<DateTime> crashHistory)  $default,) {final _that = this;
switch (_that) {
case _Person():
return $default(_that.id,_that.name,_that.driver,_that.gender,_that.crashHistory);}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  String name,  Driver driver, @JsonKey(fromJson: immutableJson<Gender>, toJson: immutableJson<Gender>)  Gender gender, @JsonKey(fromJson: immutableJson<List<DateTime>>)  List<DateTime> crashHistory)?  $default,) {final _that = this;
switch (_that) {
case _Person() when $default != null:
return $default(_that.id,_that.name,_that.driver,_that.gender,_that.crashHistory);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Person implements Person {
  const _Person({required this.id, required this.name, required this.driver, @JsonKey(fromJson: immutableJson<Gender>, toJson: immutableJson<Gender>) required this.gender, @JsonKey(fromJson: immutableJson<List<DateTime>>) required final  List<DateTime> crashHistory}): _crashHistory = crashHistory;
  factory _Person.fromJson(Map<String, dynamic> json) => _$PersonFromJson(json);

@override final  int id;
@override final  String name;
@override final  Driver driver;
@override@JsonKey(fromJson: immutableJson<Gender>, toJson: immutableJson<Gender>) final  Gender gender;
 final  List<DateTime> _crashHistory;
@override@JsonKey(fromJson: immutableJson<List<DateTime>>) List<DateTime> get crashHistory {
  if (_crashHistory is EqualUnmodifiableListView) return _crashHistory;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_crashHistory);
}


/// Create a copy of Person
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PersonCopyWith<_Person> get copyWith => __$PersonCopyWithImpl<_Person>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PersonToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Person&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.driver, driver) || other.driver == driver)&&(identical(other.gender, gender) || other.gender == gender)&&const DeepCollectionEquality().equals(other._crashHistory, _crashHistory));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,name,driver,gender,const DeepCollectionEquality().hash(_crashHistory));

@override
String toString() {
  return 'Person(id: $id, name: $name, driver: $driver, gender: $gender, crashHistory: $crashHistory)';
}


}

/// @nodoc
abstract mixin class _$PersonCopyWith<$Res> implements $PersonCopyWith<$Res> {
  factory _$PersonCopyWith(_Person value, $Res Function(_Person) _then) = __$PersonCopyWithImpl;
@override @useResult
$Res call({
 int id, String name, Driver driver,@JsonKey(fromJson: immutableJson<Gender>, toJson: immutableJson<Gender>) Gender gender,@JsonKey(fromJson: immutableJson<List<DateTime>>) List<DateTime> crashHistory
});


@override $DriverCopyWith<$Res> get driver;

}
/// @nodoc
class __$PersonCopyWithImpl<$Res>
    implements _$PersonCopyWith<$Res> {
  __$PersonCopyWithImpl(this._self, this._then);

  final _Person _self;
  final $Res Function(_Person) _then;

/// Create a copy of Person
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? driver = null,Object? gender = null,Object? crashHistory = null,}) {
  return _then(_Person(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,driver: null == driver ? _self.driver : driver // ignore: cast_nullable_to_non_nullable
as Driver,gender: null == gender ? _self.gender : gender // ignore: cast_nullable_to_non_nullable
as Gender,crashHistory: null == crashHistory ? _self._crashHistory : crashHistory // ignore: cast_nullable_to_non_nullable
as List<DateTime>,
  ));
}

/// Create a copy of Person
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$DriverCopyWith<$Res> get driver {
  
  return $DriverCopyWith<$Res>(_self.driver, (value) {
    return _then(_self.copyWith(driver: value));
  });
}
}

// dart format on
