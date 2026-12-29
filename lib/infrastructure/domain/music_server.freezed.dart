// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'music_server.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$MusicServer {

 String get id; String get name; String get url; String get type; String? get username;@JsonKey(includeToJson: false, includeFromJson: false) String? get password;@JsonKey(includeToJson: false, includeFromJson: false) String? get token; String? get userId; String? get libraryId; List<String> get otherUrls; String? get identity;
/// Create a copy of MusicServer
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MusicServerCopyWith<MusicServer> get copyWith => _$MusicServerCopyWithImpl<MusicServer>(this as MusicServer, _$identity);

  /// Serializes this MusicServer to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MusicServer;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MusicServer&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.url, _this.url) || other.url == _this.url)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.username, _this.username) || other.username == _this.username)&&(identical(other.password, _this.password) || other.password == _this.password)&&(identical(other.token, _this.token) || other.token == _this.token)&&(identical(other.userId, _this.userId) || other.userId == _this.userId)&&(identical(other.libraryId, _this.libraryId) || other.libraryId == _this.libraryId)&&const DeepCollectionEquality().equals(other.otherUrls, _this.otherUrls)&&(identical(other.identity, _this.identity) || other.identity == _this.identity));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MusicServer;
  return Object.hash(runtimeType,_this.id,_this.name,_this.url,_this.type,_this.username,_this.password,_this.token,_this.userId,_this.libraryId,const DeepCollectionEquality().hash(_this.otherUrls),_this.identity);
}



}

/// @nodoc
abstract mixin class $MusicServerCopyWith<$Res>  {
  factory $MusicServerCopyWith(MusicServer value, $Res Function(MusicServer) _then) = _$MusicServerCopyWithImpl;
@useResult
$Res call({
 String id, String name, String url, String type, String? username,@JsonKey(includeToJson: false, includeFromJson: false) String? password,@JsonKey(includeToJson: false, includeFromJson: false) String? token, String? userId, String? libraryId, List<String> otherUrls, String? identity
});




}
/// @nodoc
class _$MusicServerCopyWithImpl<$Res>
    implements $MusicServerCopyWith<$Res> {
  _$MusicServerCopyWithImpl(this._self, this._then);

  final MusicServer _self;
  final $Res Function(MusicServer) _then;

/// Create a copy of MusicServer
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? url = null,Object? type = null,Object? username = freezed,Object? password = freezed,Object? token = freezed,Object? userId = freezed,Object? libraryId = freezed,Object? otherUrls = null,Object? identity = freezed,}) {
  return _then(MusicServer(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,username: freezed == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String?,password: freezed == password ? _self.password : password // ignore: cast_nullable_to_non_nullable
as String?,token: freezed == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String?,userId: freezed == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String?,libraryId: freezed == libraryId ? _self.libraryId : libraryId // ignore: cast_nullable_to_non_nullable
as String?,otherUrls: null == otherUrls ? _self.otherUrls : otherUrls // ignore: cast_nullable_to_non_nullable
as List<String>,identity: freezed == identity ? _self.identity : identity // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [MusicServer].
extension MusicServerPatterns on MusicServer {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MusicServer value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MusicServer() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MusicServer value)  $default,){
final _that = this;
switch (_that) {
case _MusicServer():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MusicServer value)?  $default,){
final _that = this;
switch (_that) {
case _MusicServer() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String url,  String type,  String? username, @JsonKey(includeToJson: false, includeFromJson: false)  String? password, @JsonKey(includeToJson: false, includeFromJson: false)  String? token,  String? userId,  String? libraryId,  List<String> otherUrls,  String? identity)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MusicServer() when $default != null:
return $default(_that.id,_that.name,_that.url,_that.type,_that.username,_that.password,_that.token,_that.userId,_that.libraryId,_that.otherUrls,_that.identity);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String url,  String type,  String? username, @JsonKey(includeToJson: false, includeFromJson: false)  String? password, @JsonKey(includeToJson: false, includeFromJson: false)  String? token,  String? userId,  String? libraryId,  List<String> otherUrls,  String? identity)  $default,) {final _that = this;
switch (_that) {
case _MusicServer():
return $default(_that.id,_that.name,_that.url,_that.type,_that.username,_that.password,_that.token,_that.userId,_that.libraryId,_that.otherUrls,_that.identity);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String url,  String type,  String? username, @JsonKey(includeToJson: false, includeFromJson: false)  String? password, @JsonKey(includeToJson: false, includeFromJson: false)  String? token,  String? userId,  String? libraryId,  List<String> otherUrls,  String? identity)?  $default,) {final _that = this;
switch (_that) {
case _MusicServer() when $default != null:
return $default(_that.id,_that.name,_that.url,_that.type,_that.username,_that.password,_that.token,_that.userId,_that.libraryId,_that.otherUrls,_that.identity);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MusicServer extends MusicServer {
  const _MusicServer({required this.id, required this.name, required this.url, required this.type, this.username, @JsonKey(includeToJson: false, includeFromJson: false) this.password, @JsonKey(includeToJson: false, includeFromJson: false) this.token, this.userId, this.libraryId,  List<String> otherUrls = const <String>[], this.identity}): _otherUrls = otherUrls,super._();
  factory _MusicServer.fromJson(Map<String, dynamic> json) => _$MusicServerFromJson(json);

@override final  String id;
@override final  String name;
@override final  String url;
@override final  String type;
@override final  String? username;
@override@JsonKey(includeToJson: false, includeFromJson: false) final  String? password;
@override@JsonKey(includeToJson: false, includeFromJson: false) final  String? token;
@override final  String? userId;
@override final  String? libraryId;
 final  List<String> _otherUrls;
@override@JsonKey() List<String> get otherUrls {
  if (_otherUrls is EqualUnmodifiableListView) return _otherUrls;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_otherUrls);
}

@override final  String? identity;

/// Create a copy of MusicServer
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MusicServerCopyWith<_MusicServer> get copyWith => __$MusicServerCopyWithImpl<_MusicServer>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MusicServerToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MusicServer&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.url, url) || other.url == url)&&(identical(other.type, type) || other.type == type)&&(identical(other.username, username) || other.username == username)&&(identical(other.password, password) || other.password == password)&&(identical(other.token, token) || other.token == token)&&(identical(other.userId, userId) || other.userId == userId)&&(identical(other.libraryId, libraryId) || other.libraryId == libraryId)&&const DeepCollectionEquality().equals(other.otherUrls, _otherUrls)&&(identical(other.identity, identity) || other.identity == identity));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,name,url,type,username,password,token,userId,libraryId,const DeepCollectionEquality().hash(_otherUrls),identity);
}



}

/// @nodoc
abstract mixin class _$MusicServerCopyWith<$Res> implements $MusicServerCopyWith<$Res> {
  factory _$MusicServerCopyWith(_MusicServer value, $Res Function(_MusicServer) _then) = __$MusicServerCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String url, String type, String? username,@JsonKey(includeToJson: false, includeFromJson: false) String? password,@JsonKey(includeToJson: false, includeFromJson: false) String? token, String? userId, String? libraryId, List<String> otherUrls, String? identity
});




}
/// @nodoc
class __$MusicServerCopyWithImpl<$Res>
    implements _$MusicServerCopyWith<$Res> {
  __$MusicServerCopyWithImpl(this._self, this._then);

  final _MusicServer _self;
  final $Res Function(_MusicServer) _then;

/// Create a copy of MusicServer
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? url = null,Object? type = null,Object? username = freezed,Object? password = freezed,Object? token = freezed,Object? userId = freezed,Object? libraryId = freezed,Object? otherUrls = null,Object? identity = freezed,}) {
  return _then(_MusicServer(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,url: null == url ? _self.url : url // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as String,username: freezed == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String?,password: freezed == password ? _self.password : password // ignore: cast_nullable_to_non_nullable
as String?,token: freezed == token ? _self.token : token // ignore: cast_nullable_to_non_nullable
as String?,userId: freezed == userId ? _self.userId : userId // ignore: cast_nullable_to_non_nullable
as String?,libraryId: freezed == libraryId ? _self.libraryId : libraryId // ignore: cast_nullable_to_non_nullable
as String?,otherUrls: null == otherUrls ? _self._otherUrls : otherUrls // ignore: cast_nullable_to_non_nullable
as List<String>,identity: freezed == identity ? _self.identity : identity // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

// dart format on
