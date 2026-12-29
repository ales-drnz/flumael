// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'artwork_ref.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$ArtworkRef {

 String get serverId;
/// Create a copy of ArtworkRef
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ArtworkRefCopyWith<ArtworkRef> get copyWith => _$ArtworkRefCopyWithImpl<ArtworkRef>(this as ArtworkRef, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as ArtworkRef;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ArtworkRef&&(identical(other.serverId, _this.serverId) || other.serverId == _this.serverId));
}


@override
int get hashCode {
  final _this = this as ArtworkRef;
  return Object.hash(runtimeType,_this.serverId);
}

@override
String toString() {
  final _this = this as ArtworkRef;
  return 'ArtworkRef(serverId: ${_this.serverId})';
}


}

/// @nodoc
abstract mixin class $ArtworkRefCopyWith<$Res>  {
  factory $ArtworkRefCopyWith(ArtworkRef value, $Res Function(ArtworkRef) _then) = _$ArtworkRefCopyWithImpl;
@useResult
$Res call({
 String serverId
});




}
/// @nodoc
class _$ArtworkRefCopyWithImpl<$Res>
    implements $ArtworkRefCopyWith<$Res> {
  _$ArtworkRefCopyWithImpl(this._self, this._then);

  final ArtworkRef _self;
  final $Res Function(ArtworkRef) _then;

/// Create a copy of ArtworkRef
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? serverId = null,}) {
  return _then(_self.copyWith(
serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [ArtworkRef].
extension ArtworkRefPatterns on ArtworkRef {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( SingleArtworkRef value)?  $default,{TResult Function( CompositeArtworkRef value)?  composite,required TResult orElse(),}){
final _that = this;
switch (_that) {
case SingleArtworkRef() when $default != null:
return $default(_that);case CompositeArtworkRef() when composite != null:
return composite(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( SingleArtworkRef value)  $default,{required TResult Function( CompositeArtworkRef value)  composite,}){
final _that = this;
switch (_that) {
case SingleArtworkRef():
return $default(_that);case CompositeArtworkRef():
return composite(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( SingleArtworkRef value)?  $default,{TResult? Function( CompositeArtworkRef value)?  composite,}){
final _that = this;
switch (_that) {
case SingleArtworkRef() when $default != null:
return $default(_that);case CompositeArtworkRef() when composite != null:
return composite(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String serverId,  String itemId,  String? albumId,  String? version)?  $default,{TResult Function( String serverId,  String compositeId,  List<String> sourceItemIds)?  composite,required TResult orElse(),}) {final _that = this;
switch (_that) {
case SingleArtworkRef() when $default != null:
return $default(_that.serverId,_that.itemId,_that.albumId,_that.version);case CompositeArtworkRef() when composite != null:
return composite(_that.serverId,_that.compositeId,_that.sourceItemIds);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String serverId,  String itemId,  String? albumId,  String? version)  $default,{required TResult Function( String serverId,  String compositeId,  List<String> sourceItemIds)  composite,}) {final _that = this;
switch (_that) {
case SingleArtworkRef():
return $default(_that.serverId,_that.itemId,_that.albumId,_that.version);case CompositeArtworkRef():
return composite(_that.serverId,_that.compositeId,_that.sourceItemIds);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String serverId,  String itemId,  String? albumId,  String? version)?  $default,{TResult? Function( String serverId,  String compositeId,  List<String> sourceItemIds)?  composite,}) {final _that = this;
switch (_that) {
case SingleArtworkRef() when $default != null:
return $default(_that.serverId,_that.itemId,_that.albumId,_that.version);case CompositeArtworkRef() when composite != null:
return composite(_that.serverId,_that.compositeId,_that.sourceItemIds);case _:
  return null;

}
}

}

/// @nodoc


class SingleArtworkRef extends ArtworkRef {
  const SingleArtworkRef({required this.serverId, required this.itemId, this.albumId, this.version}): super._();
  

@override final  String serverId;
 final  String itemId;
 final  String? albumId;
 final  String? version;

/// Create a copy of ArtworkRef
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SingleArtworkRefCopyWith<SingleArtworkRef> get copyWith => _$SingleArtworkRefCopyWithImpl<SingleArtworkRef>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is SingleArtworkRef&&(identical(other.serverId, serverId) || other.serverId == serverId)&&(identical(other.itemId, itemId) || other.itemId == itemId)&&(identical(other.albumId, albumId) || other.albumId == albumId)&&(identical(other.version, version) || other.version == version));
}


@override
int get hashCode {
    return Object.hash(runtimeType,serverId,itemId,albumId,version);
}

@override
String toString() {
    return 'ArtworkRef(serverId: $serverId, itemId: $itemId, albumId: $albumId, version: $version)';
}


}

/// @nodoc
abstract mixin class $SingleArtworkRefCopyWith<$Res> implements $ArtworkRefCopyWith<$Res> {
  factory $SingleArtworkRefCopyWith(SingleArtworkRef value, $Res Function(SingleArtworkRef) _then) = _$SingleArtworkRefCopyWithImpl;
@override @useResult
$Res call({
 String serverId, String itemId, String? albumId, String? version
});




}
/// @nodoc
class _$SingleArtworkRefCopyWithImpl<$Res>
    implements $SingleArtworkRefCopyWith<$Res> {
  _$SingleArtworkRefCopyWithImpl(this._self, this._then);

  final SingleArtworkRef _self;
  final $Res Function(SingleArtworkRef) _then;

/// Create a copy of ArtworkRef
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? serverId = null,Object? itemId = null,Object? albumId = freezed,Object? version = freezed,}) {
  return _then(SingleArtworkRef(
serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,itemId: null == itemId ? _self.itemId : itemId // ignore: cast_nullable_to_non_nullable
as String,albumId: freezed == albumId ? _self.albumId : albumId // ignore: cast_nullable_to_non_nullable
as String?,version: freezed == version ? _self.version : version // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc


class CompositeArtworkRef extends ArtworkRef {
  const CompositeArtworkRef({required this.serverId, required this.compositeId, required  List<String> sourceItemIds}): _sourceItemIds = sourceItemIds,super._();
  

@override final  String serverId;
 final  String compositeId;
 final  List<String> _sourceItemIds;
 List<String> get sourceItemIds {
  if (_sourceItemIds is EqualUnmodifiableListView) return _sourceItemIds;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_sourceItemIds);
}


/// Create a copy of ArtworkRef
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$CompositeArtworkRefCopyWith<CompositeArtworkRef> get copyWith => _$CompositeArtworkRefCopyWithImpl<CompositeArtworkRef>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is CompositeArtworkRef&&(identical(other.serverId, serverId) || other.serverId == serverId)&&(identical(other.compositeId, compositeId) || other.compositeId == compositeId)&&const DeepCollectionEquality().equals(other.sourceItemIds, _sourceItemIds));
}


@override
int get hashCode {
    return Object.hash(runtimeType,serverId,compositeId,const DeepCollectionEquality().hash(_sourceItemIds));
}

@override
String toString() {
    return 'ArtworkRef.composite(serverId: $serverId, compositeId: $compositeId, sourceItemIds: $sourceItemIds)';
}


}

/// @nodoc
abstract mixin class $CompositeArtworkRefCopyWith<$Res> implements $ArtworkRefCopyWith<$Res> {
  factory $CompositeArtworkRefCopyWith(CompositeArtworkRef value, $Res Function(CompositeArtworkRef) _then) = _$CompositeArtworkRefCopyWithImpl;
@override @useResult
$Res call({
 String serverId, String compositeId, List<String> sourceItemIds
});




}
/// @nodoc
class _$CompositeArtworkRefCopyWithImpl<$Res>
    implements $CompositeArtworkRefCopyWith<$Res> {
  _$CompositeArtworkRefCopyWithImpl(this._self, this._then);

  final CompositeArtworkRef _self;
  final $Res Function(CompositeArtworkRef) _then;

/// Create a copy of ArtworkRef
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? serverId = null,Object? compositeId = null,Object? sourceItemIds = null,}) {
  return _then(CompositeArtworkRef(
serverId: null == serverId ? _self.serverId : serverId // ignore: cast_nullable_to_non_nullable
as String,compositeId: null == compositeId ? _self.compositeId : compositeId // ignore: cast_nullable_to_non_nullable
as String,sourceItemIds: null == sourceItemIds ? _self._sourceItemIds : sourceItemIds // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
