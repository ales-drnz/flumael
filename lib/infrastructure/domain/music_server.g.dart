// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'music_server.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_MusicServer _$MusicServerFromJson(Map<String, dynamic> json) => _MusicServer(
  id: json['id'] as String,
  name: json['name'] as String,
  url: json['url'] as String,
  type: json['type'] as String,
  username: json['username'] as String?,
  userId: json['userId'] as String?,
  libraryId: json['libraryId'] as String?,
  otherUrls:
      (json['otherUrls'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  identity: json['identity'] as String?,
);

Map<String, dynamic> _$MusicServerToJson(_MusicServer instance) =>
    <String, dynamic>{
      'id': instance.id,
      'name': instance.name,
      'url': instance.url,
      'type': instance.type,
      'username': instance.username,
      'userId': instance.userId,
      'libraryId': instance.libraryId,
      'otherUrls': instance.otherUrls,
      'identity': instance.identity,
    };
