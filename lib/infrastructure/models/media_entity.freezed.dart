// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'media_entity.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$MediaEntity {

 String get id; String get name; MediaItemType get type; String? get artist; String? get album; String? get albumId; String? get artistId; int? get indexNumber; int? get parentIndexNumber; int? get productionYear; String? get releaseDate; String? get overview; int? get durationTicks; bool? get isFavorite; String? get imageTag; String? get blurHash; Map<String, String> get imageTags;/// The server's version stamp for the cover [toArtworkRef] addresses —
/// for a song, its **album's** cover, since songs share the album's
/// cache file. Jellyfin: the `Primary` image tag (a song's
/// `AlbumPrimaryImageTag`); Plex: the versioned thumb path
/// (`/library/metadata/<id>/thumb/<ts>`, a song's `parentThumb`). Null
/// for the indexed backends and whenever the server sent none; a null
/// version never invalidates a cached cover. It becomes
/// `SingleArtworkRef.version`, which is what lets a cover replaced on
/// the server replace the one on disk.
 String? get artworkVersion; List<String> get artistNames; List<String> get genres; int? get childCount; int? get recursiveItemCount; int? get bitRate; int? get sampleRate; int? get bitDepth; int? get channels; String? get codec; String? get container; int? get size; String? get composer;/// Loudness normalisation measured by the **server** (Plex's loudness
/// analysis: the audio stream's `gain` / `albumGain` / `peak` /
/// `albumPeak`, only in the full item; Jellyfin's `NormalizationGain` /
/// `AlbumNormalizationGain`, no peak). Gains in dB to the ReplayGain
/// reference, peaks linear (1.0 = full scale). They survive a transcode
/// that drops the file's own ReplayGain tags: the engine applies them
/// as mpv's `replaygain-fallback`, which mpv uses only for a file
/// without tags (`effectiveReplayGain`). Null when the server never
/// analysed the file, and on the indexed backends (mpv reads the tags).
 double? get trackGain; double? get albumGain; double? get trackPeak; double? get albumPeak;/// Plex only: the file's Part key (`/library/parts/…`). Every Plex list
/// response already carries it, and it is all a direct-play stream URL
/// needs — so keeping it here saves a `library.item` per track when a
/// queue is built. Null for the other backends, and on entities
/// persisted without it; `PlexMusicService.getStreamUrl`
/// falls back to fetching it.
 String? get streamKey;/// A track listed in a playlist: its entry there (Plex
/// `playlistItemID`, Jellyfin `PlaylistItemId`). A playlist may hold
/// one track twice, and removing or moving names the entry, so the
/// copy chosen is the one that goes. Null for a track listed anywhere
/// else, and on the indexed backends, whose playlists hold a track at
/// most once (their key is playlist + track).
 String? get playlistItemId;/// A playlist the server fills by a rule (Plex's smart ones): its songs
/// are not the user's to add, remove or move.
 bool get smart;/// How many times the **server** thinks this item has been played.
///
/// Plex `viewCount`, Jellyfin `UserData.PlayCount`, and the
/// `local_tracks.play_count` column for SMB/Local. Null when the
/// backend doesn't report it for this item type.
///
/// This is the cold-start half of the taste signal: a user arriving
/// from years of another client of the server already has a rich history
/// there, and without reading it the For You feed would sit empty until
/// the device-local `PlayEvents` log filled up. The two are additive —
/// see `TasteProfile`.
 int? get playCount;/// When the **server** last saw this item played. Same sources and
/// same caveats as [playCount].
 DateTime? get lastPlayedAt;
/// Create a copy of MediaEntity
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MediaEntityCopyWith<MediaEntity> get copyWith => _$MediaEntityCopyWithImpl<MediaEntity>(this as MediaEntity, _$identity);

  /// Serializes this MediaEntity to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MediaEntity;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MediaEntity&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.type, _this.type) || other.type == _this.type)&&(identical(other.artist, _this.artist) || other.artist == _this.artist)&&(identical(other.album, _this.album) || other.album == _this.album)&&(identical(other.albumId, _this.albumId) || other.albumId == _this.albumId)&&(identical(other.artistId, _this.artistId) || other.artistId == _this.artistId)&&(identical(other.indexNumber, _this.indexNumber) || other.indexNumber == _this.indexNumber)&&(identical(other.parentIndexNumber, _this.parentIndexNumber) || other.parentIndexNumber == _this.parentIndexNumber)&&(identical(other.productionYear, _this.productionYear) || other.productionYear == _this.productionYear)&&(identical(other.releaseDate, _this.releaseDate) || other.releaseDate == _this.releaseDate)&&(identical(other.overview, _this.overview) || other.overview == _this.overview)&&(identical(other.durationTicks, _this.durationTicks) || other.durationTicks == _this.durationTicks)&&(identical(other.isFavorite, _this.isFavorite) || other.isFavorite == _this.isFavorite)&&(identical(other.imageTag, _this.imageTag) || other.imageTag == _this.imageTag)&&(identical(other.blurHash, _this.blurHash) || other.blurHash == _this.blurHash)&&const DeepCollectionEquality().equals(other.imageTags, _this.imageTags)&&(identical(other.artworkVersion, _this.artworkVersion) || other.artworkVersion == _this.artworkVersion)&&const DeepCollectionEquality().equals(other.artistNames, _this.artistNames)&&const DeepCollectionEquality().equals(other.genres, _this.genres)&&(identical(other.childCount, _this.childCount) || other.childCount == _this.childCount)&&(identical(other.recursiveItemCount, _this.recursiveItemCount) || other.recursiveItemCount == _this.recursiveItemCount)&&(identical(other.bitRate, _this.bitRate) || other.bitRate == _this.bitRate)&&(identical(other.sampleRate, _this.sampleRate) || other.sampleRate == _this.sampleRate)&&(identical(other.bitDepth, _this.bitDepth) || other.bitDepth == _this.bitDepth)&&(identical(other.channels, _this.channels) || other.channels == _this.channels)&&(identical(other.codec, _this.codec) || other.codec == _this.codec)&&(identical(other.container, _this.container) || other.container == _this.container)&&(identical(other.size, _this.size) || other.size == _this.size)&&(identical(other.composer, _this.composer) || other.composer == _this.composer)&&(identical(other.trackGain, _this.trackGain) || other.trackGain == _this.trackGain)&&(identical(other.albumGain, _this.albumGain) || other.albumGain == _this.albumGain)&&(identical(other.trackPeak, _this.trackPeak) || other.trackPeak == _this.trackPeak)&&(identical(other.albumPeak, _this.albumPeak) || other.albumPeak == _this.albumPeak)&&(identical(other.streamKey, _this.streamKey) || other.streamKey == _this.streamKey)&&(identical(other.playlistItemId, _this.playlistItemId) || other.playlistItemId == _this.playlistItemId)&&(identical(other.smart, _this.smart) || other.smart == _this.smart)&&(identical(other.playCount, _this.playCount) || other.playCount == _this.playCount)&&(identical(other.lastPlayedAt, _this.lastPlayedAt) || other.lastPlayedAt == _this.lastPlayedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MediaEntity;
  return Object.hashAll([runtimeType,_this.id,_this.name,_this.type,_this.artist,_this.album,_this.albumId,_this.artistId,_this.indexNumber,_this.parentIndexNumber,_this.productionYear,_this.releaseDate,_this.overview,_this.durationTicks,_this.isFavorite,_this.imageTag,_this.blurHash,const DeepCollectionEquality().hash(_this.imageTags),_this.artworkVersion,const DeepCollectionEquality().hash(_this.artistNames),const DeepCollectionEquality().hash(_this.genres),_this.childCount,_this.recursiveItemCount,_this.bitRate,_this.sampleRate,_this.bitDepth,_this.channels,_this.codec,_this.container,_this.size,_this.composer,_this.trackGain,_this.albumGain,_this.trackPeak,_this.albumPeak,_this.streamKey,_this.playlistItemId,_this.smart,_this.playCount,_this.lastPlayedAt]);
}

@override
String toString() {
  final _this = this as MediaEntity;
  return 'MediaEntity(id: ${_this.id}, name: ${_this.name}, type: ${_this.type}, artist: ${_this.artist}, album: ${_this.album}, albumId: ${_this.albumId}, artistId: ${_this.artistId}, indexNumber: ${_this.indexNumber}, parentIndexNumber: ${_this.parentIndexNumber}, productionYear: ${_this.productionYear}, releaseDate: ${_this.releaseDate}, overview: ${_this.overview}, durationTicks: ${_this.durationTicks}, isFavorite: ${_this.isFavorite}, imageTag: ${_this.imageTag}, blurHash: ${_this.blurHash}, imageTags: ${_this.imageTags}, artworkVersion: ${_this.artworkVersion}, artistNames: ${_this.artistNames}, genres: ${_this.genres}, childCount: ${_this.childCount}, recursiveItemCount: ${_this.recursiveItemCount}, bitRate: ${_this.bitRate}, sampleRate: ${_this.sampleRate}, bitDepth: ${_this.bitDepth}, channels: ${_this.channels}, codec: ${_this.codec}, container: ${_this.container}, size: ${_this.size}, composer: ${_this.composer}, trackGain: ${_this.trackGain}, albumGain: ${_this.albumGain}, trackPeak: ${_this.trackPeak}, albumPeak: ${_this.albumPeak}, streamKey: ${_this.streamKey}, playlistItemId: ${_this.playlistItemId}, smart: ${_this.smart}, playCount: ${_this.playCount}, lastPlayedAt: ${_this.lastPlayedAt})';
}


}

/// @nodoc
abstract mixin class $MediaEntityCopyWith<$Res>  {
  factory $MediaEntityCopyWith(MediaEntity value, $Res Function(MediaEntity) _then) = _$MediaEntityCopyWithImpl;
@useResult
$Res call({
 String id, String name, MediaItemType type, String? artist, String? album, String? albumId, String? artistId, int? indexNumber, int? parentIndexNumber, int? productionYear, String? releaseDate, String? overview, int? durationTicks, bool? isFavorite, String? imageTag, String? blurHash, Map<String, String> imageTags, String? artworkVersion, List<String> artistNames, List<String> genres, int? childCount, int? recursiveItemCount, int? bitRate, int? sampleRate, int? bitDepth, int? channels, String? codec, String? container, int? size, String? composer, double? trackGain, double? albumGain, double? trackPeak, double? albumPeak, String? streamKey, String? playlistItemId, bool smart, int? playCount, DateTime? lastPlayedAt
});




}
/// @nodoc
class _$MediaEntityCopyWithImpl<$Res>
    implements $MediaEntityCopyWith<$Res> {
  _$MediaEntityCopyWithImpl(this._self, this._then);

  final MediaEntity _self;
  final $Res Function(MediaEntity) _then;

/// Create a copy of MediaEntity
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? type = null,Object? artist = freezed,Object? album = freezed,Object? albumId = freezed,Object? artistId = freezed,Object? indexNumber = freezed,Object? parentIndexNumber = freezed,Object? productionYear = freezed,Object? releaseDate = freezed,Object? overview = freezed,Object? durationTicks = freezed,Object? isFavorite = freezed,Object? imageTag = freezed,Object? blurHash = freezed,Object? imageTags = null,Object? artworkVersion = freezed,Object? artistNames = null,Object? genres = null,Object? childCount = freezed,Object? recursiveItemCount = freezed,Object? bitRate = freezed,Object? sampleRate = freezed,Object? bitDepth = freezed,Object? channels = freezed,Object? codec = freezed,Object? container = freezed,Object? size = freezed,Object? composer = freezed,Object? trackGain = freezed,Object? albumGain = freezed,Object? trackPeak = freezed,Object? albumPeak = freezed,Object? streamKey = freezed,Object? playlistItemId = freezed,Object? smart = null,Object? playCount = freezed,Object? lastPlayedAt = freezed,}) {
  return _then(MediaEntity(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as MediaItemType,artist: freezed == artist ? _self.artist : artist // ignore: cast_nullable_to_non_nullable
as String?,album: freezed == album ? _self.album : album // ignore: cast_nullable_to_non_nullable
as String?,albumId: freezed == albumId ? _self.albumId : albumId // ignore: cast_nullable_to_non_nullable
as String?,artistId: freezed == artistId ? _self.artistId : artistId // ignore: cast_nullable_to_non_nullable
as String?,indexNumber: freezed == indexNumber ? _self.indexNumber : indexNumber // ignore: cast_nullable_to_non_nullable
as int?,parentIndexNumber: freezed == parentIndexNumber ? _self.parentIndexNumber : parentIndexNumber // ignore: cast_nullable_to_non_nullable
as int?,productionYear: freezed == productionYear ? _self.productionYear : productionYear // ignore: cast_nullable_to_non_nullable
as int?,releaseDate: freezed == releaseDate ? _self.releaseDate : releaseDate // ignore: cast_nullable_to_non_nullable
as String?,overview: freezed == overview ? _self.overview : overview // ignore: cast_nullable_to_non_nullable
as String?,durationTicks: freezed == durationTicks ? _self.durationTicks : durationTicks // ignore: cast_nullable_to_non_nullable
as int?,isFavorite: freezed == isFavorite ? _self.isFavorite : isFavorite // ignore: cast_nullable_to_non_nullable
as bool?,imageTag: freezed == imageTag ? _self.imageTag : imageTag // ignore: cast_nullable_to_non_nullable
as String?,blurHash: freezed == blurHash ? _self.blurHash : blurHash // ignore: cast_nullable_to_non_nullable
as String?,imageTags: null == imageTags ? _self.imageTags : imageTags // ignore: cast_nullable_to_non_nullable
as Map<String, String>,artworkVersion: freezed == artworkVersion ? _self.artworkVersion : artworkVersion // ignore: cast_nullable_to_non_nullable
as String?,artistNames: null == artistNames ? _self.artistNames : artistNames // ignore: cast_nullable_to_non_nullable
as List<String>,genres: null == genres ? _self.genres : genres // ignore: cast_nullable_to_non_nullable
as List<String>,childCount: freezed == childCount ? _self.childCount : childCount // ignore: cast_nullable_to_non_nullable
as int?,recursiveItemCount: freezed == recursiveItemCount ? _self.recursiveItemCount : recursiveItemCount // ignore: cast_nullable_to_non_nullable
as int?,bitRate: freezed == bitRate ? _self.bitRate : bitRate // ignore: cast_nullable_to_non_nullable
as int?,sampleRate: freezed == sampleRate ? _self.sampleRate : sampleRate // ignore: cast_nullable_to_non_nullable
as int?,bitDepth: freezed == bitDepth ? _self.bitDepth : bitDepth // ignore: cast_nullable_to_non_nullable
as int?,channels: freezed == channels ? _self.channels : channels // ignore: cast_nullable_to_non_nullable
as int?,codec: freezed == codec ? _self.codec : codec // ignore: cast_nullable_to_non_nullable
as String?,container: freezed == container ? _self.container : container // ignore: cast_nullable_to_non_nullable
as String?,size: freezed == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as int?,composer: freezed == composer ? _self.composer : composer // ignore: cast_nullable_to_non_nullable
as String?,trackGain: freezed == trackGain ? _self.trackGain : trackGain // ignore: cast_nullable_to_non_nullable
as double?,albumGain: freezed == albumGain ? _self.albumGain : albumGain // ignore: cast_nullable_to_non_nullable
as double?,trackPeak: freezed == trackPeak ? _self.trackPeak : trackPeak // ignore: cast_nullable_to_non_nullable
as double?,albumPeak: freezed == albumPeak ? _self.albumPeak : albumPeak // ignore: cast_nullable_to_non_nullable
as double?,streamKey: freezed == streamKey ? _self.streamKey : streamKey // ignore: cast_nullable_to_non_nullable
as String?,playlistItemId: freezed == playlistItemId ? _self.playlistItemId : playlistItemId // ignore: cast_nullable_to_non_nullable
as String?,smart: null == smart ? _self.smart : smart // ignore: cast_nullable_to_non_nullable
as bool,playCount: freezed == playCount ? _self.playCount : playCount // ignore: cast_nullable_to_non_nullable
as int?,lastPlayedAt: freezed == lastPlayedAt ? _self.lastPlayedAt : lastPlayedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [MediaEntity].
extension MediaEntityPatterns on MediaEntity {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MediaEntity value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MediaEntity() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MediaEntity value)  $default,){
final _that = this;
switch (_that) {
case _MediaEntity():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MediaEntity value)?  $default,){
final _that = this;
switch (_that) {
case _MediaEntity() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  MediaItemType type,  String? artist,  String? album,  String? albumId,  String? artistId,  int? indexNumber,  int? parentIndexNumber,  int? productionYear,  String? releaseDate,  String? overview,  int? durationTicks,  bool? isFavorite,  String? imageTag,  String? blurHash,  Map<String, String> imageTags,  String? artworkVersion,  List<String> artistNames,  List<String> genres,  int? childCount,  int? recursiveItemCount,  int? bitRate,  int? sampleRate,  int? bitDepth,  int? channels,  String? codec,  String? container,  int? size,  String? composer,  double? trackGain,  double? albumGain,  double? trackPeak,  double? albumPeak,  String? streamKey,  String? playlistItemId,  bool smart,  int? playCount,  DateTime? lastPlayedAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MediaEntity() when $default != null:
return $default(_that.id,_that.name,_that.type,_that.artist,_that.album,_that.albumId,_that.artistId,_that.indexNumber,_that.parentIndexNumber,_that.productionYear,_that.releaseDate,_that.overview,_that.durationTicks,_that.isFavorite,_that.imageTag,_that.blurHash,_that.imageTags,_that.artworkVersion,_that.artistNames,_that.genres,_that.childCount,_that.recursiveItemCount,_that.bitRate,_that.sampleRate,_that.bitDepth,_that.channels,_that.codec,_that.container,_that.size,_that.composer,_that.trackGain,_that.albumGain,_that.trackPeak,_that.albumPeak,_that.streamKey,_that.playlistItemId,_that.smart,_that.playCount,_that.lastPlayedAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  MediaItemType type,  String? artist,  String? album,  String? albumId,  String? artistId,  int? indexNumber,  int? parentIndexNumber,  int? productionYear,  String? releaseDate,  String? overview,  int? durationTicks,  bool? isFavorite,  String? imageTag,  String? blurHash,  Map<String, String> imageTags,  String? artworkVersion,  List<String> artistNames,  List<String> genres,  int? childCount,  int? recursiveItemCount,  int? bitRate,  int? sampleRate,  int? bitDepth,  int? channels,  String? codec,  String? container,  int? size,  String? composer,  double? trackGain,  double? albumGain,  double? trackPeak,  double? albumPeak,  String? streamKey,  String? playlistItemId,  bool smart,  int? playCount,  DateTime? lastPlayedAt)  $default,) {final _that = this;
switch (_that) {
case _MediaEntity():
return $default(_that.id,_that.name,_that.type,_that.artist,_that.album,_that.albumId,_that.artistId,_that.indexNumber,_that.parentIndexNumber,_that.productionYear,_that.releaseDate,_that.overview,_that.durationTicks,_that.isFavorite,_that.imageTag,_that.blurHash,_that.imageTags,_that.artworkVersion,_that.artistNames,_that.genres,_that.childCount,_that.recursiveItemCount,_that.bitRate,_that.sampleRate,_that.bitDepth,_that.channels,_that.codec,_that.container,_that.size,_that.composer,_that.trackGain,_that.albumGain,_that.trackPeak,_that.albumPeak,_that.streamKey,_that.playlistItemId,_that.smart,_that.playCount,_that.lastPlayedAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  MediaItemType type,  String? artist,  String? album,  String? albumId,  String? artistId,  int? indexNumber,  int? parentIndexNumber,  int? productionYear,  String? releaseDate,  String? overview,  int? durationTicks,  bool? isFavorite,  String? imageTag,  String? blurHash,  Map<String, String> imageTags,  String? artworkVersion,  List<String> artistNames,  List<String> genres,  int? childCount,  int? recursiveItemCount,  int? bitRate,  int? sampleRate,  int? bitDepth,  int? channels,  String? codec,  String? container,  int? size,  String? composer,  double? trackGain,  double? albumGain,  double? trackPeak,  double? albumPeak,  String? streamKey,  String? playlistItemId,  bool smart,  int? playCount,  DateTime? lastPlayedAt)?  $default,) {final _that = this;
switch (_that) {
case _MediaEntity() when $default != null:
return $default(_that.id,_that.name,_that.type,_that.artist,_that.album,_that.albumId,_that.artistId,_that.indexNumber,_that.parentIndexNumber,_that.productionYear,_that.releaseDate,_that.overview,_that.durationTicks,_that.isFavorite,_that.imageTag,_that.blurHash,_that.imageTags,_that.artworkVersion,_that.artistNames,_that.genres,_that.childCount,_that.recursiveItemCount,_that.bitRate,_that.sampleRate,_that.bitDepth,_that.channels,_that.codec,_that.container,_that.size,_that.composer,_that.trackGain,_that.albumGain,_that.trackPeak,_that.albumPeak,_that.streamKey,_that.playlistItemId,_that.smart,_that.playCount,_that.lastPlayedAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MediaEntity implements MediaEntity {
  const _MediaEntity({required this.id, required this.name, required this.type, this.artist, this.album, this.albumId, this.artistId, this.indexNumber, this.parentIndexNumber, this.productionYear, this.releaseDate, this.overview, this.durationTicks, this.isFavorite, this.imageTag, this.blurHash,  Map<String, String> imageTags = const {}, this.artworkVersion,  List<String> artistNames = const [],  List<String> genres = const [], this.childCount, this.recursiveItemCount, this.bitRate, this.sampleRate, this.bitDepth, this.channels, this.codec, this.container, this.size, this.composer, this.trackGain, this.albumGain, this.trackPeak, this.albumPeak, this.streamKey, this.playlistItemId, this.smart = false, this.playCount, this.lastPlayedAt}): _imageTags = imageTags,_artistNames = artistNames,_genres = genres;
  factory _MediaEntity.fromJson(Map<String, dynamic> json) => _$MediaEntityFromJson(json);

@override final  String id;
@override final  String name;
@override final  MediaItemType type;
@override final  String? artist;
@override final  String? album;
@override final  String? albumId;
@override final  String? artistId;
@override final  int? indexNumber;
@override final  int? parentIndexNumber;
@override final  int? productionYear;
@override final  String? releaseDate;
@override final  String? overview;
@override final  int? durationTicks;
@override final  bool? isFavorite;
@override final  String? imageTag;
@override final  String? blurHash;
 final  Map<String, String> _imageTags;
@override@JsonKey() Map<String, String> get imageTags {
  if (_imageTags is EqualUnmodifiableMapView) return _imageTags;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_imageTags);
}

/// The server's version stamp for the cover [toArtworkRef] addresses —
/// for a song, its **album's** cover, since songs share the album's
/// cache file. Jellyfin: the `Primary` image tag (a song's
/// `AlbumPrimaryImageTag`); Plex: the versioned thumb path
/// (`/library/metadata/<id>/thumb/<ts>`, a song's `parentThumb`). Null
/// for the indexed backends and whenever the server sent none; a null
/// version never invalidates a cached cover. It becomes
/// `SingleArtworkRef.version`, which is what lets a cover replaced on
/// the server replace the one on disk.
@override final  String? artworkVersion;
 final  List<String> _artistNames;
@override@JsonKey() List<String> get artistNames {
  if (_artistNames is EqualUnmodifiableListView) return _artistNames;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_artistNames);
}

 final  List<String> _genres;
@override@JsonKey() List<String> get genres {
  if (_genres is EqualUnmodifiableListView) return _genres;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_genres);
}

@override final  int? childCount;
@override final  int? recursiveItemCount;
@override final  int? bitRate;
@override final  int? sampleRate;
@override final  int? bitDepth;
@override final  int? channels;
@override final  String? codec;
@override final  String? container;
@override final  int? size;
@override final  String? composer;
/// Loudness normalisation measured by the **server** (Plex's loudness
/// analysis: the audio stream's `gain` / `albumGain` / `peak` /
/// `albumPeak`, only in the full item; Jellyfin's `NormalizationGain` /
/// `AlbumNormalizationGain`, no peak). Gains in dB to the ReplayGain
/// reference, peaks linear (1.0 = full scale). They survive a transcode
/// that drops the file's own ReplayGain tags: the engine applies them
/// as mpv's `replaygain-fallback`, which mpv uses only for a file
/// without tags (`effectiveReplayGain`). Null when the server never
/// analysed the file, and on the indexed backends (mpv reads the tags).
@override final  double? trackGain;
@override final  double? albumGain;
@override final  double? trackPeak;
@override final  double? albumPeak;
/// Plex only: the file's Part key (`/library/parts/…`). Every Plex list
/// response already carries it, and it is all a direct-play stream URL
/// needs — so keeping it here saves a `library.item` per track when a
/// queue is built. Null for the other backends, and on entities
/// persisted without it; `PlexMusicService.getStreamUrl`
/// falls back to fetching it.
@override final  String? streamKey;
/// A track listed in a playlist: its entry there (Plex
/// `playlistItemID`, Jellyfin `PlaylistItemId`). A playlist may hold
/// one track twice, and removing or moving names the entry, so the
/// copy chosen is the one that goes. Null for a track listed anywhere
/// else, and on the indexed backends, whose playlists hold a track at
/// most once (their key is playlist + track).
@override final  String? playlistItemId;
/// A playlist the server fills by a rule (Plex's smart ones): its songs
/// are not the user's to add, remove or move.
@override@JsonKey() final  bool smart;
/// How many times the **server** thinks this item has been played.
///
/// Plex `viewCount`, Jellyfin `UserData.PlayCount`, and the
/// `local_tracks.play_count` column for SMB/Local. Null when the
/// backend doesn't report it for this item type.
///
/// This is the cold-start half of the taste signal: a user arriving
/// from years of another client of the server already has a rich history
/// there, and without reading it the For You feed would sit empty until
/// the device-local `PlayEvents` log filled up. The two are additive —
/// see `TasteProfile`.
@override final  int? playCount;
/// When the **server** last saw this item played. Same sources and
/// same caveats as [playCount].
@override final  DateTime? lastPlayedAt;

/// Create a copy of MediaEntity
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MediaEntityCopyWith<_MediaEntity> get copyWith => __$MediaEntityCopyWithImpl<_MediaEntity>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MediaEntityToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MediaEntity&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.type, type) || other.type == type)&&(identical(other.artist, artist) || other.artist == artist)&&(identical(other.album, album) || other.album == album)&&(identical(other.albumId, albumId) || other.albumId == albumId)&&(identical(other.artistId, artistId) || other.artistId == artistId)&&(identical(other.indexNumber, indexNumber) || other.indexNumber == indexNumber)&&(identical(other.parentIndexNumber, parentIndexNumber) || other.parentIndexNumber == parentIndexNumber)&&(identical(other.productionYear, productionYear) || other.productionYear == productionYear)&&(identical(other.releaseDate, releaseDate) || other.releaseDate == releaseDate)&&(identical(other.overview, overview) || other.overview == overview)&&(identical(other.durationTicks, durationTicks) || other.durationTicks == durationTicks)&&(identical(other.isFavorite, isFavorite) || other.isFavorite == isFavorite)&&(identical(other.imageTag, imageTag) || other.imageTag == imageTag)&&(identical(other.blurHash, blurHash) || other.blurHash == blurHash)&&const DeepCollectionEquality().equals(other.imageTags, _imageTags)&&(identical(other.artworkVersion, artworkVersion) || other.artworkVersion == artworkVersion)&&const DeepCollectionEquality().equals(other.artistNames, _artistNames)&&const DeepCollectionEquality().equals(other.genres, _genres)&&(identical(other.childCount, childCount) || other.childCount == childCount)&&(identical(other.recursiveItemCount, recursiveItemCount) || other.recursiveItemCount == recursiveItemCount)&&(identical(other.bitRate, bitRate) || other.bitRate == bitRate)&&(identical(other.sampleRate, sampleRate) || other.sampleRate == sampleRate)&&(identical(other.bitDepth, bitDepth) || other.bitDepth == bitDepth)&&(identical(other.channels, channels) || other.channels == channels)&&(identical(other.codec, codec) || other.codec == codec)&&(identical(other.container, container) || other.container == container)&&(identical(other.size, size) || other.size == size)&&(identical(other.composer, composer) || other.composer == composer)&&(identical(other.trackGain, trackGain) || other.trackGain == trackGain)&&(identical(other.albumGain, albumGain) || other.albumGain == albumGain)&&(identical(other.trackPeak, trackPeak) || other.trackPeak == trackPeak)&&(identical(other.albumPeak, albumPeak) || other.albumPeak == albumPeak)&&(identical(other.streamKey, streamKey) || other.streamKey == streamKey)&&(identical(other.playlistItemId, playlistItemId) || other.playlistItemId == playlistItemId)&&(identical(other.smart, smart) || other.smart == smart)&&(identical(other.playCount, playCount) || other.playCount == playCount)&&(identical(other.lastPlayedAt, lastPlayedAt) || other.lastPlayedAt == lastPlayedAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,id,name,type,artist,album,albumId,artistId,indexNumber,parentIndexNumber,productionYear,releaseDate,overview,durationTicks,isFavorite,imageTag,blurHash,const DeepCollectionEquality().hash(_imageTags),artworkVersion,const DeepCollectionEquality().hash(_artistNames),const DeepCollectionEquality().hash(_genres),childCount,recursiveItemCount,bitRate,sampleRate,bitDepth,channels,codec,container,size,composer,trackGain,albumGain,trackPeak,albumPeak,streamKey,playlistItemId,smart,playCount,lastPlayedAt]);
}

@override
String toString() {
    return 'MediaEntity(id: $id, name: $name, type: $type, artist: $artist, album: $album, albumId: $albumId, artistId: $artistId, indexNumber: $indexNumber, parentIndexNumber: $parentIndexNumber, productionYear: $productionYear, releaseDate: $releaseDate, overview: $overview, durationTicks: $durationTicks, isFavorite: $isFavorite, imageTag: $imageTag, blurHash: $blurHash, imageTags: $imageTags, artworkVersion: $artworkVersion, artistNames: $artistNames, genres: $genres, childCount: $childCount, recursiveItemCount: $recursiveItemCount, bitRate: $bitRate, sampleRate: $sampleRate, bitDepth: $bitDepth, channels: $channels, codec: $codec, container: $container, size: $size, composer: $composer, trackGain: $trackGain, albumGain: $albumGain, trackPeak: $trackPeak, albumPeak: $albumPeak, streamKey: $streamKey, playlistItemId: $playlistItemId, smart: $smart, playCount: $playCount, lastPlayedAt: $lastPlayedAt)';
}


}

/// @nodoc
abstract mixin class _$MediaEntityCopyWith<$Res> implements $MediaEntityCopyWith<$Res> {
  factory _$MediaEntityCopyWith(_MediaEntity value, $Res Function(_MediaEntity) _then) = __$MediaEntityCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, MediaItemType type, String? artist, String? album, String? albumId, String? artistId, int? indexNumber, int? parentIndexNumber, int? productionYear, String? releaseDate, String? overview, int? durationTicks, bool? isFavorite, String? imageTag, String? blurHash, Map<String, String> imageTags, String? artworkVersion, List<String> artistNames, List<String> genres, int? childCount, int? recursiveItemCount, int? bitRate, int? sampleRate, int? bitDepth, int? channels, String? codec, String? container, int? size, String? composer, double? trackGain, double? albumGain, double? trackPeak, double? albumPeak, String? streamKey, String? playlistItemId, bool smart, int? playCount, DateTime? lastPlayedAt
});




}
/// @nodoc
class __$MediaEntityCopyWithImpl<$Res>
    implements _$MediaEntityCopyWith<$Res> {
  __$MediaEntityCopyWithImpl(this._self, this._then);

  final _MediaEntity _self;
  final $Res Function(_MediaEntity) _then;

/// Create a copy of MediaEntity
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? type = null,Object? artist = freezed,Object? album = freezed,Object? albumId = freezed,Object? artistId = freezed,Object? indexNumber = freezed,Object? parentIndexNumber = freezed,Object? productionYear = freezed,Object? releaseDate = freezed,Object? overview = freezed,Object? durationTicks = freezed,Object? isFavorite = freezed,Object? imageTag = freezed,Object? blurHash = freezed,Object? imageTags = null,Object? artworkVersion = freezed,Object? artistNames = null,Object? genres = null,Object? childCount = freezed,Object? recursiveItemCount = freezed,Object? bitRate = freezed,Object? sampleRate = freezed,Object? bitDepth = freezed,Object? channels = freezed,Object? codec = freezed,Object? container = freezed,Object? size = freezed,Object? composer = freezed,Object? trackGain = freezed,Object? albumGain = freezed,Object? trackPeak = freezed,Object? albumPeak = freezed,Object? streamKey = freezed,Object? playlistItemId = freezed,Object? smart = null,Object? playCount = freezed,Object? lastPlayedAt = freezed,}) {
  return _then(_MediaEntity(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,type: null == type ? _self.type : type // ignore: cast_nullable_to_non_nullable
as MediaItemType,artist: freezed == artist ? _self.artist : artist // ignore: cast_nullable_to_non_nullable
as String?,album: freezed == album ? _self.album : album // ignore: cast_nullable_to_non_nullable
as String?,albumId: freezed == albumId ? _self.albumId : albumId // ignore: cast_nullable_to_non_nullable
as String?,artistId: freezed == artistId ? _self.artistId : artistId // ignore: cast_nullable_to_non_nullable
as String?,indexNumber: freezed == indexNumber ? _self.indexNumber : indexNumber // ignore: cast_nullable_to_non_nullable
as int?,parentIndexNumber: freezed == parentIndexNumber ? _self.parentIndexNumber : parentIndexNumber // ignore: cast_nullable_to_non_nullable
as int?,productionYear: freezed == productionYear ? _self.productionYear : productionYear // ignore: cast_nullable_to_non_nullable
as int?,releaseDate: freezed == releaseDate ? _self.releaseDate : releaseDate // ignore: cast_nullable_to_non_nullable
as String?,overview: freezed == overview ? _self.overview : overview // ignore: cast_nullable_to_non_nullable
as String?,durationTicks: freezed == durationTicks ? _self.durationTicks : durationTicks // ignore: cast_nullable_to_non_nullable
as int?,isFavorite: freezed == isFavorite ? _self.isFavorite : isFavorite // ignore: cast_nullable_to_non_nullable
as bool?,imageTag: freezed == imageTag ? _self.imageTag : imageTag // ignore: cast_nullable_to_non_nullable
as String?,blurHash: freezed == blurHash ? _self.blurHash : blurHash // ignore: cast_nullable_to_non_nullable
as String?,imageTags: null == imageTags ? _self._imageTags : imageTags // ignore: cast_nullable_to_non_nullable
as Map<String, String>,artworkVersion: freezed == artworkVersion ? _self.artworkVersion : artworkVersion // ignore: cast_nullable_to_non_nullable
as String?,artistNames: null == artistNames ? _self._artistNames : artistNames // ignore: cast_nullable_to_non_nullable
as List<String>,genres: null == genres ? _self._genres : genres // ignore: cast_nullable_to_non_nullable
as List<String>,childCount: freezed == childCount ? _self.childCount : childCount // ignore: cast_nullable_to_non_nullable
as int?,recursiveItemCount: freezed == recursiveItemCount ? _self.recursiveItemCount : recursiveItemCount // ignore: cast_nullable_to_non_nullable
as int?,bitRate: freezed == bitRate ? _self.bitRate : bitRate // ignore: cast_nullable_to_non_nullable
as int?,sampleRate: freezed == sampleRate ? _self.sampleRate : sampleRate // ignore: cast_nullable_to_non_nullable
as int?,bitDepth: freezed == bitDepth ? _self.bitDepth : bitDepth // ignore: cast_nullable_to_non_nullable
as int?,channels: freezed == channels ? _self.channels : channels // ignore: cast_nullable_to_non_nullable
as int?,codec: freezed == codec ? _self.codec : codec // ignore: cast_nullable_to_non_nullable
as String?,container: freezed == container ? _self.container : container // ignore: cast_nullable_to_non_nullable
as String?,size: freezed == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as int?,composer: freezed == composer ? _self.composer : composer // ignore: cast_nullable_to_non_nullable
as String?,trackGain: freezed == trackGain ? _self.trackGain : trackGain // ignore: cast_nullable_to_non_nullable
as double?,albumGain: freezed == albumGain ? _self.albumGain : albumGain // ignore: cast_nullable_to_non_nullable
as double?,trackPeak: freezed == trackPeak ? _self.trackPeak : trackPeak // ignore: cast_nullable_to_non_nullable
as double?,albumPeak: freezed == albumPeak ? _self.albumPeak : albumPeak // ignore: cast_nullable_to_non_nullable
as double?,streamKey: freezed == streamKey ? _self.streamKey : streamKey // ignore: cast_nullable_to_non_nullable
as String?,playlistItemId: freezed == playlistItemId ? _self.playlistItemId : playlistItemId // ignore: cast_nullable_to_non_nullable
as String?,smart: null == smart ? _self.smart : smart // ignore: cast_nullable_to_non_nullable
as bool,playCount: freezed == playCount ? _self.playCount : playCount // ignore: cast_nullable_to_non_nullable
as int?,lastPlayedAt: freezed == lastPlayedAt ? _self.lastPlayedAt : lastPlayedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

// dart format on
