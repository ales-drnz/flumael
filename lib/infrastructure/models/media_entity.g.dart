// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'media_entity.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_MediaEntity _$MediaEntityFromJson(Map<String, dynamic> json) => _MediaEntity(
  id: json['id'] as String,
  name: json['name'] as String,
  type: $enumDecode(_$MediaItemTypeEnumMap, json['type']),
  artist: json['artist'] as String?,
  album: json['album'] as String?,
  albumId: json['albumId'] as String?,
  artistId: json['artistId'] as String?,
  indexNumber: (json['indexNumber'] as num?)?.toInt(),
  parentIndexNumber: (json['parentIndexNumber'] as num?)?.toInt(),
  productionYear: (json['productionYear'] as num?)?.toInt(),
  releaseDate: json['releaseDate'] as String?,
  overview: json['overview'] as String?,
  durationTicks: (json['durationTicks'] as num?)?.toInt(),
  isFavorite: json['isFavorite'] as bool?,
  imageTag: json['imageTag'] as String?,
  blurHash: json['blurHash'] as String?,
  imageTags:
      (json['imageTags'] as Map<String, dynamic>?)?.map(
        (k, e) => MapEntry(k, e as String),
      ) ??
      const {},
  artworkVersion: json['artworkVersion'] as String?,
  artistNames:
      (json['artistNames'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const [],
  genres:
      (json['genres'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const [],
  childCount: (json['childCount'] as num?)?.toInt(),
  recursiveItemCount: (json['recursiveItemCount'] as num?)?.toInt(),
  bitRate: (json['bitRate'] as num?)?.toInt(),
  sampleRate: (json['sampleRate'] as num?)?.toInt(),
  bitDepth: (json['bitDepth'] as num?)?.toInt(),
  channels: (json['channels'] as num?)?.toInt(),
  codec: json['codec'] as String?,
  container: json['container'] as String?,
  size: (json['size'] as num?)?.toInt(),
  composer: json['composer'] as String?,
  trackGain: (json['trackGain'] as num?)?.toDouble(),
  albumGain: (json['albumGain'] as num?)?.toDouble(),
  trackPeak: (json['trackPeak'] as num?)?.toDouble(),
  albumPeak: (json['albumPeak'] as num?)?.toDouble(),
  streamKey: json['streamKey'] as String?,
  playlistItemId: json['playlistItemId'] as String?,
  smart: json['smart'] as bool? ?? false,
  playCount: (json['playCount'] as num?)?.toInt(),
  lastPlayedAt: json['lastPlayedAt'] == null
      ? null
      : DateTime.parse(json['lastPlayedAt'] as String),
);

Map<String, dynamic> _$MediaEntityToJson(_MediaEntity instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'type': _$MediaItemTypeEnumMap[instance.type]!,
      'artist': instance.artist,
      'album': instance.album,
      'albumId': instance.albumId,
      'artistId': instance.artistId,
      'indexNumber': instance.indexNumber,
      'parentIndexNumber': instance.parentIndexNumber,
      'productionYear': instance.productionYear,
      'releaseDate': instance.releaseDate,
      'overview': instance.overview,
      'durationTicks': instance.durationTicks,
      'isFavorite': instance.isFavorite,
      'imageTag': instance.imageTag,
      'blurHash': instance.blurHash,
      'imageTags': instance.imageTags,
      'artworkVersion': instance.artworkVersion,
      'artistNames': instance.artistNames,
      'genres': instance.genres,
      'childCount': instance.childCount,
      'recursiveItemCount': instance.recursiveItemCount,
      'bitRate': instance.bitRate,
      'sampleRate': instance.sampleRate,
      'bitDepth': instance.bitDepth,
      'channels': instance.channels,
      'codec': instance.codec,
      'container': instance.container,
      'size': instance.size,
      'composer': instance.composer,
      'trackGain': instance.trackGain,
      'albumGain': instance.albumGain,
      'trackPeak': instance.trackPeak,
      'albumPeak': instance.albumPeak,
      'streamKey': instance.streamKey,
      'playlistItemId': instance.playlistItemId,
      'smart': instance.smart,
      'playCount': instance.playCount,
      'lastPlayedAt': instance.lastPlayedAt?.toIso8601String(),
    };

const _$MediaItemTypeEnumMap = {
  MediaItemType.song: 'song',
  MediaItemType.album: 'album',
  MediaItemType.artist: 'artist',
  MediaItemType.playlist: 'playlist',
  MediaItemType.genre: 'genre',
  MediaItemType.collection: 'collection',
  MediaItemType.unknown: 'unknown',
};
