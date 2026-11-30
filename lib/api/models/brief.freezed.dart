// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'brief.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Brief {

/// Local date, `YYYY-MM-DD`.
 String get date; int? get uptimeS; DateTime? get bootedAt; int? get openIncidents; List<BriefIncident> get incidents; int? get updatesCount; DateTime? get updatesCheckedAt; BriefWater? get water; String? get llamaState; String? get hermesState; List<String> get missing;/// Written this long after its time: the desktop was off then (N74).
 int? get lateByS;/// The machine's own state (C1, API 26); null from an older server and
/// when the desktop's helper did not answer.
 BriefMachine? get machine;/// The alerts firing when it was written (C3, API 28); null from an
/// older server and with alerts off.
 BriefAlerts? get alerts;
/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BriefCopyWith<Brief> get copyWith => _$BriefCopyWithImpl<Brief>(this as Brief, _$identity);

  /// Serializes this Brief to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Brief&&(identical(other.date, date) || other.date == date)&&(identical(other.uptimeS, uptimeS) || other.uptimeS == uptimeS)&&(identical(other.bootedAt, bootedAt) || other.bootedAt == bootedAt)&&(identical(other.openIncidents, openIncidents) || other.openIncidents == openIncidents)&&const DeepCollectionEquality().equals(other.incidents, incidents)&&(identical(other.updatesCount, updatesCount) || other.updatesCount == updatesCount)&&(identical(other.updatesCheckedAt, updatesCheckedAt) || other.updatesCheckedAt == updatesCheckedAt)&&(identical(other.water, water) || other.water == water)&&(identical(other.llamaState, llamaState) || other.llamaState == llamaState)&&(identical(other.hermesState, hermesState) || other.hermesState == hermesState)&&const DeepCollectionEquality().equals(other.missing, missing)&&(identical(other.lateByS, lateByS) || other.lateByS == lateByS)&&(identical(other.machine, machine) || other.machine == machine)&&(identical(other.alerts, alerts) || other.alerts == alerts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,date,uptimeS,bootedAt,openIncidents,const DeepCollectionEquality().hash(incidents),updatesCount,updatesCheckedAt,water,llamaState,hermesState,const DeepCollectionEquality().hash(missing),lateByS,machine,alerts);

@override
String toString() {
  return 'Brief(date: $date, uptimeS: $uptimeS, bootedAt: $bootedAt, openIncidents: $openIncidents, incidents: $incidents, updatesCount: $updatesCount, updatesCheckedAt: $updatesCheckedAt, water: $water, llamaState: $llamaState, hermesState: $hermesState, missing: $missing, lateByS: $lateByS, machine: $machine, alerts: $alerts)';
}


}

/// @nodoc
abstract mixin class $BriefCopyWith<$Res>  {
  factory $BriefCopyWith(Brief value, $Res Function(Brief) _then) = _$BriefCopyWithImpl;
@useResult
$Res call({
 String date, int? uptimeS, DateTime? bootedAt, int? openIncidents, List<BriefIncident> incidents, int? updatesCount, DateTime? updatesCheckedAt, BriefWater? water, String? llamaState, String? hermesState, List<String> missing, int? lateByS, BriefMachine? machine, BriefAlerts? alerts
});


$BriefWaterCopyWith<$Res>? get water;$BriefMachineCopyWith<$Res>? get machine;$BriefAlertsCopyWith<$Res>? get alerts;

}
/// @nodoc
class _$BriefCopyWithImpl<$Res>
    implements $BriefCopyWith<$Res> {
  _$BriefCopyWithImpl(this._self, this._then);

  final Brief _self;
  final $Res Function(Brief) _then;

/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? date = null,Object? uptimeS = freezed,Object? bootedAt = freezed,Object? openIncidents = freezed,Object? incidents = null,Object? updatesCount = freezed,Object? updatesCheckedAt = freezed,Object? water = freezed,Object? llamaState = freezed,Object? hermesState = freezed,Object? missing = null,Object? lateByS = freezed,Object? machine = freezed,Object? alerts = freezed,}) {
  return _then(_self.copyWith(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,uptimeS: freezed == uptimeS ? _self.uptimeS : uptimeS // ignore: cast_nullable_to_non_nullable
as int?,bootedAt: freezed == bootedAt ? _self.bootedAt : bootedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,openIncidents: freezed == openIncidents ? _self.openIncidents : openIncidents // ignore: cast_nullable_to_non_nullable
as int?,incidents: null == incidents ? _self.incidents : incidents // ignore: cast_nullable_to_non_nullable
as List<BriefIncident>,updatesCount: freezed == updatesCount ? _self.updatesCount : updatesCount // ignore: cast_nullable_to_non_nullable
as int?,updatesCheckedAt: freezed == updatesCheckedAt ? _self.updatesCheckedAt : updatesCheckedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,water: freezed == water ? _self.water : water // ignore: cast_nullable_to_non_nullable
as BriefWater?,llamaState: freezed == llamaState ? _self.llamaState : llamaState // ignore: cast_nullable_to_non_nullable
as String?,hermesState: freezed == hermesState ? _self.hermesState : hermesState // ignore: cast_nullable_to_non_nullable
as String?,missing: null == missing ? _self.missing : missing // ignore: cast_nullable_to_non_nullable
as List<String>,lateByS: freezed == lateByS ? _self.lateByS : lateByS // ignore: cast_nullable_to_non_nullable
as int?,machine: freezed == machine ? _self.machine : machine // ignore: cast_nullable_to_non_nullable
as BriefMachine?,alerts: freezed == alerts ? _self.alerts : alerts // ignore: cast_nullable_to_non_nullable
as BriefAlerts?,
  ));
}
/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BriefWaterCopyWith<$Res>? get water {
    if (_self.water == null) {
    return null;
  }

  return $BriefWaterCopyWith<$Res>(_self.water!, (value) {
    return _then(_self.copyWith(water: value));
  });
}/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BriefMachineCopyWith<$Res>? get machine {
    if (_self.machine == null) {
    return null;
  }

  return $BriefMachineCopyWith<$Res>(_self.machine!, (value) {
    return _then(_self.copyWith(machine: value));
  });
}/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BriefAlertsCopyWith<$Res>? get alerts {
    if (_self.alerts == null) {
    return null;
  }

  return $BriefAlertsCopyWith<$Res>(_self.alerts!, (value) {
    return _then(_self.copyWith(alerts: value));
  });
}
}


/// Adds pattern-matching-related methods to [Brief].
extension BriefPatterns on Brief {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Brief value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Brief() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Brief value)  $default,){
final _that = this;
switch (_that) {
case _Brief():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Brief value)?  $default,){
final _that = this;
switch (_that) {
case _Brief() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String date,  int? uptimeS,  DateTime? bootedAt,  int? openIncidents,  List<BriefIncident> incidents,  int? updatesCount,  DateTime? updatesCheckedAt,  BriefWater? water,  String? llamaState,  String? hermesState,  List<String> missing,  int? lateByS,  BriefMachine? machine,  BriefAlerts? alerts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Brief() when $default != null:
return $default(_that.date,_that.uptimeS,_that.bootedAt,_that.openIncidents,_that.incidents,_that.updatesCount,_that.updatesCheckedAt,_that.water,_that.llamaState,_that.hermesState,_that.missing,_that.lateByS,_that.machine,_that.alerts);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String date,  int? uptimeS,  DateTime? bootedAt,  int? openIncidents,  List<BriefIncident> incidents,  int? updatesCount,  DateTime? updatesCheckedAt,  BriefWater? water,  String? llamaState,  String? hermesState,  List<String> missing,  int? lateByS,  BriefMachine? machine,  BriefAlerts? alerts)  $default,) {final _that = this;
switch (_that) {
case _Brief():
return $default(_that.date,_that.uptimeS,_that.bootedAt,_that.openIncidents,_that.incidents,_that.updatesCount,_that.updatesCheckedAt,_that.water,_that.llamaState,_that.hermesState,_that.missing,_that.lateByS,_that.machine,_that.alerts);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String date,  int? uptimeS,  DateTime? bootedAt,  int? openIncidents,  List<BriefIncident> incidents,  int? updatesCount,  DateTime? updatesCheckedAt,  BriefWater? water,  String? llamaState,  String? hermesState,  List<String> missing,  int? lateByS,  BriefMachine? machine,  BriefAlerts? alerts)?  $default,) {final _that = this;
switch (_that) {
case _Brief() when $default != null:
return $default(_that.date,_that.uptimeS,_that.bootedAt,_that.openIncidents,_that.incidents,_that.updatesCount,_that.updatesCheckedAt,_that.water,_that.llamaState,_that.hermesState,_that.missing,_that.lateByS,_that.machine,_that.alerts);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Brief implements Brief {
  const _Brief({required this.date, this.uptimeS, this.bootedAt, this.openIncidents, final  List<BriefIncident> incidents = const <BriefIncident>[], this.updatesCount, this.updatesCheckedAt, this.water, this.llamaState, this.hermesState, final  List<String> missing = const <String>[], this.lateByS, this.machine, this.alerts}): _incidents = incidents,_missing = missing;
  factory _Brief.fromJson(Map<String, dynamic> json) => _$BriefFromJson(json);

/// Local date, `YYYY-MM-DD`.
@override final  String date;
@override final  int? uptimeS;
@override final  DateTime? bootedAt;
@override final  int? openIncidents;
 final  List<BriefIncident> _incidents;
@override@JsonKey() List<BriefIncident> get incidents {
  if (_incidents is EqualUnmodifiableListView) return _incidents;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_incidents);
}

@override final  int? updatesCount;
@override final  DateTime? updatesCheckedAt;
@override final  BriefWater? water;
@override final  String? llamaState;
@override final  String? hermesState;
 final  List<String> _missing;
@override@JsonKey() List<String> get missing {
  if (_missing is EqualUnmodifiableListView) return _missing;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_missing);
}

/// Written this long after its time: the desktop was off then (N74).
@override final  int? lateByS;
/// The machine's own state (C1, API 26); null from an older server and
/// when the desktop's helper did not answer.
@override final  BriefMachine? machine;
/// The alerts firing when it was written (C3, API 28); null from an
/// older server and with alerts off.
@override final  BriefAlerts? alerts;

/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BriefCopyWith<_Brief> get copyWith => __$BriefCopyWithImpl<_Brief>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BriefToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _Brief&&(identical(other.date, date) || other.date == date)&&(identical(other.uptimeS, uptimeS) || other.uptimeS == uptimeS)&&(identical(other.bootedAt, bootedAt) || other.bootedAt == bootedAt)&&(identical(other.openIncidents, openIncidents) || other.openIncidents == openIncidents)&&const DeepCollectionEquality().equals(other._incidents, _incidents)&&(identical(other.updatesCount, updatesCount) || other.updatesCount == updatesCount)&&(identical(other.updatesCheckedAt, updatesCheckedAt) || other.updatesCheckedAt == updatesCheckedAt)&&(identical(other.water, water) || other.water == water)&&(identical(other.llamaState, llamaState) || other.llamaState == llamaState)&&(identical(other.hermesState, hermesState) || other.hermesState == hermesState)&&const DeepCollectionEquality().equals(other._missing, _missing)&&(identical(other.lateByS, lateByS) || other.lateByS == lateByS)&&(identical(other.machine, machine) || other.machine == machine)&&(identical(other.alerts, alerts) || other.alerts == alerts));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,date,uptimeS,bootedAt,openIncidents,const DeepCollectionEquality().hash(_incidents),updatesCount,updatesCheckedAt,water,llamaState,hermesState,const DeepCollectionEquality().hash(_missing),lateByS,machine,alerts);

@override
String toString() {
  return 'Brief(date: $date, uptimeS: $uptimeS, bootedAt: $bootedAt, openIncidents: $openIncidents, incidents: $incidents, updatesCount: $updatesCount, updatesCheckedAt: $updatesCheckedAt, water: $water, llamaState: $llamaState, hermesState: $hermesState, missing: $missing, lateByS: $lateByS, machine: $machine, alerts: $alerts)';
}


}

/// @nodoc
abstract mixin class _$BriefCopyWith<$Res> implements $BriefCopyWith<$Res> {
  factory _$BriefCopyWith(_Brief value, $Res Function(_Brief) _then) = __$BriefCopyWithImpl;
@override @useResult
$Res call({
 String date, int? uptimeS, DateTime? bootedAt, int? openIncidents, List<BriefIncident> incidents, int? updatesCount, DateTime? updatesCheckedAt, BriefWater? water, String? llamaState, String? hermesState, List<String> missing, int? lateByS, BriefMachine? machine, BriefAlerts? alerts
});


@override $BriefWaterCopyWith<$Res>? get water;@override $BriefMachineCopyWith<$Res>? get machine;@override $BriefAlertsCopyWith<$Res>? get alerts;

}
/// @nodoc
class __$BriefCopyWithImpl<$Res>
    implements _$BriefCopyWith<$Res> {
  __$BriefCopyWithImpl(this._self, this._then);

  final _Brief _self;
  final $Res Function(_Brief) _then;

/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? date = null,Object? uptimeS = freezed,Object? bootedAt = freezed,Object? openIncidents = freezed,Object? incidents = null,Object? updatesCount = freezed,Object? updatesCheckedAt = freezed,Object? water = freezed,Object? llamaState = freezed,Object? hermesState = freezed,Object? missing = null,Object? lateByS = freezed,Object? machine = freezed,Object? alerts = freezed,}) {
  return _then(_Brief(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,uptimeS: freezed == uptimeS ? _self.uptimeS : uptimeS // ignore: cast_nullable_to_non_nullable
as int?,bootedAt: freezed == bootedAt ? _self.bootedAt : bootedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,openIncidents: freezed == openIncidents ? _self.openIncidents : openIncidents // ignore: cast_nullable_to_non_nullable
as int?,incidents: null == incidents ? _self._incidents : incidents // ignore: cast_nullable_to_non_nullable
as List<BriefIncident>,updatesCount: freezed == updatesCount ? _self.updatesCount : updatesCount // ignore: cast_nullable_to_non_nullable
as int?,updatesCheckedAt: freezed == updatesCheckedAt ? _self.updatesCheckedAt : updatesCheckedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,water: freezed == water ? _self.water : water // ignore: cast_nullable_to_non_nullable
as BriefWater?,llamaState: freezed == llamaState ? _self.llamaState : llamaState // ignore: cast_nullable_to_non_nullable
as String?,hermesState: freezed == hermesState ? _self.hermesState : hermesState // ignore: cast_nullable_to_non_nullable
as String?,missing: null == missing ? _self._missing : missing // ignore: cast_nullable_to_non_nullable
as List<String>,lateByS: freezed == lateByS ? _self.lateByS : lateByS // ignore: cast_nullable_to_non_nullable
as int?,machine: freezed == machine ? _self.machine : machine // ignore: cast_nullable_to_non_nullable
as BriefMachine?,alerts: freezed == alerts ? _self.alerts : alerts // ignore: cast_nullable_to_non_nullable
as BriefAlerts?,
  ));
}

/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BriefWaterCopyWith<$Res>? get water {
    if (_self.water == null) {
    return null;
  }

  return $BriefWaterCopyWith<$Res>(_self.water!, (value) {
    return _then(_self.copyWith(water: value));
  });
}/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BriefMachineCopyWith<$Res>? get machine {
    if (_self.machine == null) {
    return null;
  }

  return $BriefMachineCopyWith<$Res>(_self.machine!, (value) {
    return _then(_self.copyWith(machine: value));
  });
}/// Create a copy of Brief
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$BriefAlertsCopyWith<$Res>? get alerts {
    if (_self.alerts == null) {
    return null;
  }

  return $BriefAlertsCopyWith<$Res>(_self.alerts!, (value) {
    return _then(_self.copyWith(alerts: value));
  });
}
}


/// @nodoc
mixin _$BriefIncident {

 String get id;/// `detected` | `alerted` | `resolved`.
 String get state; String? get job; String? get error; String? get lastSeen;
/// Create a copy of BriefIncident
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BriefIncidentCopyWith<BriefIncident> get copyWith => _$BriefIncidentCopyWithImpl<BriefIncident>(this as BriefIncident, _$identity);

  /// Serializes this BriefIncident to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BriefIncident&&(identical(other.id, id) || other.id == id)&&(identical(other.state, state) || other.state == state)&&(identical(other.job, job) || other.job == job)&&(identical(other.error, error) || other.error == error)&&(identical(other.lastSeen, lastSeen) || other.lastSeen == lastSeen));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,state,job,error,lastSeen);

@override
String toString() {
  return 'BriefIncident(id: $id, state: $state, job: $job, error: $error, lastSeen: $lastSeen)';
}


}

/// @nodoc
abstract mixin class $BriefIncidentCopyWith<$Res>  {
  factory $BriefIncidentCopyWith(BriefIncident value, $Res Function(BriefIncident) _then) = _$BriefIncidentCopyWithImpl;
@useResult
$Res call({
 String id, String state, String? job, String? error, String? lastSeen
});




}
/// @nodoc
class _$BriefIncidentCopyWithImpl<$Res>
    implements $BriefIncidentCopyWith<$Res> {
  _$BriefIncidentCopyWithImpl(this._self, this._then);

  final BriefIncident _self;
  final $Res Function(BriefIncident) _then;

/// Create a copy of BriefIncident
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? state = null,Object? job = freezed,Object? error = freezed,Object? lastSeen = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,job: freezed == job ? _self.job : job // ignore: cast_nullable_to_non_nullable
as String?,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,lastSeen: freezed == lastSeen ? _self.lastSeen : lastSeen // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [BriefIncident].
extension BriefIncidentPatterns on BriefIncident {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BriefIncident value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BriefIncident() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BriefIncident value)  $default,){
final _that = this;
switch (_that) {
case _BriefIncident():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BriefIncident value)?  $default,){
final _that = this;
switch (_that) {
case _BriefIncident() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String state,  String? job,  String? error,  String? lastSeen)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BriefIncident() when $default != null:
return $default(_that.id,_that.state,_that.job,_that.error,_that.lastSeen);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String state,  String? job,  String? error,  String? lastSeen)  $default,) {final _that = this;
switch (_that) {
case _BriefIncident():
return $default(_that.id,_that.state,_that.job,_that.error,_that.lastSeen);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String state,  String? job,  String? error,  String? lastSeen)?  $default,) {final _that = this;
switch (_that) {
case _BriefIncident() when $default != null:
return $default(_that.id,_that.state,_that.job,_that.error,_that.lastSeen);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BriefIncident implements BriefIncident {
  const _BriefIncident({required this.id, required this.state, this.job, this.error, this.lastSeen});
  factory _BriefIncident.fromJson(Map<String, dynamic> json) => _$BriefIncidentFromJson(json);

@override final  String id;
/// `detected` | `alerted` | `resolved`.
@override final  String state;
@override final  String? job;
@override final  String? error;
@override final  String? lastSeen;

/// Create a copy of BriefIncident
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BriefIncidentCopyWith<_BriefIncident> get copyWith => __$BriefIncidentCopyWithImpl<_BriefIncident>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BriefIncidentToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BriefIncident&&(identical(other.id, id) || other.id == id)&&(identical(other.state, state) || other.state == state)&&(identical(other.job, job) || other.job == job)&&(identical(other.error, error) || other.error == error)&&(identical(other.lastSeen, lastSeen) || other.lastSeen == lastSeen));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,id,state,job,error,lastSeen);

@override
String toString() {
  return 'BriefIncident(id: $id, state: $state, job: $job, error: $error, lastSeen: $lastSeen)';
}


}

/// @nodoc
abstract mixin class _$BriefIncidentCopyWith<$Res> implements $BriefIncidentCopyWith<$Res> {
  factory _$BriefIncidentCopyWith(_BriefIncident value, $Res Function(_BriefIncident) _then) = __$BriefIncidentCopyWithImpl;
@override @useResult
$Res call({
 String id, String state, String? job, String? error, String? lastSeen
});




}
/// @nodoc
class __$BriefIncidentCopyWithImpl<$Res>
    implements _$BriefIncidentCopyWith<$Res> {
  __$BriefIncidentCopyWithImpl(this._self, this._then);

  final _BriefIncident _self;
  final $Res Function(_BriefIncident) _then;

/// Create a copy of BriefIncident
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? state = null,Object? job = freezed,Object? error = freezed,Object? lastSeen = freezed,}) {
  return _then(_BriefIncident(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,job: freezed == job ? _self.job : job // ignore: cast_nullable_to_non_nullable
as String?,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,lastSeen: freezed == lastSeen ? _self.lastSeen : lastSeen // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$BriefWater {

 String? get station; double? get levelCm; double? get lakeAvgCm;@JsonKey(name: 'trend_cm_24h') double? get trendCm24h;@JsonKey(name: 'lake_avg_trend_cm_24h') double? get lakeAvgTrendCm24h; String? get measuredAt;
/// Create a copy of BriefWater
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BriefWaterCopyWith<BriefWater> get copyWith => _$BriefWaterCopyWithImpl<BriefWater>(this as BriefWater, _$identity);

  /// Serializes this BriefWater to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BriefWater&&(identical(other.station, station) || other.station == station)&&(identical(other.levelCm, levelCm) || other.levelCm == levelCm)&&(identical(other.lakeAvgCm, lakeAvgCm) || other.lakeAvgCm == lakeAvgCm)&&(identical(other.trendCm24h, trendCm24h) || other.trendCm24h == trendCm24h)&&(identical(other.lakeAvgTrendCm24h, lakeAvgTrendCm24h) || other.lakeAvgTrendCm24h == lakeAvgTrendCm24h)&&(identical(other.measuredAt, measuredAt) || other.measuredAt == measuredAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,station,levelCm,lakeAvgCm,trendCm24h,lakeAvgTrendCm24h,measuredAt);

@override
String toString() {
  return 'BriefWater(station: $station, levelCm: $levelCm, lakeAvgCm: $lakeAvgCm, trendCm24h: $trendCm24h, lakeAvgTrendCm24h: $lakeAvgTrendCm24h, measuredAt: $measuredAt)';
}


}

/// @nodoc
abstract mixin class $BriefWaterCopyWith<$Res>  {
  factory $BriefWaterCopyWith(BriefWater value, $Res Function(BriefWater) _then) = _$BriefWaterCopyWithImpl;
@useResult
$Res call({
 String? station, double? levelCm, double? lakeAvgCm,@JsonKey(name: 'trend_cm_24h') double? trendCm24h,@JsonKey(name: 'lake_avg_trend_cm_24h') double? lakeAvgTrendCm24h, String? measuredAt
});




}
/// @nodoc
class _$BriefWaterCopyWithImpl<$Res>
    implements $BriefWaterCopyWith<$Res> {
  _$BriefWaterCopyWithImpl(this._self, this._then);

  final BriefWater _self;
  final $Res Function(BriefWater) _then;

/// Create a copy of BriefWater
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? station = freezed,Object? levelCm = freezed,Object? lakeAvgCm = freezed,Object? trendCm24h = freezed,Object? lakeAvgTrendCm24h = freezed,Object? measuredAt = freezed,}) {
  return _then(_self.copyWith(
station: freezed == station ? _self.station : station // ignore: cast_nullable_to_non_nullable
as String?,levelCm: freezed == levelCm ? _self.levelCm : levelCm // ignore: cast_nullable_to_non_nullable
as double?,lakeAvgCm: freezed == lakeAvgCm ? _self.lakeAvgCm : lakeAvgCm // ignore: cast_nullable_to_non_nullable
as double?,trendCm24h: freezed == trendCm24h ? _self.trendCm24h : trendCm24h // ignore: cast_nullable_to_non_nullable
as double?,lakeAvgTrendCm24h: freezed == lakeAvgTrendCm24h ? _self.lakeAvgTrendCm24h : lakeAvgTrendCm24h // ignore: cast_nullable_to_non_nullable
as double?,measuredAt: freezed == measuredAt ? _self.measuredAt : measuredAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [BriefWater].
extension BriefWaterPatterns on BriefWater {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BriefWater value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BriefWater() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BriefWater value)  $default,){
final _that = this;
switch (_that) {
case _BriefWater():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BriefWater value)?  $default,){
final _that = this;
switch (_that) {
case _BriefWater() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String? station,  double? levelCm,  double? lakeAvgCm, @JsonKey(name: 'trend_cm_24h')  double? trendCm24h, @JsonKey(name: 'lake_avg_trend_cm_24h')  double? lakeAvgTrendCm24h,  String? measuredAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BriefWater() when $default != null:
return $default(_that.station,_that.levelCm,_that.lakeAvgCm,_that.trendCm24h,_that.lakeAvgTrendCm24h,_that.measuredAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String? station,  double? levelCm,  double? lakeAvgCm, @JsonKey(name: 'trend_cm_24h')  double? trendCm24h, @JsonKey(name: 'lake_avg_trend_cm_24h')  double? lakeAvgTrendCm24h,  String? measuredAt)  $default,) {final _that = this;
switch (_that) {
case _BriefWater():
return $default(_that.station,_that.levelCm,_that.lakeAvgCm,_that.trendCm24h,_that.lakeAvgTrendCm24h,_that.measuredAt);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String? station,  double? levelCm,  double? lakeAvgCm, @JsonKey(name: 'trend_cm_24h')  double? trendCm24h, @JsonKey(name: 'lake_avg_trend_cm_24h')  double? lakeAvgTrendCm24h,  String? measuredAt)?  $default,) {final _that = this;
switch (_that) {
case _BriefWater() when $default != null:
return $default(_that.station,_that.levelCm,_that.lakeAvgCm,_that.trendCm24h,_that.lakeAvgTrendCm24h,_that.measuredAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BriefWater implements BriefWater {
  const _BriefWater({this.station, this.levelCm, this.lakeAvgCm, @JsonKey(name: 'trend_cm_24h') this.trendCm24h, @JsonKey(name: 'lake_avg_trend_cm_24h') this.lakeAvgTrendCm24h, this.measuredAt});
  factory _BriefWater.fromJson(Map<String, dynamic> json) => _$BriefWaterFromJson(json);

@override final  String? station;
@override final  double? levelCm;
@override final  double? lakeAvgCm;
@override@JsonKey(name: 'trend_cm_24h') final  double? trendCm24h;
@override@JsonKey(name: 'lake_avg_trend_cm_24h') final  double? lakeAvgTrendCm24h;
@override final  String? measuredAt;

/// Create a copy of BriefWater
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BriefWaterCopyWith<_BriefWater> get copyWith => __$BriefWaterCopyWithImpl<_BriefWater>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BriefWaterToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BriefWater&&(identical(other.station, station) || other.station == station)&&(identical(other.levelCm, levelCm) || other.levelCm == levelCm)&&(identical(other.lakeAvgCm, lakeAvgCm) || other.lakeAvgCm == lakeAvgCm)&&(identical(other.trendCm24h, trendCm24h) || other.trendCm24h == trendCm24h)&&(identical(other.lakeAvgTrendCm24h, lakeAvgTrendCm24h) || other.lakeAvgTrendCm24h == lakeAvgTrendCm24h)&&(identical(other.measuredAt, measuredAt) || other.measuredAt == measuredAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,station,levelCm,lakeAvgCm,trendCm24h,lakeAvgTrendCm24h,measuredAt);

@override
String toString() {
  return 'BriefWater(station: $station, levelCm: $levelCm, lakeAvgCm: $lakeAvgCm, trendCm24h: $trendCm24h, lakeAvgTrendCm24h: $lakeAvgTrendCm24h, measuredAt: $measuredAt)';
}


}

/// @nodoc
abstract mixin class _$BriefWaterCopyWith<$Res> implements $BriefWaterCopyWith<$Res> {
  factory _$BriefWaterCopyWith(_BriefWater value, $Res Function(_BriefWater) _then) = __$BriefWaterCopyWithImpl;
@override @useResult
$Res call({
 String? station, double? levelCm, double? lakeAvgCm,@JsonKey(name: 'trend_cm_24h') double? trendCm24h,@JsonKey(name: 'lake_avg_trend_cm_24h') double? lakeAvgTrendCm24h, String? measuredAt
});




}
/// @nodoc
class __$BriefWaterCopyWithImpl<$Res>
    implements _$BriefWaterCopyWith<$Res> {
  __$BriefWaterCopyWithImpl(this._self, this._then);

  final _BriefWater _self;
  final $Res Function(_BriefWater) _then;

/// Create a copy of BriefWater
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? station = freezed,Object? levelCm = freezed,Object? lakeAvgCm = freezed,Object? trendCm24h = freezed,Object? lakeAvgTrendCm24h = freezed,Object? measuredAt = freezed,}) {
  return _then(_BriefWater(
station: freezed == station ? _self.station : station // ignore: cast_nullable_to_non_nullable
as String?,levelCm: freezed == levelCm ? _self.levelCm : levelCm // ignore: cast_nullable_to_non_nullable
as double?,lakeAvgCm: freezed == lakeAvgCm ? _self.lakeAvgCm : lakeAvgCm // ignore: cast_nullable_to_non_nullable
as double?,trendCm24h: freezed == trendCm24h ? _self.trendCm24h : trendCm24h // ignore: cast_nullable_to_non_nullable
as double?,lakeAvgTrendCm24h: freezed == lakeAvgTrendCm24h ? _self.lakeAvgTrendCm24h : lakeAvgTrendCm24h // ignore: cast_nullable_to_non_nullable
as double?,measuredAt: freezed == measuredAt ? _self.measuredAt : measuredAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$BriefMachine {

 String get state;/// Watched units that were not running.
 List<String> get unitsDown;/// Failed units nobody watches.
 List<String> get unitsFailed; double? get rootUsedPct;/// The disks that need attention, mounted or not.
 List<BriefDisk> get disks;@JsonKey(name: 'errors_24h') int? get errors24h; List<String> get errorSources;
/// Create a copy of BriefMachine
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BriefMachineCopyWith<BriefMachine> get copyWith => _$BriefMachineCopyWithImpl<BriefMachine>(this as BriefMachine, _$identity);

  /// Serializes this BriefMachine to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BriefMachine&&(identical(other.state, state) || other.state == state)&&const DeepCollectionEquality().equals(other.unitsDown, unitsDown)&&const DeepCollectionEquality().equals(other.unitsFailed, unitsFailed)&&(identical(other.rootUsedPct, rootUsedPct) || other.rootUsedPct == rootUsedPct)&&const DeepCollectionEquality().equals(other.disks, disks)&&(identical(other.errors24h, errors24h) || other.errors24h == errors24h)&&const DeepCollectionEquality().equals(other.errorSources, errorSources));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,state,const DeepCollectionEquality().hash(unitsDown),const DeepCollectionEquality().hash(unitsFailed),rootUsedPct,const DeepCollectionEquality().hash(disks),errors24h,const DeepCollectionEquality().hash(errorSources));

@override
String toString() {
  return 'BriefMachine(state: $state, unitsDown: $unitsDown, unitsFailed: $unitsFailed, rootUsedPct: $rootUsedPct, disks: $disks, errors24h: $errors24h, errorSources: $errorSources)';
}


}

/// @nodoc
abstract mixin class $BriefMachineCopyWith<$Res>  {
  factory $BriefMachineCopyWith(BriefMachine value, $Res Function(BriefMachine) _then) = _$BriefMachineCopyWithImpl;
@useResult
$Res call({
 String state, List<String> unitsDown, List<String> unitsFailed, double? rootUsedPct, List<BriefDisk> disks,@JsonKey(name: 'errors_24h') int? errors24h, List<String> errorSources
});




}
/// @nodoc
class _$BriefMachineCopyWithImpl<$Res>
    implements $BriefMachineCopyWith<$Res> {
  _$BriefMachineCopyWithImpl(this._self, this._then);

  final BriefMachine _self;
  final $Res Function(BriefMachine) _then;

/// Create a copy of BriefMachine
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? state = null,Object? unitsDown = null,Object? unitsFailed = null,Object? rootUsedPct = freezed,Object? disks = null,Object? errors24h = freezed,Object? errorSources = null,}) {
  return _then(_self.copyWith(
state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,unitsDown: null == unitsDown ? _self.unitsDown : unitsDown // ignore: cast_nullable_to_non_nullable
as List<String>,unitsFailed: null == unitsFailed ? _self.unitsFailed : unitsFailed // ignore: cast_nullable_to_non_nullable
as List<String>,rootUsedPct: freezed == rootUsedPct ? _self.rootUsedPct : rootUsedPct // ignore: cast_nullable_to_non_nullable
as double?,disks: null == disks ? _self.disks : disks // ignore: cast_nullable_to_non_nullable
as List<BriefDisk>,errors24h: freezed == errors24h ? _self.errors24h : errors24h // ignore: cast_nullable_to_non_nullable
as int?,errorSources: null == errorSources ? _self.errorSources : errorSources // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [BriefMachine].
extension BriefMachinePatterns on BriefMachine {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BriefMachine value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BriefMachine() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BriefMachine value)  $default,){
final _that = this;
switch (_that) {
case _BriefMachine():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BriefMachine value)?  $default,){
final _that = this;
switch (_that) {
case _BriefMachine() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String state,  List<String> unitsDown,  List<String> unitsFailed,  double? rootUsedPct,  List<BriefDisk> disks, @JsonKey(name: 'errors_24h')  int? errors24h,  List<String> errorSources)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BriefMachine() when $default != null:
return $default(_that.state,_that.unitsDown,_that.unitsFailed,_that.rootUsedPct,_that.disks,_that.errors24h,_that.errorSources);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String state,  List<String> unitsDown,  List<String> unitsFailed,  double? rootUsedPct,  List<BriefDisk> disks, @JsonKey(name: 'errors_24h')  int? errors24h,  List<String> errorSources)  $default,) {final _that = this;
switch (_that) {
case _BriefMachine():
return $default(_that.state,_that.unitsDown,_that.unitsFailed,_that.rootUsedPct,_that.disks,_that.errors24h,_that.errorSources);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String state,  List<String> unitsDown,  List<String> unitsFailed,  double? rootUsedPct,  List<BriefDisk> disks, @JsonKey(name: 'errors_24h')  int? errors24h,  List<String> errorSources)?  $default,) {final _that = this;
switch (_that) {
case _BriefMachine() when $default != null:
return $default(_that.state,_that.unitsDown,_that.unitsFailed,_that.rootUsedPct,_that.disks,_that.errors24h,_that.errorSources);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BriefMachine implements BriefMachine {
  const _BriefMachine({required this.state, final  List<String> unitsDown = const <String>[], final  List<String> unitsFailed = const <String>[], this.rootUsedPct, final  List<BriefDisk> disks = const <BriefDisk>[], @JsonKey(name: 'errors_24h') this.errors24h, final  List<String> errorSources = const <String>[]}): _unitsDown = unitsDown,_unitsFailed = unitsFailed,_disks = disks,_errorSources = errorSources;
  factory _BriefMachine.fromJson(Map<String, dynamic> json) => _$BriefMachineFromJson(json);

@override final  String state;
/// Watched units that were not running.
 final  List<String> _unitsDown;
/// Watched units that were not running.
@override@JsonKey() List<String> get unitsDown {
  if (_unitsDown is EqualUnmodifiableListView) return _unitsDown;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_unitsDown);
}

/// Failed units nobody watches.
 final  List<String> _unitsFailed;
/// Failed units nobody watches.
@override@JsonKey() List<String> get unitsFailed {
  if (_unitsFailed is EqualUnmodifiableListView) return _unitsFailed;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_unitsFailed);
}

@override final  double? rootUsedPct;
/// The disks that need attention, mounted or not.
 final  List<BriefDisk> _disks;
/// The disks that need attention, mounted or not.
@override@JsonKey() List<BriefDisk> get disks {
  if (_disks is EqualUnmodifiableListView) return _disks;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_disks);
}

@override@JsonKey(name: 'errors_24h') final  int? errors24h;
 final  List<String> _errorSources;
@override@JsonKey() List<String> get errorSources {
  if (_errorSources is EqualUnmodifiableListView) return _errorSources;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_errorSources);
}


/// Create a copy of BriefMachine
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BriefMachineCopyWith<_BriefMachine> get copyWith => __$BriefMachineCopyWithImpl<_BriefMachine>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BriefMachineToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BriefMachine&&(identical(other.state, state) || other.state == state)&&const DeepCollectionEquality().equals(other._unitsDown, _unitsDown)&&const DeepCollectionEquality().equals(other._unitsFailed, _unitsFailed)&&(identical(other.rootUsedPct, rootUsedPct) || other.rootUsedPct == rootUsedPct)&&const DeepCollectionEquality().equals(other._disks, _disks)&&(identical(other.errors24h, errors24h) || other.errors24h == errors24h)&&const DeepCollectionEquality().equals(other._errorSources, _errorSources));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,state,const DeepCollectionEquality().hash(_unitsDown),const DeepCollectionEquality().hash(_unitsFailed),rootUsedPct,const DeepCollectionEquality().hash(_disks),errors24h,const DeepCollectionEquality().hash(_errorSources));

@override
String toString() {
  return 'BriefMachine(state: $state, unitsDown: $unitsDown, unitsFailed: $unitsFailed, rootUsedPct: $rootUsedPct, disks: $disks, errors24h: $errors24h, errorSources: $errorSources)';
}


}

/// @nodoc
abstract mixin class _$BriefMachineCopyWith<$Res> implements $BriefMachineCopyWith<$Res> {
  factory _$BriefMachineCopyWith(_BriefMachine value, $Res Function(_BriefMachine) _then) = __$BriefMachineCopyWithImpl;
@override @useResult
$Res call({
 String state, List<String> unitsDown, List<String> unitsFailed, double? rootUsedPct, List<BriefDisk> disks,@JsonKey(name: 'errors_24h') int? errors24h, List<String> errorSources
});




}
/// @nodoc
class __$BriefMachineCopyWithImpl<$Res>
    implements _$BriefMachineCopyWith<$Res> {
  __$BriefMachineCopyWithImpl(this._self, this._then);

  final _BriefMachine _self;
  final $Res Function(_BriefMachine) _then;

/// Create a copy of BriefMachine
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? state = null,Object? unitsDown = null,Object? unitsFailed = null,Object? rootUsedPct = freezed,Object? disks = null,Object? errors24h = freezed,Object? errorSources = null,}) {
  return _then(_BriefMachine(
state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,unitsDown: null == unitsDown ? _self._unitsDown : unitsDown // ignore: cast_nullable_to_non_nullable
as List<String>,unitsFailed: null == unitsFailed ? _self._unitsFailed : unitsFailed // ignore: cast_nullable_to_non_nullable
as List<String>,rootUsedPct: freezed == rootUsedPct ? _self.rootUsedPct : rootUsedPct // ignore: cast_nullable_to_non_nullable
as double?,disks: null == disks ? _self._disks : disks // ignore: cast_nullable_to_non_nullable
as List<BriefDisk>,errors24h: freezed == errors24h ? _self.errors24h : errors24h // ignore: cast_nullable_to_non_nullable
as int?,errorSources: null == errorSources ? _self._errorSources : errorSources // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$BriefDisk {

 String get name; String get state; String? get model; bool get mounted; List<String> get reasons;
/// Create a copy of BriefDisk
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BriefDiskCopyWith<BriefDisk> get copyWith => _$BriefDiskCopyWithImpl<BriefDisk>(this as BriefDisk, _$identity);

  /// Serializes this BriefDisk to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BriefDisk&&(identical(other.name, name) || other.name == name)&&(identical(other.state, state) || other.state == state)&&(identical(other.model, model) || other.model == model)&&(identical(other.mounted, mounted) || other.mounted == mounted)&&const DeepCollectionEquality().equals(other.reasons, reasons));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,name,state,model,mounted,const DeepCollectionEquality().hash(reasons));

@override
String toString() {
  return 'BriefDisk(name: $name, state: $state, model: $model, mounted: $mounted, reasons: $reasons)';
}


}

/// @nodoc
abstract mixin class $BriefDiskCopyWith<$Res>  {
  factory $BriefDiskCopyWith(BriefDisk value, $Res Function(BriefDisk) _then) = _$BriefDiskCopyWithImpl;
@useResult
$Res call({
 String name, String state, String? model, bool mounted, List<String> reasons
});




}
/// @nodoc
class _$BriefDiskCopyWithImpl<$Res>
    implements $BriefDiskCopyWith<$Res> {
  _$BriefDiskCopyWithImpl(this._self, this._then);

  final BriefDisk _self;
  final $Res Function(BriefDisk) _then;

/// Create a copy of BriefDisk
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? state = null,Object? model = freezed,Object? mounted = null,Object? reasons = null,}) {
  return _then(_self.copyWith(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,mounted: null == mounted ? _self.mounted : mounted // ignore: cast_nullable_to_non_nullable
as bool,reasons: null == reasons ? _self.reasons : reasons // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [BriefDisk].
extension BriefDiskPatterns on BriefDisk {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BriefDisk value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BriefDisk() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BriefDisk value)  $default,){
final _that = this;
switch (_that) {
case _BriefDisk():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BriefDisk value)?  $default,){
final _that = this;
switch (_that) {
case _BriefDisk() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  String state,  String? model,  bool mounted,  List<String> reasons)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BriefDisk() when $default != null:
return $default(_that.name,_that.state,_that.model,_that.mounted,_that.reasons);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  String state,  String? model,  bool mounted,  List<String> reasons)  $default,) {final _that = this;
switch (_that) {
case _BriefDisk():
return $default(_that.name,_that.state,_that.model,_that.mounted,_that.reasons);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  String state,  String? model,  bool mounted,  List<String> reasons)?  $default,) {final _that = this;
switch (_that) {
case _BriefDisk() when $default != null:
return $default(_that.name,_that.state,_that.model,_that.mounted,_that.reasons);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BriefDisk implements BriefDisk {
  const _BriefDisk({this.name = '', required this.state, this.model, this.mounted = false, final  List<String> reasons = const <String>[]}): _reasons = reasons;
  factory _BriefDisk.fromJson(Map<String, dynamic> json) => _$BriefDiskFromJson(json);

@override@JsonKey() final  String name;
@override final  String state;
@override final  String? model;
@override@JsonKey() final  bool mounted;
 final  List<String> _reasons;
@override@JsonKey() List<String> get reasons {
  if (_reasons is EqualUnmodifiableListView) return _reasons;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_reasons);
}


/// Create a copy of BriefDisk
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BriefDiskCopyWith<_BriefDisk> get copyWith => __$BriefDiskCopyWithImpl<_BriefDisk>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BriefDiskToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BriefDisk&&(identical(other.name, name) || other.name == name)&&(identical(other.state, state) || other.state == state)&&(identical(other.model, model) || other.model == model)&&(identical(other.mounted, mounted) || other.mounted == mounted)&&const DeepCollectionEquality().equals(other._reasons, _reasons));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,name,state,model,mounted,const DeepCollectionEquality().hash(_reasons));

@override
String toString() {
  return 'BriefDisk(name: $name, state: $state, model: $model, mounted: $mounted, reasons: $reasons)';
}


}

/// @nodoc
abstract mixin class _$BriefDiskCopyWith<$Res> implements $BriefDiskCopyWith<$Res> {
  factory _$BriefDiskCopyWith(_BriefDisk value, $Res Function(_BriefDisk) _then) = __$BriefDiskCopyWithImpl;
@override @useResult
$Res call({
 String name, String state, String? model, bool mounted, List<String> reasons
});




}
/// @nodoc
class __$BriefDiskCopyWithImpl<$Res>
    implements _$BriefDiskCopyWith<$Res> {
  __$BriefDiskCopyWithImpl(this._self, this._then);

  final _BriefDisk _self;
  final $Res Function(_BriefDisk) _then;

/// Create a copy of BriefDisk
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? state = null,Object? model = freezed,Object? mounted = null,Object? reasons = null,}) {
  return _then(_BriefDisk(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,model: freezed == model ? _self.model : model // ignore: cast_nullable_to_non_nullable
as String?,mounted: null == mounted ? _self.mounted : mounted // ignore: cast_nullable_to_non_nullable
as bool,reasons: null == reasons ? _self._reasons : reasons // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$BriefAlerts {

 int get firing; List<BriefAlert> get items;
/// Create a copy of BriefAlerts
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BriefAlertsCopyWith<BriefAlerts> get copyWith => _$BriefAlertsCopyWithImpl<BriefAlerts>(this as BriefAlerts, _$identity);

  /// Serializes this BriefAlerts to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BriefAlerts&&(identical(other.firing, firing) || other.firing == firing)&&const DeepCollectionEquality().equals(other.items, items));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,firing,const DeepCollectionEquality().hash(items));

@override
String toString() {
  return 'BriefAlerts(firing: $firing, items: $items)';
}


}

/// @nodoc
abstract mixin class $BriefAlertsCopyWith<$Res>  {
  factory $BriefAlertsCopyWith(BriefAlerts value, $Res Function(BriefAlerts) _then) = _$BriefAlertsCopyWithImpl;
@useResult
$Res call({
 int firing, List<BriefAlert> items
});




}
/// @nodoc
class _$BriefAlertsCopyWithImpl<$Res>
    implements $BriefAlertsCopyWith<$Res> {
  _$BriefAlertsCopyWithImpl(this._self, this._then);

  final BriefAlerts _self;
  final $Res Function(BriefAlerts) _then;

/// Create a copy of BriefAlerts
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? firing = null,Object? items = null,}) {
  return _then(_self.copyWith(
firing: null == firing ? _self.firing : firing // ignore: cast_nullable_to_non_nullable
as int,items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<BriefAlert>,
  ));
}

}


/// Adds pattern-matching-related methods to [BriefAlerts].
extension BriefAlertsPatterns on BriefAlerts {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BriefAlerts value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BriefAlerts() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BriefAlerts value)  $default,){
final _that = this;
switch (_that) {
case _BriefAlerts():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BriefAlerts value)?  $default,){
final _that = this;
switch (_that) {
case _BriefAlerts() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int firing,  List<BriefAlert> items)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BriefAlerts() when $default != null:
return $default(_that.firing,_that.items);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int firing,  List<BriefAlert> items)  $default,) {final _that = this;
switch (_that) {
case _BriefAlerts():
return $default(_that.firing,_that.items);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int firing,  List<BriefAlert> items)?  $default,) {final _that = this;
switch (_that) {
case _BriefAlerts() when $default != null:
return $default(_that.firing,_that.items);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BriefAlerts implements BriefAlerts {
  const _BriefAlerts({this.firing = 0, final  List<BriefAlert> items = const <BriefAlert>[]}): _items = items;
  factory _BriefAlerts.fromJson(Map<String, dynamic> json) => _$BriefAlertsFromJson(json);

@override@JsonKey() final  int firing;
 final  List<BriefAlert> _items;
@override@JsonKey() List<BriefAlert> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}


/// Create a copy of BriefAlerts
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BriefAlertsCopyWith<_BriefAlerts> get copyWith => __$BriefAlertsCopyWithImpl<_BriefAlerts>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BriefAlertsToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BriefAlerts&&(identical(other.firing, firing) || other.firing == firing)&&const DeepCollectionEquality().equals(other._items, _items));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,firing,const DeepCollectionEquality().hash(_items));

@override
String toString() {
  return 'BriefAlerts(firing: $firing, items: $items)';
}


}

/// @nodoc
abstract mixin class _$BriefAlertsCopyWith<$Res> implements $BriefAlertsCopyWith<$Res> {
  factory _$BriefAlertsCopyWith(_BriefAlerts value, $Res Function(_BriefAlerts) _then) = __$BriefAlertsCopyWithImpl;
@override @useResult
$Res call({
 int firing, List<BriefAlert> items
});




}
/// @nodoc
class __$BriefAlertsCopyWithImpl<$Res>
    implements _$BriefAlertsCopyWith<$Res> {
  __$BriefAlertsCopyWithImpl(this._self, this._then);

  final _BriefAlerts _self;
  final $Res Function(_BriefAlerts) _then;

/// Create a copy of BriefAlerts
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? firing = null,Object? items = null,}) {
  return _then(_BriefAlerts(
firing: null == firing ? _self.firing : firing // ignore: cast_nullable_to_non_nullable
as int,items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<BriefAlert>,
  ));
}


}


/// @nodoc
mixin _$BriefAlert {

 String get rule;/// `warn` | `alert`.
 String get severity; String get title;
/// Create a copy of BriefAlert
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$BriefAlertCopyWith<BriefAlert> get copyWith => _$BriefAlertCopyWithImpl<BriefAlert>(this as BriefAlert, _$identity);

  /// Serializes this BriefAlert to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is BriefAlert&&(identical(other.rule, rule) || other.rule == rule)&&(identical(other.severity, severity) || other.severity == severity)&&(identical(other.title, title) || other.title == title));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,rule,severity,title);

@override
String toString() {
  return 'BriefAlert(rule: $rule, severity: $severity, title: $title)';
}


}

/// @nodoc
abstract mixin class $BriefAlertCopyWith<$Res>  {
  factory $BriefAlertCopyWith(BriefAlert value, $Res Function(BriefAlert) _then) = _$BriefAlertCopyWithImpl;
@useResult
$Res call({
 String rule, String severity, String title
});




}
/// @nodoc
class _$BriefAlertCopyWithImpl<$Res>
    implements $BriefAlertCopyWith<$Res> {
  _$BriefAlertCopyWithImpl(this._self, this._then);

  final BriefAlert _self;
  final $Res Function(BriefAlert) _then;

/// Create a copy of BriefAlert
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? rule = null,Object? severity = null,Object? title = null,}) {
  return _then(_self.copyWith(
rule: null == rule ? _self.rule : rule // ignore: cast_nullable_to_non_nullable
as String,severity: null == severity ? _self.severity : severity // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [BriefAlert].
extension BriefAlertPatterns on BriefAlert {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _BriefAlert value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _BriefAlert() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _BriefAlert value)  $default,){
final _that = this;
switch (_that) {
case _BriefAlert():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _BriefAlert value)?  $default,){
final _that = this;
switch (_that) {
case _BriefAlert() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String rule,  String severity,  String title)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _BriefAlert() when $default != null:
return $default(_that.rule,_that.severity,_that.title);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String rule,  String severity,  String title)  $default,) {final _that = this;
switch (_that) {
case _BriefAlert():
return $default(_that.rule,_that.severity,_that.title);case _:
  throw StateError('Unexpected subclass');

}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String rule,  String severity,  String title)?  $default,) {final _that = this;
switch (_that) {
case _BriefAlert() when $default != null:
return $default(_that.rule,_that.severity,_that.title);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _BriefAlert implements BriefAlert {
  const _BriefAlert({this.rule = '', this.severity = 'warn', this.title = ''});
  factory _BriefAlert.fromJson(Map<String, dynamic> json) => _$BriefAlertFromJson(json);

@override@JsonKey() final  String rule;
/// `warn` | `alert`.
@override@JsonKey() final  String severity;
@override@JsonKey() final  String title;

/// Create a copy of BriefAlert
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$BriefAlertCopyWith<_BriefAlert> get copyWith => __$BriefAlertCopyWithImpl<_BriefAlert>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$BriefAlertToJson(this, );
}

@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _BriefAlert&&(identical(other.rule, rule) || other.rule == rule)&&(identical(other.severity, severity) || other.severity == severity)&&(identical(other.title, title) || other.title == title));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode => Object.hash(runtimeType,rule,severity,title);

@override
String toString() {
  return 'BriefAlert(rule: $rule, severity: $severity, title: $title)';
}


}

/// @nodoc
abstract mixin class _$BriefAlertCopyWith<$Res> implements $BriefAlertCopyWith<$Res> {
  factory _$BriefAlertCopyWith(_BriefAlert value, $Res Function(_BriefAlert) _then) = __$BriefAlertCopyWithImpl;
@override @useResult
$Res call({
 String rule, String severity, String title
});




}
/// @nodoc
class __$BriefAlertCopyWithImpl<$Res>
    implements _$BriefAlertCopyWith<$Res> {
  __$BriefAlertCopyWithImpl(this._self, this._then);

  final _BriefAlert _self;
  final $Res Function(_BriefAlert) _then;

/// Create a copy of BriefAlert
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? rule = null,Object? severity = null,Object? title = null,}) {
  return _then(_BriefAlert(
rule: null == rule ? _self.rule : rule // ignore: cast_nullable_to_non_nullable
as String,severity: null == severity ? _self.severity : severity // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
