// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'music_service_controller_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$MusicServiceControllerState {

 List<MusicServer> get servers; MusicServer? get currentServer; String? get deviceId;
/// Create a copy of MusicServiceControllerState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MusicServiceControllerStateCopyWith<MusicServiceControllerState> get copyWith => _$MusicServiceControllerStateCopyWithImpl<MusicServiceControllerState>(this as MusicServiceControllerState, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as MusicServiceControllerState;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MusicServiceControllerState&&const DeepCollectionEquality().equals(other.servers, _this.servers)&&(identical(other.currentServer, _this.currentServer) || other.currentServer == _this.currentServer)&&(identical(other.deviceId, _this.deviceId) || other.deviceId == _this.deviceId));
}


@override
int get hashCode {
  final _this = this as MusicServiceControllerState;
  return Object.hash(runtimeType,const DeepCollectionEquality().hash(_this.servers),_this.currentServer,_this.deviceId);
}

@override
String toString() {
  final _this = this as MusicServiceControllerState;
  return 'MusicServiceControllerState(servers: ${_this.servers}, currentServer: ${_this.currentServer}, deviceId: ${_this.deviceId})';
}


}

/// @nodoc
abstract mixin class $MusicServiceControllerStateCopyWith<$Res>  {
  factory $MusicServiceControllerStateCopyWith(MusicServiceControllerState value, $Res Function(MusicServiceControllerState) _then) = _$MusicServiceControllerStateCopyWithImpl;
@useResult
$Res call({
 List<MusicServer> servers, MusicServer? currentServer, String? deviceId
});


$MusicServerCopyWith<$Res>? get currentServer;

}
/// @nodoc
class _$MusicServiceControllerStateCopyWithImpl<$Res>
    implements $MusicServiceControllerStateCopyWith<$Res> {
  _$MusicServiceControllerStateCopyWithImpl(this._self, this._then);

  final MusicServiceControllerState _self;
  final $Res Function(MusicServiceControllerState) _then;

/// Create a copy of MusicServiceControllerState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? servers = null,Object? currentServer = freezed,Object? deviceId = freezed,}) {
  return _then(MusicServiceControllerState(
servers: null == servers ? _self.servers : servers // ignore: cast_nullable_to_non_nullable
as List<MusicServer>,currentServer: freezed == currentServer ? _self.currentServer : currentServer // ignore: cast_nullable_to_non_nullable
as MusicServer?,deviceId: freezed == deviceId ? _self.deviceId : deviceId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}
/// Create a copy of MusicServiceControllerState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MusicServerCopyWith<$Res>? get currentServer {
    if (_self.currentServer == null) {
    return null;
  }

  return $MusicServerCopyWith<$Res>(_self.currentServer!, (value) {
    return _then(_self.copyWith(currentServer: value));
  });
}
}


/// Adds pattern-matching-related methods to [MusicServiceControllerState].
extension MusicServiceControllerStatePatterns on MusicServiceControllerState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MusicServiceControllerState value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MusicServiceControllerState() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MusicServiceControllerState value)  $default,){
final _that = this;
switch (_that) {
case _MusicServiceControllerState():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MusicServiceControllerState value)?  $default,){
final _that = this;
switch (_that) {
case _MusicServiceControllerState() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( List<MusicServer> servers,  MusicServer? currentServer,  String? deviceId)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MusicServiceControllerState() when $default != null:
return $default(_that.servers,_that.currentServer,_that.deviceId);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( List<MusicServer> servers,  MusicServer? currentServer,  String? deviceId)  $default,) {final _that = this;
switch (_that) {
case _MusicServiceControllerState():
return $default(_that.servers,_that.currentServer,_that.deviceId);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( List<MusicServer> servers,  MusicServer? currentServer,  String? deviceId)?  $default,) {final _that = this;
switch (_that) {
case _MusicServiceControllerState() when $default != null:
return $default(_that.servers,_that.currentServer,_that.deviceId);case _:
  return null;

}
}

}

/// @nodoc


class _MusicServiceControllerState implements MusicServiceControllerState {
  const _MusicServiceControllerState({ List<MusicServer> servers = const [], this.currentServer, this.deviceId}): _servers = servers;
  

 final  List<MusicServer> _servers;
@override@JsonKey() List<MusicServer> get servers {
  if (_servers is EqualUnmodifiableListView) return _servers;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_servers);
}

@override final  MusicServer? currentServer;
@override final  String? deviceId;

/// Create a copy of MusicServiceControllerState
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MusicServiceControllerStateCopyWith<_MusicServiceControllerState> get copyWith => __$MusicServiceControllerStateCopyWithImpl<_MusicServiceControllerState>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MusicServiceControllerState&&const DeepCollectionEquality().equals(other.servers, _servers)&&(identical(other.currentServer, currentServer) || other.currentServer == currentServer)&&(identical(other.deviceId, deviceId) || other.deviceId == deviceId));
}


@override
int get hashCode {
    return Object.hash(runtimeType,const DeepCollectionEquality().hash(_servers),currentServer,deviceId);
}

@override
String toString() {
    return 'MusicServiceControllerState(servers: $servers, currentServer: $currentServer, deviceId: $deviceId)';
}


}

/// @nodoc
abstract mixin class _$MusicServiceControllerStateCopyWith<$Res> implements $MusicServiceControllerStateCopyWith<$Res> {
  factory _$MusicServiceControllerStateCopyWith(_MusicServiceControllerState value, $Res Function(_MusicServiceControllerState) _then) = __$MusicServiceControllerStateCopyWithImpl;
@override @useResult
$Res call({
 List<MusicServer> servers, MusicServer? currentServer, String? deviceId
});


@override $MusicServerCopyWith<$Res>? get currentServer;

}
/// @nodoc
class __$MusicServiceControllerStateCopyWithImpl<$Res>
    implements _$MusicServiceControllerStateCopyWith<$Res> {
  __$MusicServiceControllerStateCopyWithImpl(this._self, this._then);

  final _MusicServiceControllerState _self;
  final $Res Function(_MusicServiceControllerState) _then;

/// Create a copy of MusicServiceControllerState
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? servers = null,Object? currentServer = freezed,Object? deviceId = freezed,}) {
  return _then(_MusicServiceControllerState(
servers: null == servers ? _self._servers : servers // ignore: cast_nullable_to_non_nullable
as List<MusicServer>,currentServer: freezed == currentServer ? _self.currentServer : currentServer // ignore: cast_nullable_to_non_nullable
as MusicServer?,deviceId: freezed == deviceId ? _self.deviceId : deviceId // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

/// Create a copy of MusicServiceControllerState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MusicServerCopyWith<$Res>? get currentServer {
    if (_self.currentServer == null) {
    return null;
  }

  return $MusicServerCopyWith<$Res>(_self.currentServer!, (value) {
    return _then(_self.copyWith(currentServer: value));
  });
}
}

// dart format on
