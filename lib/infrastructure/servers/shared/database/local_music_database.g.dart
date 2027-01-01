// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'local_music_database.dart';

// ignore_for_file: type=lint
class $LocalTracksTable extends LocalTracks
    with TableInfo<$LocalTracksTable, LocalTrack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistNameMeta = const VerificationMeta(
    'artistName',
  );
  @override
  late final GeneratedColumn<String> artistName = GeneratedColumn<String>(
    'artist_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumNameMeta = const VerificationMeta(
    'albumName',
  );
  @override
  late final GeneratedColumn<String> albumName = GeneratedColumn<String>(
    'album_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackNumberMeta = const VerificationMeta(
    'trackNumber',
  );
  @override
  late final GeneratedColumn<int> trackNumber = GeneratedColumn<int>(
    'track_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _discNumberMeta = const VerificationMeta(
    'discNumber',
  );
  @override
  late final GeneratedColumn<int> discNumber = GeneratedColumn<int>(
    'disc_number',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _releaseDateMeta = const VerificationMeta(
    'releaseDate',
  );
  @override
  late final GeneratedColumn<String> releaseDate = GeneratedColumn<String>(
    'release_date',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _composerMeta = const VerificationMeta(
    'composer',
  );
  @override
  late final GeneratedColumn<String> composer = GeneratedColumn<String>(
    'composer',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bitrateMeta = const VerificationMeta(
    'bitrate',
  );
  @override
  late final GeneratedColumn<int> bitrate = GeneratedColumn<int>(
    'bitrate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sampleRateMeta = const VerificationMeta(
    'sampleRate',
  );
  @override
  late final GeneratedColumn<int> sampleRate = GeneratedColumn<int>(
    'sample_rate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _bitDepthMeta = const VerificationMeta(
    'bitDepth',
  );
  @override
  late final GeneratedColumn<int> bitDepth = GeneratedColumn<int>(
    'bit_depth',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _channelsMeta = const VerificationMeta(
    'channels',
  );
  @override
  late final GeneratedColumn<int> channels = GeneratedColumn<int>(
    'channels',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _codecMeta = const VerificationMeta('codec');
  @override
  late final GeneratedColumn<String> codec = GeneratedColumn<String>(
    'codec',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _containerMeta = const VerificationMeta(
    'container',
  );
  @override
  late final GeneratedColumn<String> container = GeneratedColumn<String>(
    'container',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fileSizeMeta = const VerificationMeta(
    'fileSize',
  );
  @override
  late final GeneratedColumn<int> fileSize = GeneratedColumn<int>(
    'file_size',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _playCountMeta = const VerificationMeta(
    'playCount',
  );
  @override
  late final GeneratedColumn<int> playCount = GeneratedColumn<int>(
    'play_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _lastPlayedAtMeta = const VerificationMeta(
    'lastPlayedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastPlayedAt = GeneratedColumn<DateTime>(
    'last_played_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _fileModifiedAtMeta = const VerificationMeta(
    'fileModifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> fileModifiedAt =
      GeneratedColumn<DateTime>(
        'file_modified_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _folderImagePathMeta = const VerificationMeta(
    'folderImagePath',
  );
  @override
  late final GeneratedColumn<String> folderImagePath = GeneratedColumn<String>(
    'folder_image_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistFolderImagePathMeta =
      const VerificationMeta('artistFolderImagePath');
  @override
  late final GeneratedColumn<String> artistFolderImagePath =
      GeneratedColumn<String>(
        'artist_folder_image_path',
        aliasedName,
        true,
        type: DriftSqlType.string,
        requiredDuringInsert: false,
      );
  static const VerificationMeta _titleKeyMeta = const VerificationMeta(
    'titleKey',
  );
  @override
  late final GeneratedColumn<String> titleKey = GeneratedColumn<String>(
    'title_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _namesKeyMeta = const VerificationMeta(
    'namesKey',
  );
  @override
  late final GeneratedColumn<String> namesKey = GeneratedColumn<String>(
    'names_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _readAgainMeta = const VerificationMeta(
    'readAgain',
  );
  @override
  late final GeneratedColumn<bool> readAgain = GeneratedColumn<bool>(
    'read_again',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("read_again" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _ownerNameMeta = const VerificationMeta(
    'ownerName',
  );
  @override
  late final GeneratedColumn<String> ownerName = GeneratedColumn<String>(
    'owner_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fingerprintMeta = const VerificationMeta(
    'fingerprint',
  );
  @override
  late final GeneratedColumn<String> fingerprint = GeneratedColumn<String>(
    'fingerprint',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    filePath,
    title,
    albumId,
    artistId,
    artistName,
    albumName,
    trackNumber,
    discNumber,
    year,
    releaseDate,
    composer,
    durationMs,
    bitrate,
    sampleRate,
    bitDepth,
    channels,
    codec,
    container,
    fileSize,
    playCount,
    lastPlayedAt,
    addedAt,
    fileModifiedAt,
    folderImagePath,
    artistFolderImagePath,
    titleKey,
    namesKey,
    readAgain,
    ownerName,
    fingerprint,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalTrack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('artist_name')) {
      context.handle(
        _artistNameMeta,
        artistName.isAcceptableOrUnknown(data['artist_name']!, _artistNameMeta),
      );
    }
    if (data.containsKey('album_name')) {
      context.handle(
        _albumNameMeta,
        albumName.isAcceptableOrUnknown(data['album_name']!, _albumNameMeta),
      );
    }
    if (data.containsKey('track_number')) {
      context.handle(
        _trackNumberMeta,
        trackNumber.isAcceptableOrUnknown(
          data['track_number']!,
          _trackNumberMeta,
        ),
      );
    }
    if (data.containsKey('disc_number')) {
      context.handle(
        _discNumberMeta,
        discNumber.isAcceptableOrUnknown(data['disc_number']!, _discNumberMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('release_date')) {
      context.handle(
        _releaseDateMeta,
        releaseDate.isAcceptableOrUnknown(
          data['release_date']!,
          _releaseDateMeta,
        ),
      );
    }
    if (data.containsKey('composer')) {
      context.handle(
        _composerMeta,
        composer.isAcceptableOrUnknown(data['composer']!, _composerMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('bitrate')) {
      context.handle(
        _bitrateMeta,
        bitrate.isAcceptableOrUnknown(data['bitrate']!, _bitrateMeta),
      );
    }
    if (data.containsKey('sample_rate')) {
      context.handle(
        _sampleRateMeta,
        sampleRate.isAcceptableOrUnknown(data['sample_rate']!, _sampleRateMeta),
      );
    }
    if (data.containsKey('bit_depth')) {
      context.handle(
        _bitDepthMeta,
        bitDepth.isAcceptableOrUnknown(data['bit_depth']!, _bitDepthMeta),
      );
    }
    if (data.containsKey('channels')) {
      context.handle(
        _channelsMeta,
        channels.isAcceptableOrUnknown(data['channels']!, _channelsMeta),
      );
    }
    if (data.containsKey('codec')) {
      context.handle(
        _codecMeta,
        codec.isAcceptableOrUnknown(data['codec']!, _codecMeta),
      );
    }
    if (data.containsKey('container')) {
      context.handle(
        _containerMeta,
        container.isAcceptableOrUnknown(data['container']!, _containerMeta),
      );
    }
    if (data.containsKey('file_size')) {
      context.handle(
        _fileSizeMeta,
        fileSize.isAcceptableOrUnknown(data['file_size']!, _fileSizeMeta),
      );
    }
    if (data.containsKey('play_count')) {
      context.handle(
        _playCountMeta,
        playCount.isAcceptableOrUnknown(data['play_count']!, _playCountMeta),
      );
    }
    if (data.containsKey('last_played_at')) {
      context.handle(
        _lastPlayedAtMeta,
        lastPlayedAt.isAcceptableOrUnknown(
          data['last_played_at']!,
          _lastPlayedAtMeta,
        ),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    }
    if (data.containsKey('file_modified_at')) {
      context.handle(
        _fileModifiedAtMeta,
        fileModifiedAt.isAcceptableOrUnknown(
          data['file_modified_at']!,
          _fileModifiedAtMeta,
        ),
      );
    }
    if (data.containsKey('folder_image_path')) {
      context.handle(
        _folderImagePathMeta,
        folderImagePath.isAcceptableOrUnknown(
          data['folder_image_path']!,
          _folderImagePathMeta,
        ),
      );
    }
    if (data.containsKey('artist_folder_image_path')) {
      context.handle(
        _artistFolderImagePathMeta,
        artistFolderImagePath.isAcceptableOrUnknown(
          data['artist_folder_image_path']!,
          _artistFolderImagePathMeta,
        ),
      );
    }
    if (data.containsKey('title_key')) {
      context.handle(
        _titleKeyMeta,
        titleKey.isAcceptableOrUnknown(data['title_key']!, _titleKeyMeta),
      );
    }
    if (data.containsKey('names_key')) {
      context.handle(
        _namesKeyMeta,
        namesKey.isAcceptableOrUnknown(data['names_key']!, _namesKeyMeta),
      );
    }
    if (data.containsKey('read_again')) {
      context.handle(
        _readAgainMeta,
        readAgain.isAcceptableOrUnknown(data['read_again']!, _readAgainMeta),
      );
    }
    if (data.containsKey('owner_name')) {
      context.handle(
        _ownerNameMeta,
        ownerName.isAcceptableOrUnknown(data['owner_name']!, _ownerNameMeta),
      );
    }
    if (data.containsKey('fingerprint')) {
      context.handle(
        _fingerprintMeta,
        fingerprint.isAcceptableOrUnknown(
          data['fingerprint']!,
          _fingerprintMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id, serverId};
  @override
  LocalTrack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalTrack(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      ),
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      artistName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_name'],
      ),
      albumName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_name'],
      ),
      trackNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_number'],
      ),
      discNumber: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}disc_number'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      releaseDate: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}release_date'],
      ),
      composer: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}composer'],
      ),
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      bitrate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bitrate'],
      ),
      sampleRate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}sample_rate'],
      ),
      bitDepth: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bit_depth'],
      ),
      channels: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}channels'],
      ),
      codec: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}codec'],
      ),
      container: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}container'],
      ),
      fileSize: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}file_size'],
      ),
      playCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}play_count'],
      )!,
      lastPlayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_played_at'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      fileModifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}file_modified_at'],
      ),
      folderImagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}folder_image_path'],
      ),
      artistFolderImagePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_folder_image_path'],
      ),
      titleKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title_key'],
      )!,
      namesKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}names_key'],
      )!,
      readAgain: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}read_again'],
      )!,
      ownerName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}owner_name'],
      ),
      fingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fingerprint'],
      ),
    );
  }

  @override
  $LocalTracksTable createAlias(String alias) {
    return $LocalTracksTable(attachedDatabase, alias);
  }
}

class LocalTrack extends DataClass implements Insertable<LocalTrack> {
  final String id;
  final String serverId;
  final String filePath;
  final String title;
  final String? albumId;
  final String? artistId;
  final String? artistName;
  final String? albumName;
  final int? trackNumber;
  final int? discNumber;
  final int? year;
  final String? releaseDate;
  final String? composer;
  final int? durationMs;
  final int? bitrate;
  final int? sampleRate;
  final int? bitDepth;
  final int? channels;
  final String? codec;
  final String? container;
  final int? fileSize;
  final int playCount;
  final DateTime? lastPlayedAt;
  final DateTime addedAt;
  final DateTime? fileModifiedAt;
  final String? folderImagePath;
  final String? artistFolderImagePath;

  /// The `nameKey` of [title]: what lists are ordered by and searched in.
  final String titleKey;

  /// The keys of [artistName] and [albumName], a line each, for the search.
  final String namesKey;

  /// The next run reads the file, whether it changed or not.
  final bool readAgain;

  /// The artist this track is filed under as its file writes it: the artist's
  /// row has the spelling most of its tracks have.
  final String? ownerName;

  /// The file's size and a hash of its first bytes: the same file is known by
  /// it in another place.
  final String? fingerprint;
  const LocalTrack({
    required this.id,
    required this.serverId,
    required this.filePath,
    required this.title,
    this.albumId,
    this.artistId,
    this.artistName,
    this.albumName,
    this.trackNumber,
    this.discNumber,
    this.year,
    this.releaseDate,
    this.composer,
    this.durationMs,
    this.bitrate,
    this.sampleRate,
    this.bitDepth,
    this.channels,
    this.codec,
    this.container,
    this.fileSize,
    required this.playCount,
    this.lastPlayedAt,
    required this.addedAt,
    this.fileModifiedAt,
    this.folderImagePath,
    this.artistFolderImagePath,
    required this.titleKey,
    required this.namesKey,
    required this.readAgain,
    this.ownerName,
    this.fingerprint,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['server_id'] = Variable<String>(serverId);
    map['file_path'] = Variable<String>(filePath);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || albumId != null) {
      map['album_id'] = Variable<String>(albumId);
    }
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    if (!nullToAbsent || artistName != null) {
      map['artist_name'] = Variable<String>(artistName);
    }
    if (!nullToAbsent || albumName != null) {
      map['album_name'] = Variable<String>(albumName);
    }
    if (!nullToAbsent || trackNumber != null) {
      map['track_number'] = Variable<int>(trackNumber);
    }
    if (!nullToAbsent || discNumber != null) {
      map['disc_number'] = Variable<int>(discNumber);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    if (!nullToAbsent || releaseDate != null) {
      map['release_date'] = Variable<String>(releaseDate);
    }
    if (!nullToAbsent || composer != null) {
      map['composer'] = Variable<String>(composer);
    }
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    if (!nullToAbsent || bitrate != null) {
      map['bitrate'] = Variable<int>(bitrate);
    }
    if (!nullToAbsent || sampleRate != null) {
      map['sample_rate'] = Variable<int>(sampleRate);
    }
    if (!nullToAbsent || bitDepth != null) {
      map['bit_depth'] = Variable<int>(bitDepth);
    }
    if (!nullToAbsent || channels != null) {
      map['channels'] = Variable<int>(channels);
    }
    if (!nullToAbsent || codec != null) {
      map['codec'] = Variable<String>(codec);
    }
    if (!nullToAbsent || container != null) {
      map['container'] = Variable<String>(container);
    }
    if (!nullToAbsent || fileSize != null) {
      map['file_size'] = Variable<int>(fileSize);
    }
    map['play_count'] = Variable<int>(playCount);
    if (!nullToAbsent || lastPlayedAt != null) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    if (!nullToAbsent || fileModifiedAt != null) {
      map['file_modified_at'] = Variable<DateTime>(fileModifiedAt);
    }
    if (!nullToAbsent || folderImagePath != null) {
      map['folder_image_path'] = Variable<String>(folderImagePath);
    }
    if (!nullToAbsent || artistFolderImagePath != null) {
      map['artist_folder_image_path'] = Variable<String>(artistFolderImagePath);
    }
    map['title_key'] = Variable<String>(titleKey);
    map['names_key'] = Variable<String>(namesKey);
    map['read_again'] = Variable<bool>(readAgain);
    if (!nullToAbsent || ownerName != null) {
      map['owner_name'] = Variable<String>(ownerName);
    }
    if (!nullToAbsent || fingerprint != null) {
      map['fingerprint'] = Variable<String>(fingerprint);
    }
    return map;
  }

  LocalTracksCompanion toCompanion(bool nullToAbsent) {
    return LocalTracksCompanion(
      id: Value(id),
      serverId: Value(serverId),
      filePath: Value(filePath),
      title: Value(title),
      albumId: albumId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumId),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      artistName: artistName == null && nullToAbsent
          ? const Value.absent()
          : Value(artistName),
      albumName: albumName == null && nullToAbsent
          ? const Value.absent()
          : Value(albumName),
      trackNumber: trackNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(trackNumber),
      discNumber: discNumber == null && nullToAbsent
          ? const Value.absent()
          : Value(discNumber),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      releaseDate: releaseDate == null && nullToAbsent
          ? const Value.absent()
          : Value(releaseDate),
      composer: composer == null && nullToAbsent
          ? const Value.absent()
          : Value(composer),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      bitrate: bitrate == null && nullToAbsent
          ? const Value.absent()
          : Value(bitrate),
      sampleRate: sampleRate == null && nullToAbsent
          ? const Value.absent()
          : Value(sampleRate),
      bitDepth: bitDepth == null && nullToAbsent
          ? const Value.absent()
          : Value(bitDepth),
      channels: channels == null && nullToAbsent
          ? const Value.absent()
          : Value(channels),
      codec: codec == null && nullToAbsent
          ? const Value.absent()
          : Value(codec),
      container: container == null && nullToAbsent
          ? const Value.absent()
          : Value(container),
      fileSize: fileSize == null && nullToAbsent
          ? const Value.absent()
          : Value(fileSize),
      playCount: Value(playCount),
      lastPlayedAt: lastPlayedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastPlayedAt),
      addedAt: Value(addedAt),
      fileModifiedAt: fileModifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(fileModifiedAt),
      folderImagePath: folderImagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(folderImagePath),
      artistFolderImagePath: artistFolderImagePath == null && nullToAbsent
          ? const Value.absent()
          : Value(artistFolderImagePath),
      titleKey: Value(titleKey),
      namesKey: Value(namesKey),
      readAgain: Value(readAgain),
      ownerName: ownerName == null && nullToAbsent
          ? const Value.absent()
          : Value(ownerName),
      fingerprint: fingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(fingerprint),
    );
  }

  factory LocalTrack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalTrack(
      id: serializer.fromJson<String>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      filePath: serializer.fromJson<String>(json['filePath']),
      title: serializer.fromJson<String>(json['title']),
      albumId: serializer.fromJson<String?>(json['albumId']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      artistName: serializer.fromJson<String?>(json['artistName']),
      albumName: serializer.fromJson<String?>(json['albumName']),
      trackNumber: serializer.fromJson<int?>(json['trackNumber']),
      discNumber: serializer.fromJson<int?>(json['discNumber']),
      year: serializer.fromJson<int?>(json['year']),
      releaseDate: serializer.fromJson<String?>(json['releaseDate']),
      composer: serializer.fromJson<String?>(json['composer']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      bitrate: serializer.fromJson<int?>(json['bitrate']),
      sampleRate: serializer.fromJson<int?>(json['sampleRate']),
      bitDepth: serializer.fromJson<int?>(json['bitDepth']),
      channels: serializer.fromJson<int?>(json['channels']),
      codec: serializer.fromJson<String?>(json['codec']),
      container: serializer.fromJson<String?>(json['container']),
      fileSize: serializer.fromJson<int?>(json['fileSize']),
      playCount: serializer.fromJson<int>(json['playCount']),
      lastPlayedAt: serializer.fromJson<DateTime?>(json['lastPlayedAt']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      fileModifiedAt: serializer.fromJson<DateTime?>(json['fileModifiedAt']),
      folderImagePath: serializer.fromJson<String?>(json['folderImagePath']),
      artistFolderImagePath: serializer.fromJson<String?>(
        json['artistFolderImagePath'],
      ),
      titleKey: serializer.fromJson<String>(json['titleKey']),
      namesKey: serializer.fromJson<String>(json['namesKey']),
      readAgain: serializer.fromJson<bool>(json['readAgain']),
      ownerName: serializer.fromJson<String?>(json['ownerName']),
      fingerprint: serializer.fromJson<String?>(json['fingerprint']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverId': serializer.toJson<String>(serverId),
      'filePath': serializer.toJson<String>(filePath),
      'title': serializer.toJson<String>(title),
      'albumId': serializer.toJson<String?>(albumId),
      'artistId': serializer.toJson<String?>(artistId),
      'artistName': serializer.toJson<String?>(artistName),
      'albumName': serializer.toJson<String?>(albumName),
      'trackNumber': serializer.toJson<int?>(trackNumber),
      'discNumber': serializer.toJson<int?>(discNumber),
      'year': serializer.toJson<int?>(year),
      'releaseDate': serializer.toJson<String?>(releaseDate),
      'composer': serializer.toJson<String?>(composer),
      'durationMs': serializer.toJson<int?>(durationMs),
      'bitrate': serializer.toJson<int?>(bitrate),
      'sampleRate': serializer.toJson<int?>(sampleRate),
      'bitDepth': serializer.toJson<int?>(bitDepth),
      'channels': serializer.toJson<int?>(channels),
      'codec': serializer.toJson<String?>(codec),
      'container': serializer.toJson<String?>(container),
      'fileSize': serializer.toJson<int?>(fileSize),
      'playCount': serializer.toJson<int>(playCount),
      'lastPlayedAt': serializer.toJson<DateTime?>(lastPlayedAt),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'fileModifiedAt': serializer.toJson<DateTime?>(fileModifiedAt),
      'folderImagePath': serializer.toJson<String?>(folderImagePath),
      'artistFolderImagePath': serializer.toJson<String?>(
        artistFolderImagePath,
      ),
      'titleKey': serializer.toJson<String>(titleKey),
      'namesKey': serializer.toJson<String>(namesKey),
      'readAgain': serializer.toJson<bool>(readAgain),
      'ownerName': serializer.toJson<String?>(ownerName),
      'fingerprint': serializer.toJson<String?>(fingerprint),
    };
  }

  LocalTrack copyWith({
    String? id,
    String? serverId,
    String? filePath,
    String? title,
    Value<String?> albumId = const Value.absent(),
    Value<String?> artistId = const Value.absent(),
    Value<String?> artistName = const Value.absent(),
    Value<String?> albumName = const Value.absent(),
    Value<int?> trackNumber = const Value.absent(),
    Value<int?> discNumber = const Value.absent(),
    Value<int?> year = const Value.absent(),
    Value<String?> releaseDate = const Value.absent(),
    Value<String?> composer = const Value.absent(),
    Value<int?> durationMs = const Value.absent(),
    Value<int?> bitrate = const Value.absent(),
    Value<int?> sampleRate = const Value.absent(),
    Value<int?> bitDepth = const Value.absent(),
    Value<int?> channels = const Value.absent(),
    Value<String?> codec = const Value.absent(),
    Value<String?> container = const Value.absent(),
    Value<int?> fileSize = const Value.absent(),
    int? playCount,
    Value<DateTime?> lastPlayedAt = const Value.absent(),
    DateTime? addedAt,
    Value<DateTime?> fileModifiedAt = const Value.absent(),
    Value<String?> folderImagePath = const Value.absent(),
    Value<String?> artistFolderImagePath = const Value.absent(),
    String? titleKey,
    String? namesKey,
    bool? readAgain,
    Value<String?> ownerName = const Value.absent(),
    Value<String?> fingerprint = const Value.absent(),
  }) => LocalTrack(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    filePath: filePath ?? this.filePath,
    title: title ?? this.title,
    albumId: albumId.present ? albumId.value : this.albumId,
    artistId: artistId.present ? artistId.value : this.artistId,
    artistName: artistName.present ? artistName.value : this.artistName,
    albumName: albumName.present ? albumName.value : this.albumName,
    trackNumber: trackNumber.present ? trackNumber.value : this.trackNumber,
    discNumber: discNumber.present ? discNumber.value : this.discNumber,
    year: year.present ? year.value : this.year,
    releaseDate: releaseDate.present ? releaseDate.value : this.releaseDate,
    composer: composer.present ? composer.value : this.composer,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    bitrate: bitrate.present ? bitrate.value : this.bitrate,
    sampleRate: sampleRate.present ? sampleRate.value : this.sampleRate,
    bitDepth: bitDepth.present ? bitDepth.value : this.bitDepth,
    channels: channels.present ? channels.value : this.channels,
    codec: codec.present ? codec.value : this.codec,
    container: container.present ? container.value : this.container,
    fileSize: fileSize.present ? fileSize.value : this.fileSize,
    playCount: playCount ?? this.playCount,
    lastPlayedAt: lastPlayedAt.present ? lastPlayedAt.value : this.lastPlayedAt,
    addedAt: addedAt ?? this.addedAt,
    fileModifiedAt: fileModifiedAt.present
        ? fileModifiedAt.value
        : this.fileModifiedAt,
    folderImagePath: folderImagePath.present
        ? folderImagePath.value
        : this.folderImagePath,
    artistFolderImagePath: artistFolderImagePath.present
        ? artistFolderImagePath.value
        : this.artistFolderImagePath,
    titleKey: titleKey ?? this.titleKey,
    namesKey: namesKey ?? this.namesKey,
    readAgain: readAgain ?? this.readAgain,
    ownerName: ownerName.present ? ownerName.value : this.ownerName,
    fingerprint: fingerprint.present ? fingerprint.value : this.fingerprint,
  );
  LocalTrack copyWithCompanion(LocalTracksCompanion data) {
    return LocalTrack(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      title: data.title.present ? data.title.value : this.title,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      artistName: data.artistName.present
          ? data.artistName.value
          : this.artistName,
      albumName: data.albumName.present ? data.albumName.value : this.albumName,
      trackNumber: data.trackNumber.present
          ? data.trackNumber.value
          : this.trackNumber,
      discNumber: data.discNumber.present
          ? data.discNumber.value
          : this.discNumber,
      year: data.year.present ? data.year.value : this.year,
      releaseDate: data.releaseDate.present
          ? data.releaseDate.value
          : this.releaseDate,
      composer: data.composer.present ? data.composer.value : this.composer,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      bitrate: data.bitrate.present ? data.bitrate.value : this.bitrate,
      sampleRate: data.sampleRate.present
          ? data.sampleRate.value
          : this.sampleRate,
      bitDepth: data.bitDepth.present ? data.bitDepth.value : this.bitDepth,
      channels: data.channels.present ? data.channels.value : this.channels,
      codec: data.codec.present ? data.codec.value : this.codec,
      container: data.container.present ? data.container.value : this.container,
      fileSize: data.fileSize.present ? data.fileSize.value : this.fileSize,
      playCount: data.playCount.present ? data.playCount.value : this.playCount,
      lastPlayedAt: data.lastPlayedAt.present
          ? data.lastPlayedAt.value
          : this.lastPlayedAt,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      fileModifiedAt: data.fileModifiedAt.present
          ? data.fileModifiedAt.value
          : this.fileModifiedAt,
      folderImagePath: data.folderImagePath.present
          ? data.folderImagePath.value
          : this.folderImagePath,
      artistFolderImagePath: data.artistFolderImagePath.present
          ? data.artistFolderImagePath.value
          : this.artistFolderImagePath,
      titleKey: data.titleKey.present ? data.titleKey.value : this.titleKey,
      namesKey: data.namesKey.present ? data.namesKey.value : this.namesKey,
      readAgain: data.readAgain.present ? data.readAgain.value : this.readAgain,
      ownerName: data.ownerName.present ? data.ownerName.value : this.ownerName,
      fingerprint: data.fingerprint.present
          ? data.fingerprint.value
          : this.fingerprint,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalTrack(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('filePath: $filePath, ')
          ..write('title: $title, ')
          ..write('albumId: $albumId, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('albumName: $albumName, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('discNumber: $discNumber, ')
          ..write('year: $year, ')
          ..write('releaseDate: $releaseDate, ')
          ..write('composer: $composer, ')
          ..write('durationMs: $durationMs, ')
          ..write('bitrate: $bitrate, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('bitDepth: $bitDepth, ')
          ..write('channels: $channels, ')
          ..write('codec: $codec, ')
          ..write('container: $container, ')
          ..write('fileSize: $fileSize, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('fileModifiedAt: $fileModifiedAt, ')
          ..write('folderImagePath: $folderImagePath, ')
          ..write('artistFolderImagePath: $artistFolderImagePath, ')
          ..write('titleKey: $titleKey, ')
          ..write('namesKey: $namesKey, ')
          ..write('readAgain: $readAgain, ')
          ..write('ownerName: $ownerName, ')
          ..write('fingerprint: $fingerprint')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hashAll([
    id,
    serverId,
    filePath,
    title,
    albumId,
    artistId,
    artistName,
    albumName,
    trackNumber,
    discNumber,
    year,
    releaseDate,
    composer,
    durationMs,
    bitrate,
    sampleRate,
    bitDepth,
    channels,
    codec,
    container,
    fileSize,
    playCount,
    lastPlayedAt,
    addedAt,
    fileModifiedAt,
    folderImagePath,
    artistFolderImagePath,
    titleKey,
    namesKey,
    readAgain,
    ownerName,
    fingerprint,
  ]);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalTrack &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.filePath == this.filePath &&
          other.title == this.title &&
          other.albumId == this.albumId &&
          other.artistId == this.artistId &&
          other.artistName == this.artistName &&
          other.albumName == this.albumName &&
          other.trackNumber == this.trackNumber &&
          other.discNumber == this.discNumber &&
          other.year == this.year &&
          other.releaseDate == this.releaseDate &&
          other.composer == this.composer &&
          other.durationMs == this.durationMs &&
          other.bitrate == this.bitrate &&
          other.sampleRate == this.sampleRate &&
          other.bitDepth == this.bitDepth &&
          other.channels == this.channels &&
          other.codec == this.codec &&
          other.container == this.container &&
          other.fileSize == this.fileSize &&
          other.playCount == this.playCount &&
          other.lastPlayedAt == this.lastPlayedAt &&
          other.addedAt == this.addedAt &&
          other.fileModifiedAt == this.fileModifiedAt &&
          other.folderImagePath == this.folderImagePath &&
          other.artistFolderImagePath == this.artistFolderImagePath &&
          other.titleKey == this.titleKey &&
          other.namesKey == this.namesKey &&
          other.readAgain == this.readAgain &&
          other.ownerName == this.ownerName &&
          other.fingerprint == this.fingerprint);
}

class LocalTracksCompanion extends UpdateCompanion<LocalTrack> {
  final Value<String> id;
  final Value<String> serverId;
  final Value<String> filePath;
  final Value<String> title;
  final Value<String?> albumId;
  final Value<String?> artistId;
  final Value<String?> artistName;
  final Value<String?> albumName;
  final Value<int?> trackNumber;
  final Value<int?> discNumber;
  final Value<int?> year;
  final Value<String?> releaseDate;
  final Value<String?> composer;
  final Value<int?> durationMs;
  final Value<int?> bitrate;
  final Value<int?> sampleRate;
  final Value<int?> bitDepth;
  final Value<int?> channels;
  final Value<String?> codec;
  final Value<String?> container;
  final Value<int?> fileSize;
  final Value<int> playCount;
  final Value<DateTime?> lastPlayedAt;
  final Value<DateTime> addedAt;
  final Value<DateTime?> fileModifiedAt;
  final Value<String?> folderImagePath;
  final Value<String?> artistFolderImagePath;
  final Value<String> titleKey;
  final Value<String> namesKey;
  final Value<bool> readAgain;
  final Value<String?> ownerName;
  final Value<String?> fingerprint;
  final Value<int> rowid;
  const LocalTracksCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.filePath = const Value.absent(),
    this.title = const Value.absent(),
    this.albumId = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.albumName = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.discNumber = const Value.absent(),
    this.year = const Value.absent(),
    this.releaseDate = const Value.absent(),
    this.composer = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.bitrate = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.bitDepth = const Value.absent(),
    this.channels = const Value.absent(),
    this.codec = const Value.absent(),
    this.container = const Value.absent(),
    this.fileSize = const Value.absent(),
    this.playCount = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.fileModifiedAt = const Value.absent(),
    this.folderImagePath = const Value.absent(),
    this.artistFolderImagePath = const Value.absent(),
    this.titleKey = const Value.absent(),
    this.namesKey = const Value.absent(),
    this.readAgain = const Value.absent(),
    this.ownerName = const Value.absent(),
    this.fingerprint = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalTracksCompanion.insert({
    required String id,
    required String serverId,
    required String filePath,
    required String title,
    this.albumId = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.albumName = const Value.absent(),
    this.trackNumber = const Value.absent(),
    this.discNumber = const Value.absent(),
    this.year = const Value.absent(),
    this.releaseDate = const Value.absent(),
    this.composer = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.bitrate = const Value.absent(),
    this.sampleRate = const Value.absent(),
    this.bitDepth = const Value.absent(),
    this.channels = const Value.absent(),
    this.codec = const Value.absent(),
    this.container = const Value.absent(),
    this.fileSize = const Value.absent(),
    this.playCount = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.fileModifiedAt = const Value.absent(),
    this.folderImagePath = const Value.absent(),
    this.artistFolderImagePath = const Value.absent(),
    this.titleKey = const Value.absent(),
    this.namesKey = const Value.absent(),
    this.readAgain = const Value.absent(),
    this.ownerName = const Value.absent(),
    this.fingerprint = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       serverId = Value(serverId),
       filePath = Value(filePath),
       title = Value(title);
  static Insertable<LocalTrack> custom({
    Expression<String>? id,
    Expression<String>? serverId,
    Expression<String>? filePath,
    Expression<String>? title,
    Expression<String>? albumId,
    Expression<String>? artistId,
    Expression<String>? artistName,
    Expression<String>? albumName,
    Expression<int>? trackNumber,
    Expression<int>? discNumber,
    Expression<int>? year,
    Expression<String>? releaseDate,
    Expression<String>? composer,
    Expression<int>? durationMs,
    Expression<int>? bitrate,
    Expression<int>? sampleRate,
    Expression<int>? bitDepth,
    Expression<int>? channels,
    Expression<String>? codec,
    Expression<String>? container,
    Expression<int>? fileSize,
    Expression<int>? playCount,
    Expression<DateTime>? lastPlayedAt,
    Expression<DateTime>? addedAt,
    Expression<DateTime>? fileModifiedAt,
    Expression<String>? folderImagePath,
    Expression<String>? artistFolderImagePath,
    Expression<String>? titleKey,
    Expression<String>? namesKey,
    Expression<bool>? readAgain,
    Expression<String>? ownerName,
    Expression<String>? fingerprint,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (filePath != null) 'file_path': filePath,
      if (title != null) 'title': title,
      if (albumId != null) 'album_id': albumId,
      if (artistId != null) 'artist_id': artistId,
      if (artistName != null) 'artist_name': artistName,
      if (albumName != null) 'album_name': albumName,
      if (trackNumber != null) 'track_number': trackNumber,
      if (discNumber != null) 'disc_number': discNumber,
      if (year != null) 'year': year,
      if (releaseDate != null) 'release_date': releaseDate,
      if (composer != null) 'composer': composer,
      if (durationMs != null) 'duration_ms': durationMs,
      if (bitrate != null) 'bitrate': bitrate,
      if (sampleRate != null) 'sample_rate': sampleRate,
      if (bitDepth != null) 'bit_depth': bitDepth,
      if (channels != null) 'channels': channels,
      if (codec != null) 'codec': codec,
      if (container != null) 'container': container,
      if (fileSize != null) 'file_size': fileSize,
      if (playCount != null) 'play_count': playCount,
      if (lastPlayedAt != null) 'last_played_at': lastPlayedAt,
      if (addedAt != null) 'added_at': addedAt,
      if (fileModifiedAt != null) 'file_modified_at': fileModifiedAt,
      if (folderImagePath != null) 'folder_image_path': folderImagePath,
      if (artistFolderImagePath != null)
        'artist_folder_image_path': artistFolderImagePath,
      if (titleKey != null) 'title_key': titleKey,
      if (namesKey != null) 'names_key': namesKey,
      if (readAgain != null) 'read_again': readAgain,
      if (ownerName != null) 'owner_name': ownerName,
      if (fingerprint != null) 'fingerprint': fingerprint,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalTracksCompanion copyWith({
    Value<String>? id,
    Value<String>? serverId,
    Value<String>? filePath,
    Value<String>? title,
    Value<String?>? albumId,
    Value<String?>? artistId,
    Value<String?>? artistName,
    Value<String?>? albumName,
    Value<int?>? trackNumber,
    Value<int?>? discNumber,
    Value<int?>? year,
    Value<String?>? releaseDate,
    Value<String?>? composer,
    Value<int?>? durationMs,
    Value<int?>? bitrate,
    Value<int?>? sampleRate,
    Value<int?>? bitDepth,
    Value<int?>? channels,
    Value<String?>? codec,
    Value<String?>? container,
    Value<int?>? fileSize,
    Value<int>? playCount,
    Value<DateTime?>? lastPlayedAt,
    Value<DateTime>? addedAt,
    Value<DateTime?>? fileModifiedAt,
    Value<String?>? folderImagePath,
    Value<String?>? artistFolderImagePath,
    Value<String>? titleKey,
    Value<String>? namesKey,
    Value<bool>? readAgain,
    Value<String?>? ownerName,
    Value<String?>? fingerprint,
    Value<int>? rowid,
  }) {
    return LocalTracksCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      filePath: filePath ?? this.filePath,
      title: title ?? this.title,
      albumId: albumId ?? this.albumId,
      artistId: artistId ?? this.artistId,
      artistName: artistName ?? this.artistName,
      albumName: albumName ?? this.albumName,
      trackNumber: trackNumber ?? this.trackNumber,
      discNumber: discNumber ?? this.discNumber,
      year: year ?? this.year,
      releaseDate: releaseDate ?? this.releaseDate,
      composer: composer ?? this.composer,
      durationMs: durationMs ?? this.durationMs,
      bitrate: bitrate ?? this.bitrate,
      sampleRate: sampleRate ?? this.sampleRate,
      bitDepth: bitDepth ?? this.bitDepth,
      channels: channels ?? this.channels,
      codec: codec ?? this.codec,
      container: container ?? this.container,
      fileSize: fileSize ?? this.fileSize,
      playCount: playCount ?? this.playCount,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      addedAt: addedAt ?? this.addedAt,
      fileModifiedAt: fileModifiedAt ?? this.fileModifiedAt,
      folderImagePath: folderImagePath ?? this.folderImagePath,
      artistFolderImagePath:
          artistFolderImagePath ?? this.artistFolderImagePath,
      titleKey: titleKey ?? this.titleKey,
      namesKey: namesKey ?? this.namesKey,
      readAgain: readAgain ?? this.readAgain,
      ownerName: ownerName ?? this.ownerName,
      fingerprint: fingerprint ?? this.fingerprint,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (artistName.present) {
      map['artist_name'] = Variable<String>(artistName.value);
    }
    if (albumName.present) {
      map['album_name'] = Variable<String>(albumName.value);
    }
    if (trackNumber.present) {
      map['track_number'] = Variable<int>(trackNumber.value);
    }
    if (discNumber.present) {
      map['disc_number'] = Variable<int>(discNumber.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (releaseDate.present) {
      map['release_date'] = Variable<String>(releaseDate.value);
    }
    if (composer.present) {
      map['composer'] = Variable<String>(composer.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (bitrate.present) {
      map['bitrate'] = Variable<int>(bitrate.value);
    }
    if (sampleRate.present) {
      map['sample_rate'] = Variable<int>(sampleRate.value);
    }
    if (bitDepth.present) {
      map['bit_depth'] = Variable<int>(bitDepth.value);
    }
    if (channels.present) {
      map['channels'] = Variable<int>(channels.value);
    }
    if (codec.present) {
      map['codec'] = Variable<String>(codec.value);
    }
    if (container.present) {
      map['container'] = Variable<String>(container.value);
    }
    if (fileSize.present) {
      map['file_size'] = Variable<int>(fileSize.value);
    }
    if (playCount.present) {
      map['play_count'] = Variable<int>(playCount.value);
    }
    if (lastPlayedAt.present) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (fileModifiedAt.present) {
      map['file_modified_at'] = Variable<DateTime>(fileModifiedAt.value);
    }
    if (folderImagePath.present) {
      map['folder_image_path'] = Variable<String>(folderImagePath.value);
    }
    if (artistFolderImagePath.present) {
      map['artist_folder_image_path'] = Variable<String>(
        artistFolderImagePath.value,
      );
    }
    if (titleKey.present) {
      map['title_key'] = Variable<String>(titleKey.value);
    }
    if (namesKey.present) {
      map['names_key'] = Variable<String>(namesKey.value);
    }
    if (readAgain.present) {
      map['read_again'] = Variable<bool>(readAgain.value);
    }
    if (ownerName.present) {
      map['owner_name'] = Variable<String>(ownerName.value);
    }
    if (fingerprint.present) {
      map['fingerprint'] = Variable<String>(fingerprint.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalTracksCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('filePath: $filePath, ')
          ..write('title: $title, ')
          ..write('albumId: $albumId, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('albumName: $albumName, ')
          ..write('trackNumber: $trackNumber, ')
          ..write('discNumber: $discNumber, ')
          ..write('year: $year, ')
          ..write('releaseDate: $releaseDate, ')
          ..write('composer: $composer, ')
          ..write('durationMs: $durationMs, ')
          ..write('bitrate: $bitrate, ')
          ..write('sampleRate: $sampleRate, ')
          ..write('bitDepth: $bitDepth, ')
          ..write('channels: $channels, ')
          ..write('codec: $codec, ')
          ..write('container: $container, ')
          ..write('fileSize: $fileSize, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('fileModifiedAt: $fileModifiedAt, ')
          ..write('folderImagePath: $folderImagePath, ')
          ..write('artistFolderImagePath: $artistFolderImagePath, ')
          ..write('titleKey: $titleKey, ')
          ..write('namesKey: $namesKey, ')
          ..write('readAgain: $readAgain, ')
          ..write('ownerName: $ownerName, ')
          ..write('fingerprint: $fingerprint, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalAlbumsTable extends LocalAlbums
    with TableInfo<$LocalAlbumsTable, LocalAlbum> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalAlbumsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistNameMeta = const VerificationMeta(
    'artistName',
  );
  @override
  late final GeneratedColumn<String> artistName = GeneratedColumn<String>(
    'artist_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _trackCountMeta = const VerificationMeta(
    'trackCount',
  );
  @override
  late final GeneratedColumn<int> trackCount = GeneratedColumn<int>(
    'track_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _dateCreatedMeta = const VerificationMeta(
    'dateCreated',
  );
  @override
  late final GeneratedColumn<DateTime> dateCreated = GeneratedColumn<DateTime>(
    'date_created',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _nameKeyMeta = const VerificationMeta(
    'nameKey',
  );
  @override
  late final GeneratedColumn<String> nameKey = GeneratedColumn<String>(
    'name_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _artistKeyMeta = const VerificationMeta(
    'artistKey',
  );
  @override
  late final GeneratedColumn<String> artistKey = GeneratedColumn<String>(
    'artist_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    name,
    artistId,
    artistName,
    year,
    trackCount,
    dateCreated,
    nameKey,
    artistKey,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_albums';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalAlbum> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('artist_name')) {
      context.handle(
        _artistNameMeta,
        artistName.isAcceptableOrUnknown(data['artist_name']!, _artistNameMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('track_count')) {
      context.handle(
        _trackCountMeta,
        trackCount.isAcceptableOrUnknown(data['track_count']!, _trackCountMeta),
      );
    }
    if (data.containsKey('date_created')) {
      context.handle(
        _dateCreatedMeta,
        dateCreated.isAcceptableOrUnknown(
          data['date_created']!,
          _dateCreatedMeta,
        ),
      );
    }
    if (data.containsKey('name_key')) {
      context.handle(
        _nameKeyMeta,
        nameKey.isAcceptableOrUnknown(data['name_key']!, _nameKeyMeta),
      );
    }
    if (data.containsKey('artist_key')) {
      context.handle(
        _artistKeyMeta,
        artistKey.isAcceptableOrUnknown(data['artist_key']!, _artistKeyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id, serverId};
  @override
  LocalAlbum map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalAlbum(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      artistName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_name'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      trackCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}track_count'],
      )!,
      dateCreated: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}date_created'],
      ),
      nameKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_key'],
      )!,
      artistKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_key'],
      )!,
    );
  }

  @override
  $LocalAlbumsTable createAlias(String alias) {
    return $LocalAlbumsTable(attachedDatabase, alias);
  }
}

class LocalAlbum extends DataClass implements Insertable<LocalAlbum> {
  final String id;
  final String serverId;
  final String name;
  final String? artistId;
  final String? artistName;
  final int? year;
  final int trackCount;
  final DateTime? dateCreated;

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  final String nameKey;

  /// The same of [artistName], for the search.
  final String artistKey;
  const LocalAlbum({
    required this.id,
    required this.serverId,
    required this.name,
    this.artistId,
    this.artistName,
    this.year,
    required this.trackCount,
    this.dateCreated,
    required this.nameKey,
    required this.artistKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['server_id'] = Variable<String>(serverId);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    if (!nullToAbsent || artistName != null) {
      map['artist_name'] = Variable<String>(artistName);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    map['track_count'] = Variable<int>(trackCount);
    if (!nullToAbsent || dateCreated != null) {
      map['date_created'] = Variable<DateTime>(dateCreated);
    }
    map['name_key'] = Variable<String>(nameKey);
    map['artist_key'] = Variable<String>(artistKey);
    return map;
  }

  LocalAlbumsCompanion toCompanion(bool nullToAbsent) {
    return LocalAlbumsCompanion(
      id: Value(id),
      serverId: Value(serverId),
      name: Value(name),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      artistName: artistName == null && nullToAbsent
          ? const Value.absent()
          : Value(artistName),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      trackCount: Value(trackCount),
      dateCreated: dateCreated == null && nullToAbsent
          ? const Value.absent()
          : Value(dateCreated),
      nameKey: Value(nameKey),
      artistKey: Value(artistKey),
    );
  }

  factory LocalAlbum.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalAlbum(
      id: serializer.fromJson<String>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      name: serializer.fromJson<String>(json['name']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      artistName: serializer.fromJson<String?>(json['artistName']),
      year: serializer.fromJson<int?>(json['year']),
      trackCount: serializer.fromJson<int>(json['trackCount']),
      dateCreated: serializer.fromJson<DateTime?>(json['dateCreated']),
      nameKey: serializer.fromJson<String>(json['nameKey']),
      artistKey: serializer.fromJson<String>(json['artistKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverId': serializer.toJson<String>(serverId),
      'name': serializer.toJson<String>(name),
      'artistId': serializer.toJson<String?>(artistId),
      'artistName': serializer.toJson<String?>(artistName),
      'year': serializer.toJson<int?>(year),
      'trackCount': serializer.toJson<int>(trackCount),
      'dateCreated': serializer.toJson<DateTime?>(dateCreated),
      'nameKey': serializer.toJson<String>(nameKey),
      'artistKey': serializer.toJson<String>(artistKey),
    };
  }

  LocalAlbum copyWith({
    String? id,
    String? serverId,
    String? name,
    Value<String?> artistId = const Value.absent(),
    Value<String?> artistName = const Value.absent(),
    Value<int?> year = const Value.absent(),
    int? trackCount,
    Value<DateTime?> dateCreated = const Value.absent(),
    String? nameKey,
    String? artistKey,
  }) => LocalAlbum(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    name: name ?? this.name,
    artistId: artistId.present ? artistId.value : this.artistId,
    artistName: artistName.present ? artistName.value : this.artistName,
    year: year.present ? year.value : this.year,
    trackCount: trackCount ?? this.trackCount,
    dateCreated: dateCreated.present ? dateCreated.value : this.dateCreated,
    nameKey: nameKey ?? this.nameKey,
    artistKey: artistKey ?? this.artistKey,
  );
  LocalAlbum copyWithCompanion(LocalAlbumsCompanion data) {
    return LocalAlbum(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      name: data.name.present ? data.name.value : this.name,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      artistName: data.artistName.present
          ? data.artistName.value
          : this.artistName,
      year: data.year.present ? data.year.value : this.year,
      trackCount: data.trackCount.present
          ? data.trackCount.value
          : this.trackCount,
      dateCreated: data.dateCreated.present
          ? data.dateCreated.value
          : this.dateCreated,
      nameKey: data.nameKey.present ? data.nameKey.value : this.nameKey,
      artistKey: data.artistKey.present ? data.artistKey.value : this.artistKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalAlbum(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('year: $year, ')
          ..write('trackCount: $trackCount, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('nameKey: $nameKey, ')
          ..write('artistKey: $artistKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    serverId,
    name,
    artistId,
    artistName,
    year,
    trackCount,
    dateCreated,
    nameKey,
    artistKey,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalAlbum &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.name == this.name &&
          other.artistId == this.artistId &&
          other.artistName == this.artistName &&
          other.year == this.year &&
          other.trackCount == this.trackCount &&
          other.dateCreated == this.dateCreated &&
          other.nameKey == this.nameKey &&
          other.artistKey == this.artistKey);
}

class LocalAlbumsCompanion extends UpdateCompanion<LocalAlbum> {
  final Value<String> id;
  final Value<String> serverId;
  final Value<String> name;
  final Value<String?> artistId;
  final Value<String?> artistName;
  final Value<int?> year;
  final Value<int> trackCount;
  final Value<DateTime?> dateCreated;
  final Value<String> nameKey;
  final Value<String> artistKey;
  final Value<int> rowid;
  const LocalAlbumsCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.name = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.year = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.artistKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalAlbumsCompanion.insert({
    required String id,
    required String serverId,
    required String name,
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.year = const Value.absent(),
    this.trackCount = const Value.absent(),
    this.dateCreated = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.artistKey = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       serverId = Value(serverId),
       name = Value(name);
  static Insertable<LocalAlbum> custom({
    Expression<String>? id,
    Expression<String>? serverId,
    Expression<String>? name,
    Expression<String>? artistId,
    Expression<String>? artistName,
    Expression<int>? year,
    Expression<int>? trackCount,
    Expression<DateTime>? dateCreated,
    Expression<String>? nameKey,
    Expression<String>? artistKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (name != null) 'name': name,
      if (artistId != null) 'artist_id': artistId,
      if (artistName != null) 'artist_name': artistName,
      if (year != null) 'year': year,
      if (trackCount != null) 'track_count': trackCount,
      if (dateCreated != null) 'date_created': dateCreated,
      if (nameKey != null) 'name_key': nameKey,
      if (artistKey != null) 'artist_key': artistKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalAlbumsCompanion copyWith({
    Value<String>? id,
    Value<String>? serverId,
    Value<String>? name,
    Value<String?>? artistId,
    Value<String?>? artistName,
    Value<int?>? year,
    Value<int>? trackCount,
    Value<DateTime?>? dateCreated,
    Value<String>? nameKey,
    Value<String>? artistKey,
    Value<int>? rowid,
  }) {
    return LocalAlbumsCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      artistId: artistId ?? this.artistId,
      artistName: artistName ?? this.artistName,
      year: year ?? this.year,
      trackCount: trackCount ?? this.trackCount,
      dateCreated: dateCreated ?? this.dateCreated,
      nameKey: nameKey ?? this.nameKey,
      artistKey: artistKey ?? this.artistKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (artistName.present) {
      map['artist_name'] = Variable<String>(artistName.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (trackCount.present) {
      map['track_count'] = Variable<int>(trackCount.value);
    }
    if (dateCreated.present) {
      map['date_created'] = Variable<DateTime>(dateCreated.value);
    }
    if (nameKey.present) {
      map['name_key'] = Variable<String>(nameKey.value);
    }
    if (artistKey.present) {
      map['artist_key'] = Variable<String>(artistKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalAlbumsCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('year: $year, ')
          ..write('trackCount: $trackCount, ')
          ..write('dateCreated: $dateCreated, ')
          ..write('nameKey: $nameKey, ')
          ..write('artistKey: $artistKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalArtistsTable extends LocalArtists
    with TableInfo<$LocalArtistsTable, LocalArtist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalArtistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumCountMeta = const VerificationMeta(
    'albumCount',
  );
  @override
  late final GeneratedColumn<int> albumCount = GeneratedColumn<int>(
    'album_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _nameKeyMeta = const VerificationMeta(
    'nameKey',
  );
  @override
  late final GeneratedColumn<String> nameKey = GeneratedColumn<String>(
    'name_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    name,
    albumCount,
    nameKey,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_artists';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalArtist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('album_count')) {
      context.handle(
        _albumCountMeta,
        albumCount.isAcceptableOrUnknown(data['album_count']!, _albumCountMeta),
      );
    }
    if (data.containsKey('name_key')) {
      context.handle(
        _nameKeyMeta,
        nameKey.isAcceptableOrUnknown(data['name_key']!, _nameKeyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id, serverId};
  @override
  LocalArtist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalArtist(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      albumCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}album_count'],
      )!,
      nameKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_key'],
      )!,
    );
  }

  @override
  $LocalArtistsTable createAlias(String alias) {
    return $LocalArtistsTable(attachedDatabase, alias);
  }
}

class LocalArtist extends DataClass implements Insertable<LocalArtist> {
  final String id;
  final String serverId;
  final String name;
  final int albumCount;

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  final String nameKey;
  const LocalArtist({
    required this.id,
    required this.serverId,
    required this.name,
    required this.albumCount,
    required this.nameKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['server_id'] = Variable<String>(serverId);
    map['name'] = Variable<String>(name);
    map['album_count'] = Variable<int>(albumCount);
    map['name_key'] = Variable<String>(nameKey);
    return map;
  }

  LocalArtistsCompanion toCompanion(bool nullToAbsent) {
    return LocalArtistsCompanion(
      id: Value(id),
      serverId: Value(serverId),
      name: Value(name),
      albumCount: Value(albumCount),
      nameKey: Value(nameKey),
    );
  }

  factory LocalArtist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalArtist(
      id: serializer.fromJson<String>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      name: serializer.fromJson<String>(json['name']),
      albumCount: serializer.fromJson<int>(json['albumCount']),
      nameKey: serializer.fromJson<String>(json['nameKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverId': serializer.toJson<String>(serverId),
      'name': serializer.toJson<String>(name),
      'albumCount': serializer.toJson<int>(albumCount),
      'nameKey': serializer.toJson<String>(nameKey),
    };
  }

  LocalArtist copyWith({
    String? id,
    String? serverId,
    String? name,
    int? albumCount,
    String? nameKey,
  }) => LocalArtist(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    name: name ?? this.name,
    albumCount: albumCount ?? this.albumCount,
    nameKey: nameKey ?? this.nameKey,
  );
  LocalArtist copyWithCompanion(LocalArtistsCompanion data) {
    return LocalArtist(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      name: data.name.present ? data.name.value : this.name,
      albumCount: data.albumCount.present
          ? data.albumCount.value
          : this.albumCount,
      nameKey: data.nameKey.present ? data.nameKey.value : this.nameKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalArtist(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('albumCount: $albumCount, ')
          ..write('nameKey: $nameKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, serverId, name, albumCount, nameKey);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalArtist &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.name == this.name &&
          other.albumCount == this.albumCount &&
          other.nameKey == this.nameKey);
}

class LocalArtistsCompanion extends UpdateCompanion<LocalArtist> {
  final Value<String> id;
  final Value<String> serverId;
  final Value<String> name;
  final Value<int> albumCount;
  final Value<String> nameKey;
  final Value<int> rowid;
  const LocalArtistsCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.name = const Value.absent(),
    this.albumCount = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalArtistsCompanion.insert({
    required String id,
    required String serverId,
    required String name,
    this.albumCount = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       serverId = Value(serverId),
       name = Value(name);
  static Insertable<LocalArtist> custom({
    Expression<String>? id,
    Expression<String>? serverId,
    Expression<String>? name,
    Expression<int>? albumCount,
    Expression<String>? nameKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (name != null) 'name': name,
      if (albumCount != null) 'album_count': albumCount,
      if (nameKey != null) 'name_key': nameKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalArtistsCompanion copyWith({
    Value<String>? id,
    Value<String>? serverId,
    Value<String>? name,
    Value<int>? albumCount,
    Value<String>? nameKey,
    Value<int>? rowid,
  }) {
    return LocalArtistsCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      albumCount: albumCount ?? this.albumCount,
      nameKey: nameKey ?? this.nameKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (albumCount.present) {
      map['album_count'] = Variable<int>(albumCount.value);
    }
    if (nameKey.present) {
      map['name_key'] = Variable<String>(nameKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalArtistsCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('albumCount: $albumCount, ')
          ..write('nameKey: $nameKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalGenresTable extends LocalGenres
    with TableInfo<$LocalGenresTable, LocalGenre> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalGenresTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameKeyMeta = const VerificationMeta(
    'nameKey',
  );
  @override
  late final GeneratedColumn<String> nameKey = GeneratedColumn<String>(
    'name_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [id, serverId, name, nameKey];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_genres';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalGenre> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('name_key')) {
      context.handle(
        _nameKeyMeta,
        nameKey.isAcceptableOrUnknown(data['name_key']!, _nameKeyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id, serverId};
  @override
  LocalGenre map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalGenre(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      nameKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_key'],
      )!,
    );
  }

  @override
  $LocalGenresTable createAlias(String alias) {
    return $LocalGenresTable(attachedDatabase, alias);
  }
}

class LocalGenre extends DataClass implements Insertable<LocalGenre> {
  final String id;
  final String serverId;
  final String name;

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  final String nameKey;
  const LocalGenre({
    required this.id,
    required this.serverId,
    required this.name,
    required this.nameKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['server_id'] = Variable<String>(serverId);
    map['name'] = Variable<String>(name);
    map['name_key'] = Variable<String>(nameKey);
    return map;
  }

  LocalGenresCompanion toCompanion(bool nullToAbsent) {
    return LocalGenresCompanion(
      id: Value(id),
      serverId: Value(serverId),
      name: Value(name),
      nameKey: Value(nameKey),
    );
  }

  factory LocalGenre.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalGenre(
      id: serializer.fromJson<String>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      name: serializer.fromJson<String>(json['name']),
      nameKey: serializer.fromJson<String>(json['nameKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverId': serializer.toJson<String>(serverId),
      'name': serializer.toJson<String>(name),
      'nameKey': serializer.toJson<String>(nameKey),
    };
  }

  LocalGenre copyWith({
    String? id,
    String? serverId,
    String? name,
    String? nameKey,
  }) => LocalGenre(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    name: name ?? this.name,
    nameKey: nameKey ?? this.nameKey,
  );
  LocalGenre copyWithCompanion(LocalGenresCompanion data) {
    return LocalGenre(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      name: data.name.present ? data.name.value : this.name,
      nameKey: data.nameKey.present ? data.nameKey.value : this.nameKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalGenre(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('nameKey: $nameKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(id, serverId, name, nameKey);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalGenre &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.name == this.name &&
          other.nameKey == this.nameKey);
}

class LocalGenresCompanion extends UpdateCompanion<LocalGenre> {
  final Value<String> id;
  final Value<String> serverId;
  final Value<String> name;
  final Value<String> nameKey;
  final Value<int> rowid;
  const LocalGenresCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.name = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalGenresCompanion.insert({
    required String id,
    required String serverId,
    required String name,
    this.nameKey = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       serverId = Value(serverId),
       name = Value(name);
  static Insertable<LocalGenre> custom({
    Expression<String>? id,
    Expression<String>? serverId,
    Expression<String>? name,
    Expression<String>? nameKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (name != null) 'name': name,
      if (nameKey != null) 'name_key': nameKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalGenresCompanion copyWith({
    Value<String>? id,
    Value<String>? serverId,
    Value<String>? name,
    Value<String>? nameKey,
    Value<int>? rowid,
  }) {
    return LocalGenresCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      nameKey: nameKey ?? this.nameKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (nameKey.present) {
      map['name_key'] = Variable<String>(nameKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalGenresCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('nameKey: $nameKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalTrackGenresTable extends LocalTrackGenres
    with TableInfo<$LocalTrackGenresTable, LocalTrackGenre> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalTrackGenresTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _genreIdMeta = const VerificationMeta(
    'genreId',
  );
  @override
  late final GeneratedColumn<String> genreId = GeneratedColumn<String>(
    'genre_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [trackId, genreId, serverId];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_track_genres';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalTrackGenre> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('genre_id')) {
      context.handle(
        _genreIdMeta,
        genreId.isAcceptableOrUnknown(data['genre_id']!, _genreIdMeta),
      );
    } else if (isInserting) {
      context.missing(_genreIdMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {trackId, genreId, serverId};
  @override
  LocalTrackGenre map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalTrackGenre(
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      genreId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}genre_id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
    );
  }

  @override
  $LocalTrackGenresTable createAlias(String alias) {
    return $LocalTrackGenresTable(attachedDatabase, alias);
  }
}

class LocalTrackGenre extends DataClass implements Insertable<LocalTrackGenre> {
  final String trackId;
  final String genreId;
  final String serverId;
  const LocalTrackGenre({
    required this.trackId,
    required this.genreId,
    required this.serverId,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['track_id'] = Variable<String>(trackId);
    map['genre_id'] = Variable<String>(genreId);
    map['server_id'] = Variable<String>(serverId);
    return map;
  }

  LocalTrackGenresCompanion toCompanion(bool nullToAbsent) {
    return LocalTrackGenresCompanion(
      trackId: Value(trackId),
      genreId: Value(genreId),
      serverId: Value(serverId),
    );
  }

  factory LocalTrackGenre.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalTrackGenre(
      trackId: serializer.fromJson<String>(json['trackId']),
      genreId: serializer.fromJson<String>(json['genreId']),
      serverId: serializer.fromJson<String>(json['serverId']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'trackId': serializer.toJson<String>(trackId),
      'genreId': serializer.toJson<String>(genreId),
      'serverId': serializer.toJson<String>(serverId),
    };
  }

  LocalTrackGenre copyWith({
    String? trackId,
    String? genreId,
    String? serverId,
  }) => LocalTrackGenre(
    trackId: trackId ?? this.trackId,
    genreId: genreId ?? this.genreId,
    serverId: serverId ?? this.serverId,
  );
  LocalTrackGenre copyWithCompanion(LocalTrackGenresCompanion data) {
    return LocalTrackGenre(
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      genreId: data.genreId.present ? data.genreId.value : this.genreId,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalTrackGenre(')
          ..write('trackId: $trackId, ')
          ..write('genreId: $genreId, ')
          ..write('serverId: $serverId')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(trackId, genreId, serverId);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalTrackGenre &&
          other.trackId == this.trackId &&
          other.genreId == this.genreId &&
          other.serverId == this.serverId);
}

class LocalTrackGenresCompanion extends UpdateCompanion<LocalTrackGenre> {
  final Value<String> trackId;
  final Value<String> genreId;
  final Value<String> serverId;
  final Value<int> rowid;
  const LocalTrackGenresCompanion({
    this.trackId = const Value.absent(),
    this.genreId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalTrackGenresCompanion.insert({
    required String trackId,
    required String genreId,
    required String serverId,
    this.rowid = const Value.absent(),
  }) : trackId = Value(trackId),
       genreId = Value(genreId),
       serverId = Value(serverId);
  static Insertable<LocalTrackGenre> custom({
    Expression<String>? trackId,
    Expression<String>? genreId,
    Expression<String>? serverId,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (trackId != null) 'track_id': trackId,
      if (genreId != null) 'genre_id': genreId,
      if (serverId != null) 'server_id': serverId,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalTrackGenresCompanion copyWith({
    Value<String>? trackId,
    Value<String>? genreId,
    Value<String>? serverId,
    Value<int>? rowid,
  }) {
    return LocalTrackGenresCompanion(
      trackId: trackId ?? this.trackId,
      genreId: genreId ?? this.genreId,
      serverId: serverId ?? this.serverId,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (genreId.present) {
      map['genre_id'] = Variable<String>(genreId.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalTrackGenresCompanion(')
          ..write('trackId: $trackId, ')
          ..write('genreId: $genreId, ')
          ..write('serverId: $serverId, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalFavoritesTable extends LocalFavorites
    with TableInfo<$LocalFavoritesTable, LocalFavorite> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalFavoritesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemTypeMeta = const VerificationMeta(
    'itemType',
  );
  @override
  late final GeneratedColumn<String> itemType = GeneratedColumn<String>(
    'item_type',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _itemJsonMeta = const VerificationMeta(
    'itemJson',
  );
  @override
  late final GeneratedColumn<String> itemJson = GeneratedColumn<String>(
    'item_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    itemId,
    serverId,
    itemType,
    createdAt,
    itemJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_favorites';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalFavorite> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('item_type')) {
      context.handle(
        _itemTypeMeta,
        itemType.isAcceptableOrUnknown(data['item_type']!, _itemTypeMeta),
      );
    } else if (isInserting) {
      context.missing(_itemTypeMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('item_json')) {
      context.handle(
        _itemJsonMeta,
        itemJson.isAcceptableOrUnknown(data['item_json']!, _itemJsonMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {itemId, serverId};
  @override
  LocalFavorite map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalFavorite(
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      itemType: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_type'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      itemJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_json'],
      ),
    );
  }

  @override
  $LocalFavoritesTable createAlias(String alias) {
    return $LocalFavoritesTable(attachedDatabase, alias);
  }
}

class LocalFavorite extends DataClass implements Insertable<LocalFavorite> {
  final String itemId;
  final String serverId;
  final String itemType;
  final DateTime createdAt;

  /// The item itself, of a server whose favourites stay on this device
  /// (`FavouritesStore`); null for an indexed library's, which are in its own
  /// tables.
  final String? itemJson;
  const LocalFavorite({
    required this.itemId,
    required this.serverId,
    required this.itemType,
    required this.createdAt,
    this.itemJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['item_id'] = Variable<String>(itemId);
    map['server_id'] = Variable<String>(serverId);
    map['item_type'] = Variable<String>(itemType);
    map['created_at'] = Variable<DateTime>(createdAt);
    if (!nullToAbsent || itemJson != null) {
      map['item_json'] = Variable<String>(itemJson);
    }
    return map;
  }

  LocalFavoritesCompanion toCompanion(bool nullToAbsent) {
    return LocalFavoritesCompanion(
      itemId: Value(itemId),
      serverId: Value(serverId),
      itemType: Value(itemType),
      createdAt: Value(createdAt),
      itemJson: itemJson == null && nullToAbsent
          ? const Value.absent()
          : Value(itemJson),
    );
  }

  factory LocalFavorite.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalFavorite(
      itemId: serializer.fromJson<String>(json['itemId']),
      serverId: serializer.fromJson<String>(json['serverId']),
      itemType: serializer.fromJson<String>(json['itemType']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      itemJson: serializer.fromJson<String?>(json['itemJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'itemId': serializer.toJson<String>(itemId),
      'serverId': serializer.toJson<String>(serverId),
      'itemType': serializer.toJson<String>(itemType),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'itemJson': serializer.toJson<String?>(itemJson),
    };
  }

  LocalFavorite copyWith({
    String? itemId,
    String? serverId,
    String? itemType,
    DateTime? createdAt,
    Value<String?> itemJson = const Value.absent(),
  }) => LocalFavorite(
    itemId: itemId ?? this.itemId,
    serverId: serverId ?? this.serverId,
    itemType: itemType ?? this.itemType,
    createdAt: createdAt ?? this.createdAt,
    itemJson: itemJson.present ? itemJson.value : this.itemJson,
  );
  LocalFavorite copyWithCompanion(LocalFavoritesCompanion data) {
    return LocalFavorite(
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      itemType: data.itemType.present ? data.itemType.value : this.itemType,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      itemJson: data.itemJson.present ? data.itemJson.value : this.itemJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalFavorite(')
          ..write('itemId: $itemId, ')
          ..write('serverId: $serverId, ')
          ..write('itemType: $itemType, ')
          ..write('createdAt: $createdAt, ')
          ..write('itemJson: $itemJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(itemId, serverId, itemType, createdAt, itemJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalFavorite &&
          other.itemId == this.itemId &&
          other.serverId == this.serverId &&
          other.itemType == this.itemType &&
          other.createdAt == this.createdAt &&
          other.itemJson == this.itemJson);
}

class LocalFavoritesCompanion extends UpdateCompanion<LocalFavorite> {
  final Value<String> itemId;
  final Value<String> serverId;
  final Value<String> itemType;
  final Value<DateTime> createdAt;
  final Value<String?> itemJson;
  final Value<int> rowid;
  const LocalFavoritesCompanion({
    this.itemId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.itemType = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.itemJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalFavoritesCompanion.insert({
    required String itemId,
    required String serverId,
    required String itemType,
    this.createdAt = const Value.absent(),
    this.itemJson = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : itemId = Value(itemId),
       serverId = Value(serverId),
       itemType = Value(itemType);
  static Insertable<LocalFavorite> custom({
    Expression<String>? itemId,
    Expression<String>? serverId,
    Expression<String>? itemType,
    Expression<DateTime>? createdAt,
    Expression<String>? itemJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (itemId != null) 'item_id': itemId,
      if (serverId != null) 'server_id': serverId,
      if (itemType != null) 'item_type': itemType,
      if (createdAt != null) 'created_at': createdAt,
      if (itemJson != null) 'item_json': itemJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalFavoritesCompanion copyWith({
    Value<String>? itemId,
    Value<String>? serverId,
    Value<String>? itemType,
    Value<DateTime>? createdAt,
    Value<String?>? itemJson,
    Value<int>? rowid,
  }) {
    return LocalFavoritesCompanion(
      itemId: itemId ?? this.itemId,
      serverId: serverId ?? this.serverId,
      itemType: itemType ?? this.itemType,
      createdAt: createdAt ?? this.createdAt,
      itemJson: itemJson ?? this.itemJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (itemType.present) {
      map['item_type'] = Variable<String>(itemType.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (itemJson.present) {
      map['item_json'] = Variable<String>(itemJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalFavoritesCompanion(')
          ..write('itemId: $itemId, ')
          ..write('serverId: $serverId, ')
          ..write('itemType: $itemType, ')
          ..write('createdAt: $createdAt, ')
          ..write('itemJson: $itemJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalPlaylistsTable extends LocalPlaylists
    with TableInfo<$LocalPlaylistsTable, LocalPlaylist> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalPlaylistsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _createdAtMeta = const VerificationMeta(
    'createdAt',
  );
  @override
  late final GeneratedColumn<DateTime> createdAt = GeneratedColumn<DateTime>(
    'created_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
    defaultValue: currentDateAndTime,
  );
  static const VerificationMeta _nameKeyMeta = const VerificationMeta(
    'nameKey',
  );
  @override
  late final GeneratedColumn<String> nameKey = GeneratedColumn<String>(
    'name_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _sourcePathMeta = const VerificationMeta(
    'sourcePath',
  );
  @override
  late final GeneratedColumn<String> sourcePath = GeneratedColumn<String>(
    'source_path',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sourceModifiedAtMeta = const VerificationMeta(
    'sourceModifiedAt',
  );
  @override
  late final GeneratedColumn<DateTime> sourceModifiedAt =
      GeneratedColumn<DateTime>(
        'source_modified_at',
        aliasedName,
        true,
        type: DriftSqlType.dateTime,
        requiredDuringInsert: false,
      );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    name,
    createdAt,
    nameKey,
    sourcePath,
    sourceModifiedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_playlists';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPlaylist> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('created_at')) {
      context.handle(
        _createdAtMeta,
        createdAt.isAcceptableOrUnknown(data['created_at']!, _createdAtMeta),
      );
    }
    if (data.containsKey('name_key')) {
      context.handle(
        _nameKeyMeta,
        nameKey.isAcceptableOrUnknown(data['name_key']!, _nameKeyMeta),
      );
    }
    if (data.containsKey('source_path')) {
      context.handle(
        _sourcePathMeta,
        sourcePath.isAcceptableOrUnknown(data['source_path']!, _sourcePathMeta),
      );
    }
    if (data.containsKey('source_modified_at')) {
      context.handle(
        _sourceModifiedAtMeta,
        sourceModifiedAt.isAcceptableOrUnknown(
          data['source_modified_at']!,
          _sourceModifiedAtMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id, serverId};
  @override
  LocalPlaylist map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPlaylist(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      createdAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}created_at'],
      )!,
      nameKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_key'],
      )!,
      sourcePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}source_path'],
      ),
      sourceModifiedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}source_modified_at'],
      ),
    );
  }

  @override
  $LocalPlaylistsTable createAlias(String alias) {
    return $LocalPlaylistsTable(attachedDatabase, alias);
  }
}

class LocalPlaylist extends DataClass implements Insertable<LocalPlaylist> {
  final String id;
  final String serverId;
  final String name;
  final DateTime createdAt;

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  final String nameKey;

  /// The file of the library it is read from; null for the user's own.
  final String? sourcePath;
  final DateTime? sourceModifiedAt;
  const LocalPlaylist({
    required this.id,
    required this.serverId,
    required this.name,
    required this.createdAt,
    required this.nameKey,
    this.sourcePath,
    this.sourceModifiedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<String>(id);
    map['server_id'] = Variable<String>(serverId);
    map['name'] = Variable<String>(name);
    map['created_at'] = Variable<DateTime>(createdAt);
    map['name_key'] = Variable<String>(nameKey);
    if (!nullToAbsent || sourcePath != null) {
      map['source_path'] = Variable<String>(sourcePath);
    }
    if (!nullToAbsent || sourceModifiedAt != null) {
      map['source_modified_at'] = Variable<DateTime>(sourceModifiedAt);
    }
    return map;
  }

  LocalPlaylistsCompanion toCompanion(bool nullToAbsent) {
    return LocalPlaylistsCompanion(
      id: Value(id),
      serverId: Value(serverId),
      name: Value(name),
      createdAt: Value(createdAt),
      nameKey: Value(nameKey),
      sourcePath: sourcePath == null && nullToAbsent
          ? const Value.absent()
          : Value(sourcePath),
      sourceModifiedAt: sourceModifiedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(sourceModifiedAt),
    );
  }

  factory LocalPlaylist.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPlaylist(
      id: serializer.fromJson<String>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      name: serializer.fromJson<String>(json['name']),
      createdAt: serializer.fromJson<DateTime>(json['createdAt']),
      nameKey: serializer.fromJson<String>(json['nameKey']),
      sourcePath: serializer.fromJson<String?>(json['sourcePath']),
      sourceModifiedAt: serializer.fromJson<DateTime?>(
        json['sourceModifiedAt'],
      ),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<String>(id),
      'serverId': serializer.toJson<String>(serverId),
      'name': serializer.toJson<String>(name),
      'createdAt': serializer.toJson<DateTime>(createdAt),
      'nameKey': serializer.toJson<String>(nameKey),
      'sourcePath': serializer.toJson<String?>(sourcePath),
      'sourceModifiedAt': serializer.toJson<DateTime?>(sourceModifiedAt),
    };
  }

  LocalPlaylist copyWith({
    String? id,
    String? serverId,
    String? name,
    DateTime? createdAt,
    String? nameKey,
    Value<String?> sourcePath = const Value.absent(),
    Value<DateTime?> sourceModifiedAt = const Value.absent(),
  }) => LocalPlaylist(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    name: name ?? this.name,
    createdAt: createdAt ?? this.createdAt,
    nameKey: nameKey ?? this.nameKey,
    sourcePath: sourcePath.present ? sourcePath.value : this.sourcePath,
    sourceModifiedAt: sourceModifiedAt.present
        ? sourceModifiedAt.value
        : this.sourceModifiedAt,
  );
  LocalPlaylist copyWithCompanion(LocalPlaylistsCompanion data) {
    return LocalPlaylist(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      name: data.name.present ? data.name.value : this.name,
      createdAt: data.createdAt.present ? data.createdAt.value : this.createdAt,
      nameKey: data.nameKey.present ? data.nameKey.value : this.nameKey,
      sourcePath: data.sourcePath.present
          ? data.sourcePath.value
          : this.sourcePath,
      sourceModifiedAt: data.sourceModifiedAt.present
          ? data.sourceModifiedAt.value
          : this.sourceModifiedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlaylist(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('nameKey: $nameKey, ')
          ..write('sourcePath: $sourcePath, ')
          ..write('sourceModifiedAt: $sourceModifiedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    serverId,
    name,
    createdAt,
    nameKey,
    sourcePath,
    sourceModifiedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPlaylist &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.name == this.name &&
          other.createdAt == this.createdAt &&
          other.nameKey == this.nameKey &&
          other.sourcePath == this.sourcePath &&
          other.sourceModifiedAt == this.sourceModifiedAt);
}

class LocalPlaylistsCompanion extends UpdateCompanion<LocalPlaylist> {
  final Value<String> id;
  final Value<String> serverId;
  final Value<String> name;
  final Value<DateTime> createdAt;
  final Value<String> nameKey;
  final Value<String?> sourcePath;
  final Value<DateTime?> sourceModifiedAt;
  final Value<int> rowid;
  const LocalPlaylistsCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.name = const Value.absent(),
    this.createdAt = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.sourcePath = const Value.absent(),
    this.sourceModifiedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalPlaylistsCompanion.insert({
    required String id,
    required String serverId,
    required String name,
    this.createdAt = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.sourcePath = const Value.absent(),
    this.sourceModifiedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : id = Value(id),
       serverId = Value(serverId),
       name = Value(name);
  static Insertable<LocalPlaylist> custom({
    Expression<String>? id,
    Expression<String>? serverId,
    Expression<String>? name,
    Expression<DateTime>? createdAt,
    Expression<String>? nameKey,
    Expression<String>? sourcePath,
    Expression<DateTime>? sourceModifiedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (name != null) 'name': name,
      if (createdAt != null) 'created_at': createdAt,
      if (nameKey != null) 'name_key': nameKey,
      if (sourcePath != null) 'source_path': sourcePath,
      if (sourceModifiedAt != null) 'source_modified_at': sourceModifiedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalPlaylistsCompanion copyWith({
    Value<String>? id,
    Value<String>? serverId,
    Value<String>? name,
    Value<DateTime>? createdAt,
    Value<String>? nameKey,
    Value<String?>? sourcePath,
    Value<DateTime?>? sourceModifiedAt,
    Value<int>? rowid,
  }) {
    return LocalPlaylistsCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      name: name ?? this.name,
      createdAt: createdAt ?? this.createdAt,
      nameKey: nameKey ?? this.nameKey,
      sourcePath: sourcePath ?? this.sourcePath,
      sourceModifiedAt: sourceModifiedAt ?? this.sourceModifiedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (createdAt.present) {
      map['created_at'] = Variable<DateTime>(createdAt.value);
    }
    if (nameKey.present) {
      map['name_key'] = Variable<String>(nameKey.value);
    }
    if (sourcePath.present) {
      map['source_path'] = Variable<String>(sourcePath.value);
    }
    if (sourceModifiedAt.present) {
      map['source_modified_at'] = Variable<DateTime>(sourceModifiedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlaylistsCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('name: $name, ')
          ..write('createdAt: $createdAt, ')
          ..write('nameKey: $nameKey, ')
          ..write('sourcePath: $sourcePath, ')
          ..write('sourceModifiedAt: $sourceModifiedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LocalPlaylistTracksTable extends LocalPlaylistTracks
    with TableInfo<$LocalPlaylistTracksTable, LocalPlaylistTrack> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LocalPlaylistTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _playlistIdMeta = const VerificationMeta(
    'playlistId',
  );
  @override
  late final GeneratedColumn<String> playlistId = GeneratedColumn<String>(
    'playlist_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    playlistId,
    trackId,
    serverId,
    position,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'local_playlist_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<LocalPlaylistTrack> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('playlist_id')) {
      context.handle(
        _playlistIdMeta,
        playlistId.isAcceptableOrUnknown(data['playlist_id']!, _playlistIdMeta),
      );
    } else if (isInserting) {
      context.missing(_playlistIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {playlistId, trackId, serverId};
  @override
  LocalPlaylistTrack map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LocalPlaylistTrack(
      playlistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}playlist_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
    );
  }

  @override
  $LocalPlaylistTracksTable createAlias(String alias) {
    return $LocalPlaylistTracksTable(attachedDatabase, alias);
  }
}

class LocalPlaylistTrack extends DataClass
    implements Insertable<LocalPlaylistTrack> {
  final String playlistId;
  final String trackId;
  final String serverId;
  final int position;
  const LocalPlaylistTrack({
    required this.playlistId,
    required this.trackId,
    required this.serverId,
    required this.position,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['playlist_id'] = Variable<String>(playlistId);
    map['track_id'] = Variable<String>(trackId);
    map['server_id'] = Variable<String>(serverId);
    map['position'] = Variable<int>(position);
    return map;
  }

  LocalPlaylistTracksCompanion toCompanion(bool nullToAbsent) {
    return LocalPlaylistTracksCompanion(
      playlistId: Value(playlistId),
      trackId: Value(trackId),
      serverId: Value(serverId),
      position: Value(position),
    );
  }

  factory LocalPlaylistTrack.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LocalPlaylistTrack(
      playlistId: serializer.fromJson<String>(json['playlistId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      serverId: serializer.fromJson<String>(json['serverId']),
      position: serializer.fromJson<int>(json['position']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'playlistId': serializer.toJson<String>(playlistId),
      'trackId': serializer.toJson<String>(trackId),
      'serverId': serializer.toJson<String>(serverId),
      'position': serializer.toJson<int>(position),
    };
  }

  LocalPlaylistTrack copyWith({
    String? playlistId,
    String? trackId,
    String? serverId,
    int? position,
  }) => LocalPlaylistTrack(
    playlistId: playlistId ?? this.playlistId,
    trackId: trackId ?? this.trackId,
    serverId: serverId ?? this.serverId,
    position: position ?? this.position,
  );
  LocalPlaylistTrack copyWithCompanion(LocalPlaylistTracksCompanion data) {
    return LocalPlaylistTrack(
      playlistId: data.playlistId.present
          ? data.playlistId.value
          : this.playlistId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      position: data.position.present ? data.position.value : this.position,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlaylistTrack(')
          ..write('playlistId: $playlistId, ')
          ..write('trackId: $trackId, ')
          ..write('serverId: $serverId, ')
          ..write('position: $position')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(playlistId, trackId, serverId, position);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LocalPlaylistTrack &&
          other.playlistId == this.playlistId &&
          other.trackId == this.trackId &&
          other.serverId == this.serverId &&
          other.position == this.position);
}

class LocalPlaylistTracksCompanion extends UpdateCompanion<LocalPlaylistTrack> {
  final Value<String> playlistId;
  final Value<String> trackId;
  final Value<String> serverId;
  final Value<int> position;
  final Value<int> rowid;
  const LocalPlaylistTracksCompanion({
    this.playlistId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.serverId = const Value.absent(),
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LocalPlaylistTracksCompanion.insert({
    required String playlistId,
    required String trackId,
    required String serverId,
    this.position = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : playlistId = Value(playlistId),
       trackId = Value(trackId),
       serverId = Value(serverId);
  static Insertable<LocalPlaylistTrack> custom({
    Expression<String>? playlistId,
    Expression<String>? trackId,
    Expression<String>? serverId,
    Expression<int>? position,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (playlistId != null) 'playlist_id': playlistId,
      if (trackId != null) 'track_id': trackId,
      if (serverId != null) 'server_id': serverId,
      if (position != null) 'position': position,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LocalPlaylistTracksCompanion copyWith({
    Value<String>? playlistId,
    Value<String>? trackId,
    Value<String>? serverId,
    Value<int>? position,
    Value<int>? rowid,
  }) {
    return LocalPlaylistTracksCompanion(
      playlistId: playlistId ?? this.playlistId,
      trackId: trackId ?? this.trackId,
      serverId: serverId ?? this.serverId,
      position: position ?? this.position,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (playlistId.present) {
      map['playlist_id'] = Variable<String>(playlistId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LocalPlaylistTracksCompanion(')
          ..write('playlistId: $playlistId, ')
          ..write('trackId: $trackId, ')
          ..write('serverId: $serverId, ')
          ..write('position: $position, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PlayEventsTable extends PlayEvents
    with TableInfo<$PlayEventsTable, PlayEventRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PlayEventsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistNameMeta = const VerificationMeta(
    'artistName',
  );
  @override
  late final GeneratedColumn<String> artistName = GeneratedColumn<String>(
    'artist_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _genresMeta = const VerificationMeta('genres');
  @override
  late final GeneratedColumn<String> genres = GeneratedColumn<String>(
    'genres',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _productionYearMeta = const VerificationMeta(
    'productionYear',
  );
  @override
  late final GeneratedColumn<int> productionYear = GeneratedColumn<int>(
    'production_year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playedMsMeta = const VerificationMeta(
    'playedMs',
  );
  @override
  late final GeneratedColumn<int> playedMs = GeneratedColumn<int>(
    'played_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _completedMeta = const VerificationMeta(
    'completed',
  );
  @override
  late final GeneratedColumn<bool> completed = GeneratedColumn<bool>(
    'completed',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("completed" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _skippedMeta = const VerificationMeta(
    'skipped',
  );
  @override
  late final GeneratedColumn<bool> skipped = GeneratedColumn<bool>(
    'skipped',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("skipped" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    trackId,
    title,
    albumId,
    artistId,
    artistName,
    genres,
    productionYear,
    startedAt,
    playedMs,
    durationMs,
    completed,
    skipped,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'play_events';
  @override
  VerificationContext validateIntegrity(
    Insertable<PlayEventRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('artist_name')) {
      context.handle(
        _artistNameMeta,
        artistName.isAcceptableOrUnknown(data['artist_name']!, _artistNameMeta),
      );
    }
    if (data.containsKey('genres')) {
      context.handle(
        _genresMeta,
        genres.isAcceptableOrUnknown(data['genres']!, _genresMeta),
      );
    }
    if (data.containsKey('production_year')) {
      context.handle(
        _productionYearMeta,
        productionYear.isAcceptableOrUnknown(
          data['production_year']!,
          _productionYearMeta,
        ),
      );
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('played_ms')) {
      context.handle(
        _playedMsMeta,
        playedMs.isAcceptableOrUnknown(data['played_ms']!, _playedMsMeta),
      );
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('completed')) {
      context.handle(
        _completedMeta,
        completed.isAcceptableOrUnknown(data['completed']!, _completedMeta),
      );
    }
    if (data.containsKey('skipped')) {
      context.handle(
        _skippedMeta,
        skipped.isAcceptableOrUnknown(data['skipped']!, _skippedMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  PlayEventRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PlayEventRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      ),
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      ),
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      artistName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_name'],
      ),
      genres: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}genres'],
      )!,
      productionYear: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}production_year'],
      ),
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      playedMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}played_ms'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      completed: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}completed'],
      )!,
      skipped: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}skipped'],
      )!,
    );
  }

  @override
  $PlayEventsTable createAlias(String alias) {
    return $PlayEventsTable(attachedDatabase, alias);
  }
}

class PlayEventRow extends DataClass implements Insertable<PlayEventRow> {
  final int id;
  final String serverId;
  final String trackId;

  /// The track's name; null for what the listener is not to be shown again: a
  /// private session's, a room's, and what was heard before it was kept.
  final String? title;
  final String? albumId;
  final String? artistId;
  final String? artistName;

  /// Pipe-joined genre names, denormalised off the track at play time.
  /// Pipe rather than comma because genre names legitimately contain
  /// commas ("Rock, Pop" is one tag on some taggers).
  final String genres;
  final int? productionYear;
  final DateTime startedAt;

  /// Milliseconds actually heard. Not the track length — see [durationMs].
  final int playedMs;
  final int? durationMs;

  /// Heard through to (near) the end — the strongest positive signal.
  final bool completed;

  /// Abandoned early. Weighted **negatively** by the taste profile: a track
  /// you keep skipping is information, and it's the signal server-side play
  /// counts discard.
  final bool skipped;
  const PlayEventRow({
    required this.id,
    required this.serverId,
    required this.trackId,
    this.title,
    this.albumId,
    this.artistId,
    this.artistName,
    required this.genres,
    this.productionYear,
    required this.startedAt,
    required this.playedMs,
    this.durationMs,
    required this.completed,
    required this.skipped,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['server_id'] = Variable<String>(serverId);
    map['track_id'] = Variable<String>(trackId);
    if (!nullToAbsent || title != null) {
      map['title'] = Variable<String>(title);
    }
    if (!nullToAbsent || albumId != null) {
      map['album_id'] = Variable<String>(albumId);
    }
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    if (!nullToAbsent || artistName != null) {
      map['artist_name'] = Variable<String>(artistName);
    }
    map['genres'] = Variable<String>(genres);
    if (!nullToAbsent || productionYear != null) {
      map['production_year'] = Variable<int>(productionYear);
    }
    map['started_at'] = Variable<DateTime>(startedAt);
    map['played_ms'] = Variable<int>(playedMs);
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    map['completed'] = Variable<bool>(completed);
    map['skipped'] = Variable<bool>(skipped);
    return map;
  }

  PlayEventsCompanion toCompanion(bool nullToAbsent) {
    return PlayEventsCompanion(
      id: Value(id),
      serverId: Value(serverId),
      trackId: Value(trackId),
      title: title == null && nullToAbsent
          ? const Value.absent()
          : Value(title),
      albumId: albumId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumId),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      artistName: artistName == null && nullToAbsent
          ? const Value.absent()
          : Value(artistName),
      genres: Value(genres),
      productionYear: productionYear == null && nullToAbsent
          ? const Value.absent()
          : Value(productionYear),
      startedAt: Value(startedAt),
      playedMs: Value(playedMs),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      completed: Value(completed),
      skipped: Value(skipped),
    );
  }

  factory PlayEventRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PlayEventRow(
      id: serializer.fromJson<int>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      title: serializer.fromJson<String?>(json['title']),
      albumId: serializer.fromJson<String?>(json['albumId']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      artistName: serializer.fromJson<String?>(json['artistName']),
      genres: serializer.fromJson<String>(json['genres']),
      productionYear: serializer.fromJson<int?>(json['productionYear']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      playedMs: serializer.fromJson<int>(json['playedMs']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      completed: serializer.fromJson<bool>(json['completed']),
      skipped: serializer.fromJson<bool>(json['skipped']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'serverId': serializer.toJson<String>(serverId),
      'trackId': serializer.toJson<String>(trackId),
      'title': serializer.toJson<String?>(title),
      'albumId': serializer.toJson<String?>(albumId),
      'artistId': serializer.toJson<String?>(artistId),
      'artistName': serializer.toJson<String?>(artistName),
      'genres': serializer.toJson<String>(genres),
      'productionYear': serializer.toJson<int?>(productionYear),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'playedMs': serializer.toJson<int>(playedMs),
      'durationMs': serializer.toJson<int?>(durationMs),
      'completed': serializer.toJson<bool>(completed),
      'skipped': serializer.toJson<bool>(skipped),
    };
  }

  PlayEventRow copyWith({
    int? id,
    String? serverId,
    String? trackId,
    Value<String?> title = const Value.absent(),
    Value<String?> albumId = const Value.absent(),
    Value<String?> artistId = const Value.absent(),
    Value<String?> artistName = const Value.absent(),
    String? genres,
    Value<int?> productionYear = const Value.absent(),
    DateTime? startedAt,
    int? playedMs,
    Value<int?> durationMs = const Value.absent(),
    bool? completed,
    bool? skipped,
  }) => PlayEventRow(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    trackId: trackId ?? this.trackId,
    title: title.present ? title.value : this.title,
    albumId: albumId.present ? albumId.value : this.albumId,
    artistId: artistId.present ? artistId.value : this.artistId,
    artistName: artistName.present ? artistName.value : this.artistName,
    genres: genres ?? this.genres,
    productionYear: productionYear.present
        ? productionYear.value
        : this.productionYear,
    startedAt: startedAt ?? this.startedAt,
    playedMs: playedMs ?? this.playedMs,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    completed: completed ?? this.completed,
    skipped: skipped ?? this.skipped,
  );
  PlayEventRow copyWithCompanion(PlayEventsCompanion data) {
    return PlayEventRow(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      title: data.title.present ? data.title.value : this.title,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      artistName: data.artistName.present
          ? data.artistName.value
          : this.artistName,
      genres: data.genres.present ? data.genres.value : this.genres,
      productionYear: data.productionYear.present
          ? data.productionYear.value
          : this.productionYear,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      playedMs: data.playedMs.present ? data.playedMs.value : this.playedMs,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      completed: data.completed.present ? data.completed.value : this.completed,
      skipped: data.skipped.present ? data.skipped.value : this.skipped,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PlayEventRow(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('title: $title, ')
          ..write('albumId: $albumId, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('genres: $genres, ')
          ..write('productionYear: $productionYear, ')
          ..write('startedAt: $startedAt, ')
          ..write('playedMs: $playedMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('completed: $completed, ')
          ..write('skipped: $skipped')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    id,
    serverId,
    trackId,
    title,
    albumId,
    artistId,
    artistName,
    genres,
    productionYear,
    startedAt,
    playedMs,
    durationMs,
    completed,
    skipped,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PlayEventRow &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.trackId == this.trackId &&
          other.title == this.title &&
          other.albumId == this.albumId &&
          other.artistId == this.artistId &&
          other.artistName == this.artistName &&
          other.genres == this.genres &&
          other.productionYear == this.productionYear &&
          other.startedAt == this.startedAt &&
          other.playedMs == this.playedMs &&
          other.durationMs == this.durationMs &&
          other.completed == this.completed &&
          other.skipped == this.skipped);
}

class PlayEventsCompanion extends UpdateCompanion<PlayEventRow> {
  final Value<int> id;
  final Value<String> serverId;
  final Value<String> trackId;
  final Value<String?> title;
  final Value<String?> albumId;
  final Value<String?> artistId;
  final Value<String?> artistName;
  final Value<String> genres;
  final Value<int?> productionYear;
  final Value<DateTime> startedAt;
  final Value<int> playedMs;
  final Value<int?> durationMs;
  final Value<bool> completed;
  final Value<bool> skipped;
  const PlayEventsCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.title = const Value.absent(),
    this.albumId = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.genres = const Value.absent(),
    this.productionYear = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.playedMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.completed = const Value.absent(),
    this.skipped = const Value.absent(),
  });
  PlayEventsCompanion.insert({
    this.id = const Value.absent(),
    required String serverId,
    required String trackId,
    this.title = const Value.absent(),
    this.albumId = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.genres = const Value.absent(),
    this.productionYear = const Value.absent(),
    required DateTime startedAt,
    this.playedMs = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.completed = const Value.absent(),
    this.skipped = const Value.absent(),
  }) : serverId = Value(serverId),
       trackId = Value(trackId),
       startedAt = Value(startedAt);
  static Insertable<PlayEventRow> custom({
    Expression<int>? id,
    Expression<String>? serverId,
    Expression<String>? trackId,
    Expression<String>? title,
    Expression<String>? albumId,
    Expression<String>? artistId,
    Expression<String>? artistName,
    Expression<String>? genres,
    Expression<int>? productionYear,
    Expression<DateTime>? startedAt,
    Expression<int>? playedMs,
    Expression<int>? durationMs,
    Expression<bool>? completed,
    Expression<bool>? skipped,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (trackId != null) 'track_id': trackId,
      if (title != null) 'title': title,
      if (albumId != null) 'album_id': albumId,
      if (artistId != null) 'artist_id': artistId,
      if (artistName != null) 'artist_name': artistName,
      if (genres != null) 'genres': genres,
      if (productionYear != null) 'production_year': productionYear,
      if (startedAt != null) 'started_at': startedAt,
      if (playedMs != null) 'played_ms': playedMs,
      if (durationMs != null) 'duration_ms': durationMs,
      if (completed != null) 'completed': completed,
      if (skipped != null) 'skipped': skipped,
    });
  }

  PlayEventsCompanion copyWith({
    Value<int>? id,
    Value<String>? serverId,
    Value<String>? trackId,
    Value<String?>? title,
    Value<String?>? albumId,
    Value<String?>? artistId,
    Value<String?>? artistName,
    Value<String>? genres,
    Value<int?>? productionYear,
    Value<DateTime>? startedAt,
    Value<int>? playedMs,
    Value<int?>? durationMs,
    Value<bool>? completed,
    Value<bool>? skipped,
  }) {
    return PlayEventsCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      trackId: trackId ?? this.trackId,
      title: title ?? this.title,
      albumId: albumId ?? this.albumId,
      artistId: artistId ?? this.artistId,
      artistName: artistName ?? this.artistName,
      genres: genres ?? this.genres,
      productionYear: productionYear ?? this.productionYear,
      startedAt: startedAt ?? this.startedAt,
      playedMs: playedMs ?? this.playedMs,
      durationMs: durationMs ?? this.durationMs,
      completed: completed ?? this.completed,
      skipped: skipped ?? this.skipped,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (artistName.present) {
      map['artist_name'] = Variable<String>(artistName.value);
    }
    if (genres.present) {
      map['genres'] = Variable<String>(genres.value);
    }
    if (productionYear.present) {
      map['production_year'] = Variable<int>(productionYear.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (playedMs.present) {
      map['played_ms'] = Variable<int>(playedMs.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (completed.present) {
      map['completed'] = Variable<bool>(completed.value);
    }
    if (skipped.present) {
      map['skipped'] = Variable<bool>(skipped.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PlayEventsCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('title: $title, ')
          ..write('albumId: $albumId, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('genres: $genres, ')
          ..write('productionYear: $productionYear, ')
          ..write('startedAt: $startedAt, ')
          ..write('playedMs: $playedMs, ')
          ..write('durationMs: $durationMs, ')
          ..write('completed: $completed, ')
          ..write('skipped: $skipped')
          ..write(')'))
        .toString();
  }
}

class $DownloadsTable extends Downloads
    with TableInfo<$DownloadsTable, DownloadRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $DownloadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackJsonMeta = const VerificationMeta(
    'trackJson',
  );
  @override
  late final GeneratedColumn<String> trackJson = GeneratedColumn<String>(
    'track_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _formatMeta = const VerificationMeta('format');
  @override
  late final GeneratedColumn<String> format = GeneratedColumn<String>(
    'format',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _extMeta = const VerificationMeta('ext');
  @override
  late final GeneratedColumn<String> ext = GeneratedColumn<String>(
    'ext',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _bitrateMeta = const VerificationMeta(
    'bitrate',
  );
  @override
  late final GeneratedColumn<int> bitrate = GeneratedColumn<int>(
    'bitrate',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _qualityLabelMeta = const VerificationMeta(
    'qualityLabel',
  );
  @override
  late final GeneratedColumn<String> qualityLabel = GeneratedColumn<String>(
    'quality_label',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _codecMeta = const VerificationMeta('codec');
  @override
  late final GeneratedColumn<String> codec = GeneratedColumn<String>(
    'codec',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _sizeMeta = const VerificationMeta('size');
  @override
  late final GeneratedColumn<int> size = GeneratedColumn<int>(
    'size',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _downloadedAtMeta = const VerificationMeta(
    'downloadedAt',
  );
  @override
  late final GeneratedColumn<DateTime> downloadedAt = GeneratedColumn<DateTime>(
    'downloaded_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _automaticMeta = const VerificationMeta(
    'automatic',
  );
  @override
  late final GeneratedColumn<bool> automatic = GeneratedColumn<bool>(
    'automatic',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("automatic" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _forPlaylistMeta = const VerificationMeta(
    'forPlaylist',
  );
  @override
  late final GeneratedColumn<bool> forPlaylist = GeneratedColumn<bool>(
    'for_playlist',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("for_playlist" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    itemId,
    trackJson,
    albumId,
    format,
    ext,
    bitrate,
    qualityLabel,
    codec,
    size,
    downloadedAt,
    automatic,
    forPlaylist,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'downloads';
  @override
  VerificationContext validateIntegrity(
    Insertable<DownloadRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('track_json')) {
      context.handle(
        _trackJsonMeta,
        trackJson.isAcceptableOrUnknown(data['track_json']!, _trackJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_trackJsonMeta);
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('format')) {
      context.handle(
        _formatMeta,
        format.isAcceptableOrUnknown(data['format']!, _formatMeta),
      );
    } else if (isInserting) {
      context.missing(_formatMeta);
    }
    if (data.containsKey('ext')) {
      context.handle(
        _extMeta,
        ext.isAcceptableOrUnknown(data['ext']!, _extMeta),
      );
    } else if (isInserting) {
      context.missing(_extMeta);
    }
    if (data.containsKey('bitrate')) {
      context.handle(
        _bitrateMeta,
        bitrate.isAcceptableOrUnknown(data['bitrate']!, _bitrateMeta),
      );
    }
    if (data.containsKey('quality_label')) {
      context.handle(
        _qualityLabelMeta,
        qualityLabel.isAcceptableOrUnknown(
          data['quality_label']!,
          _qualityLabelMeta,
        ),
      );
    }
    if (data.containsKey('codec')) {
      context.handle(
        _codecMeta,
        codec.isAcceptableOrUnknown(data['codec']!, _codecMeta),
      );
    }
    if (data.containsKey('size')) {
      context.handle(
        _sizeMeta,
        size.isAcceptableOrUnknown(data['size']!, _sizeMeta),
      );
    }
    if (data.containsKey('downloaded_at')) {
      context.handle(
        _downloadedAtMeta,
        downloadedAt.isAcceptableOrUnknown(
          data['downloaded_at']!,
          _downloadedAtMeta,
        ),
      );
    } else if (isInserting) {
      context.missing(_downloadedAtMeta);
    }
    if (data.containsKey('automatic')) {
      context.handle(
        _automaticMeta,
        automatic.isAcceptableOrUnknown(data['automatic']!, _automaticMeta),
      );
    }
    if (data.containsKey('for_playlist')) {
      context.handle(
        _forPlaylistMeta,
        forPlaylist.isAcceptableOrUnknown(
          data['for_playlist']!,
          _forPlaylistMeta,
        ),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, itemId};
  @override
  DownloadRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return DownloadRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      trackJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_json'],
      )!,
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      ),
      format: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}format'],
      )!,
      ext: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}ext'],
      )!,
      bitrate: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}bitrate'],
      ),
      qualityLabel: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}quality_label'],
      ),
      codec: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}codec'],
      ),
      size: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}size'],
      ),
      downloadedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}downloaded_at'],
      )!,
      automatic: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}automatic'],
      )!,
      forPlaylist: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}for_playlist'],
      )!,
    );
  }

  @override
  $DownloadsTable createAlias(String alias) {
    return $DownloadsTable(attachedDatabase, alias);
  }
}

class DownloadRow extends DataClass implements Insertable<DownloadRow> {
  final String serverId;
  final String itemId;

  /// The track's `MediaEntity` JSON, as it was saved after the download
  /// (codec, container, bitrate and size of the file on disk).
  final String trackJson;

  /// Copied out of [trackJson]: the offline cover is kept per album, and
  /// "does any download still use this cover" is a query on it.
  final String? albumId;
  final String format;
  final String ext;
  final int? bitrate;
  final String? qualityLabel;
  final String? codec;

  /// Bytes of the file on disk when it was saved.
  final int? size;
  final DateTime downloadedAt;

  /// Saved by "Auto download" while it played, not asked for: the only kind
  /// the storage limit deletes.
  final bool automatic;

  /// Here because playlists hold it, and for nothing else: what a playlist
  /// kept up to date may let go. False for what was here before this was known.
  final bool forPlaylist;
  const DownloadRow({
    required this.serverId,
    required this.itemId,
    required this.trackJson,
    this.albumId,
    required this.format,
    required this.ext,
    this.bitrate,
    this.qualityLabel,
    this.codec,
    this.size,
    required this.downloadedAt,
    required this.automatic,
    required this.forPlaylist,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['item_id'] = Variable<String>(itemId);
    map['track_json'] = Variable<String>(trackJson);
    if (!nullToAbsent || albumId != null) {
      map['album_id'] = Variable<String>(albumId);
    }
    map['format'] = Variable<String>(format);
    map['ext'] = Variable<String>(ext);
    if (!nullToAbsent || bitrate != null) {
      map['bitrate'] = Variable<int>(bitrate);
    }
    if (!nullToAbsent || qualityLabel != null) {
      map['quality_label'] = Variable<String>(qualityLabel);
    }
    if (!nullToAbsent || codec != null) {
      map['codec'] = Variable<String>(codec);
    }
    if (!nullToAbsent || size != null) {
      map['size'] = Variable<int>(size);
    }
    map['downloaded_at'] = Variable<DateTime>(downloadedAt);
    map['automatic'] = Variable<bool>(automatic);
    map['for_playlist'] = Variable<bool>(forPlaylist);
    return map;
  }

  DownloadsCompanion toCompanion(bool nullToAbsent) {
    return DownloadsCompanion(
      serverId: Value(serverId),
      itemId: Value(itemId),
      trackJson: Value(trackJson),
      albumId: albumId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumId),
      format: Value(format),
      ext: Value(ext),
      bitrate: bitrate == null && nullToAbsent
          ? const Value.absent()
          : Value(bitrate),
      qualityLabel: qualityLabel == null && nullToAbsent
          ? const Value.absent()
          : Value(qualityLabel),
      codec: codec == null && nullToAbsent
          ? const Value.absent()
          : Value(codec),
      size: size == null && nullToAbsent ? const Value.absent() : Value(size),
      downloadedAt: Value(downloadedAt),
      automatic: Value(automatic),
      forPlaylist: Value(forPlaylist),
    );
  }

  factory DownloadRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return DownloadRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      itemId: serializer.fromJson<String>(json['itemId']),
      trackJson: serializer.fromJson<String>(json['trackJson']),
      albumId: serializer.fromJson<String?>(json['albumId']),
      format: serializer.fromJson<String>(json['format']),
      ext: serializer.fromJson<String>(json['ext']),
      bitrate: serializer.fromJson<int?>(json['bitrate']),
      qualityLabel: serializer.fromJson<String?>(json['qualityLabel']),
      codec: serializer.fromJson<String?>(json['codec']),
      size: serializer.fromJson<int?>(json['size']),
      downloadedAt: serializer.fromJson<DateTime>(json['downloadedAt']),
      automatic: serializer.fromJson<bool>(json['automatic']),
      forPlaylist: serializer.fromJson<bool>(json['forPlaylist']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'itemId': serializer.toJson<String>(itemId),
      'trackJson': serializer.toJson<String>(trackJson),
      'albumId': serializer.toJson<String?>(albumId),
      'format': serializer.toJson<String>(format),
      'ext': serializer.toJson<String>(ext),
      'bitrate': serializer.toJson<int?>(bitrate),
      'qualityLabel': serializer.toJson<String?>(qualityLabel),
      'codec': serializer.toJson<String?>(codec),
      'size': serializer.toJson<int?>(size),
      'downloadedAt': serializer.toJson<DateTime>(downloadedAt),
      'automatic': serializer.toJson<bool>(automatic),
      'forPlaylist': serializer.toJson<bool>(forPlaylist),
    };
  }

  DownloadRow copyWith({
    String? serverId,
    String? itemId,
    String? trackJson,
    Value<String?> albumId = const Value.absent(),
    String? format,
    String? ext,
    Value<int?> bitrate = const Value.absent(),
    Value<String?> qualityLabel = const Value.absent(),
    Value<String?> codec = const Value.absent(),
    Value<int?> size = const Value.absent(),
    DateTime? downloadedAt,
    bool? automatic,
    bool? forPlaylist,
  }) => DownloadRow(
    serverId: serverId ?? this.serverId,
    itemId: itemId ?? this.itemId,
    trackJson: trackJson ?? this.trackJson,
    albumId: albumId.present ? albumId.value : this.albumId,
    format: format ?? this.format,
    ext: ext ?? this.ext,
    bitrate: bitrate.present ? bitrate.value : this.bitrate,
    qualityLabel: qualityLabel.present ? qualityLabel.value : this.qualityLabel,
    codec: codec.present ? codec.value : this.codec,
    size: size.present ? size.value : this.size,
    downloadedAt: downloadedAt ?? this.downloadedAt,
    automatic: automatic ?? this.automatic,
    forPlaylist: forPlaylist ?? this.forPlaylist,
  );
  DownloadRow copyWithCompanion(DownloadsCompanion data) {
    return DownloadRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      trackJson: data.trackJson.present ? data.trackJson.value : this.trackJson,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      format: data.format.present ? data.format.value : this.format,
      ext: data.ext.present ? data.ext.value : this.ext,
      bitrate: data.bitrate.present ? data.bitrate.value : this.bitrate,
      qualityLabel: data.qualityLabel.present
          ? data.qualityLabel.value
          : this.qualityLabel,
      codec: data.codec.present ? data.codec.value : this.codec,
      size: data.size.present ? data.size.value : this.size,
      downloadedAt: data.downloadedAt.present
          ? data.downloadedAt.value
          : this.downloadedAt,
      automatic: data.automatic.present ? data.automatic.value : this.automatic,
      forPlaylist: data.forPlaylist.present
          ? data.forPlaylist.value
          : this.forPlaylist,
    );
  }

  @override
  String toString() {
    return (StringBuffer('DownloadRow(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('trackJson: $trackJson, ')
          ..write('albumId: $albumId, ')
          ..write('format: $format, ')
          ..write('ext: $ext, ')
          ..write('bitrate: $bitrate, ')
          ..write('qualityLabel: $qualityLabel, ')
          ..write('codec: $codec, ')
          ..write('size: $size, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('automatic: $automatic, ')
          ..write('forPlaylist: $forPlaylist')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    serverId,
    itemId,
    trackJson,
    albumId,
    format,
    ext,
    bitrate,
    qualityLabel,
    codec,
    size,
    downloadedAt,
    automatic,
    forPlaylist,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is DownloadRow &&
          other.serverId == this.serverId &&
          other.itemId == this.itemId &&
          other.trackJson == this.trackJson &&
          other.albumId == this.albumId &&
          other.format == this.format &&
          other.ext == this.ext &&
          other.bitrate == this.bitrate &&
          other.qualityLabel == this.qualityLabel &&
          other.codec == this.codec &&
          other.size == this.size &&
          other.downloadedAt == this.downloadedAt &&
          other.automatic == this.automatic &&
          other.forPlaylist == this.forPlaylist);
}

class DownloadsCompanion extends UpdateCompanion<DownloadRow> {
  final Value<String> serverId;
  final Value<String> itemId;
  final Value<String> trackJson;
  final Value<String?> albumId;
  final Value<String> format;
  final Value<String> ext;
  final Value<int?> bitrate;
  final Value<String?> qualityLabel;
  final Value<String?> codec;
  final Value<int?> size;
  final Value<DateTime> downloadedAt;
  final Value<bool> automatic;
  final Value<bool> forPlaylist;
  final Value<int> rowid;
  const DownloadsCompanion({
    this.serverId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.trackJson = const Value.absent(),
    this.albumId = const Value.absent(),
    this.format = const Value.absent(),
    this.ext = const Value.absent(),
    this.bitrate = const Value.absent(),
    this.qualityLabel = const Value.absent(),
    this.codec = const Value.absent(),
    this.size = const Value.absent(),
    this.downloadedAt = const Value.absent(),
    this.automatic = const Value.absent(),
    this.forPlaylist = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  DownloadsCompanion.insert({
    required String serverId,
    required String itemId,
    required String trackJson,
    this.albumId = const Value.absent(),
    required String format,
    required String ext,
    this.bitrate = const Value.absent(),
    this.qualityLabel = const Value.absent(),
    this.codec = const Value.absent(),
    this.size = const Value.absent(),
    required DateTime downloadedAt,
    this.automatic = const Value.absent(),
    this.forPlaylist = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       itemId = Value(itemId),
       trackJson = Value(trackJson),
       format = Value(format),
       ext = Value(ext),
       downloadedAt = Value(downloadedAt);
  static Insertable<DownloadRow> custom({
    Expression<String>? serverId,
    Expression<String>? itemId,
    Expression<String>? trackJson,
    Expression<String>? albumId,
    Expression<String>? format,
    Expression<String>? ext,
    Expression<int>? bitrate,
    Expression<String>? qualityLabel,
    Expression<String>? codec,
    Expression<int>? size,
    Expression<DateTime>? downloadedAt,
    Expression<bool>? automatic,
    Expression<bool>? forPlaylist,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (itemId != null) 'item_id': itemId,
      if (trackJson != null) 'track_json': trackJson,
      if (albumId != null) 'album_id': albumId,
      if (format != null) 'format': format,
      if (ext != null) 'ext': ext,
      if (bitrate != null) 'bitrate': bitrate,
      if (qualityLabel != null) 'quality_label': qualityLabel,
      if (codec != null) 'codec': codec,
      if (size != null) 'size': size,
      if (downloadedAt != null) 'downloaded_at': downloadedAt,
      if (automatic != null) 'automatic': automatic,
      if (forPlaylist != null) 'for_playlist': forPlaylist,
      if (rowid != null) 'rowid': rowid,
    });
  }

  DownloadsCompanion copyWith({
    Value<String>? serverId,
    Value<String>? itemId,
    Value<String>? trackJson,
    Value<String?>? albumId,
    Value<String>? format,
    Value<String>? ext,
    Value<int?>? bitrate,
    Value<String?>? qualityLabel,
    Value<String?>? codec,
    Value<int?>? size,
    Value<DateTime>? downloadedAt,
    Value<bool>? automatic,
    Value<bool>? forPlaylist,
    Value<int>? rowid,
  }) {
    return DownloadsCompanion(
      serverId: serverId ?? this.serverId,
      itemId: itemId ?? this.itemId,
      trackJson: trackJson ?? this.trackJson,
      albumId: albumId ?? this.albumId,
      format: format ?? this.format,
      ext: ext ?? this.ext,
      bitrate: bitrate ?? this.bitrate,
      qualityLabel: qualityLabel ?? this.qualityLabel,
      codec: codec ?? this.codec,
      size: size ?? this.size,
      downloadedAt: downloadedAt ?? this.downloadedAt,
      automatic: automatic ?? this.automatic,
      forPlaylist: forPlaylist ?? this.forPlaylist,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (trackJson.present) {
      map['track_json'] = Variable<String>(trackJson.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (format.present) {
      map['format'] = Variable<String>(format.value);
    }
    if (ext.present) {
      map['ext'] = Variable<String>(ext.value);
    }
    if (bitrate.present) {
      map['bitrate'] = Variable<int>(bitrate.value);
    }
    if (qualityLabel.present) {
      map['quality_label'] = Variable<String>(qualityLabel.value);
    }
    if (codec.present) {
      map['codec'] = Variable<String>(codec.value);
    }
    if (size.present) {
      map['size'] = Variable<int>(size.value);
    }
    if (downloadedAt.present) {
      map['downloaded_at'] = Variable<DateTime>(downloadedAt.value);
    }
    if (automatic.present) {
      map['automatic'] = Variable<bool>(automatic.value);
    }
    if (forPlaylist.present) {
      map['for_playlist'] = Variable<bool>(forPlaylist.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('DownloadsCompanion(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('trackJson: $trackJson, ')
          ..write('albumId: $albumId, ')
          ..write('format: $format, ')
          ..write('ext: $ext, ')
          ..write('bitrate: $bitrate, ')
          ..write('qualityLabel: $qualityLabel, ')
          ..write('codec: $codec, ')
          ..write('size: $size, ')
          ..write('downloadedAt: $downloadedAt, ')
          ..write('automatic: $automatic, ')
          ..write('forPlaylist: $forPlaylist, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AlbumSnapshotsTable extends AlbumSnapshots
    with TableInfo<$AlbumSnapshotsTable, AlbumSnapshotRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AlbumSnapshotsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _entityJsonMeta = const VerificationMeta(
    'entityJson',
  );
  @override
  late final GeneratedColumn<String> entityJson = GeneratedColumn<String>(
    'entity_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _savedAtMeta = const VerificationMeta(
    'savedAt',
  );
  @override
  late final GeneratedColumn<DateTime> savedAt = GeneratedColumn<DateTime>(
    'saved_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _followsMeta = const VerificationMeta(
    'follows',
  );
  @override
  late final GeneratedColumn<bool> follows = GeneratedColumn<bool>(
    'follows',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("follows" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _leftOutMeta = const VerificationMeta(
    'leftOut',
  );
  @override
  late final GeneratedColumn<int> leftOut = GeneratedColumn<int>(
    'left_out',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultValue: const Constant(0),
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    albumId,
    kind,
    entityJson,
    savedAt,
    follows,
    leftOut,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'album_snapshots';
  @override
  VerificationContext validateIntegrity(
    Insertable<AlbumSnapshotRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    } else if (isInserting) {
      context.missing(_albumIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('entity_json')) {
      context.handle(
        _entityJsonMeta,
        entityJson.isAcceptableOrUnknown(data['entity_json']!, _entityJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_entityJsonMeta);
    }
    if (data.containsKey('saved_at')) {
      context.handle(
        _savedAtMeta,
        savedAt.isAcceptableOrUnknown(data['saved_at']!, _savedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_savedAtMeta);
    }
    if (data.containsKey('follows')) {
      context.handle(
        _followsMeta,
        follows.isAcceptableOrUnknown(data['follows']!, _followsMeta),
      );
    }
    if (data.containsKey('left_out')) {
      context.handle(
        _leftOutMeta,
        leftOut.isAcceptableOrUnknown(data['left_out']!, _leftOutMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, albumId};
  @override
  AlbumSnapshotRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AlbumSnapshotRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      entityJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}entity_json'],
      )!,
      savedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}saved_at'],
      )!,
      follows: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}follows'],
      )!,
      leftOut: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}left_out'],
      )!,
    );
  }

  @override
  $AlbumSnapshotsTable createAlias(String alias) {
    return $AlbumSnapshotsTable(attachedDatabase, alias);
  }
}

class AlbumSnapshotRow extends DataClass
    implements Insertable<AlbumSnapshotRow> {
  final String serverId;
  final String albumId;

  /// `MediaItemType.name` of the snapshot entity: `album` or `playlist`.
  final String kind;
  final String entityJson;
  final DateTime savedAt;

  /// A playlist whose download follows it as it changes on the server.
  final bool follows;

  /// How many songs of such a playlist had no room on this device.
  final int leftOut;
  const AlbumSnapshotRow({
    required this.serverId,
    required this.albumId,
    required this.kind,
    required this.entityJson,
    required this.savedAt,
    required this.follows,
    required this.leftOut,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['album_id'] = Variable<String>(albumId);
    map['kind'] = Variable<String>(kind);
    map['entity_json'] = Variable<String>(entityJson);
    map['saved_at'] = Variable<DateTime>(savedAt);
    map['follows'] = Variable<bool>(follows);
    map['left_out'] = Variable<int>(leftOut);
    return map;
  }

  AlbumSnapshotsCompanion toCompanion(bool nullToAbsent) {
    return AlbumSnapshotsCompanion(
      serverId: Value(serverId),
      albumId: Value(albumId),
      kind: Value(kind),
      entityJson: Value(entityJson),
      savedAt: Value(savedAt),
      follows: Value(follows),
      leftOut: Value(leftOut),
    );
  }

  factory AlbumSnapshotRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AlbumSnapshotRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      albumId: serializer.fromJson<String>(json['albumId']),
      kind: serializer.fromJson<String>(json['kind']),
      entityJson: serializer.fromJson<String>(json['entityJson']),
      savedAt: serializer.fromJson<DateTime>(json['savedAt']),
      follows: serializer.fromJson<bool>(json['follows']),
      leftOut: serializer.fromJson<int>(json['leftOut']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'albumId': serializer.toJson<String>(albumId),
      'kind': serializer.toJson<String>(kind),
      'entityJson': serializer.toJson<String>(entityJson),
      'savedAt': serializer.toJson<DateTime>(savedAt),
      'follows': serializer.toJson<bool>(follows),
      'leftOut': serializer.toJson<int>(leftOut),
    };
  }

  AlbumSnapshotRow copyWith({
    String? serverId,
    String? albumId,
    String? kind,
    String? entityJson,
    DateTime? savedAt,
    bool? follows,
    int? leftOut,
  }) => AlbumSnapshotRow(
    serverId: serverId ?? this.serverId,
    albumId: albumId ?? this.albumId,
    kind: kind ?? this.kind,
    entityJson: entityJson ?? this.entityJson,
    savedAt: savedAt ?? this.savedAt,
    follows: follows ?? this.follows,
    leftOut: leftOut ?? this.leftOut,
  );
  AlbumSnapshotRow copyWithCompanion(AlbumSnapshotsCompanion data) {
    return AlbumSnapshotRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      kind: data.kind.present ? data.kind.value : this.kind,
      entityJson: data.entityJson.present
          ? data.entityJson.value
          : this.entityJson,
      savedAt: data.savedAt.present ? data.savedAt.value : this.savedAt,
      follows: data.follows.present ? data.follows.value : this.follows,
      leftOut: data.leftOut.present ? data.leftOut.value : this.leftOut,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AlbumSnapshotRow(')
          ..write('serverId: $serverId, ')
          ..write('albumId: $albumId, ')
          ..write('kind: $kind, ')
          ..write('entityJson: $entityJson, ')
          ..write('savedAt: $savedAt, ')
          ..write('follows: $follows, ')
          ..write('leftOut: $leftOut')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    serverId,
    albumId,
    kind,
    entityJson,
    savedAt,
    follows,
    leftOut,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AlbumSnapshotRow &&
          other.serverId == this.serverId &&
          other.albumId == this.albumId &&
          other.kind == this.kind &&
          other.entityJson == this.entityJson &&
          other.savedAt == this.savedAt &&
          other.follows == this.follows &&
          other.leftOut == this.leftOut);
}

class AlbumSnapshotsCompanion extends UpdateCompanion<AlbumSnapshotRow> {
  final Value<String> serverId;
  final Value<String> albumId;
  final Value<String> kind;
  final Value<String> entityJson;
  final Value<DateTime> savedAt;
  final Value<bool> follows;
  final Value<int> leftOut;
  final Value<int> rowid;
  const AlbumSnapshotsCompanion({
    this.serverId = const Value.absent(),
    this.albumId = const Value.absent(),
    this.kind = const Value.absent(),
    this.entityJson = const Value.absent(),
    this.savedAt = const Value.absent(),
    this.follows = const Value.absent(),
    this.leftOut = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AlbumSnapshotsCompanion.insert({
    required String serverId,
    required String albumId,
    required String kind,
    required String entityJson,
    required DateTime savedAt,
    this.follows = const Value.absent(),
    this.leftOut = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       albumId = Value(albumId),
       kind = Value(kind),
       entityJson = Value(entityJson),
       savedAt = Value(savedAt);
  static Insertable<AlbumSnapshotRow> custom({
    Expression<String>? serverId,
    Expression<String>? albumId,
    Expression<String>? kind,
    Expression<String>? entityJson,
    Expression<DateTime>? savedAt,
    Expression<bool>? follows,
    Expression<int>? leftOut,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (albumId != null) 'album_id': albumId,
      if (kind != null) 'kind': kind,
      if (entityJson != null) 'entity_json': entityJson,
      if (savedAt != null) 'saved_at': savedAt,
      if (follows != null) 'follows': follows,
      if (leftOut != null) 'left_out': leftOut,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AlbumSnapshotsCompanion copyWith({
    Value<String>? serverId,
    Value<String>? albumId,
    Value<String>? kind,
    Value<String>? entityJson,
    Value<DateTime>? savedAt,
    Value<bool>? follows,
    Value<int>? leftOut,
    Value<int>? rowid,
  }) {
    return AlbumSnapshotsCompanion(
      serverId: serverId ?? this.serverId,
      albumId: albumId ?? this.albumId,
      kind: kind ?? this.kind,
      entityJson: entityJson ?? this.entityJson,
      savedAt: savedAt ?? this.savedAt,
      follows: follows ?? this.follows,
      leftOut: leftOut ?? this.leftOut,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (entityJson.present) {
      map['entity_json'] = Variable<String>(entityJson.value);
    }
    if (savedAt.present) {
      map['saved_at'] = Variable<DateTime>(savedAt.value);
    }
    if (follows.present) {
      map['follows'] = Variable<bool>(follows.value);
    }
    if (leftOut.present) {
      map['left_out'] = Variable<int>(leftOut.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AlbumSnapshotsCompanion(')
          ..write('serverId: $serverId, ')
          ..write('albumId: $albumId, ')
          ..write('kind: $kind, ')
          ..write('entityJson: $entityJson, ')
          ..write('savedAt: $savedAt, ')
          ..write('follows: $follows, ')
          ..write('leftOut: $leftOut, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $AlbumSnapshotTracksTable extends AlbumSnapshotTracks
    with TableInfo<$AlbumSnapshotTracksTable, AlbumSnapshotTrackRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $AlbumSnapshotTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackJsonMeta = const VerificationMeta(
    'trackJson',
  );
  @override
  late final GeneratedColumn<String> trackJson = GeneratedColumn<String>(
    'track_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    albumId,
    position,
    trackId,
    trackJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'album_snapshot_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<AlbumSnapshotTrackRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    } else if (isInserting) {
      context.missing(_albumIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('track_json')) {
      context.handle(
        _trackJsonMeta,
        trackJson.isAcceptableOrUnknown(data['track_json']!, _trackJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_trackJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, albumId, position};
  @override
  AlbumSnapshotTrackRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return AlbumSnapshotTrackRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      trackJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_json'],
      )!,
    );
  }

  @override
  $AlbumSnapshotTracksTable createAlias(String alias) {
    return $AlbumSnapshotTracksTable(attachedDatabase, alias);
  }
}

class AlbumSnapshotTrackRow extends DataClass
    implements Insertable<AlbumSnapshotTrackRow> {
  final String serverId;
  final String albumId;
  final int position;
  final String trackId;
  final String trackJson;
  const AlbumSnapshotTrackRow({
    required this.serverId,
    required this.albumId,
    required this.position,
    required this.trackId,
    required this.trackJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['album_id'] = Variable<String>(albumId);
    map['position'] = Variable<int>(position);
    map['track_id'] = Variable<String>(trackId);
    map['track_json'] = Variable<String>(trackJson);
    return map;
  }

  AlbumSnapshotTracksCompanion toCompanion(bool nullToAbsent) {
    return AlbumSnapshotTracksCompanion(
      serverId: Value(serverId),
      albumId: Value(albumId),
      position: Value(position),
      trackId: Value(trackId),
      trackJson: Value(trackJson),
    );
  }

  factory AlbumSnapshotTrackRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return AlbumSnapshotTrackRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      albumId: serializer.fromJson<String>(json['albumId']),
      position: serializer.fromJson<int>(json['position']),
      trackId: serializer.fromJson<String>(json['trackId']),
      trackJson: serializer.fromJson<String>(json['trackJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'albumId': serializer.toJson<String>(albumId),
      'position': serializer.toJson<int>(position),
      'trackId': serializer.toJson<String>(trackId),
      'trackJson': serializer.toJson<String>(trackJson),
    };
  }

  AlbumSnapshotTrackRow copyWith({
    String? serverId,
    String? albumId,
    int? position,
    String? trackId,
    String? trackJson,
  }) => AlbumSnapshotTrackRow(
    serverId: serverId ?? this.serverId,
    albumId: albumId ?? this.albumId,
    position: position ?? this.position,
    trackId: trackId ?? this.trackId,
    trackJson: trackJson ?? this.trackJson,
  );
  AlbumSnapshotTrackRow copyWithCompanion(AlbumSnapshotTracksCompanion data) {
    return AlbumSnapshotTrackRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      position: data.position.present ? data.position.value : this.position,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      trackJson: data.trackJson.present ? data.trackJson.value : this.trackJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('AlbumSnapshotTrackRow(')
          ..write('serverId: $serverId, ')
          ..write('albumId: $albumId, ')
          ..write('position: $position, ')
          ..write('trackId: $trackId, ')
          ..write('trackJson: $trackJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(serverId, albumId, position, trackId, trackJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is AlbumSnapshotTrackRow &&
          other.serverId == this.serverId &&
          other.albumId == this.albumId &&
          other.position == this.position &&
          other.trackId == this.trackId &&
          other.trackJson == this.trackJson);
}

class AlbumSnapshotTracksCompanion
    extends UpdateCompanion<AlbumSnapshotTrackRow> {
  final Value<String> serverId;
  final Value<String> albumId;
  final Value<int> position;
  final Value<String> trackId;
  final Value<String> trackJson;
  final Value<int> rowid;
  const AlbumSnapshotTracksCompanion({
    this.serverId = const Value.absent(),
    this.albumId = const Value.absent(),
    this.position = const Value.absent(),
    this.trackId = const Value.absent(),
    this.trackJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  AlbumSnapshotTracksCompanion.insert({
    required String serverId,
    required String albumId,
    required int position,
    required String trackId,
    required String trackJson,
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       albumId = Value(albumId),
       position = Value(position),
       trackId = Value(trackId),
       trackJson = Value(trackJson);
  static Insertable<AlbumSnapshotTrackRow> custom({
    Expression<String>? serverId,
    Expression<String>? albumId,
    Expression<int>? position,
    Expression<String>? trackId,
    Expression<String>? trackJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (albumId != null) 'album_id': albumId,
      if (position != null) 'position': position,
      if (trackId != null) 'track_id': trackId,
      if (trackJson != null) 'track_json': trackJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  AlbumSnapshotTracksCompanion copyWith({
    Value<String>? serverId,
    Value<String>? albumId,
    Value<int>? position,
    Value<String>? trackId,
    Value<String>? trackJson,
    Value<int>? rowid,
  }) {
    return AlbumSnapshotTracksCompanion(
      serverId: serverId ?? this.serverId,
      albumId: albumId ?? this.albumId,
      position: position ?? this.position,
      trackId: trackId ?? this.trackId,
      trackJson: trackJson ?? this.trackJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (trackJson.present) {
      map['track_json'] = Variable<String>(trackJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('AlbumSnapshotTracksCompanion(')
          ..write('serverId: $serverId, ')
          ..write('albumId: $albumId, ')
          ..write('position: $position, ')
          ..write('trackId: $trackId, ')
          ..write('trackJson: $trackJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CollectionPiecesTable extends CollectionPieces
    with TableInfo<$CollectionPiecesTable, CollectionPieceRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollectionPiecesTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _markMeta = const VerificationMeta('mark');
  @override
  late final GeneratedColumn<String> mark = GeneratedColumn<String>(
    'mark',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemJsonMeta = const VerificationMeta(
    'itemJson',
  );
  @override
  late final GeneratedColumn<String> itemJson = GeneratedColumn<String>(
    'item_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filledAtMeta = const VerificationMeta(
    'filledAt',
  );
  @override
  late final GeneratedColumn<DateTime> filledAt = GeneratedColumn<DateTime>(
    'filled_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    itemId,
    kind,
    mark,
    itemJson,
    addedAt,
    filledAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collection_pieces';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollectionPieceRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('mark')) {
      context.handle(
        _markMeta,
        mark.isAcceptableOrUnknown(data['mark']!, _markMeta),
      );
    } else if (isInserting) {
      context.missing(_markMeta);
    }
    if (data.containsKey('item_json')) {
      context.handle(
        _itemJsonMeta,
        itemJson.isAcceptableOrUnknown(data['item_json']!, _itemJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_itemJsonMeta);
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    if (data.containsKey('filled_at')) {
      context.handle(
        _filledAtMeta,
        filledAt.isAcceptableOrUnknown(data['filled_at']!, _filledAtMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, itemId};
  @override
  CollectionPieceRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollectionPieceRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      mark: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}mark'],
      )!,
      itemJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_json'],
      )!,
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      filledAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}filled_at'],
      ),
    );
  }

  @override
  $CollectionPiecesTable createAlias(String alias) {
    return $CollectionPiecesTable(attachedDatabase, alias);
  }
}

class CollectionPieceRow extends DataClass
    implements Insertable<CollectionPieceRow> {
  final String serverId;
  final String itemId;

  /// `MediaItemType.name`.
  final String kind;

  /// `CollectionMark.name`: added, taken out of an artist or an album that is
  /// in, or not to be suggested again.
  final String mark;
  final String itemJson;
  final DateTime addedAt;

  /// When what comes with it (an artist's albums, an album's songs) was last
  /// read whole; null until it was.
  final DateTime? filledAt;
  const CollectionPieceRow({
    required this.serverId,
    required this.itemId,
    required this.kind,
    required this.mark,
    required this.itemJson,
    required this.addedAt,
    this.filledAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['item_id'] = Variable<String>(itemId);
    map['kind'] = Variable<String>(kind);
    map['mark'] = Variable<String>(mark);
    map['item_json'] = Variable<String>(itemJson);
    map['added_at'] = Variable<DateTime>(addedAt);
    if (!nullToAbsent || filledAt != null) {
      map['filled_at'] = Variable<DateTime>(filledAt);
    }
    return map;
  }

  CollectionPiecesCompanion toCompanion(bool nullToAbsent) {
    return CollectionPiecesCompanion(
      serverId: Value(serverId),
      itemId: Value(itemId),
      kind: Value(kind),
      mark: Value(mark),
      itemJson: Value(itemJson),
      addedAt: Value(addedAt),
      filledAt: filledAt == null && nullToAbsent
          ? const Value.absent()
          : Value(filledAt),
    );
  }

  factory CollectionPieceRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollectionPieceRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      itemId: serializer.fromJson<String>(json['itemId']),
      kind: serializer.fromJson<String>(json['kind']),
      mark: serializer.fromJson<String>(json['mark']),
      itemJson: serializer.fromJson<String>(json['itemJson']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      filledAt: serializer.fromJson<DateTime?>(json['filledAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'itemId': serializer.toJson<String>(itemId),
      'kind': serializer.toJson<String>(kind),
      'mark': serializer.toJson<String>(mark),
      'itemJson': serializer.toJson<String>(itemJson),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'filledAt': serializer.toJson<DateTime?>(filledAt),
    };
  }

  CollectionPieceRow copyWith({
    String? serverId,
    String? itemId,
    String? kind,
    String? mark,
    String? itemJson,
    DateTime? addedAt,
    Value<DateTime?> filledAt = const Value.absent(),
  }) => CollectionPieceRow(
    serverId: serverId ?? this.serverId,
    itemId: itemId ?? this.itemId,
    kind: kind ?? this.kind,
    mark: mark ?? this.mark,
    itemJson: itemJson ?? this.itemJson,
    addedAt: addedAt ?? this.addedAt,
    filledAt: filledAt.present ? filledAt.value : this.filledAt,
  );
  CollectionPieceRow copyWithCompanion(CollectionPiecesCompanion data) {
    return CollectionPieceRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      kind: data.kind.present ? data.kind.value : this.kind,
      mark: data.mark.present ? data.mark.value : this.mark,
      itemJson: data.itemJson.present ? data.itemJson.value : this.itemJson,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      filledAt: data.filledAt.present ? data.filledAt.value : this.filledAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollectionPieceRow(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('mark: $mark, ')
          ..write('itemJson: $itemJson, ')
          ..write('addedAt: $addedAt, ')
          ..write('filledAt: $filledAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(serverId, itemId, kind, mark, itemJson, addedAt, filledAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollectionPieceRow &&
          other.serverId == this.serverId &&
          other.itemId == this.itemId &&
          other.kind == this.kind &&
          other.mark == this.mark &&
          other.itemJson == this.itemJson &&
          other.addedAt == this.addedAt &&
          other.filledAt == this.filledAt);
}

class CollectionPiecesCompanion extends UpdateCompanion<CollectionPieceRow> {
  final Value<String> serverId;
  final Value<String> itemId;
  final Value<String> kind;
  final Value<String> mark;
  final Value<String> itemJson;
  final Value<DateTime> addedAt;
  final Value<DateTime?> filledAt;
  final Value<int> rowid;
  const CollectionPiecesCompanion({
    this.serverId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.kind = const Value.absent(),
    this.mark = const Value.absent(),
    this.itemJson = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.filledAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CollectionPiecesCompanion.insert({
    required String serverId,
    required String itemId,
    required String kind,
    required String mark,
    required String itemJson,
    required DateTime addedAt,
    this.filledAt = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       itemId = Value(itemId),
       kind = Value(kind),
       mark = Value(mark),
       itemJson = Value(itemJson),
       addedAt = Value(addedAt);
  static Insertable<CollectionPieceRow> custom({
    Expression<String>? serverId,
    Expression<String>? itemId,
    Expression<String>? kind,
    Expression<String>? mark,
    Expression<String>? itemJson,
    Expression<DateTime>? addedAt,
    Expression<DateTime>? filledAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (itemId != null) 'item_id': itemId,
      if (kind != null) 'kind': kind,
      if (mark != null) 'mark': mark,
      if (itemJson != null) 'item_json': itemJson,
      if (addedAt != null) 'added_at': addedAt,
      if (filledAt != null) 'filled_at': filledAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CollectionPiecesCompanion copyWith({
    Value<String>? serverId,
    Value<String>? itemId,
    Value<String>? kind,
    Value<String>? mark,
    Value<String>? itemJson,
    Value<DateTime>? addedAt,
    Value<DateTime?>? filledAt,
    Value<int>? rowid,
  }) {
    return CollectionPiecesCompanion(
      serverId: serverId ?? this.serverId,
      itemId: itemId ?? this.itemId,
      kind: kind ?? this.kind,
      mark: mark ?? this.mark,
      itemJson: itemJson ?? this.itemJson,
      addedAt: addedAt ?? this.addedAt,
      filledAt: filledAt ?? this.filledAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (mark.present) {
      map['mark'] = Variable<String>(mark.value);
    }
    if (itemJson.present) {
      map['item_json'] = Variable<String>(itemJson.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (filledAt.present) {
      map['filled_at'] = Variable<DateTime>(filledAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollectionPiecesCompanion(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('mark: $mark, ')
          ..write('itemJson: $itemJson, ')
          ..write('addedAt: $addedAt, ')
          ..write('filledAt: $filledAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $CollectionItemsTable extends CollectionItems
    with TableInfo<$CollectionItemsTable, CollectionItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $CollectionItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameMeta = const VerificationMeta('name');
  @override
  late final GeneratedColumn<String> name = GeneratedColumn<String>(
    'name',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _artistIdMeta = const VerificationMeta(
    'artistId',
  );
  @override
  late final GeneratedColumn<String> artistId = GeneratedColumn<String>(
    'artist_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _artistNameMeta = const VerificationMeta(
    'artistName',
  );
  @override
  late final GeneratedColumn<String> artistName = GeneratedColumn<String>(
    'artist_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _albumIdMeta = const VerificationMeta(
    'albumId',
  );
  @override
  late final GeneratedColumn<String> albumId = GeneratedColumn<String>(
    'album_id',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _yearMeta = const VerificationMeta('year');
  @override
  late final GeneratedColumn<int> year = GeneratedColumn<int>(
    'year',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _playCountMeta = const VerificationMeta(
    'playCount',
  );
  @override
  late final GeneratedColumn<int> playCount = GeneratedColumn<int>(
    'play_count',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _lastPlayedAtMeta = const VerificationMeta(
    'lastPlayedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastPlayedAt = GeneratedColumn<DateTime>(
    'last_played_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _genresMeta = const VerificationMeta('genres');
  @override
  late final GeneratedColumn<String> genres = GeneratedColumn<String>(
    'genres',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  static const VerificationMeta _itemJsonMeta = const VerificationMeta(
    'itemJson',
  );
  @override
  late final GeneratedColumn<String> itemJson = GeneratedColumn<String>(
    'item_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _nameKeyMeta = const VerificationMeta(
    'nameKey',
  );
  @override
  late final GeneratedColumn<String> nameKey = GeneratedColumn<String>(
    'name_key',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
    defaultValue: const Constant(''),
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    itemId,
    kind,
    name,
    artistId,
    artistName,
    albumId,
    year,
    playCount,
    lastPlayedAt,
    addedAt,
    genres,
    itemJson,
    nameKey,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'collection_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<CollectionItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('name')) {
      context.handle(
        _nameMeta,
        name.isAcceptableOrUnknown(data['name']!, _nameMeta),
      );
    } else if (isInserting) {
      context.missing(_nameMeta);
    }
    if (data.containsKey('artist_id')) {
      context.handle(
        _artistIdMeta,
        artistId.isAcceptableOrUnknown(data['artist_id']!, _artistIdMeta),
      );
    }
    if (data.containsKey('artist_name')) {
      context.handle(
        _artistNameMeta,
        artistName.isAcceptableOrUnknown(data['artist_name']!, _artistNameMeta),
      );
    }
    if (data.containsKey('album_id')) {
      context.handle(
        _albumIdMeta,
        albumId.isAcceptableOrUnknown(data['album_id']!, _albumIdMeta),
      );
    }
    if (data.containsKey('year')) {
      context.handle(
        _yearMeta,
        year.isAcceptableOrUnknown(data['year']!, _yearMeta),
      );
    }
    if (data.containsKey('play_count')) {
      context.handle(
        _playCountMeta,
        playCount.isAcceptableOrUnknown(data['play_count']!, _playCountMeta),
      );
    }
    if (data.containsKey('last_played_at')) {
      context.handle(
        _lastPlayedAtMeta,
        lastPlayedAt.isAcceptableOrUnknown(
          data['last_played_at']!,
          _lastPlayedAtMeta,
        ),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    if (data.containsKey('genres')) {
      context.handle(
        _genresMeta,
        genres.isAcceptableOrUnknown(data['genres']!, _genresMeta),
      );
    }
    if (data.containsKey('item_json')) {
      context.handle(
        _itemJsonMeta,
        itemJson.isAcceptableOrUnknown(data['item_json']!, _itemJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_itemJsonMeta);
    }
    if (data.containsKey('name_key')) {
      context.handle(
        _nameKeyMeta,
        nameKey.isAcceptableOrUnknown(data['name_key']!, _nameKeyMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, itemId};
  @override
  CollectionItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return CollectionItemRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      name: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name'],
      )!,
      artistId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_id'],
      ),
      artistName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}artist_name'],
      ),
      albumId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}album_id'],
      ),
      year: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}year'],
      ),
      playCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}play_count'],
      ),
      lastPlayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_played_at'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
      genres: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}genres'],
      )!,
      itemJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_json'],
      )!,
      nameKey: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}name_key'],
      )!,
    );
  }

  @override
  $CollectionItemsTable createAlias(String alias) {
    return $CollectionItemsTable(attachedDatabase, alias);
  }
}

class CollectionItemRow extends DataClass
    implements Insertable<CollectionItemRow> {
  final String serverId;
  final String itemId;
  final String kind;
  final String name;
  final String? artistId;
  final String? artistName;
  final String? albumId;
  final int? year;
  final int? playCount;
  final DateTime? lastPlayedAt;
  final DateTime addedAt;

  /// The genres' names as a JSON list; empty for none.
  final String genres;
  final String itemJson;

  /// The `nameKey` of [name]: what lists are ordered by and searched in.
  final String nameKey;
  const CollectionItemRow({
    required this.serverId,
    required this.itemId,
    required this.kind,
    required this.name,
    this.artistId,
    this.artistName,
    this.albumId,
    this.year,
    this.playCount,
    this.lastPlayedAt,
    required this.addedAt,
    required this.genres,
    required this.itemJson,
    required this.nameKey,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['item_id'] = Variable<String>(itemId);
    map['kind'] = Variable<String>(kind);
    map['name'] = Variable<String>(name);
    if (!nullToAbsent || artistId != null) {
      map['artist_id'] = Variable<String>(artistId);
    }
    if (!nullToAbsent || artistName != null) {
      map['artist_name'] = Variable<String>(artistName);
    }
    if (!nullToAbsent || albumId != null) {
      map['album_id'] = Variable<String>(albumId);
    }
    if (!nullToAbsent || year != null) {
      map['year'] = Variable<int>(year);
    }
    if (!nullToAbsent || playCount != null) {
      map['play_count'] = Variable<int>(playCount);
    }
    if (!nullToAbsent || lastPlayedAt != null) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    map['genres'] = Variable<String>(genres);
    map['item_json'] = Variable<String>(itemJson);
    map['name_key'] = Variable<String>(nameKey);
    return map;
  }

  CollectionItemsCompanion toCompanion(bool nullToAbsent) {
    return CollectionItemsCompanion(
      serverId: Value(serverId),
      itemId: Value(itemId),
      kind: Value(kind),
      name: Value(name),
      artistId: artistId == null && nullToAbsent
          ? const Value.absent()
          : Value(artistId),
      artistName: artistName == null && nullToAbsent
          ? const Value.absent()
          : Value(artistName),
      albumId: albumId == null && nullToAbsent
          ? const Value.absent()
          : Value(albumId),
      year: year == null && nullToAbsent ? const Value.absent() : Value(year),
      playCount: playCount == null && nullToAbsent
          ? const Value.absent()
          : Value(playCount),
      lastPlayedAt: lastPlayedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastPlayedAt),
      addedAt: Value(addedAt),
      genres: Value(genres),
      itemJson: Value(itemJson),
      nameKey: Value(nameKey),
    );
  }

  factory CollectionItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return CollectionItemRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      itemId: serializer.fromJson<String>(json['itemId']),
      kind: serializer.fromJson<String>(json['kind']),
      name: serializer.fromJson<String>(json['name']),
      artistId: serializer.fromJson<String?>(json['artistId']),
      artistName: serializer.fromJson<String?>(json['artistName']),
      albumId: serializer.fromJson<String?>(json['albumId']),
      year: serializer.fromJson<int?>(json['year']),
      playCount: serializer.fromJson<int?>(json['playCount']),
      lastPlayedAt: serializer.fromJson<DateTime?>(json['lastPlayedAt']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
      genres: serializer.fromJson<String>(json['genres']),
      itemJson: serializer.fromJson<String>(json['itemJson']),
      nameKey: serializer.fromJson<String>(json['nameKey']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'itemId': serializer.toJson<String>(itemId),
      'kind': serializer.toJson<String>(kind),
      'name': serializer.toJson<String>(name),
      'artistId': serializer.toJson<String?>(artistId),
      'artistName': serializer.toJson<String?>(artistName),
      'albumId': serializer.toJson<String?>(albumId),
      'year': serializer.toJson<int?>(year),
      'playCount': serializer.toJson<int?>(playCount),
      'lastPlayedAt': serializer.toJson<DateTime?>(lastPlayedAt),
      'addedAt': serializer.toJson<DateTime>(addedAt),
      'genres': serializer.toJson<String>(genres),
      'itemJson': serializer.toJson<String>(itemJson),
      'nameKey': serializer.toJson<String>(nameKey),
    };
  }

  CollectionItemRow copyWith({
    String? serverId,
    String? itemId,
    String? kind,
    String? name,
    Value<String?> artistId = const Value.absent(),
    Value<String?> artistName = const Value.absent(),
    Value<String?> albumId = const Value.absent(),
    Value<int?> year = const Value.absent(),
    Value<int?> playCount = const Value.absent(),
    Value<DateTime?> lastPlayedAt = const Value.absent(),
    DateTime? addedAt,
    String? genres,
    String? itemJson,
    String? nameKey,
  }) => CollectionItemRow(
    serverId: serverId ?? this.serverId,
    itemId: itemId ?? this.itemId,
    kind: kind ?? this.kind,
    name: name ?? this.name,
    artistId: artistId.present ? artistId.value : this.artistId,
    artistName: artistName.present ? artistName.value : this.artistName,
    albumId: albumId.present ? albumId.value : this.albumId,
    year: year.present ? year.value : this.year,
    playCount: playCount.present ? playCount.value : this.playCount,
    lastPlayedAt: lastPlayedAt.present ? lastPlayedAt.value : this.lastPlayedAt,
    addedAt: addedAt ?? this.addedAt,
    genres: genres ?? this.genres,
    itemJson: itemJson ?? this.itemJson,
    nameKey: nameKey ?? this.nameKey,
  );
  CollectionItemRow copyWithCompanion(CollectionItemsCompanion data) {
    return CollectionItemRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      kind: data.kind.present ? data.kind.value : this.kind,
      name: data.name.present ? data.name.value : this.name,
      artistId: data.artistId.present ? data.artistId.value : this.artistId,
      artistName: data.artistName.present
          ? data.artistName.value
          : this.artistName,
      albumId: data.albumId.present ? data.albumId.value : this.albumId,
      year: data.year.present ? data.year.value : this.year,
      playCount: data.playCount.present ? data.playCount.value : this.playCount,
      lastPlayedAt: data.lastPlayedAt.present
          ? data.lastPlayedAt.value
          : this.lastPlayedAt,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
      genres: data.genres.present ? data.genres.value : this.genres,
      itemJson: data.itemJson.present ? data.itemJson.value : this.itemJson,
      nameKey: data.nameKey.present ? data.nameKey.value : this.nameKey,
    );
  }

  @override
  String toString() {
    return (StringBuffer('CollectionItemRow(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('albumId: $albumId, ')
          ..write('year: $year, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('genres: $genres, ')
          ..write('itemJson: $itemJson, ')
          ..write('nameKey: $nameKey')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    serverId,
    itemId,
    kind,
    name,
    artistId,
    artistName,
    albumId,
    year,
    playCount,
    lastPlayedAt,
    addedAt,
    genres,
    itemJson,
    nameKey,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is CollectionItemRow &&
          other.serverId == this.serverId &&
          other.itemId == this.itemId &&
          other.kind == this.kind &&
          other.name == this.name &&
          other.artistId == this.artistId &&
          other.artistName == this.artistName &&
          other.albumId == this.albumId &&
          other.year == this.year &&
          other.playCount == this.playCount &&
          other.lastPlayedAt == this.lastPlayedAt &&
          other.addedAt == this.addedAt &&
          other.genres == this.genres &&
          other.itemJson == this.itemJson &&
          other.nameKey == this.nameKey);
}

class CollectionItemsCompanion extends UpdateCompanion<CollectionItemRow> {
  final Value<String> serverId;
  final Value<String> itemId;
  final Value<String> kind;
  final Value<String> name;
  final Value<String?> artistId;
  final Value<String?> artistName;
  final Value<String?> albumId;
  final Value<int?> year;
  final Value<int?> playCount;
  final Value<DateTime?> lastPlayedAt;
  final Value<DateTime> addedAt;
  final Value<String> genres;
  final Value<String> itemJson;
  final Value<String> nameKey;
  final Value<int> rowid;
  const CollectionItemsCompanion({
    this.serverId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.kind = const Value.absent(),
    this.name = const Value.absent(),
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.albumId = const Value.absent(),
    this.year = const Value.absent(),
    this.playCount = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.genres = const Value.absent(),
    this.itemJson = const Value.absent(),
    this.nameKey = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  CollectionItemsCompanion.insert({
    required String serverId,
    required String itemId,
    required String kind,
    required String name,
    this.artistId = const Value.absent(),
    this.artistName = const Value.absent(),
    this.albumId = const Value.absent(),
    this.year = const Value.absent(),
    this.playCount = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    required DateTime addedAt,
    this.genres = const Value.absent(),
    required String itemJson,
    this.nameKey = const Value.absent(),
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       itemId = Value(itemId),
       kind = Value(kind),
       name = Value(name),
       addedAt = Value(addedAt),
       itemJson = Value(itemJson);
  static Insertable<CollectionItemRow> custom({
    Expression<String>? serverId,
    Expression<String>? itemId,
    Expression<String>? kind,
    Expression<String>? name,
    Expression<String>? artistId,
    Expression<String>? artistName,
    Expression<String>? albumId,
    Expression<int>? year,
    Expression<int>? playCount,
    Expression<DateTime>? lastPlayedAt,
    Expression<DateTime>? addedAt,
    Expression<String>? genres,
    Expression<String>? itemJson,
    Expression<String>? nameKey,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (itemId != null) 'item_id': itemId,
      if (kind != null) 'kind': kind,
      if (name != null) 'name': name,
      if (artistId != null) 'artist_id': artistId,
      if (artistName != null) 'artist_name': artistName,
      if (albumId != null) 'album_id': albumId,
      if (year != null) 'year': year,
      if (playCount != null) 'play_count': playCount,
      if (lastPlayedAt != null) 'last_played_at': lastPlayedAt,
      if (addedAt != null) 'added_at': addedAt,
      if (genres != null) 'genres': genres,
      if (itemJson != null) 'item_json': itemJson,
      if (nameKey != null) 'name_key': nameKey,
      if (rowid != null) 'rowid': rowid,
    });
  }

  CollectionItemsCompanion copyWith({
    Value<String>? serverId,
    Value<String>? itemId,
    Value<String>? kind,
    Value<String>? name,
    Value<String?>? artistId,
    Value<String?>? artistName,
    Value<String?>? albumId,
    Value<int?>? year,
    Value<int?>? playCount,
    Value<DateTime?>? lastPlayedAt,
    Value<DateTime>? addedAt,
    Value<String>? genres,
    Value<String>? itemJson,
    Value<String>? nameKey,
    Value<int>? rowid,
  }) {
    return CollectionItemsCompanion(
      serverId: serverId ?? this.serverId,
      itemId: itemId ?? this.itemId,
      kind: kind ?? this.kind,
      name: name ?? this.name,
      artistId: artistId ?? this.artistId,
      artistName: artistName ?? this.artistName,
      albumId: albumId ?? this.albumId,
      year: year ?? this.year,
      playCount: playCount ?? this.playCount,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      addedAt: addedAt ?? this.addedAt,
      genres: genres ?? this.genres,
      itemJson: itemJson ?? this.itemJson,
      nameKey: nameKey ?? this.nameKey,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (name.present) {
      map['name'] = Variable<String>(name.value);
    }
    if (artistId.present) {
      map['artist_id'] = Variable<String>(artistId.value);
    }
    if (artistName.present) {
      map['artist_name'] = Variable<String>(artistName.value);
    }
    if (albumId.present) {
      map['album_id'] = Variable<String>(albumId.value);
    }
    if (year.present) {
      map['year'] = Variable<int>(year.value);
    }
    if (playCount.present) {
      map['play_count'] = Variable<int>(playCount.value);
    }
    if (lastPlayedAt.present) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (genres.present) {
      map['genres'] = Variable<String>(genres.value);
    }
    if (itemJson.present) {
      map['item_json'] = Variable<String>(itemJson.value);
    }
    if (nameKey.present) {
      map['name_key'] = Variable<String>(nameKey.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('CollectionItemsCompanion(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('name: $name, ')
          ..write('artistId: $artistId, ')
          ..write('artistName: $artistName, ')
          ..write('albumId: $albumId, ')
          ..write('year: $year, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('genres: $genres, ')
          ..write('itemJson: $itemJson, ')
          ..write('nameKey: $nameKey, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $QueuedDownloadsTable extends QueuedDownloads
    with TableInfo<$QueuedDownloadsTable, QueuedDownloadRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $QueuedDownloadsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _batchIdMeta = const VerificationMeta(
    'batchId',
  );
  @override
  late final GeneratedColumn<String> batchId = GeneratedColumn<String>(
    'batch_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackJsonMeta = const VerificationMeta(
    'trackJson',
  );
  @override
  late final GeneratedColumn<String> trackJson = GeneratedColumn<String>(
    'track_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _batchNameMeta = const VerificationMeta(
    'batchName',
  );
  @override
  late final GeneratedColumn<String> batchName = GeneratedColumn<String>(
    'batch_name',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _collectionJsonMeta = const VerificationMeta(
    'collectionJson',
  );
  @override
  late final GeneratedColumn<String> collectionJson = GeneratedColumn<String>(
    'collection_json',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _onMobileMeta = const VerificationMeta(
    'onMobile',
  );
  @override
  late final GeneratedColumn<bool> onMobile = GeneratedColumn<bool>(
    'on_mobile',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("on_mobile" IN (0, 1))',
    ),
    defaultValue: const Constant(false),
  );
  static const VerificationMeta _queuedAtMeta = const VerificationMeta(
    'queuedAt',
  );
  @override
  late final GeneratedColumn<DateTime> queuedAt = GeneratedColumn<DateTime>(
    'queued_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    batchId,
    trackId,
    position,
    trackJson,
    batchName,
    collectionJson,
    onMobile,
    queuedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'queued_downloads';
  @override
  VerificationContext validateIntegrity(
    Insertable<QueuedDownloadRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('batch_id')) {
      context.handle(
        _batchIdMeta,
        batchId.isAcceptableOrUnknown(data['batch_id']!, _batchIdMeta),
      );
    } else if (isInserting) {
      context.missing(_batchIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('track_json')) {
      context.handle(
        _trackJsonMeta,
        trackJson.isAcceptableOrUnknown(data['track_json']!, _trackJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_trackJsonMeta);
    }
    if (data.containsKey('batch_name')) {
      context.handle(
        _batchNameMeta,
        batchName.isAcceptableOrUnknown(data['batch_name']!, _batchNameMeta),
      );
    }
    if (data.containsKey('collection_json')) {
      context.handle(
        _collectionJsonMeta,
        collectionJson.isAcceptableOrUnknown(
          data['collection_json']!,
          _collectionJsonMeta,
        ),
      );
    }
    if (data.containsKey('on_mobile')) {
      context.handle(
        _onMobileMeta,
        onMobile.isAcceptableOrUnknown(data['on_mobile']!, _onMobileMeta),
      );
    }
    if (data.containsKey('queued_at')) {
      context.handle(
        _queuedAtMeta,
        queuedAt.isAcceptableOrUnknown(data['queued_at']!, _queuedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_queuedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, batchId, trackId};
  @override
  QueuedDownloadRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return QueuedDownloadRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      batchId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      trackJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_json'],
      )!,
      batchName: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}batch_name'],
      ),
      collectionJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}collection_json'],
      ),
      onMobile: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}on_mobile'],
      )!,
      queuedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}queued_at'],
      )!,
    );
  }

  @override
  $QueuedDownloadsTable createAlias(String alias) {
    return $QueuedDownloadsTable(attachedDatabase, alias);
  }
}

class QueuedDownloadRow extends DataClass
    implements Insertable<QueuedDownloadRow> {
  final String serverId;

  /// The collection's id, or `DownloadQueueStore.looseBatch` for songs asked
  /// for one by one.
  final String batchId;
  final String trackId;
  final int position;
  final String trackJson;
  final String? batchName;

  /// The collection's own JSON, on its first row alone.
  final String? collectionJson;

  /// Asked for on mobile data, so it may go on there.
  final bool onMobile;
  final DateTime queuedAt;
  const QueuedDownloadRow({
    required this.serverId,
    required this.batchId,
    required this.trackId,
    required this.position,
    required this.trackJson,
    this.batchName,
    this.collectionJson,
    required this.onMobile,
    required this.queuedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['batch_id'] = Variable<String>(batchId);
    map['track_id'] = Variable<String>(trackId);
    map['position'] = Variable<int>(position);
    map['track_json'] = Variable<String>(trackJson);
    if (!nullToAbsent || batchName != null) {
      map['batch_name'] = Variable<String>(batchName);
    }
    if (!nullToAbsent || collectionJson != null) {
      map['collection_json'] = Variable<String>(collectionJson);
    }
    map['on_mobile'] = Variable<bool>(onMobile);
    map['queued_at'] = Variable<DateTime>(queuedAt);
    return map;
  }

  QueuedDownloadsCompanion toCompanion(bool nullToAbsent) {
    return QueuedDownloadsCompanion(
      serverId: Value(serverId),
      batchId: Value(batchId),
      trackId: Value(trackId),
      position: Value(position),
      trackJson: Value(trackJson),
      batchName: batchName == null && nullToAbsent
          ? const Value.absent()
          : Value(batchName),
      collectionJson: collectionJson == null && nullToAbsent
          ? const Value.absent()
          : Value(collectionJson),
      onMobile: Value(onMobile),
      queuedAt: Value(queuedAt),
    );
  }

  factory QueuedDownloadRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return QueuedDownloadRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      batchId: serializer.fromJson<String>(json['batchId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      position: serializer.fromJson<int>(json['position']),
      trackJson: serializer.fromJson<String>(json['trackJson']),
      batchName: serializer.fromJson<String?>(json['batchName']),
      collectionJson: serializer.fromJson<String?>(json['collectionJson']),
      onMobile: serializer.fromJson<bool>(json['onMobile']),
      queuedAt: serializer.fromJson<DateTime>(json['queuedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'batchId': serializer.toJson<String>(batchId),
      'trackId': serializer.toJson<String>(trackId),
      'position': serializer.toJson<int>(position),
      'trackJson': serializer.toJson<String>(trackJson),
      'batchName': serializer.toJson<String?>(batchName),
      'collectionJson': serializer.toJson<String?>(collectionJson),
      'onMobile': serializer.toJson<bool>(onMobile),
      'queuedAt': serializer.toJson<DateTime>(queuedAt),
    };
  }

  QueuedDownloadRow copyWith({
    String? serverId,
    String? batchId,
    String? trackId,
    int? position,
    String? trackJson,
    Value<String?> batchName = const Value.absent(),
    Value<String?> collectionJson = const Value.absent(),
    bool? onMobile,
    DateTime? queuedAt,
  }) => QueuedDownloadRow(
    serverId: serverId ?? this.serverId,
    batchId: batchId ?? this.batchId,
    trackId: trackId ?? this.trackId,
    position: position ?? this.position,
    trackJson: trackJson ?? this.trackJson,
    batchName: batchName.present ? batchName.value : this.batchName,
    collectionJson: collectionJson.present
        ? collectionJson.value
        : this.collectionJson,
    onMobile: onMobile ?? this.onMobile,
    queuedAt: queuedAt ?? this.queuedAt,
  );
  QueuedDownloadRow copyWithCompanion(QueuedDownloadsCompanion data) {
    return QueuedDownloadRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      batchId: data.batchId.present ? data.batchId.value : this.batchId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      position: data.position.present ? data.position.value : this.position,
      trackJson: data.trackJson.present ? data.trackJson.value : this.trackJson,
      batchName: data.batchName.present ? data.batchName.value : this.batchName,
      collectionJson: data.collectionJson.present
          ? data.collectionJson.value
          : this.collectionJson,
      onMobile: data.onMobile.present ? data.onMobile.value : this.onMobile,
      queuedAt: data.queuedAt.present ? data.queuedAt.value : this.queuedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('QueuedDownloadRow(')
          ..write('serverId: $serverId, ')
          ..write('batchId: $batchId, ')
          ..write('trackId: $trackId, ')
          ..write('position: $position, ')
          ..write('trackJson: $trackJson, ')
          ..write('batchName: $batchName, ')
          ..write('collectionJson: $collectionJson, ')
          ..write('onMobile: $onMobile, ')
          ..write('queuedAt: $queuedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    serverId,
    batchId,
    trackId,
    position,
    trackJson,
    batchName,
    collectionJson,
    onMobile,
    queuedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is QueuedDownloadRow &&
          other.serverId == this.serverId &&
          other.batchId == this.batchId &&
          other.trackId == this.trackId &&
          other.position == this.position &&
          other.trackJson == this.trackJson &&
          other.batchName == this.batchName &&
          other.collectionJson == this.collectionJson &&
          other.onMobile == this.onMobile &&
          other.queuedAt == this.queuedAt);
}

class QueuedDownloadsCompanion extends UpdateCompanion<QueuedDownloadRow> {
  final Value<String> serverId;
  final Value<String> batchId;
  final Value<String> trackId;
  final Value<int> position;
  final Value<String> trackJson;
  final Value<String?> batchName;
  final Value<String?> collectionJson;
  final Value<bool> onMobile;
  final Value<DateTime> queuedAt;
  final Value<int> rowid;
  const QueuedDownloadsCompanion({
    this.serverId = const Value.absent(),
    this.batchId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.position = const Value.absent(),
    this.trackJson = const Value.absent(),
    this.batchName = const Value.absent(),
    this.collectionJson = const Value.absent(),
    this.onMobile = const Value.absent(),
    this.queuedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  QueuedDownloadsCompanion.insert({
    required String serverId,
    required String batchId,
    required String trackId,
    required int position,
    required String trackJson,
    this.batchName = const Value.absent(),
    this.collectionJson = const Value.absent(),
    this.onMobile = const Value.absent(),
    required DateTime queuedAt,
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       batchId = Value(batchId),
       trackId = Value(trackId),
       position = Value(position),
       trackJson = Value(trackJson),
       queuedAt = Value(queuedAt);
  static Insertable<QueuedDownloadRow> custom({
    Expression<String>? serverId,
    Expression<String>? batchId,
    Expression<String>? trackId,
    Expression<int>? position,
    Expression<String>? trackJson,
    Expression<String>? batchName,
    Expression<String>? collectionJson,
    Expression<bool>? onMobile,
    Expression<DateTime>? queuedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (batchId != null) 'batch_id': batchId,
      if (trackId != null) 'track_id': trackId,
      if (position != null) 'position': position,
      if (trackJson != null) 'track_json': trackJson,
      if (batchName != null) 'batch_name': batchName,
      if (collectionJson != null) 'collection_json': collectionJson,
      if (onMobile != null) 'on_mobile': onMobile,
      if (queuedAt != null) 'queued_at': queuedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  QueuedDownloadsCompanion copyWith({
    Value<String>? serverId,
    Value<String>? batchId,
    Value<String>? trackId,
    Value<int>? position,
    Value<String>? trackJson,
    Value<String?>? batchName,
    Value<String?>? collectionJson,
    Value<bool>? onMobile,
    Value<DateTime>? queuedAt,
    Value<int>? rowid,
  }) {
    return QueuedDownloadsCompanion(
      serverId: serverId ?? this.serverId,
      batchId: batchId ?? this.batchId,
      trackId: trackId ?? this.trackId,
      position: position ?? this.position,
      trackJson: trackJson ?? this.trackJson,
      batchName: batchName ?? this.batchName,
      collectionJson: collectionJson ?? this.collectionJson,
      onMobile: onMobile ?? this.onMobile,
      queuedAt: queuedAt ?? this.queuedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (batchId.present) {
      map['batch_id'] = Variable<String>(batchId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (trackJson.present) {
      map['track_json'] = Variable<String>(trackJson.value);
    }
    if (batchName.present) {
      map['batch_name'] = Variable<String>(batchName.value);
    }
    if (collectionJson.present) {
      map['collection_json'] = Variable<String>(collectionJson.value);
    }
    if (onMobile.present) {
      map['on_mobile'] = Variable<bool>(onMobile.value);
    }
    if (queuedAt.present) {
      map['queued_at'] = Variable<DateTime>(queuedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('QueuedDownloadsCompanion(')
          ..write('serverId: $serverId, ')
          ..write('batchId: $batchId, ')
          ..write('trackId: $trackId, ')
          ..write('position: $position, ')
          ..write('trackJson: $trackJson, ')
          ..write('batchName: $batchName, ')
          ..write('collectionJson: $collectionJson, ')
          ..write('onMobile: $onMobile, ')
          ..write('queuedAt: $queuedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $UnsentPlaysTable extends UnsentPlays
    with TableInfo<$UnsentPlaysTable, UnsentPlayRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UnsentPlaysTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<int> id = GeneratedColumn<int>(
    'id',
    aliasedName,
    false,
    hasAutoIncrement: true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'PRIMARY KEY AUTOINCREMENT',
    ),
  );
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _startedAtMeta = const VerificationMeta(
    'startedAt',
  );
  @override
  late final GeneratedColumn<DateTime> startedAt = GeneratedColumn<DateTime>(
    'started_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _playedMsMeta = const VerificationMeta(
    'playedMs',
  );
  @override
  late final GeneratedColumn<int> playedMs = GeneratedColumn<int>(
    'played_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  @override
  List<GeneratedColumn> get $columns => [
    id,
    serverId,
    trackId,
    startedAt,
    playedMs,
    durationMs,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'unsent_plays';
  @override
  VerificationContext validateIntegrity(
    Insertable<UnsentPlayRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    }
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('started_at')) {
      context.handle(
        _startedAtMeta,
        startedAt.isAcceptableOrUnknown(data['started_at']!, _startedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_startedAtMeta);
    }
    if (data.containsKey('played_ms')) {
      context.handle(
        _playedMsMeta,
        playedMs.isAcceptableOrUnknown(data['played_ms']!, _playedMsMeta),
      );
    } else if (isInserting) {
      context.missing(_playedMsMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {id};
  @override
  UnsentPlayRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UnsentPlayRow(
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}id'],
      )!,
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      startedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}started_at'],
      )!,
      playedMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}played_ms'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
    );
  }

  @override
  $UnsentPlaysTable createAlias(String alias) {
    return $UnsentPlaysTable(attachedDatabase, alias);
  }
}

class UnsentPlayRow extends DataClass implements Insertable<UnsentPlayRow> {
  final int id;
  final String serverId;
  final String trackId;
  final DateTime startedAt;
  final int playedMs;
  final int? durationMs;
  const UnsentPlayRow({
    required this.id,
    required this.serverId,
    required this.trackId,
    required this.startedAt,
    required this.playedMs,
    this.durationMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['id'] = Variable<int>(id);
    map['server_id'] = Variable<String>(serverId);
    map['track_id'] = Variable<String>(trackId);
    map['started_at'] = Variable<DateTime>(startedAt);
    map['played_ms'] = Variable<int>(playedMs);
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    return map;
  }

  UnsentPlaysCompanion toCompanion(bool nullToAbsent) {
    return UnsentPlaysCompanion(
      id: Value(id),
      serverId: Value(serverId),
      trackId: Value(trackId),
      startedAt: Value(startedAt),
      playedMs: Value(playedMs),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
    );
  }

  factory UnsentPlayRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UnsentPlayRow(
      id: serializer.fromJson<int>(json['id']),
      serverId: serializer.fromJson<String>(json['serverId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      startedAt: serializer.fromJson<DateTime>(json['startedAt']),
      playedMs: serializer.fromJson<int>(json['playedMs']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'id': serializer.toJson<int>(id),
      'serverId': serializer.toJson<String>(serverId),
      'trackId': serializer.toJson<String>(trackId),
      'startedAt': serializer.toJson<DateTime>(startedAt),
      'playedMs': serializer.toJson<int>(playedMs),
      'durationMs': serializer.toJson<int?>(durationMs),
    };
  }

  UnsentPlayRow copyWith({
    int? id,
    String? serverId,
    String? trackId,
    DateTime? startedAt,
    int? playedMs,
    Value<int?> durationMs = const Value.absent(),
  }) => UnsentPlayRow(
    id: id ?? this.id,
    serverId: serverId ?? this.serverId,
    trackId: trackId ?? this.trackId,
    startedAt: startedAt ?? this.startedAt,
    playedMs: playedMs ?? this.playedMs,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
  );
  UnsentPlayRow copyWithCompanion(UnsentPlaysCompanion data) {
    return UnsentPlayRow(
      id: data.id.present ? data.id.value : this.id,
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      startedAt: data.startedAt.present ? data.startedAt.value : this.startedAt,
      playedMs: data.playedMs.present ? data.playedMs.value : this.playedMs,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UnsentPlayRow(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('startedAt: $startedAt, ')
          ..write('playedMs: $playedMs, ')
          ..write('durationMs: $durationMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(id, serverId, trackId, startedAt, playedMs, durationMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UnsentPlayRow &&
          other.id == this.id &&
          other.serverId == this.serverId &&
          other.trackId == this.trackId &&
          other.startedAt == this.startedAt &&
          other.playedMs == this.playedMs &&
          other.durationMs == this.durationMs);
}

class UnsentPlaysCompanion extends UpdateCompanion<UnsentPlayRow> {
  final Value<int> id;
  final Value<String> serverId;
  final Value<String> trackId;
  final Value<DateTime> startedAt;
  final Value<int> playedMs;
  final Value<int?> durationMs;
  const UnsentPlaysCompanion({
    this.id = const Value.absent(),
    this.serverId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.startedAt = const Value.absent(),
    this.playedMs = const Value.absent(),
    this.durationMs = const Value.absent(),
  });
  UnsentPlaysCompanion.insert({
    this.id = const Value.absent(),
    required String serverId,
    required String trackId,
    required DateTime startedAt,
    required int playedMs,
    this.durationMs = const Value.absent(),
  }) : serverId = Value(serverId),
       trackId = Value(trackId),
       startedAt = Value(startedAt),
       playedMs = Value(playedMs);
  static Insertable<UnsentPlayRow> custom({
    Expression<int>? id,
    Expression<String>? serverId,
    Expression<String>? trackId,
    Expression<DateTime>? startedAt,
    Expression<int>? playedMs,
    Expression<int>? durationMs,
  }) {
    return RawValuesInsertable({
      if (id != null) 'id': id,
      if (serverId != null) 'server_id': serverId,
      if (trackId != null) 'track_id': trackId,
      if (startedAt != null) 'started_at': startedAt,
      if (playedMs != null) 'played_ms': playedMs,
      if (durationMs != null) 'duration_ms': durationMs,
    });
  }

  UnsentPlaysCompanion copyWith({
    Value<int>? id,
    Value<String>? serverId,
    Value<String>? trackId,
    Value<DateTime>? startedAt,
    Value<int>? playedMs,
    Value<int?>? durationMs,
  }) {
    return UnsentPlaysCompanion(
      id: id ?? this.id,
      serverId: serverId ?? this.serverId,
      trackId: trackId ?? this.trackId,
      startedAt: startedAt ?? this.startedAt,
      playedMs: playedMs ?? this.playedMs,
      durationMs: durationMs ?? this.durationMs,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (id.present) {
      map['id'] = Variable<int>(id.value);
    }
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (startedAt.present) {
      map['started_at'] = Variable<DateTime>(startedAt.value);
    }
    if (playedMs.present) {
      map['played_ms'] = Variable<int>(playedMs.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UnsentPlaysCompanion(')
          ..write('id: $id, ')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('startedAt: $startedAt, ')
          ..write('playedMs: $playedMs, ')
          ..write('durationMs: $durationMs')
          ..write(')'))
        .toString();
  }
}

class $UnsentHeartsTable extends UnsentHearts
    with TableInfo<$UnsentHeartsTable, UnsentHeartRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $UnsentHeartsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _favouriteMeta = const VerificationMeta(
    'favourite',
  );
  @override
  late final GeneratedColumn<bool> favourite = GeneratedColumn<bool>(
    'favourite',
    aliasedName,
    false,
    type: DriftSqlType.bool,
    requiredDuringInsert: true,
    defaultConstraints: GeneratedColumn.constraintIsAlways(
      'CHECK ("favourite" IN (0, 1))',
    ),
  );
  static const VerificationMeta _itemJsonMeta = const VerificationMeta(
    'itemJson',
  );
  @override
  late final GeneratedColumn<String> itemJson = GeneratedColumn<String>(
    'item_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _changedAtMeta = const VerificationMeta(
    'changedAt',
  );
  @override
  late final GeneratedColumn<DateTime> changedAt = GeneratedColumn<DateTime>(
    'changed_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    itemId,
    favourite,
    itemJson,
    changedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'unsent_hearts';
  @override
  VerificationContext validateIntegrity(
    Insertable<UnsentHeartRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('favourite')) {
      context.handle(
        _favouriteMeta,
        favourite.isAcceptableOrUnknown(data['favourite']!, _favouriteMeta),
      );
    } else if (isInserting) {
      context.missing(_favouriteMeta);
    }
    if (data.containsKey('item_json')) {
      context.handle(
        _itemJsonMeta,
        itemJson.isAcceptableOrUnknown(data['item_json']!, _itemJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_itemJsonMeta);
    }
    if (data.containsKey('changed_at')) {
      context.handle(
        _changedAtMeta,
        changedAt.isAcceptableOrUnknown(data['changed_at']!, _changedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_changedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, itemId};
  @override
  UnsentHeartRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return UnsentHeartRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      favourite: attachedDatabase.typeMapping.read(
        DriftSqlType.bool,
        data['${effectivePrefix}favourite'],
      )!,
      itemJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_json'],
      )!,
      changedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}changed_at'],
      )!,
    );
  }

  @override
  $UnsentHeartsTable createAlias(String alias) {
    return $UnsentHeartsTable(attachedDatabase, alias);
  }
}

class UnsentHeartRow extends DataClass implements Insertable<UnsentHeartRow> {
  final String serverId;
  final String itemId;
  final bool favourite;
  final String itemJson;
  final DateTime changedAt;
  const UnsentHeartRow({
    required this.serverId,
    required this.itemId,
    required this.favourite,
    required this.itemJson,
    required this.changedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['item_id'] = Variable<String>(itemId);
    map['favourite'] = Variable<bool>(favourite);
    map['item_json'] = Variable<String>(itemJson);
    map['changed_at'] = Variable<DateTime>(changedAt);
    return map;
  }

  UnsentHeartsCompanion toCompanion(bool nullToAbsent) {
    return UnsentHeartsCompanion(
      serverId: Value(serverId),
      itemId: Value(itemId),
      favourite: Value(favourite),
      itemJson: Value(itemJson),
      changedAt: Value(changedAt),
    );
  }

  factory UnsentHeartRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return UnsentHeartRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      itemId: serializer.fromJson<String>(json['itemId']),
      favourite: serializer.fromJson<bool>(json['favourite']),
      itemJson: serializer.fromJson<String>(json['itemJson']),
      changedAt: serializer.fromJson<DateTime>(json['changedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'itemId': serializer.toJson<String>(itemId),
      'favourite': serializer.toJson<bool>(favourite),
      'itemJson': serializer.toJson<String>(itemJson),
      'changedAt': serializer.toJson<DateTime>(changedAt),
    };
  }

  UnsentHeartRow copyWith({
    String? serverId,
    String? itemId,
    bool? favourite,
    String? itemJson,
    DateTime? changedAt,
  }) => UnsentHeartRow(
    serverId: serverId ?? this.serverId,
    itemId: itemId ?? this.itemId,
    favourite: favourite ?? this.favourite,
    itemJson: itemJson ?? this.itemJson,
    changedAt: changedAt ?? this.changedAt,
  );
  UnsentHeartRow copyWithCompanion(UnsentHeartsCompanion data) {
    return UnsentHeartRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      favourite: data.favourite.present ? data.favourite.value : this.favourite,
      itemJson: data.itemJson.present ? data.itemJson.value : this.itemJson,
      changedAt: data.changedAt.present ? data.changedAt.value : this.changedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('UnsentHeartRow(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('favourite: $favourite, ')
          ..write('itemJson: $itemJson, ')
          ..write('changedAt: $changedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode =>
      Object.hash(serverId, itemId, favourite, itemJson, changedAt);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is UnsentHeartRow &&
          other.serverId == this.serverId &&
          other.itemId == this.itemId &&
          other.favourite == this.favourite &&
          other.itemJson == this.itemJson &&
          other.changedAt == this.changedAt);
}

class UnsentHeartsCompanion extends UpdateCompanion<UnsentHeartRow> {
  final Value<String> serverId;
  final Value<String> itemId;
  final Value<bool> favourite;
  final Value<String> itemJson;
  final Value<DateTime> changedAt;
  final Value<int> rowid;
  const UnsentHeartsCompanion({
    this.serverId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.favourite = const Value.absent(),
    this.itemJson = const Value.absent(),
    this.changedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  UnsentHeartsCompanion.insert({
    required String serverId,
    required String itemId,
    required bool favourite,
    required String itemJson,
    required DateTime changedAt,
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       itemId = Value(itemId),
       favourite = Value(favourite),
       itemJson = Value(itemJson),
       changedAt = Value(changedAt);
  static Insertable<UnsentHeartRow> custom({
    Expression<String>? serverId,
    Expression<String>? itemId,
    Expression<bool>? favourite,
    Expression<String>? itemJson,
    Expression<DateTime>? changedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (itemId != null) 'item_id': itemId,
      if (favourite != null) 'favourite': favourite,
      if (itemJson != null) 'item_json': itemJson,
      if (changedAt != null) 'changed_at': changedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  UnsentHeartsCompanion copyWith({
    Value<String>? serverId,
    Value<String>? itemId,
    Value<bool>? favourite,
    Value<String>? itemJson,
    Value<DateTime>? changedAt,
    Value<int>? rowid,
  }) {
    return UnsentHeartsCompanion(
      serverId: serverId ?? this.serverId,
      itemId: itemId ?? this.itemId,
      favourite: favourite ?? this.favourite,
      itemJson: itemJson ?? this.itemJson,
      changedAt: changedAt ?? this.changedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (favourite.present) {
      map['favourite'] = Variable<bool>(favourite.value);
    }
    if (itemJson.present) {
      map['item_json'] = Variable<String>(itemJson.value);
    }
    if (changedAt.present) {
      map['changed_at'] = Variable<DateTime>(changedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('UnsentHeartsCompanion(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('favourite: $favourite, ')
          ..write('itemJson: $itemJson, ')
          ..write('changedAt: $changedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $MovedItemsTable extends MovedItems
    with TableInfo<$MovedItemsTable, MovedItemRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $MovedItemsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _oldIdMeta = const VerificationMeta('oldId');
  @override
  late final GeneratedColumn<String> oldId = GeneratedColumn<String>(
    'old_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _newIdMeta = const VerificationMeta('newId');
  @override
  late final GeneratedColumn<String> newId = GeneratedColumn<String>(
    'new_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _tracksMeta = const VerificationMeta('tracks');
  @override
  late final GeneratedColumn<int> tracks = GeneratedColumn<int>(
    'tracks',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [serverId, oldId, newId, kind, tracks];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'moved_items';
  @override
  VerificationContext validateIntegrity(
    Insertable<MovedItemRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('old_id')) {
      context.handle(
        _oldIdMeta,
        oldId.isAcceptableOrUnknown(data['old_id']!, _oldIdMeta),
      );
    } else if (isInserting) {
      context.missing(_oldIdMeta);
    }
    if (data.containsKey('new_id')) {
      context.handle(
        _newIdMeta,
        newId.isAcceptableOrUnknown(data['new_id']!, _newIdMeta),
      );
    } else if (isInserting) {
      context.missing(_newIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('tracks')) {
      context.handle(
        _tracksMeta,
        tracks.isAcceptableOrUnknown(data['tracks']!, _tracksMeta),
      );
    } else if (isInserting) {
      context.missing(_tracksMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, oldId, newId};
  @override
  MovedItemRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return MovedItemRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      oldId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}old_id'],
      )!,
      newId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}new_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      tracks: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}tracks'],
      )!,
    );
  }

  @override
  $MovedItemsTable createAlias(String alias) {
    return $MovedItemsTable(attachedDatabase, alias);
  }
}

class MovedItemRow extends DataClass implements Insertable<MovedItemRow> {
  final String serverId;
  final String oldId;
  final String newId;

  /// 'artist' or 'album', as in [LocalFavorites].
  final String kind;

  /// How many tracks went that way.
  final int tracks;
  const MovedItemRow({
    required this.serverId,
    required this.oldId,
    required this.newId,
    required this.kind,
    required this.tracks,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['old_id'] = Variable<String>(oldId);
    map['new_id'] = Variable<String>(newId);
    map['kind'] = Variable<String>(kind);
    map['tracks'] = Variable<int>(tracks);
    return map;
  }

  MovedItemsCompanion toCompanion(bool nullToAbsent) {
    return MovedItemsCompanion(
      serverId: Value(serverId),
      oldId: Value(oldId),
      newId: Value(newId),
      kind: Value(kind),
      tracks: Value(tracks),
    );
  }

  factory MovedItemRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return MovedItemRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      oldId: serializer.fromJson<String>(json['oldId']),
      newId: serializer.fromJson<String>(json['newId']),
      kind: serializer.fromJson<String>(json['kind']),
      tracks: serializer.fromJson<int>(json['tracks']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'oldId': serializer.toJson<String>(oldId),
      'newId': serializer.toJson<String>(newId),
      'kind': serializer.toJson<String>(kind),
      'tracks': serializer.toJson<int>(tracks),
    };
  }

  MovedItemRow copyWith({
    String? serverId,
    String? oldId,
    String? newId,
    String? kind,
    int? tracks,
  }) => MovedItemRow(
    serverId: serverId ?? this.serverId,
    oldId: oldId ?? this.oldId,
    newId: newId ?? this.newId,
    kind: kind ?? this.kind,
    tracks: tracks ?? this.tracks,
  );
  MovedItemRow copyWithCompanion(MovedItemsCompanion data) {
    return MovedItemRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      oldId: data.oldId.present ? data.oldId.value : this.oldId,
      newId: data.newId.present ? data.newId.value : this.newId,
      kind: data.kind.present ? data.kind.value : this.kind,
      tracks: data.tracks.present ? data.tracks.value : this.tracks,
    );
  }

  @override
  String toString() {
    return (StringBuffer('MovedItemRow(')
          ..write('serverId: $serverId, ')
          ..write('oldId: $oldId, ')
          ..write('newId: $newId, ')
          ..write('kind: $kind, ')
          ..write('tracks: $tracks')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(serverId, oldId, newId, kind, tracks);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is MovedItemRow &&
          other.serverId == this.serverId &&
          other.oldId == this.oldId &&
          other.newId == this.newId &&
          other.kind == this.kind &&
          other.tracks == this.tracks);
}

class MovedItemsCompanion extends UpdateCompanion<MovedItemRow> {
  final Value<String> serverId;
  final Value<String> oldId;
  final Value<String> newId;
  final Value<String> kind;
  final Value<int> tracks;
  final Value<int> rowid;
  const MovedItemsCompanion({
    this.serverId = const Value.absent(),
    this.oldId = const Value.absent(),
    this.newId = const Value.absent(),
    this.kind = const Value.absent(),
    this.tracks = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  MovedItemsCompanion.insert({
    required String serverId,
    required String oldId,
    required String newId,
    required String kind,
    required int tracks,
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       oldId = Value(oldId),
       newId = Value(newId),
       kind = Value(kind),
       tracks = Value(tracks);
  static Insertable<MovedItemRow> custom({
    Expression<String>? serverId,
    Expression<String>? oldId,
    Expression<String>? newId,
    Expression<String>? kind,
    Expression<int>? tracks,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (oldId != null) 'old_id': oldId,
      if (newId != null) 'new_id': newId,
      if (kind != null) 'kind': kind,
      if (tracks != null) 'tracks': tracks,
      if (rowid != null) 'rowid': rowid,
    });
  }

  MovedItemsCompanion copyWith({
    Value<String>? serverId,
    Value<String>? oldId,
    Value<String>? newId,
    Value<String>? kind,
    Value<int>? tracks,
    Value<int>? rowid,
  }) {
    return MovedItemsCompanion(
      serverId: serverId ?? this.serverId,
      oldId: oldId ?? this.oldId,
      newId: newId ?? this.newId,
      kind: kind ?? this.kind,
      tracks: tracks ?? this.tracks,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (oldId.present) {
      map['old_id'] = Variable<String>(oldId.value);
    }
    if (newId.present) {
      map['new_id'] = Variable<String>(newId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (tracks.present) {
      map['tracks'] = Variable<int>(tracks.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('MovedItemsCompanion(')
          ..write('serverId: $serverId, ')
          ..write('oldId: $oldId, ')
          ..write('newId: $newId, ')
          ..write('kind: $kind, ')
          ..write('tracks: $tracks, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RemovedTracksTable extends RemovedTracks
    with TableInfo<$RemovedTracksTable, RemovedTrackRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RemovedTracksTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _idMeta = const VerificationMeta('id');
  @override
  late final GeneratedColumn<String> id = GeneratedColumn<String>(
    'id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _filePathMeta = const VerificationMeta(
    'filePath',
  );
  @override
  late final GeneratedColumn<String> filePath = GeneratedColumn<String>(
    'file_path',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _titleMeta = const VerificationMeta('title');
  @override
  late final GeneratedColumn<String> title = GeneratedColumn<String>(
    'title',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _durationMsMeta = const VerificationMeta(
    'durationMs',
  );
  @override
  late final GeneratedColumn<int> durationMs = GeneratedColumn<int>(
    'duration_ms',
    aliasedName,
    true,
    type: DriftSqlType.int,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _fingerprintMeta = const VerificationMeta(
    'fingerprint',
  );
  @override
  late final GeneratedColumn<String> fingerprint = GeneratedColumn<String>(
    'fingerprint',
    aliasedName,
    true,
    type: DriftSqlType.string,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _playCountMeta = const VerificationMeta(
    'playCount',
  );
  @override
  late final GeneratedColumn<int> playCount = GeneratedColumn<int>(
    'play_count',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _lastPlayedAtMeta = const VerificationMeta(
    'lastPlayedAt',
  );
  @override
  late final GeneratedColumn<DateTime> lastPlayedAt = GeneratedColumn<DateTime>(
    'last_played_at',
    aliasedName,
    true,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: false,
  );
  static const VerificationMeta _addedAtMeta = const VerificationMeta(
    'addedAt',
  );
  @override
  late final GeneratedColumn<DateTime> addedAt = GeneratedColumn<DateTime>(
    'added_at',
    aliasedName,
    false,
    type: DriftSqlType.dateTime,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    id,
    filePath,
    title,
    durationMs,
    fingerprint,
    playCount,
    lastPlayedAt,
    addedAt,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'removed_tracks';
  @override
  VerificationContext validateIntegrity(
    Insertable<RemovedTrackRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('id')) {
      context.handle(_idMeta, id.isAcceptableOrUnknown(data['id']!, _idMeta));
    } else if (isInserting) {
      context.missing(_idMeta);
    }
    if (data.containsKey('file_path')) {
      context.handle(
        _filePathMeta,
        filePath.isAcceptableOrUnknown(data['file_path']!, _filePathMeta),
      );
    } else if (isInserting) {
      context.missing(_filePathMeta);
    }
    if (data.containsKey('title')) {
      context.handle(
        _titleMeta,
        title.isAcceptableOrUnknown(data['title']!, _titleMeta),
      );
    } else if (isInserting) {
      context.missing(_titleMeta);
    }
    if (data.containsKey('duration_ms')) {
      context.handle(
        _durationMsMeta,
        durationMs.isAcceptableOrUnknown(data['duration_ms']!, _durationMsMeta),
      );
    }
    if (data.containsKey('fingerprint')) {
      context.handle(
        _fingerprintMeta,
        fingerprint.isAcceptableOrUnknown(
          data['fingerprint']!,
          _fingerprintMeta,
        ),
      );
    }
    if (data.containsKey('play_count')) {
      context.handle(
        _playCountMeta,
        playCount.isAcceptableOrUnknown(data['play_count']!, _playCountMeta),
      );
    } else if (isInserting) {
      context.missing(_playCountMeta);
    }
    if (data.containsKey('last_played_at')) {
      context.handle(
        _lastPlayedAtMeta,
        lastPlayedAt.isAcceptableOrUnknown(
          data['last_played_at']!,
          _lastPlayedAtMeta,
        ),
      );
    }
    if (data.containsKey('added_at')) {
      context.handle(
        _addedAtMeta,
        addedAt.isAcceptableOrUnknown(data['added_at']!, _addedAtMeta),
      );
    } else if (isInserting) {
      context.missing(_addedAtMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, id};
  @override
  RemovedTrackRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RemovedTrackRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      id: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}id'],
      )!,
      filePath: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}file_path'],
      )!,
      title: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}title'],
      )!,
      durationMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}duration_ms'],
      ),
      fingerprint: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}fingerprint'],
      ),
      playCount: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}play_count'],
      )!,
      lastPlayedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}last_played_at'],
      ),
      addedAt: attachedDatabase.typeMapping.read(
        DriftSqlType.dateTime,
        data['${effectivePrefix}added_at'],
      )!,
    );
  }

  @override
  $RemovedTracksTable createAlias(String alias) {
    return $RemovedTracksTable(attachedDatabase, alias);
  }
}

class RemovedTrackRow extends DataClass implements Insertable<RemovedTrackRow> {
  final String serverId;
  final String id;
  final String filePath;
  final String title;
  final int? durationMs;
  final String? fingerprint;
  final int playCount;
  final DateTime? lastPlayedAt;
  final DateTime addedAt;
  const RemovedTrackRow({
    required this.serverId,
    required this.id,
    required this.filePath,
    required this.title,
    this.durationMs,
    this.fingerprint,
    required this.playCount,
    this.lastPlayedAt,
    required this.addedAt,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['id'] = Variable<String>(id);
    map['file_path'] = Variable<String>(filePath);
    map['title'] = Variable<String>(title);
    if (!nullToAbsent || durationMs != null) {
      map['duration_ms'] = Variable<int>(durationMs);
    }
    if (!nullToAbsent || fingerprint != null) {
      map['fingerprint'] = Variable<String>(fingerprint);
    }
    map['play_count'] = Variable<int>(playCount);
    if (!nullToAbsent || lastPlayedAt != null) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt);
    }
    map['added_at'] = Variable<DateTime>(addedAt);
    return map;
  }

  RemovedTracksCompanion toCompanion(bool nullToAbsent) {
    return RemovedTracksCompanion(
      serverId: Value(serverId),
      id: Value(id),
      filePath: Value(filePath),
      title: Value(title),
      durationMs: durationMs == null && nullToAbsent
          ? const Value.absent()
          : Value(durationMs),
      fingerprint: fingerprint == null && nullToAbsent
          ? const Value.absent()
          : Value(fingerprint),
      playCount: Value(playCount),
      lastPlayedAt: lastPlayedAt == null && nullToAbsent
          ? const Value.absent()
          : Value(lastPlayedAt),
      addedAt: Value(addedAt),
    );
  }

  factory RemovedTrackRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RemovedTrackRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      id: serializer.fromJson<String>(json['id']),
      filePath: serializer.fromJson<String>(json['filePath']),
      title: serializer.fromJson<String>(json['title']),
      durationMs: serializer.fromJson<int?>(json['durationMs']),
      fingerprint: serializer.fromJson<String?>(json['fingerprint']),
      playCount: serializer.fromJson<int>(json['playCount']),
      lastPlayedAt: serializer.fromJson<DateTime?>(json['lastPlayedAt']),
      addedAt: serializer.fromJson<DateTime>(json['addedAt']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'id': serializer.toJson<String>(id),
      'filePath': serializer.toJson<String>(filePath),
      'title': serializer.toJson<String>(title),
      'durationMs': serializer.toJson<int?>(durationMs),
      'fingerprint': serializer.toJson<String?>(fingerprint),
      'playCount': serializer.toJson<int>(playCount),
      'lastPlayedAt': serializer.toJson<DateTime?>(lastPlayedAt),
      'addedAt': serializer.toJson<DateTime>(addedAt),
    };
  }

  RemovedTrackRow copyWith({
    String? serverId,
    String? id,
    String? filePath,
    String? title,
    Value<int?> durationMs = const Value.absent(),
    Value<String?> fingerprint = const Value.absent(),
    int? playCount,
    Value<DateTime?> lastPlayedAt = const Value.absent(),
    DateTime? addedAt,
  }) => RemovedTrackRow(
    serverId: serverId ?? this.serverId,
    id: id ?? this.id,
    filePath: filePath ?? this.filePath,
    title: title ?? this.title,
    durationMs: durationMs.present ? durationMs.value : this.durationMs,
    fingerprint: fingerprint.present ? fingerprint.value : this.fingerprint,
    playCount: playCount ?? this.playCount,
    lastPlayedAt: lastPlayedAt.present ? lastPlayedAt.value : this.lastPlayedAt,
    addedAt: addedAt ?? this.addedAt,
  );
  RemovedTrackRow copyWithCompanion(RemovedTracksCompanion data) {
    return RemovedTrackRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      id: data.id.present ? data.id.value : this.id,
      filePath: data.filePath.present ? data.filePath.value : this.filePath,
      title: data.title.present ? data.title.value : this.title,
      durationMs: data.durationMs.present
          ? data.durationMs.value
          : this.durationMs,
      fingerprint: data.fingerprint.present
          ? data.fingerprint.value
          : this.fingerprint,
      playCount: data.playCount.present ? data.playCount.value : this.playCount,
      lastPlayedAt: data.lastPlayedAt.present
          ? data.lastPlayedAt.value
          : this.lastPlayedAt,
      addedAt: data.addedAt.present ? data.addedAt.value : this.addedAt,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RemovedTrackRow(')
          ..write('serverId: $serverId, ')
          ..write('id: $id, ')
          ..write('filePath: $filePath, ')
          ..write('title: $title, ')
          ..write('durationMs: $durationMs, ')
          ..write('fingerprint: $fingerprint, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('addedAt: $addedAt')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(
    serverId,
    id,
    filePath,
    title,
    durationMs,
    fingerprint,
    playCount,
    lastPlayedAt,
    addedAt,
  );
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RemovedTrackRow &&
          other.serverId == this.serverId &&
          other.id == this.id &&
          other.filePath == this.filePath &&
          other.title == this.title &&
          other.durationMs == this.durationMs &&
          other.fingerprint == this.fingerprint &&
          other.playCount == this.playCount &&
          other.lastPlayedAt == this.lastPlayedAt &&
          other.addedAt == this.addedAt);
}

class RemovedTracksCompanion extends UpdateCompanion<RemovedTrackRow> {
  final Value<String> serverId;
  final Value<String> id;
  final Value<String> filePath;
  final Value<String> title;
  final Value<int?> durationMs;
  final Value<String?> fingerprint;
  final Value<int> playCount;
  final Value<DateTime?> lastPlayedAt;
  final Value<DateTime> addedAt;
  final Value<int> rowid;
  const RemovedTracksCompanion({
    this.serverId = const Value.absent(),
    this.id = const Value.absent(),
    this.filePath = const Value.absent(),
    this.title = const Value.absent(),
    this.durationMs = const Value.absent(),
    this.fingerprint = const Value.absent(),
    this.playCount = const Value.absent(),
    this.lastPlayedAt = const Value.absent(),
    this.addedAt = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RemovedTracksCompanion.insert({
    required String serverId,
    required String id,
    required String filePath,
    required String title,
    this.durationMs = const Value.absent(),
    this.fingerprint = const Value.absent(),
    required int playCount,
    this.lastPlayedAt = const Value.absent(),
    required DateTime addedAt,
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       id = Value(id),
       filePath = Value(filePath),
       title = Value(title),
       playCount = Value(playCount),
       addedAt = Value(addedAt);
  static Insertable<RemovedTrackRow> custom({
    Expression<String>? serverId,
    Expression<String>? id,
    Expression<String>? filePath,
    Expression<String>? title,
    Expression<int>? durationMs,
    Expression<String>? fingerprint,
    Expression<int>? playCount,
    Expression<DateTime>? lastPlayedAt,
    Expression<DateTime>? addedAt,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (id != null) 'id': id,
      if (filePath != null) 'file_path': filePath,
      if (title != null) 'title': title,
      if (durationMs != null) 'duration_ms': durationMs,
      if (fingerprint != null) 'fingerprint': fingerprint,
      if (playCount != null) 'play_count': playCount,
      if (lastPlayedAt != null) 'last_played_at': lastPlayedAt,
      if (addedAt != null) 'added_at': addedAt,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RemovedTracksCompanion copyWith({
    Value<String>? serverId,
    Value<String>? id,
    Value<String>? filePath,
    Value<String>? title,
    Value<int?>? durationMs,
    Value<String?>? fingerprint,
    Value<int>? playCount,
    Value<DateTime?>? lastPlayedAt,
    Value<DateTime>? addedAt,
    Value<int>? rowid,
  }) {
    return RemovedTracksCompanion(
      serverId: serverId ?? this.serverId,
      id: id ?? this.id,
      filePath: filePath ?? this.filePath,
      title: title ?? this.title,
      durationMs: durationMs ?? this.durationMs,
      fingerprint: fingerprint ?? this.fingerprint,
      playCount: playCount ?? this.playCount,
      lastPlayedAt: lastPlayedAt ?? this.lastPlayedAt,
      addedAt: addedAt ?? this.addedAt,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (id.present) {
      map['id'] = Variable<String>(id.value);
    }
    if (filePath.present) {
      map['file_path'] = Variable<String>(filePath.value);
    }
    if (title.present) {
      map['title'] = Variable<String>(title.value);
    }
    if (durationMs.present) {
      map['duration_ms'] = Variable<int>(durationMs.value);
    }
    if (fingerprint.present) {
      map['fingerprint'] = Variable<String>(fingerprint.value);
    }
    if (playCount.present) {
      map['play_count'] = Variable<int>(playCount.value);
    }
    if (lastPlayedAt.present) {
      map['last_played_at'] = Variable<DateTime>(lastPlayedAt.value);
    }
    if (addedAt.present) {
      map['added_at'] = Variable<DateTime>(addedAt.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RemovedTracksCompanion(')
          ..write('serverId: $serverId, ')
          ..write('id: $id, ')
          ..write('filePath: $filePath, ')
          ..write('title: $title, ')
          ..write('durationMs: $durationMs, ')
          ..write('fingerprint: $fingerprint, ')
          ..write('playCount: $playCount, ')
          ..write('lastPlayedAt: $lastPlayedAt, ')
          ..write('addedAt: $addedAt, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $PinsTable extends Pins with TableInfo<$PinsTable, PinRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $PinsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _positionMeta = const VerificationMeta(
    'position',
  );
  @override
  late final GeneratedColumn<int> position = GeneratedColumn<int>(
    'position',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemJsonMeta = const VerificationMeta(
    'itemJson',
  );
  @override
  late final GeneratedColumn<String> itemJson = GeneratedColumn<String>(
    'item_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    itemId,
    kind,
    position,
    itemJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'pins';
  @override
  VerificationContext validateIntegrity(
    Insertable<PinRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('position')) {
      context.handle(
        _positionMeta,
        position.isAcceptableOrUnknown(data['position']!, _positionMeta),
      );
    } else if (isInserting) {
      context.missing(_positionMeta);
    }
    if (data.containsKey('item_json')) {
      context.handle(
        _itemJsonMeta,
        itemJson.isAcceptableOrUnknown(data['item_json']!, _itemJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_itemJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, itemId};
  @override
  PinRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return PinRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      position: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}position'],
      )!,
      itemJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_json'],
      )!,
    );
  }

  @override
  $PinsTable createAlias(String alias) {
    return $PinsTable(attachedDatabase, alias);
  }
}

class PinRow extends DataClass implements Insertable<PinRow> {
  final String serverId;
  final String itemId;

  /// `MediaItemType.name`.
  final String kind;

  /// Below zero: let go. Only the favourite songs have such a row, since they
  /// are pinned until the user says otherwise.
  final int position;
  final String itemJson;
  const PinRow({
    required this.serverId,
    required this.itemId,
    required this.kind,
    required this.position,
    required this.itemJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['item_id'] = Variable<String>(itemId);
    map['kind'] = Variable<String>(kind);
    map['position'] = Variable<int>(position);
    map['item_json'] = Variable<String>(itemJson);
    return map;
  }

  PinsCompanion toCompanion(bool nullToAbsent) {
    return PinsCompanion(
      serverId: Value(serverId),
      itemId: Value(itemId),
      kind: Value(kind),
      position: Value(position),
      itemJson: Value(itemJson),
    );
  }

  factory PinRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return PinRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      itemId: serializer.fromJson<String>(json['itemId']),
      kind: serializer.fromJson<String>(json['kind']),
      position: serializer.fromJson<int>(json['position']),
      itemJson: serializer.fromJson<String>(json['itemJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'itemId': serializer.toJson<String>(itemId),
      'kind': serializer.toJson<String>(kind),
      'position': serializer.toJson<int>(position),
      'itemJson': serializer.toJson<String>(itemJson),
    };
  }

  PinRow copyWith({
    String? serverId,
    String? itemId,
    String? kind,
    int? position,
    String? itemJson,
  }) => PinRow(
    serverId: serverId ?? this.serverId,
    itemId: itemId ?? this.itemId,
    kind: kind ?? this.kind,
    position: position ?? this.position,
    itemJson: itemJson ?? this.itemJson,
  );
  PinRow copyWithCompanion(PinsCompanion data) {
    return PinRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      kind: data.kind.present ? data.kind.value : this.kind,
      position: data.position.present ? data.position.value : this.position,
      itemJson: data.itemJson.present ? data.itemJson.value : this.itemJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('PinRow(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('position: $position, ')
          ..write('itemJson: $itemJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(serverId, itemId, kind, position, itemJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is PinRow &&
          other.serverId == this.serverId &&
          other.itemId == this.itemId &&
          other.kind == this.kind &&
          other.position == this.position &&
          other.itemJson == this.itemJson);
}

class PinsCompanion extends UpdateCompanion<PinRow> {
  final Value<String> serverId;
  final Value<String> itemId;
  final Value<String> kind;
  final Value<int> position;
  final Value<String> itemJson;
  final Value<int> rowid;
  const PinsCompanion({
    this.serverId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.kind = const Value.absent(),
    this.position = const Value.absent(),
    this.itemJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  PinsCompanion.insert({
    required String serverId,
    required String itemId,
    required String kind,
    required int position,
    required String itemJson,
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       itemId = Value(itemId),
       kind = Value(kind),
       position = Value(position),
       itemJson = Value(itemJson);
  static Insertable<PinRow> custom({
    Expression<String>? serverId,
    Expression<String>? itemId,
    Expression<String>? kind,
    Expression<int>? position,
    Expression<String>? itemJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (itemId != null) 'item_id': itemId,
      if (kind != null) 'kind': kind,
      if (position != null) 'position': position,
      if (itemJson != null) 'item_json': itemJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  PinsCompanion copyWith({
    Value<String>? serverId,
    Value<String>? itemId,
    Value<String>? kind,
    Value<int>? position,
    Value<String>? itemJson,
    Value<int>? rowid,
  }) {
    return PinsCompanion(
      serverId: serverId ?? this.serverId,
      itemId: itemId ?? this.itemId,
      kind: kind ?? this.kind,
      position: position ?? this.position,
      itemJson: itemJson ?? this.itemJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (position.present) {
      map['position'] = Variable<int>(position.value);
    }
    if (itemJson.present) {
      map['item_json'] = Variable<String>(itemJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('PinsCompanion(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('position: $position, ')
          ..write('itemJson: $itemJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $RecentFoundTable extends RecentFound
    with TableInfo<$RecentFoundTable, RecentFoundRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $RecentFoundTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemIdMeta = const VerificationMeta('itemId');
  @override
  late final GeneratedColumn<String> itemId = GeneratedColumn<String>(
    'item_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _kindMeta = const VerificationMeta('kind');
  @override
  late final GeneratedColumn<String> kind = GeneratedColumn<String>(
    'kind',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _foundAtMeta = const VerificationMeta(
    'foundAt',
  );
  @override
  late final GeneratedColumn<int> foundAt = GeneratedColumn<int>(
    'found_at',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _itemJsonMeta = const VerificationMeta(
    'itemJson',
  );
  @override
  late final GeneratedColumn<String> itemJson = GeneratedColumn<String>(
    'item_json',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [
    serverId,
    itemId,
    kind,
    foundAt,
    itemJson,
  ];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'recent_found';
  @override
  VerificationContext validateIntegrity(
    Insertable<RecentFoundRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('item_id')) {
      context.handle(
        _itemIdMeta,
        itemId.isAcceptableOrUnknown(data['item_id']!, _itemIdMeta),
      );
    } else if (isInserting) {
      context.missing(_itemIdMeta);
    }
    if (data.containsKey('kind')) {
      context.handle(
        _kindMeta,
        kind.isAcceptableOrUnknown(data['kind']!, _kindMeta),
      );
    } else if (isInserting) {
      context.missing(_kindMeta);
    }
    if (data.containsKey('found_at')) {
      context.handle(
        _foundAtMeta,
        foundAt.isAcceptableOrUnknown(data['found_at']!, _foundAtMeta),
      );
    } else if (isInserting) {
      context.missing(_foundAtMeta);
    }
    if (data.containsKey('item_json')) {
      context.handle(
        _itemJsonMeta,
        itemJson.isAcceptableOrUnknown(data['item_json']!, _itemJsonMeta),
      );
    } else if (isInserting) {
      context.missing(_itemJsonMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, itemId};
  @override
  RecentFoundRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return RecentFoundRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      itemId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_id'],
      )!,
      kind: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}kind'],
      )!,
      foundAt: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}found_at'],
      )!,
      itemJson: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}item_json'],
      )!,
    );
  }

  @override
  $RecentFoundTable createAlias(String alias) {
    return $RecentFoundTable(attachedDatabase, alias);
  }
}

class RecentFoundRow extends DataClass implements Insertable<RecentFoundRow> {
  final String serverId;
  final String itemId;

  /// `MediaItemType.name`.
  final String kind;

  /// Microseconds, which are also their order: two of the same second differ.
  final int foundAt;
  final String itemJson;
  const RecentFoundRow({
    required this.serverId,
    required this.itemId,
    required this.kind,
    required this.foundAt,
    required this.itemJson,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['item_id'] = Variable<String>(itemId);
    map['kind'] = Variable<String>(kind);
    map['found_at'] = Variable<int>(foundAt);
    map['item_json'] = Variable<String>(itemJson);
    return map;
  }

  RecentFoundCompanion toCompanion(bool nullToAbsent) {
    return RecentFoundCompanion(
      serverId: Value(serverId),
      itemId: Value(itemId),
      kind: Value(kind),
      foundAt: Value(foundAt),
      itemJson: Value(itemJson),
    );
  }

  factory RecentFoundRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return RecentFoundRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      itemId: serializer.fromJson<String>(json['itemId']),
      kind: serializer.fromJson<String>(json['kind']),
      foundAt: serializer.fromJson<int>(json['foundAt']),
      itemJson: serializer.fromJson<String>(json['itemJson']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'itemId': serializer.toJson<String>(itemId),
      'kind': serializer.toJson<String>(kind),
      'foundAt': serializer.toJson<int>(foundAt),
      'itemJson': serializer.toJson<String>(itemJson),
    };
  }

  RecentFoundRow copyWith({
    String? serverId,
    String? itemId,
    String? kind,
    int? foundAt,
    String? itemJson,
  }) => RecentFoundRow(
    serverId: serverId ?? this.serverId,
    itemId: itemId ?? this.itemId,
    kind: kind ?? this.kind,
    foundAt: foundAt ?? this.foundAt,
    itemJson: itemJson ?? this.itemJson,
  );
  RecentFoundRow copyWithCompanion(RecentFoundCompanion data) {
    return RecentFoundRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      itemId: data.itemId.present ? data.itemId.value : this.itemId,
      kind: data.kind.present ? data.kind.value : this.kind,
      foundAt: data.foundAt.present ? data.foundAt.value : this.foundAt,
      itemJson: data.itemJson.present ? data.itemJson.value : this.itemJson,
    );
  }

  @override
  String toString() {
    return (StringBuffer('RecentFoundRow(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('foundAt: $foundAt, ')
          ..write('itemJson: $itemJson')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(serverId, itemId, kind, foundAt, itemJson);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is RecentFoundRow &&
          other.serverId == this.serverId &&
          other.itemId == this.itemId &&
          other.kind == this.kind &&
          other.foundAt == this.foundAt &&
          other.itemJson == this.itemJson);
}

class RecentFoundCompanion extends UpdateCompanion<RecentFoundRow> {
  final Value<String> serverId;
  final Value<String> itemId;
  final Value<String> kind;
  final Value<int> foundAt;
  final Value<String> itemJson;
  final Value<int> rowid;
  const RecentFoundCompanion({
    this.serverId = const Value.absent(),
    this.itemId = const Value.absent(),
    this.kind = const Value.absent(),
    this.foundAt = const Value.absent(),
    this.itemJson = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  RecentFoundCompanion.insert({
    required String serverId,
    required String itemId,
    required String kind,
    required int foundAt,
    required String itemJson,
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       itemId = Value(itemId),
       kind = Value(kind),
       foundAt = Value(foundAt),
       itemJson = Value(itemJson);
  static Insertable<RecentFoundRow> custom({
    Expression<String>? serverId,
    Expression<String>? itemId,
    Expression<String>? kind,
    Expression<int>? foundAt,
    Expression<String>? itemJson,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (itemId != null) 'item_id': itemId,
      if (kind != null) 'kind': kind,
      if (foundAt != null) 'found_at': foundAt,
      if (itemJson != null) 'item_json': itemJson,
      if (rowid != null) 'rowid': rowid,
    });
  }

  RecentFoundCompanion copyWith({
    Value<String>? serverId,
    Value<String>? itemId,
    Value<String>? kind,
    Value<int>? foundAt,
    Value<String>? itemJson,
    Value<int>? rowid,
  }) {
    return RecentFoundCompanion(
      serverId: serverId ?? this.serverId,
      itemId: itemId ?? this.itemId,
      kind: kind ?? this.kind,
      foundAt: foundAt ?? this.foundAt,
      itemJson: itemJson ?? this.itemJson,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (itemId.present) {
      map['item_id'] = Variable<String>(itemId.value);
    }
    if (kind.present) {
      map['kind'] = Variable<String>(kind.value);
    }
    if (foundAt.present) {
      map['found_at'] = Variable<int>(foundAt.value);
    }
    if (itemJson.present) {
      map['item_json'] = Variable<String>(itemJson.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('RecentFoundCompanion(')
          ..write('serverId: $serverId, ')
          ..write('itemId: $itemId, ')
          ..write('kind: $kind, ')
          ..write('foundAt: $foundAt, ')
          ..write('itemJson: $itemJson, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

class $LyricShiftsTable extends LyricShifts
    with TableInfo<$LyricShiftsTable, LyricShiftRow> {
  @override
  final GeneratedDatabase attachedDatabase;
  final String? _alias;
  $LyricShiftsTable(this.attachedDatabase, [this._alias]);
  static const VerificationMeta _serverIdMeta = const VerificationMeta(
    'serverId',
  );
  @override
  late final GeneratedColumn<String> serverId = GeneratedColumn<String>(
    'server_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _trackIdMeta = const VerificationMeta(
    'trackId',
  );
  @override
  late final GeneratedColumn<String> trackId = GeneratedColumn<String>(
    'track_id',
    aliasedName,
    false,
    type: DriftSqlType.string,
    requiredDuringInsert: true,
  );
  static const VerificationMeta _shiftMsMeta = const VerificationMeta(
    'shiftMs',
  );
  @override
  late final GeneratedColumn<int> shiftMs = GeneratedColumn<int>(
    'shift_ms',
    aliasedName,
    false,
    type: DriftSqlType.int,
    requiredDuringInsert: true,
  );
  @override
  List<GeneratedColumn> get $columns => [serverId, trackId, shiftMs];
  @override
  String get aliasedName => _alias ?? actualTableName;
  @override
  String get actualTableName => $name;
  static const String $name = 'lyric_shifts';
  @override
  VerificationContext validateIntegrity(
    Insertable<LyricShiftRow> instance, {
    bool isInserting = false,
  }) {
    final context = VerificationContext();
    final data = instance.toColumns(true);
    if (data.containsKey('server_id')) {
      context.handle(
        _serverIdMeta,
        serverId.isAcceptableOrUnknown(data['server_id']!, _serverIdMeta),
      );
    } else if (isInserting) {
      context.missing(_serverIdMeta);
    }
    if (data.containsKey('track_id')) {
      context.handle(
        _trackIdMeta,
        trackId.isAcceptableOrUnknown(data['track_id']!, _trackIdMeta),
      );
    } else if (isInserting) {
      context.missing(_trackIdMeta);
    }
    if (data.containsKey('shift_ms')) {
      context.handle(
        _shiftMsMeta,
        shiftMs.isAcceptableOrUnknown(data['shift_ms']!, _shiftMsMeta),
      );
    } else if (isInserting) {
      context.missing(_shiftMsMeta);
    }
    return context;
  }

  @override
  Set<GeneratedColumn> get $primaryKey => {serverId, trackId};
  @override
  LyricShiftRow map(Map<String, dynamic> data, {String? tablePrefix}) {
    final effectivePrefix = tablePrefix != null ? '$tablePrefix.' : '';
    return LyricShiftRow(
      serverId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}server_id'],
      )!,
      trackId: attachedDatabase.typeMapping.read(
        DriftSqlType.string,
        data['${effectivePrefix}track_id'],
      )!,
      shiftMs: attachedDatabase.typeMapping.read(
        DriftSqlType.int,
        data['${effectivePrefix}shift_ms'],
      )!,
    );
  }

  @override
  $LyricShiftsTable createAlias(String alias) {
    return $LyricShiftsTable(attachedDatabase, alias);
  }
}

class LyricShiftRow extends DataClass implements Insertable<LyricShiftRow> {
  final String serverId;
  final String trackId;
  final int shiftMs;
  const LyricShiftRow({
    required this.serverId,
    required this.trackId,
    required this.shiftMs,
  });
  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    map['server_id'] = Variable<String>(serverId);
    map['track_id'] = Variable<String>(trackId);
    map['shift_ms'] = Variable<int>(shiftMs);
    return map;
  }

  LyricShiftsCompanion toCompanion(bool nullToAbsent) {
    return LyricShiftsCompanion(
      serverId: Value(serverId),
      trackId: Value(trackId),
      shiftMs: Value(shiftMs),
    );
  }

  factory LyricShiftRow.fromJson(
    Map<String, dynamic> json, {
    ValueSerializer? serializer,
  }) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return LyricShiftRow(
      serverId: serializer.fromJson<String>(json['serverId']),
      trackId: serializer.fromJson<String>(json['trackId']),
      shiftMs: serializer.fromJson<int>(json['shiftMs']),
    );
  }
  @override
  Map<String, dynamic> toJson({ValueSerializer? serializer}) {
    serializer ??= driftRuntimeOptions.defaultSerializer;
    return <String, dynamic>{
      'serverId': serializer.toJson<String>(serverId),
      'trackId': serializer.toJson<String>(trackId),
      'shiftMs': serializer.toJson<int>(shiftMs),
    };
  }

  LyricShiftRow copyWith({String? serverId, String? trackId, int? shiftMs}) =>
      LyricShiftRow(
        serverId: serverId ?? this.serverId,
        trackId: trackId ?? this.trackId,
        shiftMs: shiftMs ?? this.shiftMs,
      );
  LyricShiftRow copyWithCompanion(LyricShiftsCompanion data) {
    return LyricShiftRow(
      serverId: data.serverId.present ? data.serverId.value : this.serverId,
      trackId: data.trackId.present ? data.trackId.value : this.trackId,
      shiftMs: data.shiftMs.present ? data.shiftMs.value : this.shiftMs,
    );
  }

  @override
  String toString() {
    return (StringBuffer('LyricShiftRow(')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('shiftMs: $shiftMs')
          ..write(')'))
        .toString();
  }

  @override
  int get hashCode => Object.hash(serverId, trackId, shiftMs);
  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is LyricShiftRow &&
          other.serverId == this.serverId &&
          other.trackId == this.trackId &&
          other.shiftMs == this.shiftMs);
}

class LyricShiftsCompanion extends UpdateCompanion<LyricShiftRow> {
  final Value<String> serverId;
  final Value<String> trackId;
  final Value<int> shiftMs;
  final Value<int> rowid;
  const LyricShiftsCompanion({
    this.serverId = const Value.absent(),
    this.trackId = const Value.absent(),
    this.shiftMs = const Value.absent(),
    this.rowid = const Value.absent(),
  });
  LyricShiftsCompanion.insert({
    required String serverId,
    required String trackId,
    required int shiftMs,
    this.rowid = const Value.absent(),
  }) : serverId = Value(serverId),
       trackId = Value(trackId),
       shiftMs = Value(shiftMs);
  static Insertable<LyricShiftRow> custom({
    Expression<String>? serverId,
    Expression<String>? trackId,
    Expression<int>? shiftMs,
    Expression<int>? rowid,
  }) {
    return RawValuesInsertable({
      if (serverId != null) 'server_id': serverId,
      if (trackId != null) 'track_id': trackId,
      if (shiftMs != null) 'shift_ms': shiftMs,
      if (rowid != null) 'rowid': rowid,
    });
  }

  LyricShiftsCompanion copyWith({
    Value<String>? serverId,
    Value<String>? trackId,
    Value<int>? shiftMs,
    Value<int>? rowid,
  }) {
    return LyricShiftsCompanion(
      serverId: serverId ?? this.serverId,
      trackId: trackId ?? this.trackId,
      shiftMs: shiftMs ?? this.shiftMs,
      rowid: rowid ?? this.rowid,
    );
  }

  @override
  Map<String, Expression> toColumns(bool nullToAbsent) {
    final map = <String, Expression>{};
    if (serverId.present) {
      map['server_id'] = Variable<String>(serverId.value);
    }
    if (trackId.present) {
      map['track_id'] = Variable<String>(trackId.value);
    }
    if (shiftMs.present) {
      map['shift_ms'] = Variable<int>(shiftMs.value);
    }
    if (rowid.present) {
      map['rowid'] = Variable<int>(rowid.value);
    }
    return map;
  }

  @override
  String toString() {
    return (StringBuffer('LyricShiftsCompanion(')
          ..write('serverId: $serverId, ')
          ..write('trackId: $trackId, ')
          ..write('shiftMs: $shiftMs, ')
          ..write('rowid: $rowid')
          ..write(')'))
        .toString();
  }
}

abstract class _$LocalMusicDatabase extends GeneratedDatabase {
  _$LocalMusicDatabase(QueryExecutor e) : super(e);
  $LocalMusicDatabaseManager get managers => $LocalMusicDatabaseManager(this);
  late final $LocalTracksTable localTracks = $LocalTracksTable(this);
  late final $LocalAlbumsTable localAlbums = $LocalAlbumsTable(this);
  late final $LocalArtistsTable localArtists = $LocalArtistsTable(this);
  late final $LocalGenresTable localGenres = $LocalGenresTable(this);
  late final $LocalTrackGenresTable localTrackGenres = $LocalTrackGenresTable(
    this,
  );
  late final $LocalFavoritesTable localFavorites = $LocalFavoritesTable(this);
  late final $LocalPlaylistsTable localPlaylists = $LocalPlaylistsTable(this);
  late final $LocalPlaylistTracksTable localPlaylistTracks =
      $LocalPlaylistTracksTable(this);
  late final $PlayEventsTable playEvents = $PlayEventsTable(this);
  late final $DownloadsTable downloads = $DownloadsTable(this);
  late final $AlbumSnapshotsTable albumSnapshots = $AlbumSnapshotsTable(this);
  late final $AlbumSnapshotTracksTable albumSnapshotTracks =
      $AlbumSnapshotTracksTable(this);
  late final $CollectionPiecesTable collectionPieces = $CollectionPiecesTable(
    this,
  );
  late final $CollectionItemsTable collectionItems = $CollectionItemsTable(
    this,
  );
  late final $QueuedDownloadsTable queuedDownloads = $QueuedDownloadsTable(
    this,
  );
  late final $UnsentPlaysTable unsentPlays = $UnsentPlaysTable(this);
  late final $UnsentHeartsTable unsentHearts = $UnsentHeartsTable(this);
  late final $MovedItemsTable movedItems = $MovedItemsTable(this);
  late final $RemovedTracksTable removedTracks = $RemovedTracksTable(this);
  late final $PinsTable pins = $PinsTable(this);
  late final $RecentFoundTable recentFound = $RecentFoundTable(this);
  late final $LyricShiftsTable lyricShifts = $LyricShiftsTable(this);
  @override
  Iterable<TableInfo<Table, Object?>> get allTables =>
      allSchemaEntities.whereType<TableInfo<Table, Object?>>();
  @override
  List<DatabaseSchemaEntity> get allSchemaEntities => [
    localTracks,
    localAlbums,
    localArtists,
    localGenres,
    localTrackGenres,
    localFavorites,
    localPlaylists,
    localPlaylistTracks,
    playEvents,
    downloads,
    albumSnapshots,
    albumSnapshotTracks,
    collectionPieces,
    collectionItems,
    queuedDownloads,
    unsentPlays,
    unsentHearts,
    movedItems,
    removedTracks,
    pins,
    recentFound,
    lyricShifts,
  ];
}

typedef $$LocalTracksTableCreateCompanionBuilder =
    LocalTracksCompanion Function({
      required String id,
      required String serverId,
      required String filePath,
      required String title,
      Value<String?> albumId,
      Value<String?> artistId,
      Value<String?> artistName,
      Value<String?> albumName,
      Value<int?> trackNumber,
      Value<int?> discNumber,
      Value<int?> year,
      Value<String?> releaseDate,
      Value<String?> composer,
      Value<int?> durationMs,
      Value<int?> bitrate,
      Value<int?> sampleRate,
      Value<int?> bitDepth,
      Value<int?> channels,
      Value<String?> codec,
      Value<String?> container,
      Value<int?> fileSize,
      Value<int> playCount,
      Value<DateTime?> lastPlayedAt,
      Value<DateTime> addedAt,
      Value<DateTime?> fileModifiedAt,
      Value<String?> folderImagePath,
      Value<String?> artistFolderImagePath,
      Value<String> titleKey,
      Value<String> namesKey,
      Value<bool> readAgain,
      Value<String?> ownerName,
      Value<String?> fingerprint,
      Value<int> rowid,
    });
typedef $$LocalTracksTableUpdateCompanionBuilder =
    LocalTracksCompanion Function({
      Value<String> id,
      Value<String> serverId,
      Value<String> filePath,
      Value<String> title,
      Value<String?> albumId,
      Value<String?> artistId,
      Value<String?> artistName,
      Value<String?> albumName,
      Value<int?> trackNumber,
      Value<int?> discNumber,
      Value<int?> year,
      Value<String?> releaseDate,
      Value<String?> composer,
      Value<int?> durationMs,
      Value<int?> bitrate,
      Value<int?> sampleRate,
      Value<int?> bitDepth,
      Value<int?> channels,
      Value<String?> codec,
      Value<String?> container,
      Value<int?> fileSize,
      Value<int> playCount,
      Value<DateTime?> lastPlayedAt,
      Value<DateTime> addedAt,
      Value<DateTime?> fileModifiedAt,
      Value<String?> folderImagePath,
      Value<String?> artistFolderImagePath,
      Value<String> titleKey,
      Value<String> namesKey,
      Value<bool> readAgain,
      Value<String?> ownerName,
      Value<String?> fingerprint,
      Value<int> rowid,
    });

class $$LocalTracksTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $LocalTracksTable> {
  $$LocalTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumName => $composableBuilder(
    column: $table.albumName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get releaseDate => $composableBuilder(
    column: $table.releaseDate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get composer => $composableBuilder(
    column: $table.composer,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bitrate => $composableBuilder(
    column: $table.bitrate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bitDepth => $composableBuilder(
    column: $table.bitDepth,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get channels => $composableBuilder(
    column: $table.channels,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get codec => $composableBuilder(
    column: $table.codec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get container => $composableBuilder(
    column: $table.container,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get fileSize => $composableBuilder(
    column: $table.fileSize,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get fileModifiedAt => $composableBuilder(
    column: $table.fileModifiedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get folderImagePath => $composableBuilder(
    column: $table.folderImagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistFolderImagePath => $composableBuilder(
    column: $table.artistFolderImagePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get titleKey => $composableBuilder(
    column: $table.titleKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get namesKey => $composableBuilder(
    column: $table.namesKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get readAgain => $composableBuilder(
    column: $table.readAgain,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ownerName => $composableBuilder(
    column: $table.ownerName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalTracksTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $LocalTracksTable> {
  $$LocalTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumName => $composableBuilder(
    column: $table.albumName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get releaseDate => $composableBuilder(
    column: $table.releaseDate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get composer => $composableBuilder(
    column: $table.composer,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bitrate => $composableBuilder(
    column: $table.bitrate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bitDepth => $composableBuilder(
    column: $table.bitDepth,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get channels => $composableBuilder(
    column: $table.channels,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get codec => $composableBuilder(
    column: $table.codec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get container => $composableBuilder(
    column: $table.container,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get fileSize => $composableBuilder(
    column: $table.fileSize,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get fileModifiedAt => $composableBuilder(
    column: $table.fileModifiedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get folderImagePath => $composableBuilder(
    column: $table.folderImagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistFolderImagePath => $composableBuilder(
    column: $table.artistFolderImagePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get titleKey => $composableBuilder(
    column: $table.titleKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get namesKey => $composableBuilder(
    column: $table.namesKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get readAgain => $composableBuilder(
    column: $table.readAgain,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ownerName => $composableBuilder(
    column: $table.ownerName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalTracksTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $LocalTracksTable> {
  $$LocalTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get albumName =>
      $composableBuilder(column: $table.albumName, builder: (column) => column);

  GeneratedColumn<int> get trackNumber => $composableBuilder(
    column: $table.trackNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get discNumber => $composableBuilder(
    column: $table.discNumber,
    builder: (column) => column,
  );

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<String> get releaseDate => $composableBuilder(
    column: $table.releaseDate,
    builder: (column) => column,
  );

  GeneratedColumn<String> get composer =>
      $composableBuilder(column: $table.composer, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bitrate =>
      $composableBuilder(column: $table.bitrate, builder: (column) => column);

  GeneratedColumn<int> get sampleRate => $composableBuilder(
    column: $table.sampleRate,
    builder: (column) => column,
  );

  GeneratedColumn<int> get bitDepth =>
      $composableBuilder(column: $table.bitDepth, builder: (column) => column);

  GeneratedColumn<int> get channels =>
      $composableBuilder(column: $table.channels, builder: (column) => column);

  GeneratedColumn<String> get codec =>
      $composableBuilder(column: $table.codec, builder: (column) => column);

  GeneratedColumn<String> get container =>
      $composableBuilder(column: $table.container, builder: (column) => column);

  GeneratedColumn<int> get fileSize =>
      $composableBuilder(column: $table.fileSize, builder: (column) => column);

  GeneratedColumn<int> get playCount =>
      $composableBuilder(column: $table.playCount, builder: (column) => column);

  GeneratedColumn<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get fileModifiedAt => $composableBuilder(
    column: $table.fileModifiedAt,
    builder: (column) => column,
  );

  GeneratedColumn<String> get folderImagePath => $composableBuilder(
    column: $table.folderImagePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get artistFolderImagePath => $composableBuilder(
    column: $table.artistFolderImagePath,
    builder: (column) => column,
  );

  GeneratedColumn<String> get titleKey =>
      $composableBuilder(column: $table.titleKey, builder: (column) => column);

  GeneratedColumn<String> get namesKey =>
      $composableBuilder(column: $table.namesKey, builder: (column) => column);

  GeneratedColumn<bool> get readAgain =>
      $composableBuilder(column: $table.readAgain, builder: (column) => column);

  GeneratedColumn<String> get ownerName =>
      $composableBuilder(column: $table.ownerName, builder: (column) => column);

  GeneratedColumn<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => column,
  );
}

class $$LocalTracksTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $LocalTracksTable,
          LocalTrack,
          $$LocalTracksTableFilterComposer,
          $$LocalTracksTableOrderingComposer,
          $$LocalTracksTableAnnotationComposer,
          $$LocalTracksTableCreateCompanionBuilder,
          $$LocalTracksTableUpdateCompanionBuilder,
          (
            LocalTrack,
            BaseReferences<_$LocalMusicDatabase, $LocalTracksTable, LocalTrack>,
          ),
          LocalTrack,
          PrefetchHooks Function()
        > {
  $$LocalTracksTableTableManager(
    _$LocalMusicDatabase db,
    $LocalTracksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalTracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalTracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<String?> albumName = const Value.absent(),
                Value<int?> trackNumber = const Value.absent(),
                Value<int?> discNumber = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String?> releaseDate = const Value.absent(),
                Value<String?> composer = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<int?> bitrate = const Value.absent(),
                Value<int?> sampleRate = const Value.absent(),
                Value<int?> bitDepth = const Value.absent(),
                Value<int?> channels = const Value.absent(),
                Value<String?> codec = const Value.absent(),
                Value<String?> container = const Value.absent(),
                Value<int?> fileSize = const Value.absent(),
                Value<int> playCount = const Value.absent(),
                Value<DateTime?> lastPlayedAt = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime?> fileModifiedAt = const Value.absent(),
                Value<String?> folderImagePath = const Value.absent(),
                Value<String?> artistFolderImagePath = const Value.absent(),
                Value<String> titleKey = const Value.absent(),
                Value<String> namesKey = const Value.absent(),
                Value<bool> readAgain = const Value.absent(),
                Value<String?> ownerName = const Value.absent(),
                Value<String?> fingerprint = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTracksCompanion(
                id: id,
                serverId: serverId,
                filePath: filePath,
                title: title,
                albumId: albumId,
                artistId: artistId,
                artistName: artistName,
                albumName: albumName,
                trackNumber: trackNumber,
                discNumber: discNumber,
                year: year,
                releaseDate: releaseDate,
                composer: composer,
                durationMs: durationMs,
                bitrate: bitrate,
                sampleRate: sampleRate,
                bitDepth: bitDepth,
                channels: channels,
                codec: codec,
                container: container,
                fileSize: fileSize,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                addedAt: addedAt,
                fileModifiedAt: fileModifiedAt,
                folderImagePath: folderImagePath,
                artistFolderImagePath: artistFolderImagePath,
                titleKey: titleKey,
                namesKey: namesKey,
                readAgain: readAgain,
                ownerName: ownerName,
                fingerprint: fingerprint,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String serverId,
                required String filePath,
                required String title,
                Value<String?> albumId = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<String?> albumName = const Value.absent(),
                Value<int?> trackNumber = const Value.absent(),
                Value<int?> discNumber = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<String?> releaseDate = const Value.absent(),
                Value<String?> composer = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<int?> bitrate = const Value.absent(),
                Value<int?> sampleRate = const Value.absent(),
                Value<int?> bitDepth = const Value.absent(),
                Value<int?> channels = const Value.absent(),
                Value<String?> codec = const Value.absent(),
                Value<String?> container = const Value.absent(),
                Value<int?> fileSize = const Value.absent(),
                Value<int> playCount = const Value.absent(),
                Value<DateTime?> lastPlayedAt = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime?> fileModifiedAt = const Value.absent(),
                Value<String?> folderImagePath = const Value.absent(),
                Value<String?> artistFolderImagePath = const Value.absent(),
                Value<String> titleKey = const Value.absent(),
                Value<String> namesKey = const Value.absent(),
                Value<bool> readAgain = const Value.absent(),
                Value<String?> ownerName = const Value.absent(),
                Value<String?> fingerprint = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTracksCompanion.insert(
                id: id,
                serverId: serverId,
                filePath: filePath,
                title: title,
                albumId: albumId,
                artistId: artistId,
                artistName: artistName,
                albumName: albumName,
                trackNumber: trackNumber,
                discNumber: discNumber,
                year: year,
                releaseDate: releaseDate,
                composer: composer,
                durationMs: durationMs,
                bitrate: bitrate,
                sampleRate: sampleRate,
                bitDepth: bitDepth,
                channels: channels,
                codec: codec,
                container: container,
                fileSize: fileSize,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                addedAt: addedAt,
                fileModifiedAt: fileModifiedAt,
                folderImagePath: folderImagePath,
                artistFolderImagePath: artistFolderImagePath,
                titleKey: titleKey,
                namesKey: namesKey,
                readAgain: readAgain,
                ownerName: ownerName,
                fingerprint: fingerprint,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalTracksTable, LocalTrack>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $LocalTracksTable,
                    LocalTrack
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $LocalTracksTable,
      LocalTrack,
      $$LocalTracksTableFilterComposer,
      $$LocalTracksTableOrderingComposer,
      $$LocalTracksTableAnnotationComposer,
      $$LocalTracksTableCreateCompanionBuilder,
      $$LocalTracksTableUpdateCompanionBuilder,
      (
        LocalTrack,
        BaseReferences<_$LocalMusicDatabase, $LocalTracksTable, LocalTrack>,
      ),
      LocalTrack,
      PrefetchHooks Function()
    >;
typedef $$LocalAlbumsTableCreateCompanionBuilder =
    LocalAlbumsCompanion Function({
      required String id,
      required String serverId,
      required String name,
      Value<String?> artistId,
      Value<String?> artistName,
      Value<int?> year,
      Value<int> trackCount,
      Value<DateTime?> dateCreated,
      Value<String> nameKey,
      Value<String> artistKey,
      Value<int> rowid,
    });
typedef $$LocalAlbumsTableUpdateCompanionBuilder =
    LocalAlbumsCompanion Function({
      Value<String> id,
      Value<String> serverId,
      Value<String> name,
      Value<String?> artistId,
      Value<String?> artistName,
      Value<int?> year,
      Value<int> trackCount,
      Value<DateTime?> dateCreated,
      Value<String> nameKey,
      Value<String> artistKey,
      Value<int> rowid,
    });

class $$LocalAlbumsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $LocalAlbumsTable> {
  $$LocalAlbumsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get dateCreated => $composableBuilder(
    column: $table.dateCreated,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistKey => $composableBuilder(
    column: $table.artistKey,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalAlbumsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $LocalAlbumsTable> {
  $$LocalAlbumsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get dateCreated => $composableBuilder(
    column: $table.dateCreated,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistKey => $composableBuilder(
    column: $table.artistKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalAlbumsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $LocalAlbumsTable> {
  $$LocalAlbumsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => column,
  );

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<int> get trackCount => $composableBuilder(
    column: $table.trackCount,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get dateCreated => $composableBuilder(
    column: $table.dateCreated,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nameKey =>
      $composableBuilder(column: $table.nameKey, builder: (column) => column);

  GeneratedColumn<String> get artistKey =>
      $composableBuilder(column: $table.artistKey, builder: (column) => column);
}

class $$LocalAlbumsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $LocalAlbumsTable,
          LocalAlbum,
          $$LocalAlbumsTableFilterComposer,
          $$LocalAlbumsTableOrderingComposer,
          $$LocalAlbumsTableAnnotationComposer,
          $$LocalAlbumsTableCreateCompanionBuilder,
          $$LocalAlbumsTableUpdateCompanionBuilder,
          (
            LocalAlbum,
            BaseReferences<_$LocalMusicDatabase, $LocalAlbumsTable, LocalAlbum>,
          ),
          LocalAlbum,
          PrefetchHooks Function()
        > {
  $$LocalAlbumsTableTableManager(
    _$LocalMusicDatabase db,
    $LocalAlbumsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalAlbumsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalAlbumsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalAlbumsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                Value<DateTime?> dateCreated = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<String> artistKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalAlbumsCompanion(
                id: id,
                serverId: serverId,
                name: name,
                artistId: artistId,
                artistName: artistName,
                year: year,
                trackCount: trackCount,
                dateCreated: dateCreated,
                nameKey: nameKey,
                artistKey: artistKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String serverId,
                required String name,
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<int> trackCount = const Value.absent(),
                Value<DateTime?> dateCreated = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<String> artistKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalAlbumsCompanion.insert(
                id: id,
                serverId: serverId,
                name: name,
                artistId: artistId,
                artistName: artistName,
                year: year,
                trackCount: trackCount,
                dateCreated: dateCreated,
                nameKey: nameKey,
                artistKey: artistKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalAlbumsTable, LocalAlbum>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $LocalAlbumsTable,
                    LocalAlbum
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalAlbumsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $LocalAlbumsTable,
      LocalAlbum,
      $$LocalAlbumsTableFilterComposer,
      $$LocalAlbumsTableOrderingComposer,
      $$LocalAlbumsTableAnnotationComposer,
      $$LocalAlbumsTableCreateCompanionBuilder,
      $$LocalAlbumsTableUpdateCompanionBuilder,
      (
        LocalAlbum,
        BaseReferences<_$LocalMusicDatabase, $LocalAlbumsTable, LocalAlbum>,
      ),
      LocalAlbum,
      PrefetchHooks Function()
    >;
typedef $$LocalArtistsTableCreateCompanionBuilder =
    LocalArtistsCompanion Function({
      required String id,
      required String serverId,
      required String name,
      Value<int> albumCount,
      Value<String> nameKey,
      Value<int> rowid,
    });
typedef $$LocalArtistsTableUpdateCompanionBuilder =
    LocalArtistsCompanion Function({
      Value<String> id,
      Value<String> serverId,
      Value<String> name,
      Value<int> albumCount,
      Value<String> nameKey,
      Value<int> rowid,
    });

class $$LocalArtistsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $LocalArtistsTable> {
  $$LocalArtistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get albumCount => $composableBuilder(
    column: $table.albumCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalArtistsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $LocalArtistsTable> {
  $$LocalArtistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get albumCount => $composableBuilder(
    column: $table.albumCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalArtistsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $LocalArtistsTable> {
  $$LocalArtistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<int> get albumCount => $composableBuilder(
    column: $table.albumCount,
    builder: (column) => column,
  );

  GeneratedColumn<String> get nameKey =>
      $composableBuilder(column: $table.nameKey, builder: (column) => column);
}

class $$LocalArtistsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $LocalArtistsTable,
          LocalArtist,
          $$LocalArtistsTableFilterComposer,
          $$LocalArtistsTableOrderingComposer,
          $$LocalArtistsTableAnnotationComposer,
          $$LocalArtistsTableCreateCompanionBuilder,
          $$LocalArtistsTableUpdateCompanionBuilder,
          (
            LocalArtist,
            BaseReferences<
              _$LocalMusicDatabase,
              $LocalArtistsTable,
              LocalArtist
            >,
          ),
          LocalArtist,
          PrefetchHooks Function()
        > {
  $$LocalArtistsTableTableManager(
    _$LocalMusicDatabase db,
    $LocalArtistsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalArtistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalArtistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalArtistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<int> albumCount = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalArtistsCompanion(
                id: id,
                serverId: serverId,
                name: name,
                albumCount: albumCount,
                nameKey: nameKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String serverId,
                required String name,
                Value<int> albumCount = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalArtistsCompanion.insert(
                id: id,
                serverId: serverId,
                name: name,
                albumCount: albumCount,
                nameKey: nameKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalArtistsTable, LocalArtist>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $LocalArtistsTable,
                    LocalArtist
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalArtistsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $LocalArtistsTable,
      LocalArtist,
      $$LocalArtistsTableFilterComposer,
      $$LocalArtistsTableOrderingComposer,
      $$LocalArtistsTableAnnotationComposer,
      $$LocalArtistsTableCreateCompanionBuilder,
      $$LocalArtistsTableUpdateCompanionBuilder,
      (
        LocalArtist,
        BaseReferences<_$LocalMusicDatabase, $LocalArtistsTable, LocalArtist>,
      ),
      LocalArtist,
      PrefetchHooks Function()
    >;
typedef $$LocalGenresTableCreateCompanionBuilder =
    LocalGenresCompanion Function({
      required String id,
      required String serverId,
      required String name,
      Value<String> nameKey,
      Value<int> rowid,
    });
typedef $$LocalGenresTableUpdateCompanionBuilder =
    LocalGenresCompanion Function({
      Value<String> id,
      Value<String> serverId,
      Value<String> name,
      Value<String> nameKey,
      Value<int> rowid,
    });

class $$LocalGenresTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $LocalGenresTable> {
  $$LocalGenresTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalGenresTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $LocalGenresTable> {
  $$LocalGenresTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalGenresTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $LocalGenresTable> {
  $$LocalGenresTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get nameKey =>
      $composableBuilder(column: $table.nameKey, builder: (column) => column);
}

class $$LocalGenresTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $LocalGenresTable,
          LocalGenre,
          $$LocalGenresTableFilterComposer,
          $$LocalGenresTableOrderingComposer,
          $$LocalGenresTableAnnotationComposer,
          $$LocalGenresTableCreateCompanionBuilder,
          $$LocalGenresTableUpdateCompanionBuilder,
          (
            LocalGenre,
            BaseReferences<_$LocalMusicDatabase, $LocalGenresTable, LocalGenre>,
          ),
          LocalGenre,
          PrefetchHooks Function()
        > {
  $$LocalGenresTableTableManager(
    _$LocalMusicDatabase db,
    $LocalGenresTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalGenresTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalGenresTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalGenresTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalGenresCompanion(
                id: id,
                serverId: serverId,
                name: name,
                nameKey: nameKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String serverId,
                required String name,
                Value<String> nameKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalGenresCompanion.insert(
                id: id,
                serverId: serverId,
                name: name,
                nameKey: nameKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalGenresTable, LocalGenre>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $LocalGenresTable,
                    LocalGenre
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalGenresTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $LocalGenresTable,
      LocalGenre,
      $$LocalGenresTableFilterComposer,
      $$LocalGenresTableOrderingComposer,
      $$LocalGenresTableAnnotationComposer,
      $$LocalGenresTableCreateCompanionBuilder,
      $$LocalGenresTableUpdateCompanionBuilder,
      (
        LocalGenre,
        BaseReferences<_$LocalMusicDatabase, $LocalGenresTable, LocalGenre>,
      ),
      LocalGenre,
      PrefetchHooks Function()
    >;
typedef $$LocalTrackGenresTableCreateCompanionBuilder =
    LocalTrackGenresCompanion Function({
      required String trackId,
      required String genreId,
      required String serverId,
      Value<int> rowid,
    });
typedef $$LocalTrackGenresTableUpdateCompanionBuilder =
    LocalTrackGenresCompanion Function({
      Value<String> trackId,
      Value<String> genreId,
      Value<String> serverId,
      Value<int> rowid,
    });

class $$LocalTrackGenresTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $LocalTrackGenresTable> {
  $$LocalTrackGenresTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get genreId => $composableBuilder(
    column: $table.genreId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalTrackGenresTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $LocalTrackGenresTable> {
  $$LocalTrackGenresTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get genreId => $composableBuilder(
    column: $table.genreId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalTrackGenresTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $LocalTrackGenresTable> {
  $$LocalTrackGenresTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get genreId =>
      $composableBuilder(column: $table.genreId, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);
}

class $$LocalTrackGenresTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $LocalTrackGenresTable,
          LocalTrackGenre,
          $$LocalTrackGenresTableFilterComposer,
          $$LocalTrackGenresTableOrderingComposer,
          $$LocalTrackGenresTableAnnotationComposer,
          $$LocalTrackGenresTableCreateCompanionBuilder,
          $$LocalTrackGenresTableUpdateCompanionBuilder,
          (
            LocalTrackGenre,
            BaseReferences<
              _$LocalMusicDatabase,
              $LocalTrackGenresTable,
              LocalTrackGenre
            >,
          ),
          LocalTrackGenre,
          PrefetchHooks Function()
        > {
  $$LocalTrackGenresTableTableManager(
    _$LocalMusicDatabase db,
    $LocalTrackGenresTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalTrackGenresTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalTrackGenresTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalTrackGenresTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> trackId = const Value.absent(),
                Value<String> genreId = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalTrackGenresCompanion(
                trackId: trackId,
                genreId: genreId,
                serverId: serverId,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String trackId,
                required String genreId,
                required String serverId,
                Value<int> rowid = const Value.absent(),
              }) => LocalTrackGenresCompanion.insert(
                trackId: trackId,
                genreId: genreId,
                serverId: serverId,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalTrackGenresTable, LocalTrackGenre>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $LocalTrackGenresTable,
                    LocalTrackGenre
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalTrackGenresTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $LocalTrackGenresTable,
      LocalTrackGenre,
      $$LocalTrackGenresTableFilterComposer,
      $$LocalTrackGenresTableOrderingComposer,
      $$LocalTrackGenresTableAnnotationComposer,
      $$LocalTrackGenresTableCreateCompanionBuilder,
      $$LocalTrackGenresTableUpdateCompanionBuilder,
      (
        LocalTrackGenre,
        BaseReferences<
          _$LocalMusicDatabase,
          $LocalTrackGenresTable,
          LocalTrackGenre
        >,
      ),
      LocalTrackGenre,
      PrefetchHooks Function()
    >;
typedef $$LocalFavoritesTableCreateCompanionBuilder =
    LocalFavoritesCompanion Function({
      required String itemId,
      required String serverId,
      required String itemType,
      Value<DateTime> createdAt,
      Value<String?> itemJson,
      Value<int> rowid,
    });
typedef $$LocalFavoritesTableUpdateCompanionBuilder =
    LocalFavoritesCompanion Function({
      Value<String> itemId,
      Value<String> serverId,
      Value<String> itemType,
      Value<DateTime> createdAt,
      Value<String?> itemJson,
      Value<int> rowid,
    });

class $$LocalFavoritesTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $LocalFavoritesTable> {
  $$LocalFavoritesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemType => $composableBuilder(
    column: $table.itemType,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalFavoritesTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $LocalFavoritesTable> {
  $$LocalFavoritesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemType => $composableBuilder(
    column: $table.itemType,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalFavoritesTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $LocalFavoritesTable> {
  $$LocalFavoritesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get itemType =>
      $composableBuilder(column: $table.itemType, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get itemJson =>
      $composableBuilder(column: $table.itemJson, builder: (column) => column);
}

class $$LocalFavoritesTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $LocalFavoritesTable,
          LocalFavorite,
          $$LocalFavoritesTableFilterComposer,
          $$LocalFavoritesTableOrderingComposer,
          $$LocalFavoritesTableAnnotationComposer,
          $$LocalFavoritesTableCreateCompanionBuilder,
          $$LocalFavoritesTableUpdateCompanionBuilder,
          (
            LocalFavorite,
            BaseReferences<
              _$LocalMusicDatabase,
              $LocalFavoritesTable,
              LocalFavorite
            >,
          ),
          LocalFavorite,
          PrefetchHooks Function()
        > {
  $$LocalFavoritesTableTableManager(
    _$LocalMusicDatabase db,
    $LocalFavoritesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalFavoritesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalFavoritesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalFavoritesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> itemId = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> itemType = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String?> itemJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalFavoritesCompanion(
                itemId: itemId,
                serverId: serverId,
                itemType: itemType,
                createdAt: createdAt,
                itemJson: itemJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String itemId,
                required String serverId,
                required String itemType,
                Value<DateTime> createdAt = const Value.absent(),
                Value<String?> itemJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalFavoritesCompanion.insert(
                itemId: itemId,
                serverId: serverId,
                itemType: itemType,
                createdAt: createdAt,
                itemJson: itemJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalFavoritesTable, LocalFavorite>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $LocalFavoritesTable,
                    LocalFavorite
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalFavoritesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $LocalFavoritesTable,
      LocalFavorite,
      $$LocalFavoritesTableFilterComposer,
      $$LocalFavoritesTableOrderingComposer,
      $$LocalFavoritesTableAnnotationComposer,
      $$LocalFavoritesTableCreateCompanionBuilder,
      $$LocalFavoritesTableUpdateCompanionBuilder,
      (
        LocalFavorite,
        BaseReferences<
          _$LocalMusicDatabase,
          $LocalFavoritesTable,
          LocalFavorite
        >,
      ),
      LocalFavorite,
      PrefetchHooks Function()
    >;
typedef $$LocalPlaylistsTableCreateCompanionBuilder =
    LocalPlaylistsCompanion Function({
      required String id,
      required String serverId,
      required String name,
      Value<DateTime> createdAt,
      Value<String> nameKey,
      Value<String?> sourcePath,
      Value<DateTime?> sourceModifiedAt,
      Value<int> rowid,
    });
typedef $$LocalPlaylistsTableUpdateCompanionBuilder =
    LocalPlaylistsCompanion Function({
      Value<String> id,
      Value<String> serverId,
      Value<String> name,
      Value<DateTime> createdAt,
      Value<String> nameKey,
      Value<String?> sourcePath,
      Value<DateTime?> sourceModifiedAt,
      Value<int> rowid,
    });

class $$LocalPlaylistsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $LocalPlaylistsTable> {
  $$LocalPlaylistsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get sourceModifiedAt => $composableBuilder(
    column: $table.sourceModifiedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalPlaylistsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $LocalPlaylistsTable> {
  $$LocalPlaylistsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get createdAt => $composableBuilder(
    column: $table.createdAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get sourceModifiedAt => $composableBuilder(
    column: $table.sourceModifiedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalPlaylistsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $LocalPlaylistsTable> {
  $$LocalPlaylistsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<DateTime> get createdAt =>
      $composableBuilder(column: $table.createdAt, builder: (column) => column);

  GeneratedColumn<String> get nameKey =>
      $composableBuilder(column: $table.nameKey, builder: (column) => column);

  GeneratedColumn<String> get sourcePath => $composableBuilder(
    column: $table.sourcePath,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get sourceModifiedAt => $composableBuilder(
    column: $table.sourceModifiedAt,
    builder: (column) => column,
  );
}

class $$LocalPlaylistsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $LocalPlaylistsTable,
          LocalPlaylist,
          $$LocalPlaylistsTableFilterComposer,
          $$LocalPlaylistsTableOrderingComposer,
          $$LocalPlaylistsTableAnnotationComposer,
          $$LocalPlaylistsTableCreateCompanionBuilder,
          $$LocalPlaylistsTableUpdateCompanionBuilder,
          (
            LocalPlaylist,
            BaseReferences<
              _$LocalMusicDatabase,
              $LocalPlaylistsTable,
              LocalPlaylist
            >,
          ),
          LocalPlaylist,
          PrefetchHooks Function()
        > {
  $$LocalPlaylistsTableTableManager(
    _$LocalMusicDatabase db,
    $LocalPlaylistsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalPlaylistsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalPlaylistsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LocalPlaylistsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<String?> sourcePath = const Value.absent(),
                Value<DateTime?> sourceModifiedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPlaylistsCompanion(
                id: id,
                serverId: serverId,
                name: name,
                createdAt: createdAt,
                nameKey: nameKey,
                sourcePath: sourcePath,
                sourceModifiedAt: sourceModifiedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String id,
                required String serverId,
                required String name,
                Value<DateTime> createdAt = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<String?> sourcePath = const Value.absent(),
                Value<DateTime?> sourceModifiedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPlaylistsCompanion.insert(
                id: id,
                serverId: serverId,
                name: name,
                createdAt: createdAt,
                nameKey: nameKey,
                sourcePath: sourcePath,
                sourceModifiedAt: sourceModifiedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalPlaylistsTable, LocalPlaylist>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $LocalPlaylistsTable,
                    LocalPlaylist
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalPlaylistsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $LocalPlaylistsTable,
      LocalPlaylist,
      $$LocalPlaylistsTableFilterComposer,
      $$LocalPlaylistsTableOrderingComposer,
      $$LocalPlaylistsTableAnnotationComposer,
      $$LocalPlaylistsTableCreateCompanionBuilder,
      $$LocalPlaylistsTableUpdateCompanionBuilder,
      (
        LocalPlaylist,
        BaseReferences<
          _$LocalMusicDatabase,
          $LocalPlaylistsTable,
          LocalPlaylist
        >,
      ),
      LocalPlaylist,
      PrefetchHooks Function()
    >;
typedef $$LocalPlaylistTracksTableCreateCompanionBuilder =
    LocalPlaylistTracksCompanion Function({
      required String playlistId,
      required String trackId,
      required String serverId,
      Value<int> position,
      Value<int> rowid,
    });
typedef $$LocalPlaylistTracksTableUpdateCompanionBuilder =
    LocalPlaylistTracksCompanion Function({
      Value<String> playlistId,
      Value<String> trackId,
      Value<String> serverId,
      Value<int> position,
      Value<int> rowid,
    });

class $$LocalPlaylistTracksTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $LocalPlaylistTracksTable> {
  $$LocalPlaylistTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LocalPlaylistTracksTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $LocalPlaylistTracksTable> {
  $$LocalPlaylistTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LocalPlaylistTracksTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $LocalPlaylistTracksTable> {
  $$LocalPlaylistTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get playlistId => $composableBuilder(
    column: $table.playlistId,
    builder: (column) => column,
  );

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);
}

class $$LocalPlaylistTracksTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $LocalPlaylistTracksTable,
          LocalPlaylistTrack,
          $$LocalPlaylistTracksTableFilterComposer,
          $$LocalPlaylistTracksTableOrderingComposer,
          $$LocalPlaylistTracksTableAnnotationComposer,
          $$LocalPlaylistTracksTableCreateCompanionBuilder,
          $$LocalPlaylistTracksTableUpdateCompanionBuilder,
          (
            LocalPlaylistTrack,
            BaseReferences<
              _$LocalMusicDatabase,
              $LocalPlaylistTracksTable,
              LocalPlaylistTrack
            >,
          ),
          LocalPlaylistTrack,
          PrefetchHooks Function()
        > {
  $$LocalPlaylistTracksTableTableManager(
    _$LocalMusicDatabase db,
    $LocalPlaylistTracksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LocalPlaylistTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LocalPlaylistTracksTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$LocalPlaylistTracksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> playlistId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPlaylistTracksCompanion(
                playlistId: playlistId,
                trackId: trackId,
                serverId: serverId,
                position: position,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String playlistId,
                required String trackId,
                required String serverId,
                Value<int> position = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LocalPlaylistTracksCompanion.insert(
                playlistId: playlistId,
                trackId: trackId,
                serverId: serverId,
                position: position,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LocalPlaylistTracksTable, LocalPlaylistTrack>(
                    table,
                  ),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $LocalPlaylistTracksTable,
                    LocalPlaylistTrack
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LocalPlaylistTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $LocalPlaylistTracksTable,
      LocalPlaylistTrack,
      $$LocalPlaylistTracksTableFilterComposer,
      $$LocalPlaylistTracksTableOrderingComposer,
      $$LocalPlaylistTracksTableAnnotationComposer,
      $$LocalPlaylistTracksTableCreateCompanionBuilder,
      $$LocalPlaylistTracksTableUpdateCompanionBuilder,
      (
        LocalPlaylistTrack,
        BaseReferences<
          _$LocalMusicDatabase,
          $LocalPlaylistTracksTable,
          LocalPlaylistTrack
        >,
      ),
      LocalPlaylistTrack,
      PrefetchHooks Function()
    >;
typedef $$PlayEventsTableCreateCompanionBuilder =
    PlayEventsCompanion Function({
      Value<int> id,
      required String serverId,
      required String trackId,
      Value<String?> title,
      Value<String?> albumId,
      Value<String?> artistId,
      Value<String?> artistName,
      Value<String> genres,
      Value<int?> productionYear,
      required DateTime startedAt,
      Value<int> playedMs,
      Value<int?> durationMs,
      Value<bool> completed,
      Value<bool> skipped,
    });
typedef $$PlayEventsTableUpdateCompanionBuilder =
    PlayEventsCompanion Function({
      Value<int> id,
      Value<String> serverId,
      Value<String> trackId,
      Value<String?> title,
      Value<String?> albumId,
      Value<String?> artistId,
      Value<String?> artistName,
      Value<String> genres,
      Value<int?> productionYear,
      Value<DateTime> startedAt,
      Value<int> playedMs,
      Value<int?> durationMs,
      Value<bool> completed,
      Value<bool> skipped,
    });

class $$PlayEventsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $PlayEventsTable> {
  $$PlayEventsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get genres => $composableBuilder(
    column: $table.genres,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get productionYear => $composableBuilder(
    column: $table.productionYear,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playedMs => $composableBuilder(
    column: $table.playedMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PlayEventsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $PlayEventsTable> {
  $$PlayEventsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get genres => $composableBuilder(
    column: $table.genres,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get productionYear => $composableBuilder(
    column: $table.productionYear,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playedMs => $composableBuilder(
    column: $table.playedMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get completed => $composableBuilder(
    column: $table.completed,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get skipped => $composableBuilder(
    column: $table.skipped,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PlayEventsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $PlayEventsTable> {
  $$PlayEventsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get genres =>
      $composableBuilder(column: $table.genres, builder: (column) => column);

  GeneratedColumn<int> get productionYear => $composableBuilder(
    column: $table.productionYear,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get playedMs =>
      $composableBuilder(column: $table.playedMs, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get completed =>
      $composableBuilder(column: $table.completed, builder: (column) => column);

  GeneratedColumn<bool> get skipped =>
      $composableBuilder(column: $table.skipped, builder: (column) => column);
}

class $$PlayEventsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $PlayEventsTable,
          PlayEventRow,
          $$PlayEventsTableFilterComposer,
          $$PlayEventsTableOrderingComposer,
          $$PlayEventsTableAnnotationComposer,
          $$PlayEventsTableCreateCompanionBuilder,
          $$PlayEventsTableUpdateCompanionBuilder,
          (
            PlayEventRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $PlayEventsTable,
              PlayEventRow
            >,
          ),
          PlayEventRow,
          PrefetchHooks Function()
        > {
  $$PlayEventsTableTableManager(_$LocalMusicDatabase db, $PlayEventsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PlayEventsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PlayEventsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PlayEventsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String?> title = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<String> genres = const Value.absent(),
                Value<int?> productionYear = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<int> playedMs = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<bool> skipped = const Value.absent(),
              }) => PlayEventsCompanion(
                id: id,
                serverId: serverId,
                trackId: trackId,
                title: title,
                albumId: albumId,
                artistId: artistId,
                artistName: artistName,
                genres: genres,
                productionYear: productionYear,
                startedAt: startedAt,
                playedMs: playedMs,
                durationMs: durationMs,
                completed: completed,
                skipped: skipped,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String serverId,
                required String trackId,
                Value<String?> title = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<String> genres = const Value.absent(),
                Value<int?> productionYear = const Value.absent(),
                required DateTime startedAt,
                Value<int> playedMs = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<bool> completed = const Value.absent(),
                Value<bool> skipped = const Value.absent(),
              }) => PlayEventsCompanion.insert(
                id: id,
                serverId: serverId,
                trackId: trackId,
                title: title,
                albumId: albumId,
                artistId: artistId,
                artistName: artistName,
                genres: genres,
                productionYear: productionYear,
                startedAt: startedAt,
                playedMs: playedMs,
                durationMs: durationMs,
                completed: completed,
                skipped: skipped,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PlayEventsTable, PlayEventRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $PlayEventsTable,
                    PlayEventRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PlayEventsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $PlayEventsTable,
      PlayEventRow,
      $$PlayEventsTableFilterComposer,
      $$PlayEventsTableOrderingComposer,
      $$PlayEventsTableAnnotationComposer,
      $$PlayEventsTableCreateCompanionBuilder,
      $$PlayEventsTableUpdateCompanionBuilder,
      (
        PlayEventRow,
        BaseReferences<_$LocalMusicDatabase, $PlayEventsTable, PlayEventRow>,
      ),
      PlayEventRow,
      PrefetchHooks Function()
    >;
typedef $$DownloadsTableCreateCompanionBuilder =
    DownloadsCompanion Function({
      required String serverId,
      required String itemId,
      required String trackJson,
      Value<String?> albumId,
      required String format,
      required String ext,
      Value<int?> bitrate,
      Value<String?> qualityLabel,
      Value<String?> codec,
      Value<int?> size,
      required DateTime downloadedAt,
      Value<bool> automatic,
      Value<bool> forPlaylist,
      Value<int> rowid,
    });
typedef $$DownloadsTableUpdateCompanionBuilder =
    DownloadsCompanion Function({
      Value<String> serverId,
      Value<String> itemId,
      Value<String> trackJson,
      Value<String?> albumId,
      Value<String> format,
      Value<String> ext,
      Value<int?> bitrate,
      Value<String?> qualityLabel,
      Value<String?> codec,
      Value<int?> size,
      Value<DateTime> downloadedAt,
      Value<bool> automatic,
      Value<bool> forPlaylist,
      Value<int> rowid,
    });

class $$DownloadsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $DownloadsTable> {
  $$DownloadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackJson => $composableBuilder(
    column: $table.trackJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get ext => $composableBuilder(
    column: $table.ext,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get bitrate => $composableBuilder(
    column: $table.bitrate,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get qualityLabel => $composableBuilder(
    column: $table.qualityLabel,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get codec => $composableBuilder(
    column: $table.codec,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get automatic => $composableBuilder(
    column: $table.automatic,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get forPlaylist => $composableBuilder(
    column: $table.forPlaylist,
    builder: (column) => ColumnFilters(column),
  );
}

class $$DownloadsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $DownloadsTable> {
  $$DownloadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackJson => $composableBuilder(
    column: $table.trackJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get format => $composableBuilder(
    column: $table.format,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get ext => $composableBuilder(
    column: $table.ext,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get bitrate => $composableBuilder(
    column: $table.bitrate,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get qualityLabel => $composableBuilder(
    column: $table.qualityLabel,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get codec => $composableBuilder(
    column: $table.codec,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get size => $composableBuilder(
    column: $table.size,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get automatic => $composableBuilder(
    column: $table.automatic,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get forPlaylist => $composableBuilder(
    column: $table.forPlaylist,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$DownloadsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $DownloadsTable> {
  $$DownloadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get trackJson =>
      $composableBuilder(column: $table.trackJson, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get format =>
      $composableBuilder(column: $table.format, builder: (column) => column);

  GeneratedColumn<String> get ext =>
      $composableBuilder(column: $table.ext, builder: (column) => column);

  GeneratedColumn<int> get bitrate =>
      $composableBuilder(column: $table.bitrate, builder: (column) => column);

  GeneratedColumn<String> get qualityLabel => $composableBuilder(
    column: $table.qualityLabel,
    builder: (column) => column,
  );

  GeneratedColumn<String> get codec =>
      $composableBuilder(column: $table.codec, builder: (column) => column);

  GeneratedColumn<int> get size =>
      $composableBuilder(column: $table.size, builder: (column) => column);

  GeneratedColumn<DateTime> get downloadedAt => $composableBuilder(
    column: $table.downloadedAt,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get automatic =>
      $composableBuilder(column: $table.automatic, builder: (column) => column);

  GeneratedColumn<bool> get forPlaylist => $composableBuilder(
    column: $table.forPlaylist,
    builder: (column) => column,
  );
}

class $$DownloadsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $DownloadsTable,
          DownloadRow,
          $$DownloadsTableFilterComposer,
          $$DownloadsTableOrderingComposer,
          $$DownloadsTableAnnotationComposer,
          $$DownloadsTableCreateCompanionBuilder,
          $$DownloadsTableUpdateCompanionBuilder,
          (
            DownloadRow,
            BaseReferences<_$LocalMusicDatabase, $DownloadsTable, DownloadRow>,
          ),
          DownloadRow,
          PrefetchHooks Function()
        > {
  $$DownloadsTableTableManager(_$LocalMusicDatabase db, $DownloadsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$DownloadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$DownloadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$DownloadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> trackJson = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<String> format = const Value.absent(),
                Value<String> ext = const Value.absent(),
                Value<int?> bitrate = const Value.absent(),
                Value<String?> qualityLabel = const Value.absent(),
                Value<String?> codec = const Value.absent(),
                Value<int?> size = const Value.absent(),
                Value<DateTime> downloadedAt = const Value.absent(),
                Value<bool> automatic = const Value.absent(),
                Value<bool> forPlaylist = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion(
                serverId: serverId,
                itemId: itemId,
                trackJson: trackJson,
                albumId: albumId,
                format: format,
                ext: ext,
                bitrate: bitrate,
                qualityLabel: qualityLabel,
                codec: codec,
                size: size,
                downloadedAt: downloadedAt,
                automatic: automatic,
                forPlaylist: forPlaylist,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String itemId,
                required String trackJson,
                Value<String?> albumId = const Value.absent(),
                required String format,
                required String ext,
                Value<int?> bitrate = const Value.absent(),
                Value<String?> qualityLabel = const Value.absent(),
                Value<String?> codec = const Value.absent(),
                Value<int?> size = const Value.absent(),
                required DateTime downloadedAt,
                Value<bool> automatic = const Value.absent(),
                Value<bool> forPlaylist = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => DownloadsCompanion.insert(
                serverId: serverId,
                itemId: itemId,
                trackJson: trackJson,
                albumId: albumId,
                format: format,
                ext: ext,
                bitrate: bitrate,
                qualityLabel: qualityLabel,
                codec: codec,
                size: size,
                downloadedAt: downloadedAt,
                automatic: automatic,
                forPlaylist: forPlaylist,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$DownloadsTable, DownloadRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $DownloadsTable,
                    DownloadRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$DownloadsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $DownloadsTable,
      DownloadRow,
      $$DownloadsTableFilterComposer,
      $$DownloadsTableOrderingComposer,
      $$DownloadsTableAnnotationComposer,
      $$DownloadsTableCreateCompanionBuilder,
      $$DownloadsTableUpdateCompanionBuilder,
      (
        DownloadRow,
        BaseReferences<_$LocalMusicDatabase, $DownloadsTable, DownloadRow>,
      ),
      DownloadRow,
      PrefetchHooks Function()
    >;
typedef $$AlbumSnapshotsTableCreateCompanionBuilder =
    AlbumSnapshotsCompanion Function({
      required String serverId,
      required String albumId,
      required String kind,
      required String entityJson,
      required DateTime savedAt,
      Value<bool> follows,
      Value<int> leftOut,
      Value<int> rowid,
    });
typedef $$AlbumSnapshotsTableUpdateCompanionBuilder =
    AlbumSnapshotsCompanion Function({
      Value<String> serverId,
      Value<String> albumId,
      Value<String> kind,
      Value<String> entityJson,
      Value<DateTime> savedAt,
      Value<bool> follows,
      Value<int> leftOut,
      Value<int> rowid,
    });

class $$AlbumSnapshotsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $AlbumSnapshotsTable> {
  $$AlbumSnapshotsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get entityJson => $composableBuilder(
    column: $table.entityJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get savedAt => $composableBuilder(
    column: $table.savedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get follows => $composableBuilder(
    column: $table.follows,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get leftOut => $composableBuilder(
    column: $table.leftOut,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AlbumSnapshotsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $AlbumSnapshotsTable> {
  $$AlbumSnapshotsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get entityJson => $composableBuilder(
    column: $table.entityJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get savedAt => $composableBuilder(
    column: $table.savedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get follows => $composableBuilder(
    column: $table.follows,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get leftOut => $composableBuilder(
    column: $table.leftOut,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AlbumSnapshotsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $AlbumSnapshotsTable> {
  $$AlbumSnapshotsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get entityJson => $composableBuilder(
    column: $table.entityJson,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get savedAt =>
      $composableBuilder(column: $table.savedAt, builder: (column) => column);

  GeneratedColumn<bool> get follows =>
      $composableBuilder(column: $table.follows, builder: (column) => column);

  GeneratedColumn<int> get leftOut =>
      $composableBuilder(column: $table.leftOut, builder: (column) => column);
}

class $$AlbumSnapshotsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $AlbumSnapshotsTable,
          AlbumSnapshotRow,
          $$AlbumSnapshotsTableFilterComposer,
          $$AlbumSnapshotsTableOrderingComposer,
          $$AlbumSnapshotsTableAnnotationComposer,
          $$AlbumSnapshotsTableCreateCompanionBuilder,
          $$AlbumSnapshotsTableUpdateCompanionBuilder,
          (
            AlbumSnapshotRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $AlbumSnapshotsTable,
              AlbumSnapshotRow
            >,
          ),
          AlbumSnapshotRow,
          PrefetchHooks Function()
        > {
  $$AlbumSnapshotsTableTableManager(
    _$LocalMusicDatabase db,
    $AlbumSnapshotsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AlbumSnapshotsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AlbumSnapshotsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$AlbumSnapshotsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> albumId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> entityJson = const Value.absent(),
                Value<DateTime> savedAt = const Value.absent(),
                Value<bool> follows = const Value.absent(),
                Value<int> leftOut = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AlbumSnapshotsCompanion(
                serverId: serverId,
                albumId: albumId,
                kind: kind,
                entityJson: entityJson,
                savedAt: savedAt,
                follows: follows,
                leftOut: leftOut,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String albumId,
                required String kind,
                required String entityJson,
                required DateTime savedAt,
                Value<bool> follows = const Value.absent(),
                Value<int> leftOut = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AlbumSnapshotsCompanion.insert(
                serverId: serverId,
                albumId: albumId,
                kind: kind,
                entityJson: entityJson,
                savedAt: savedAt,
                follows: follows,
                leftOut: leftOut,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AlbumSnapshotsTable, AlbumSnapshotRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $AlbumSnapshotsTable,
                    AlbumSnapshotRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AlbumSnapshotsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $AlbumSnapshotsTable,
      AlbumSnapshotRow,
      $$AlbumSnapshotsTableFilterComposer,
      $$AlbumSnapshotsTableOrderingComposer,
      $$AlbumSnapshotsTableAnnotationComposer,
      $$AlbumSnapshotsTableCreateCompanionBuilder,
      $$AlbumSnapshotsTableUpdateCompanionBuilder,
      (
        AlbumSnapshotRow,
        BaseReferences<
          _$LocalMusicDatabase,
          $AlbumSnapshotsTable,
          AlbumSnapshotRow
        >,
      ),
      AlbumSnapshotRow,
      PrefetchHooks Function()
    >;
typedef $$AlbumSnapshotTracksTableCreateCompanionBuilder =
    AlbumSnapshotTracksCompanion Function({
      required String serverId,
      required String albumId,
      required int position,
      required String trackId,
      required String trackJson,
      Value<int> rowid,
    });
typedef $$AlbumSnapshotTracksTableUpdateCompanionBuilder =
    AlbumSnapshotTracksCompanion Function({
      Value<String> serverId,
      Value<String> albumId,
      Value<int> position,
      Value<String> trackId,
      Value<String> trackJson,
      Value<int> rowid,
    });

class $$AlbumSnapshotTracksTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $AlbumSnapshotTracksTable> {
  $$AlbumSnapshotTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackJson => $composableBuilder(
    column: $table.trackJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$AlbumSnapshotTracksTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $AlbumSnapshotTracksTable> {
  $$AlbumSnapshotTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackJson => $composableBuilder(
    column: $table.trackJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$AlbumSnapshotTracksTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $AlbumSnapshotTracksTable> {
  $$AlbumSnapshotTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<String> get trackJson =>
      $composableBuilder(column: $table.trackJson, builder: (column) => column);
}

class $$AlbumSnapshotTracksTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $AlbumSnapshotTracksTable,
          AlbumSnapshotTrackRow,
          $$AlbumSnapshotTracksTableFilterComposer,
          $$AlbumSnapshotTracksTableOrderingComposer,
          $$AlbumSnapshotTracksTableAnnotationComposer,
          $$AlbumSnapshotTracksTableCreateCompanionBuilder,
          $$AlbumSnapshotTracksTableUpdateCompanionBuilder,
          (
            AlbumSnapshotTrackRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $AlbumSnapshotTracksTable,
              AlbumSnapshotTrackRow
            >,
          ),
          AlbumSnapshotTrackRow,
          PrefetchHooks Function()
        > {
  $$AlbumSnapshotTracksTableTableManager(
    _$LocalMusicDatabase db,
    $AlbumSnapshotTracksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$AlbumSnapshotTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$AlbumSnapshotTracksTableOrderingComposer(
                $db: db,
                $table: table,
              ),
          createComputedFieldComposer: () =>
              $$AlbumSnapshotTracksTableAnnotationComposer(
                $db: db,
                $table: table,
              ),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> albumId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<String> trackJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => AlbumSnapshotTracksCompanion(
                serverId: serverId,
                albumId: albumId,
                position: position,
                trackId: trackId,
                trackJson: trackJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String albumId,
                required int position,
                required String trackId,
                required String trackJson,
                Value<int> rowid = const Value.absent(),
              }) => AlbumSnapshotTracksCompanion.insert(
                serverId: serverId,
                albumId: albumId,
                position: position,
                trackId: trackId,
                trackJson: trackJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$AlbumSnapshotTracksTable, AlbumSnapshotTrackRow>(
                    table,
                  ),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $AlbumSnapshotTracksTable,
                    AlbumSnapshotTrackRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$AlbumSnapshotTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $AlbumSnapshotTracksTable,
      AlbumSnapshotTrackRow,
      $$AlbumSnapshotTracksTableFilterComposer,
      $$AlbumSnapshotTracksTableOrderingComposer,
      $$AlbumSnapshotTracksTableAnnotationComposer,
      $$AlbumSnapshotTracksTableCreateCompanionBuilder,
      $$AlbumSnapshotTracksTableUpdateCompanionBuilder,
      (
        AlbumSnapshotTrackRow,
        BaseReferences<
          _$LocalMusicDatabase,
          $AlbumSnapshotTracksTable,
          AlbumSnapshotTrackRow
        >,
      ),
      AlbumSnapshotTrackRow,
      PrefetchHooks Function()
    >;
typedef $$CollectionPiecesTableCreateCompanionBuilder =
    CollectionPiecesCompanion Function({
      required String serverId,
      required String itemId,
      required String kind,
      required String mark,
      required String itemJson,
      required DateTime addedAt,
      Value<DateTime?> filledAt,
      Value<int> rowid,
    });
typedef $$CollectionPiecesTableUpdateCompanionBuilder =
    CollectionPiecesCompanion Function({
      Value<String> serverId,
      Value<String> itemId,
      Value<String> kind,
      Value<String> mark,
      Value<String> itemJson,
      Value<DateTime> addedAt,
      Value<DateTime?> filledAt,
      Value<int> rowid,
    });

class $$CollectionPiecesTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $CollectionPiecesTable> {
  $$CollectionPiecesTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get mark => $composableBuilder(
    column: $table.mark,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get filledAt => $composableBuilder(
    column: $table.filledAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CollectionPiecesTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $CollectionPiecesTable> {
  $$CollectionPiecesTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get mark => $composableBuilder(
    column: $table.mark,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get filledAt => $composableBuilder(
    column: $table.filledAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CollectionPiecesTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $CollectionPiecesTable> {
  $$CollectionPiecesTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get mark =>
      $composableBuilder(column: $table.mark, builder: (column) => column);

  GeneratedColumn<String> get itemJson =>
      $composableBuilder(column: $table.itemJson, builder: (column) => column);

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<DateTime> get filledAt =>
      $composableBuilder(column: $table.filledAt, builder: (column) => column);
}

class $$CollectionPiecesTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $CollectionPiecesTable,
          CollectionPieceRow,
          $$CollectionPiecesTableFilterComposer,
          $$CollectionPiecesTableOrderingComposer,
          $$CollectionPiecesTableAnnotationComposer,
          $$CollectionPiecesTableCreateCompanionBuilder,
          $$CollectionPiecesTableUpdateCompanionBuilder,
          (
            CollectionPieceRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $CollectionPiecesTable,
              CollectionPieceRow
            >,
          ),
          CollectionPieceRow,
          PrefetchHooks Function()
        > {
  $$CollectionPiecesTableTableManager(
    _$LocalMusicDatabase db,
    $CollectionPiecesTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollectionPiecesTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollectionPiecesTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollectionPiecesTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> mark = const Value.absent(),
                Value<String> itemJson = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<DateTime?> filledAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionPiecesCompanion(
                serverId: serverId,
                itemId: itemId,
                kind: kind,
                mark: mark,
                itemJson: itemJson,
                addedAt: addedAt,
                filledAt: filledAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String itemId,
                required String kind,
                required String mark,
                required String itemJson,
                required DateTime addedAt,
                Value<DateTime?> filledAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionPiecesCompanion.insert(
                serverId: serverId,
                itemId: itemId,
                kind: kind,
                mark: mark,
                itemJson: itemJson,
                addedAt: addedAt,
                filledAt: filledAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CollectionPiecesTable, CollectionPieceRow>(
                    table,
                  ),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $CollectionPiecesTable,
                    CollectionPieceRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CollectionPiecesTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $CollectionPiecesTable,
      CollectionPieceRow,
      $$CollectionPiecesTableFilterComposer,
      $$CollectionPiecesTableOrderingComposer,
      $$CollectionPiecesTableAnnotationComposer,
      $$CollectionPiecesTableCreateCompanionBuilder,
      $$CollectionPiecesTableUpdateCompanionBuilder,
      (
        CollectionPieceRow,
        BaseReferences<
          _$LocalMusicDatabase,
          $CollectionPiecesTable,
          CollectionPieceRow
        >,
      ),
      CollectionPieceRow,
      PrefetchHooks Function()
    >;
typedef $$CollectionItemsTableCreateCompanionBuilder =
    CollectionItemsCompanion Function({
      required String serverId,
      required String itemId,
      required String kind,
      required String name,
      Value<String?> artistId,
      Value<String?> artistName,
      Value<String?> albumId,
      Value<int?> year,
      Value<int?> playCount,
      Value<DateTime?> lastPlayedAt,
      required DateTime addedAt,
      Value<String> genres,
      required String itemJson,
      Value<String> nameKey,
      Value<int> rowid,
    });
typedef $$CollectionItemsTableUpdateCompanionBuilder =
    CollectionItemsCompanion Function({
      Value<String> serverId,
      Value<String> itemId,
      Value<String> kind,
      Value<String> name,
      Value<String?> artistId,
      Value<String?> artistName,
      Value<String?> albumId,
      Value<int?> year,
      Value<int?> playCount,
      Value<DateTime?> lastPlayedAt,
      Value<DateTime> addedAt,
      Value<String> genres,
      Value<String> itemJson,
      Value<String> nameKey,
      Value<int> rowid,
    });

class $$CollectionItemsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $CollectionItemsTable> {
  $$CollectionItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get genres => $composableBuilder(
    column: $table.genres,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnFilters(column),
  );
}

class $$CollectionItemsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $CollectionItemsTable> {
  $$CollectionItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get name => $composableBuilder(
    column: $table.name,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistId => $composableBuilder(
    column: $table.artistId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get albumId => $composableBuilder(
    column: $table.albumId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get year => $composableBuilder(
    column: $table.year,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get genres => $composableBuilder(
    column: $table.genres,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get nameKey => $composableBuilder(
    column: $table.nameKey,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$CollectionItemsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $CollectionItemsTable> {
  $$CollectionItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<String> get name =>
      $composableBuilder(column: $table.name, builder: (column) => column);

  GeneratedColumn<String> get artistId =>
      $composableBuilder(column: $table.artistId, builder: (column) => column);

  GeneratedColumn<String> get artistName => $composableBuilder(
    column: $table.artistName,
    builder: (column) => column,
  );

  GeneratedColumn<String> get albumId =>
      $composableBuilder(column: $table.albumId, builder: (column) => column);

  GeneratedColumn<int> get year =>
      $composableBuilder(column: $table.year, builder: (column) => column);

  GeneratedColumn<int> get playCount =>
      $composableBuilder(column: $table.playCount, builder: (column) => column);

  GeneratedColumn<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);

  GeneratedColumn<String> get genres =>
      $composableBuilder(column: $table.genres, builder: (column) => column);

  GeneratedColumn<String> get itemJson =>
      $composableBuilder(column: $table.itemJson, builder: (column) => column);

  GeneratedColumn<String> get nameKey =>
      $composableBuilder(column: $table.nameKey, builder: (column) => column);
}

class $$CollectionItemsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $CollectionItemsTable,
          CollectionItemRow,
          $$CollectionItemsTableFilterComposer,
          $$CollectionItemsTableOrderingComposer,
          $$CollectionItemsTableAnnotationComposer,
          $$CollectionItemsTableCreateCompanionBuilder,
          $$CollectionItemsTableUpdateCompanionBuilder,
          (
            CollectionItemRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $CollectionItemsTable,
              CollectionItemRow
            >,
          ),
          CollectionItemRow,
          PrefetchHooks Function()
        > {
  $$CollectionItemsTableTableManager(
    _$LocalMusicDatabase db,
    $CollectionItemsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$CollectionItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$CollectionItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$CollectionItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<String> name = const Value.absent(),
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<int?> playCount = const Value.absent(),
                Value<DateTime?> lastPlayedAt = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<String> genres = const Value.absent(),
                Value<String> itemJson = const Value.absent(),
                Value<String> nameKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionItemsCompanion(
                serverId: serverId,
                itemId: itemId,
                kind: kind,
                name: name,
                artistId: artistId,
                artistName: artistName,
                albumId: albumId,
                year: year,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                addedAt: addedAt,
                genres: genres,
                itemJson: itemJson,
                nameKey: nameKey,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String itemId,
                required String kind,
                required String name,
                Value<String?> artistId = const Value.absent(),
                Value<String?> artistName = const Value.absent(),
                Value<String?> albumId = const Value.absent(),
                Value<int?> year = const Value.absent(),
                Value<int?> playCount = const Value.absent(),
                Value<DateTime?> lastPlayedAt = const Value.absent(),
                required DateTime addedAt,
                Value<String> genres = const Value.absent(),
                required String itemJson,
                Value<String> nameKey = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => CollectionItemsCompanion.insert(
                serverId: serverId,
                itemId: itemId,
                kind: kind,
                name: name,
                artistId: artistId,
                artistName: artistName,
                albumId: albumId,
                year: year,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                addedAt: addedAt,
                genres: genres,
                itemJson: itemJson,
                nameKey: nameKey,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$CollectionItemsTable, CollectionItemRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $CollectionItemsTable,
                    CollectionItemRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$CollectionItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $CollectionItemsTable,
      CollectionItemRow,
      $$CollectionItemsTableFilterComposer,
      $$CollectionItemsTableOrderingComposer,
      $$CollectionItemsTableAnnotationComposer,
      $$CollectionItemsTableCreateCompanionBuilder,
      $$CollectionItemsTableUpdateCompanionBuilder,
      (
        CollectionItemRow,
        BaseReferences<
          _$LocalMusicDatabase,
          $CollectionItemsTable,
          CollectionItemRow
        >,
      ),
      CollectionItemRow,
      PrefetchHooks Function()
    >;
typedef $$QueuedDownloadsTableCreateCompanionBuilder =
    QueuedDownloadsCompanion Function({
      required String serverId,
      required String batchId,
      required String trackId,
      required int position,
      required String trackJson,
      Value<String?> batchName,
      Value<String?> collectionJson,
      Value<bool> onMobile,
      required DateTime queuedAt,
      Value<int> rowid,
    });
typedef $$QueuedDownloadsTableUpdateCompanionBuilder =
    QueuedDownloadsCompanion Function({
      Value<String> serverId,
      Value<String> batchId,
      Value<String> trackId,
      Value<int> position,
      Value<String> trackJson,
      Value<String?> batchName,
      Value<String?> collectionJson,
      Value<bool> onMobile,
      Value<DateTime> queuedAt,
      Value<int> rowid,
    });

class $$QueuedDownloadsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $QueuedDownloadsTable> {
  $$QueuedDownloadsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackJson => $composableBuilder(
    column: $table.trackJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get batchName => $composableBuilder(
    column: $table.batchName,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get collectionJson => $composableBuilder(
    column: $table.collectionJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get onMobile => $composableBuilder(
    column: $table.onMobile,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get queuedAt => $composableBuilder(
    column: $table.queuedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$QueuedDownloadsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $QueuedDownloadsTable> {
  $$QueuedDownloadsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get batchId => $composableBuilder(
    column: $table.batchId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackJson => $composableBuilder(
    column: $table.trackJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get batchName => $composableBuilder(
    column: $table.batchName,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get collectionJson => $composableBuilder(
    column: $table.collectionJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get onMobile => $composableBuilder(
    column: $table.onMobile,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get queuedAt => $composableBuilder(
    column: $table.queuedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$QueuedDownloadsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $QueuedDownloadsTable> {
  $$QueuedDownloadsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get batchId =>
      $composableBuilder(column: $table.batchId, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get trackJson =>
      $composableBuilder(column: $table.trackJson, builder: (column) => column);

  GeneratedColumn<String> get batchName =>
      $composableBuilder(column: $table.batchName, builder: (column) => column);

  GeneratedColumn<String> get collectionJson => $composableBuilder(
    column: $table.collectionJson,
    builder: (column) => column,
  );

  GeneratedColumn<bool> get onMobile =>
      $composableBuilder(column: $table.onMobile, builder: (column) => column);

  GeneratedColumn<DateTime> get queuedAt =>
      $composableBuilder(column: $table.queuedAt, builder: (column) => column);
}

class $$QueuedDownloadsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $QueuedDownloadsTable,
          QueuedDownloadRow,
          $$QueuedDownloadsTableFilterComposer,
          $$QueuedDownloadsTableOrderingComposer,
          $$QueuedDownloadsTableAnnotationComposer,
          $$QueuedDownloadsTableCreateCompanionBuilder,
          $$QueuedDownloadsTableUpdateCompanionBuilder,
          (
            QueuedDownloadRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $QueuedDownloadsTable,
              QueuedDownloadRow
            >,
          ),
          QueuedDownloadRow,
          PrefetchHooks Function()
        > {
  $$QueuedDownloadsTableTableManager(
    _$LocalMusicDatabase db,
    $QueuedDownloadsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$QueuedDownloadsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$QueuedDownloadsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$QueuedDownloadsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> batchId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> trackJson = const Value.absent(),
                Value<String?> batchName = const Value.absent(),
                Value<String?> collectionJson = const Value.absent(),
                Value<bool> onMobile = const Value.absent(),
                Value<DateTime> queuedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => QueuedDownloadsCompanion(
                serverId: serverId,
                batchId: batchId,
                trackId: trackId,
                position: position,
                trackJson: trackJson,
                batchName: batchName,
                collectionJson: collectionJson,
                onMobile: onMobile,
                queuedAt: queuedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String batchId,
                required String trackId,
                required int position,
                required String trackJson,
                Value<String?> batchName = const Value.absent(),
                Value<String?> collectionJson = const Value.absent(),
                Value<bool> onMobile = const Value.absent(),
                required DateTime queuedAt,
                Value<int> rowid = const Value.absent(),
              }) => QueuedDownloadsCompanion.insert(
                serverId: serverId,
                batchId: batchId,
                trackId: trackId,
                position: position,
                trackJson: trackJson,
                batchName: batchName,
                collectionJson: collectionJson,
                onMobile: onMobile,
                queuedAt: queuedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$QueuedDownloadsTable, QueuedDownloadRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $QueuedDownloadsTable,
                    QueuedDownloadRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$QueuedDownloadsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $QueuedDownloadsTable,
      QueuedDownloadRow,
      $$QueuedDownloadsTableFilterComposer,
      $$QueuedDownloadsTableOrderingComposer,
      $$QueuedDownloadsTableAnnotationComposer,
      $$QueuedDownloadsTableCreateCompanionBuilder,
      $$QueuedDownloadsTableUpdateCompanionBuilder,
      (
        QueuedDownloadRow,
        BaseReferences<
          _$LocalMusicDatabase,
          $QueuedDownloadsTable,
          QueuedDownloadRow
        >,
      ),
      QueuedDownloadRow,
      PrefetchHooks Function()
    >;
typedef $$UnsentPlaysTableCreateCompanionBuilder =
    UnsentPlaysCompanion Function({
      Value<int> id,
      required String serverId,
      required String trackId,
      required DateTime startedAt,
      required int playedMs,
      Value<int?> durationMs,
    });
typedef $$UnsentPlaysTableUpdateCompanionBuilder =
    UnsentPlaysCompanion Function({
      Value<int> id,
      Value<String> serverId,
      Value<String> trackId,
      Value<DateTime> startedAt,
      Value<int> playedMs,
      Value<int?> durationMs,
    });

class $$UnsentPlaysTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $UnsentPlaysTable> {
  $$UnsentPlaysTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playedMs => $composableBuilder(
    column: $table.playedMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UnsentPlaysTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $UnsentPlaysTable> {
  $$UnsentPlaysTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<int> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get startedAt => $composableBuilder(
    column: $table.startedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playedMs => $composableBuilder(
    column: $table.playedMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UnsentPlaysTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $UnsentPlaysTable> {
  $$UnsentPlaysTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<int> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<DateTime> get startedAt =>
      $composableBuilder(column: $table.startedAt, builder: (column) => column);

  GeneratedColumn<int> get playedMs =>
      $composableBuilder(column: $table.playedMs, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );
}

class $$UnsentPlaysTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $UnsentPlaysTable,
          UnsentPlayRow,
          $$UnsentPlaysTableFilterComposer,
          $$UnsentPlaysTableOrderingComposer,
          $$UnsentPlaysTableAnnotationComposer,
          $$UnsentPlaysTableCreateCompanionBuilder,
          $$UnsentPlaysTableUpdateCompanionBuilder,
          (
            UnsentPlayRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $UnsentPlaysTable,
              UnsentPlayRow
            >,
          ),
          UnsentPlayRow,
          PrefetchHooks Function()
        > {
  $$UnsentPlaysTableTableManager(
    _$LocalMusicDatabase db,
    $UnsentPlaysTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UnsentPlaysTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UnsentPlaysTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UnsentPlaysTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                Value<String> serverId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<DateTime> startedAt = const Value.absent(),
                Value<int> playedMs = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
              }) => UnsentPlaysCompanion(
                id: id,
                serverId: serverId,
                trackId: trackId,
                startedAt: startedAt,
                playedMs: playedMs,
                durationMs: durationMs,
              ),
          createCompanionCallback:
              ({
                Value<int> id = const Value.absent(),
                required String serverId,
                required String trackId,
                required DateTime startedAt,
                required int playedMs,
                Value<int?> durationMs = const Value.absent(),
              }) => UnsentPlaysCompanion.insert(
                id: id,
                serverId: serverId,
                trackId: trackId,
                startedAt: startedAt,
                playedMs: playedMs,
                durationMs: durationMs,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UnsentPlaysTable, UnsentPlayRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $UnsentPlaysTable,
                    UnsentPlayRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UnsentPlaysTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $UnsentPlaysTable,
      UnsentPlayRow,
      $$UnsentPlaysTableFilterComposer,
      $$UnsentPlaysTableOrderingComposer,
      $$UnsentPlaysTableAnnotationComposer,
      $$UnsentPlaysTableCreateCompanionBuilder,
      $$UnsentPlaysTableUpdateCompanionBuilder,
      (
        UnsentPlayRow,
        BaseReferences<_$LocalMusicDatabase, $UnsentPlaysTable, UnsentPlayRow>,
      ),
      UnsentPlayRow,
      PrefetchHooks Function()
    >;
typedef $$UnsentHeartsTableCreateCompanionBuilder =
    UnsentHeartsCompanion Function({
      required String serverId,
      required String itemId,
      required bool favourite,
      required String itemJson,
      required DateTime changedAt,
      Value<int> rowid,
    });
typedef $$UnsentHeartsTableUpdateCompanionBuilder =
    UnsentHeartsCompanion Function({
      Value<String> serverId,
      Value<String> itemId,
      Value<bool> favourite,
      Value<String> itemJson,
      Value<DateTime> changedAt,
      Value<int> rowid,
    });

class $$UnsentHeartsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $UnsentHeartsTable> {
  $$UnsentHeartsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<bool> get favourite => $composableBuilder(
    column: $table.favourite,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$UnsentHeartsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $UnsentHeartsTable> {
  $$UnsentHeartsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<bool> get favourite => $composableBuilder(
    column: $table.favourite,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get changedAt => $composableBuilder(
    column: $table.changedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$UnsentHeartsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $UnsentHeartsTable> {
  $$UnsentHeartsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<bool> get favourite =>
      $composableBuilder(column: $table.favourite, builder: (column) => column);

  GeneratedColumn<String> get itemJson =>
      $composableBuilder(column: $table.itemJson, builder: (column) => column);

  GeneratedColumn<DateTime> get changedAt =>
      $composableBuilder(column: $table.changedAt, builder: (column) => column);
}

class $$UnsentHeartsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $UnsentHeartsTable,
          UnsentHeartRow,
          $$UnsentHeartsTableFilterComposer,
          $$UnsentHeartsTableOrderingComposer,
          $$UnsentHeartsTableAnnotationComposer,
          $$UnsentHeartsTableCreateCompanionBuilder,
          $$UnsentHeartsTableUpdateCompanionBuilder,
          (
            UnsentHeartRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $UnsentHeartsTable,
              UnsentHeartRow
            >,
          ),
          UnsentHeartRow,
          PrefetchHooks Function()
        > {
  $$UnsentHeartsTableTableManager(
    _$LocalMusicDatabase db,
    $UnsentHeartsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$UnsentHeartsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$UnsentHeartsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$UnsentHeartsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<bool> favourite = const Value.absent(),
                Value<String> itemJson = const Value.absent(),
                Value<DateTime> changedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => UnsentHeartsCompanion(
                serverId: serverId,
                itemId: itemId,
                favourite: favourite,
                itemJson: itemJson,
                changedAt: changedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String itemId,
                required bool favourite,
                required String itemJson,
                required DateTime changedAt,
                Value<int> rowid = const Value.absent(),
              }) => UnsentHeartsCompanion.insert(
                serverId: serverId,
                itemId: itemId,
                favourite: favourite,
                itemJson: itemJson,
                changedAt: changedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$UnsentHeartsTable, UnsentHeartRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $UnsentHeartsTable,
                    UnsentHeartRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$UnsentHeartsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $UnsentHeartsTable,
      UnsentHeartRow,
      $$UnsentHeartsTableFilterComposer,
      $$UnsentHeartsTableOrderingComposer,
      $$UnsentHeartsTableAnnotationComposer,
      $$UnsentHeartsTableCreateCompanionBuilder,
      $$UnsentHeartsTableUpdateCompanionBuilder,
      (
        UnsentHeartRow,
        BaseReferences<
          _$LocalMusicDatabase,
          $UnsentHeartsTable,
          UnsentHeartRow
        >,
      ),
      UnsentHeartRow,
      PrefetchHooks Function()
    >;
typedef $$MovedItemsTableCreateCompanionBuilder =
    MovedItemsCompanion Function({
      required String serverId,
      required String oldId,
      required String newId,
      required String kind,
      required int tracks,
      Value<int> rowid,
    });
typedef $$MovedItemsTableUpdateCompanionBuilder =
    MovedItemsCompanion Function({
      Value<String> serverId,
      Value<String> oldId,
      Value<String> newId,
      Value<String> kind,
      Value<int> tracks,
      Value<int> rowid,
    });

class $$MovedItemsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $MovedItemsTable> {
  $$MovedItemsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get oldId => $composableBuilder(
    column: $table.oldId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get newId => $composableBuilder(
    column: $table.newId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get tracks => $composableBuilder(
    column: $table.tracks,
    builder: (column) => ColumnFilters(column),
  );
}

class $$MovedItemsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $MovedItemsTable> {
  $$MovedItemsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get oldId => $composableBuilder(
    column: $table.oldId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get newId => $composableBuilder(
    column: $table.newId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get tracks => $composableBuilder(
    column: $table.tracks,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$MovedItemsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $MovedItemsTable> {
  $$MovedItemsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get oldId =>
      $composableBuilder(column: $table.oldId, builder: (column) => column);

  GeneratedColumn<String> get newId =>
      $composableBuilder(column: $table.newId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get tracks =>
      $composableBuilder(column: $table.tracks, builder: (column) => column);
}

class $$MovedItemsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $MovedItemsTable,
          MovedItemRow,
          $$MovedItemsTableFilterComposer,
          $$MovedItemsTableOrderingComposer,
          $$MovedItemsTableAnnotationComposer,
          $$MovedItemsTableCreateCompanionBuilder,
          $$MovedItemsTableUpdateCompanionBuilder,
          (
            MovedItemRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $MovedItemsTable,
              MovedItemRow
            >,
          ),
          MovedItemRow,
          PrefetchHooks Function()
        > {
  $$MovedItemsTableTableManager(_$LocalMusicDatabase db, $MovedItemsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$MovedItemsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$MovedItemsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$MovedItemsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> oldId = const Value.absent(),
                Value<String> newId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> tracks = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => MovedItemsCompanion(
                serverId: serverId,
                oldId: oldId,
                newId: newId,
                kind: kind,
                tracks: tracks,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String oldId,
                required String newId,
                required String kind,
                required int tracks,
                Value<int> rowid = const Value.absent(),
              }) => MovedItemsCompanion.insert(
                serverId: serverId,
                oldId: oldId,
                newId: newId,
                kind: kind,
                tracks: tracks,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$MovedItemsTable, MovedItemRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $MovedItemsTable,
                    MovedItemRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$MovedItemsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $MovedItemsTable,
      MovedItemRow,
      $$MovedItemsTableFilterComposer,
      $$MovedItemsTableOrderingComposer,
      $$MovedItemsTableAnnotationComposer,
      $$MovedItemsTableCreateCompanionBuilder,
      $$MovedItemsTableUpdateCompanionBuilder,
      (
        MovedItemRow,
        BaseReferences<_$LocalMusicDatabase, $MovedItemsTable, MovedItemRow>,
      ),
      MovedItemRow,
      PrefetchHooks Function()
    >;
typedef $$RemovedTracksTableCreateCompanionBuilder =
    RemovedTracksCompanion Function({
      required String serverId,
      required String id,
      required String filePath,
      required String title,
      Value<int?> durationMs,
      Value<String?> fingerprint,
      required int playCount,
      Value<DateTime?> lastPlayedAt,
      required DateTime addedAt,
      Value<int> rowid,
    });
typedef $$RemovedTracksTableUpdateCompanionBuilder =
    RemovedTracksCompanion Function({
      Value<String> serverId,
      Value<String> id,
      Value<String> filePath,
      Value<String> title,
      Value<int?> durationMs,
      Value<String?> fingerprint,
      Value<int> playCount,
      Value<DateTime?> lastPlayedAt,
      Value<DateTime> addedAt,
      Value<int> rowid,
    });

class $$RemovedTracksTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $RemovedTracksTable> {
  $$RemovedTracksTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RemovedTracksTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $RemovedTracksTable> {
  $$RemovedTracksTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get id => $composableBuilder(
    column: $table.id,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get filePath => $composableBuilder(
    column: $table.filePath,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get title => $composableBuilder(
    column: $table.title,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get playCount => $composableBuilder(
    column: $table.playCount,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<DateTime> get addedAt => $composableBuilder(
    column: $table.addedAt,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RemovedTracksTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $RemovedTracksTable> {
  $$RemovedTracksTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get id =>
      $composableBuilder(column: $table.id, builder: (column) => column);

  GeneratedColumn<String> get filePath =>
      $composableBuilder(column: $table.filePath, builder: (column) => column);

  GeneratedColumn<String> get title =>
      $composableBuilder(column: $table.title, builder: (column) => column);

  GeneratedColumn<int> get durationMs => $composableBuilder(
    column: $table.durationMs,
    builder: (column) => column,
  );

  GeneratedColumn<String> get fingerprint => $composableBuilder(
    column: $table.fingerprint,
    builder: (column) => column,
  );

  GeneratedColumn<int> get playCount =>
      $composableBuilder(column: $table.playCount, builder: (column) => column);

  GeneratedColumn<DateTime> get lastPlayedAt => $composableBuilder(
    column: $table.lastPlayedAt,
    builder: (column) => column,
  );

  GeneratedColumn<DateTime> get addedAt =>
      $composableBuilder(column: $table.addedAt, builder: (column) => column);
}

class $$RemovedTracksTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $RemovedTracksTable,
          RemovedTrackRow,
          $$RemovedTracksTableFilterComposer,
          $$RemovedTracksTableOrderingComposer,
          $$RemovedTracksTableAnnotationComposer,
          $$RemovedTracksTableCreateCompanionBuilder,
          $$RemovedTracksTableUpdateCompanionBuilder,
          (
            RemovedTrackRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $RemovedTracksTable,
              RemovedTrackRow
            >,
          ),
          RemovedTrackRow,
          PrefetchHooks Function()
        > {
  $$RemovedTracksTableTableManager(
    _$LocalMusicDatabase db,
    $RemovedTracksTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RemovedTracksTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RemovedTracksTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RemovedTracksTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> id = const Value.absent(),
                Value<String> filePath = const Value.absent(),
                Value<String> title = const Value.absent(),
                Value<int?> durationMs = const Value.absent(),
                Value<String?> fingerprint = const Value.absent(),
                Value<int> playCount = const Value.absent(),
                Value<DateTime?> lastPlayedAt = const Value.absent(),
                Value<DateTime> addedAt = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RemovedTracksCompanion(
                serverId: serverId,
                id: id,
                filePath: filePath,
                title: title,
                durationMs: durationMs,
                fingerprint: fingerprint,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                addedAt: addedAt,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String id,
                required String filePath,
                required String title,
                Value<int?> durationMs = const Value.absent(),
                Value<String?> fingerprint = const Value.absent(),
                required int playCount,
                Value<DateTime?> lastPlayedAt = const Value.absent(),
                required DateTime addedAt,
                Value<int> rowid = const Value.absent(),
              }) => RemovedTracksCompanion.insert(
                serverId: serverId,
                id: id,
                filePath: filePath,
                title: title,
                durationMs: durationMs,
                fingerprint: fingerprint,
                playCount: playCount,
                lastPlayedAt: lastPlayedAt,
                addedAt: addedAt,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RemovedTracksTable, RemovedTrackRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $RemovedTracksTable,
                    RemovedTrackRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RemovedTracksTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $RemovedTracksTable,
      RemovedTrackRow,
      $$RemovedTracksTableFilterComposer,
      $$RemovedTracksTableOrderingComposer,
      $$RemovedTracksTableAnnotationComposer,
      $$RemovedTracksTableCreateCompanionBuilder,
      $$RemovedTracksTableUpdateCompanionBuilder,
      (
        RemovedTrackRow,
        BaseReferences<
          _$LocalMusicDatabase,
          $RemovedTracksTable,
          RemovedTrackRow
        >,
      ),
      RemovedTrackRow,
      PrefetchHooks Function()
    >;
typedef $$PinsTableCreateCompanionBuilder =
    PinsCompanion Function({
      required String serverId,
      required String itemId,
      required String kind,
      required int position,
      required String itemJson,
      Value<int> rowid,
    });
typedef $$PinsTableUpdateCompanionBuilder =
    PinsCompanion Function({
      Value<String> serverId,
      Value<String> itemId,
      Value<String> kind,
      Value<int> position,
      Value<String> itemJson,
      Value<int> rowid,
    });

class $$PinsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $PinsTable> {
  $$PinsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$PinsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $PinsTable> {
  $$PinsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get position => $composableBuilder(
    column: $table.position,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$PinsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $PinsTable> {
  $$PinsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get position =>
      $composableBuilder(column: $table.position, builder: (column) => column);

  GeneratedColumn<String> get itemJson =>
      $composableBuilder(column: $table.itemJson, builder: (column) => column);
}

class $$PinsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $PinsTable,
          PinRow,
          $$PinsTableFilterComposer,
          $$PinsTableOrderingComposer,
          $$PinsTableAnnotationComposer,
          $$PinsTableCreateCompanionBuilder,
          $$PinsTableUpdateCompanionBuilder,
          (PinRow, BaseReferences<_$LocalMusicDatabase, $PinsTable, PinRow>),
          PinRow,
          PrefetchHooks Function()
        > {
  $$PinsTableTableManager(_$LocalMusicDatabase db, $PinsTable table)
    : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$PinsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$PinsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$PinsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> position = const Value.absent(),
                Value<String> itemJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => PinsCompanion(
                serverId: serverId,
                itemId: itemId,
                kind: kind,
                position: position,
                itemJson: itemJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String itemId,
                required String kind,
                required int position,
                required String itemJson,
                Value<int> rowid = const Value.absent(),
              }) => PinsCompanion.insert(
                serverId: serverId,
                itemId: itemId,
                kind: kind,
                position: position,
                itemJson: itemJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$PinsTable, PinRow>(table),
                  BaseReferences<_$LocalMusicDatabase, $PinsTable, PinRow>(
                    db,
                    table,
                    e,
                  ),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$PinsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $PinsTable,
      PinRow,
      $$PinsTableFilterComposer,
      $$PinsTableOrderingComposer,
      $$PinsTableAnnotationComposer,
      $$PinsTableCreateCompanionBuilder,
      $$PinsTableUpdateCompanionBuilder,
      (PinRow, BaseReferences<_$LocalMusicDatabase, $PinsTable, PinRow>),
      PinRow,
      PrefetchHooks Function()
    >;
typedef $$RecentFoundTableCreateCompanionBuilder =
    RecentFoundCompanion Function({
      required String serverId,
      required String itemId,
      required String kind,
      required int foundAt,
      required String itemJson,
      Value<int> rowid,
    });
typedef $$RecentFoundTableUpdateCompanionBuilder =
    RecentFoundCompanion Function({
      Value<String> serverId,
      Value<String> itemId,
      Value<String> kind,
      Value<int> foundAt,
      Value<String> itemJson,
      Value<int> rowid,
    });

class $$RecentFoundTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $RecentFoundTable> {
  $$RecentFoundTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get foundAt => $composableBuilder(
    column: $table.foundAt,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnFilters(column),
  );
}

class $$RecentFoundTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $RecentFoundTable> {
  $$RecentFoundTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemId => $composableBuilder(
    column: $table.itemId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get kind => $composableBuilder(
    column: $table.kind,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get foundAt => $composableBuilder(
    column: $table.foundAt,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get itemJson => $composableBuilder(
    column: $table.itemJson,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$RecentFoundTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $RecentFoundTable> {
  $$RecentFoundTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get itemId =>
      $composableBuilder(column: $table.itemId, builder: (column) => column);

  GeneratedColumn<String> get kind =>
      $composableBuilder(column: $table.kind, builder: (column) => column);

  GeneratedColumn<int> get foundAt =>
      $composableBuilder(column: $table.foundAt, builder: (column) => column);

  GeneratedColumn<String> get itemJson =>
      $composableBuilder(column: $table.itemJson, builder: (column) => column);
}

class $$RecentFoundTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $RecentFoundTable,
          RecentFoundRow,
          $$RecentFoundTableFilterComposer,
          $$RecentFoundTableOrderingComposer,
          $$RecentFoundTableAnnotationComposer,
          $$RecentFoundTableCreateCompanionBuilder,
          $$RecentFoundTableUpdateCompanionBuilder,
          (
            RecentFoundRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $RecentFoundTable,
              RecentFoundRow
            >,
          ),
          RecentFoundRow,
          PrefetchHooks Function()
        > {
  $$RecentFoundTableTableManager(
    _$LocalMusicDatabase db,
    $RecentFoundTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$RecentFoundTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$RecentFoundTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$RecentFoundTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> itemId = const Value.absent(),
                Value<String> kind = const Value.absent(),
                Value<int> foundAt = const Value.absent(),
                Value<String> itemJson = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => RecentFoundCompanion(
                serverId: serverId,
                itemId: itemId,
                kind: kind,
                foundAt: foundAt,
                itemJson: itemJson,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String itemId,
                required String kind,
                required int foundAt,
                required String itemJson,
                Value<int> rowid = const Value.absent(),
              }) => RecentFoundCompanion.insert(
                serverId: serverId,
                itemId: itemId,
                kind: kind,
                foundAt: foundAt,
                itemJson: itemJson,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$RecentFoundTable, RecentFoundRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $RecentFoundTable,
                    RecentFoundRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$RecentFoundTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $RecentFoundTable,
      RecentFoundRow,
      $$RecentFoundTableFilterComposer,
      $$RecentFoundTableOrderingComposer,
      $$RecentFoundTableAnnotationComposer,
      $$RecentFoundTableCreateCompanionBuilder,
      $$RecentFoundTableUpdateCompanionBuilder,
      (
        RecentFoundRow,
        BaseReferences<_$LocalMusicDatabase, $RecentFoundTable, RecentFoundRow>,
      ),
      RecentFoundRow,
      PrefetchHooks Function()
    >;
typedef $$LyricShiftsTableCreateCompanionBuilder =
    LyricShiftsCompanion Function({
      required String serverId,
      required String trackId,
      required int shiftMs,
      Value<int> rowid,
    });
typedef $$LyricShiftsTableUpdateCompanionBuilder =
    LyricShiftsCompanion Function({
      Value<String> serverId,
      Value<String> trackId,
      Value<int> shiftMs,
      Value<int> rowid,
    });

class $$LyricShiftsTableFilterComposer
    extends Composer<_$LocalMusicDatabase, $LyricShiftsTable> {
  $$LyricShiftsTableFilterComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnFilters<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnFilters(column),
  );

  ColumnFilters<int> get shiftMs => $composableBuilder(
    column: $table.shiftMs,
    builder: (column) => ColumnFilters(column),
  );
}

class $$LyricShiftsTableOrderingComposer
    extends Composer<_$LocalMusicDatabase, $LyricShiftsTable> {
  $$LyricShiftsTableOrderingComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  ColumnOrderings<String> get serverId => $composableBuilder(
    column: $table.serverId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<String> get trackId => $composableBuilder(
    column: $table.trackId,
    builder: (column) => ColumnOrderings(column),
  );

  ColumnOrderings<int> get shiftMs => $composableBuilder(
    column: $table.shiftMs,
    builder: (column) => ColumnOrderings(column),
  );
}

class $$LyricShiftsTableAnnotationComposer
    extends Composer<_$LocalMusicDatabase, $LyricShiftsTable> {
  $$LyricShiftsTableAnnotationComposer({
    required super.$db,
    required super.$table,
    super.joinBuilder,
    super.$addJoinBuilderToRootComposer,
    super.$removeJoinBuilderFromRootComposer,
  });
  GeneratedColumn<String> get serverId =>
      $composableBuilder(column: $table.serverId, builder: (column) => column);

  GeneratedColumn<String> get trackId =>
      $composableBuilder(column: $table.trackId, builder: (column) => column);

  GeneratedColumn<int> get shiftMs =>
      $composableBuilder(column: $table.shiftMs, builder: (column) => column);
}

class $$LyricShiftsTableTableManager
    extends
        RootTableManager<
          _$LocalMusicDatabase,
          $LyricShiftsTable,
          LyricShiftRow,
          $$LyricShiftsTableFilterComposer,
          $$LyricShiftsTableOrderingComposer,
          $$LyricShiftsTableAnnotationComposer,
          $$LyricShiftsTableCreateCompanionBuilder,
          $$LyricShiftsTableUpdateCompanionBuilder,
          (
            LyricShiftRow,
            BaseReferences<
              _$LocalMusicDatabase,
              $LyricShiftsTable,
              LyricShiftRow
            >,
          ),
          LyricShiftRow,
          PrefetchHooks Function()
        > {
  $$LyricShiftsTableTableManager(
    _$LocalMusicDatabase db,
    $LyricShiftsTable table,
  ) : super(
        TableManagerState(
          db: db,
          table: table,
          createFilteringComposer: () =>
              $$LyricShiftsTableFilterComposer($db: db, $table: table),
          createOrderingComposer: () =>
              $$LyricShiftsTableOrderingComposer($db: db, $table: table),
          createComputedFieldComposer: () =>
              $$LyricShiftsTableAnnotationComposer($db: db, $table: table),
          updateCompanionCallback:
              ({
                Value<String> serverId = const Value.absent(),
                Value<String> trackId = const Value.absent(),
                Value<int> shiftMs = const Value.absent(),
                Value<int> rowid = const Value.absent(),
              }) => LyricShiftsCompanion(
                serverId: serverId,
                trackId: trackId,
                shiftMs: shiftMs,
                rowid: rowid,
              ),
          createCompanionCallback:
              ({
                required String serverId,
                required String trackId,
                required int shiftMs,
                Value<int> rowid = const Value.absent(),
              }) => LyricShiftsCompanion.insert(
                serverId: serverId,
                trackId: trackId,
                shiftMs: shiftMs,
                rowid: rowid,
              ),
          withReferenceMapper: (p0) => p0
              .map(
                (e) => (
                  e.readTable<$LyricShiftsTable, LyricShiftRow>(table),
                  BaseReferences<
                    _$LocalMusicDatabase,
                    $LyricShiftsTable,
                    LyricShiftRow
                  >(db, table, e),
                ),
              )
              .toList(),
          prefetchHooksCallback: null,
        ),
      );
}

typedef $$LyricShiftsTableProcessedTableManager =
    ProcessedTableManager<
      _$LocalMusicDatabase,
      $LyricShiftsTable,
      LyricShiftRow,
      $$LyricShiftsTableFilterComposer,
      $$LyricShiftsTableOrderingComposer,
      $$LyricShiftsTableAnnotationComposer,
      $$LyricShiftsTableCreateCompanionBuilder,
      $$LyricShiftsTableUpdateCompanionBuilder,
      (
        LyricShiftRow,
        BaseReferences<_$LocalMusicDatabase, $LyricShiftsTable, LyricShiftRow>,
      ),
      LyricShiftRow,
      PrefetchHooks Function()
    >;

class $LocalMusicDatabaseManager {
  final _$LocalMusicDatabase _db;
  $LocalMusicDatabaseManager(this._db);
  $$LocalTracksTableTableManager get localTracks =>
      $$LocalTracksTableTableManager(_db, _db.localTracks);
  $$LocalAlbumsTableTableManager get localAlbums =>
      $$LocalAlbumsTableTableManager(_db, _db.localAlbums);
  $$LocalArtistsTableTableManager get localArtists =>
      $$LocalArtistsTableTableManager(_db, _db.localArtists);
  $$LocalGenresTableTableManager get localGenres =>
      $$LocalGenresTableTableManager(_db, _db.localGenres);
  $$LocalTrackGenresTableTableManager get localTrackGenres =>
      $$LocalTrackGenresTableTableManager(_db, _db.localTrackGenres);
  $$LocalFavoritesTableTableManager get localFavorites =>
      $$LocalFavoritesTableTableManager(_db, _db.localFavorites);
  $$LocalPlaylistsTableTableManager get localPlaylists =>
      $$LocalPlaylistsTableTableManager(_db, _db.localPlaylists);
  $$LocalPlaylistTracksTableTableManager get localPlaylistTracks =>
      $$LocalPlaylistTracksTableTableManager(_db, _db.localPlaylistTracks);
  $$PlayEventsTableTableManager get playEvents =>
      $$PlayEventsTableTableManager(_db, _db.playEvents);
  $$DownloadsTableTableManager get downloads =>
      $$DownloadsTableTableManager(_db, _db.downloads);
  $$AlbumSnapshotsTableTableManager get albumSnapshots =>
      $$AlbumSnapshotsTableTableManager(_db, _db.albumSnapshots);
  $$AlbumSnapshotTracksTableTableManager get albumSnapshotTracks =>
      $$AlbumSnapshotTracksTableTableManager(_db, _db.albumSnapshotTracks);
  $$CollectionPiecesTableTableManager get collectionPieces =>
      $$CollectionPiecesTableTableManager(_db, _db.collectionPieces);
  $$CollectionItemsTableTableManager get collectionItems =>
      $$CollectionItemsTableTableManager(_db, _db.collectionItems);
  $$QueuedDownloadsTableTableManager get queuedDownloads =>
      $$QueuedDownloadsTableTableManager(_db, _db.queuedDownloads);
  $$UnsentPlaysTableTableManager get unsentPlays =>
      $$UnsentPlaysTableTableManager(_db, _db.unsentPlays);
  $$UnsentHeartsTableTableManager get unsentHearts =>
      $$UnsentHeartsTableTableManager(_db, _db.unsentHearts);
  $$MovedItemsTableTableManager get movedItems =>
      $$MovedItemsTableTableManager(_db, _db.movedItems);
  $$RemovedTracksTableTableManager get removedTracks =>
      $$RemovedTracksTableTableManager(_db, _db.removedTracks);
  $$PinsTableTableManager get pins => $$PinsTableTableManager(_db, _db.pins);
  $$RecentFoundTableTableManager get recentFound =>
      $$RecentFoundTableTableManager(_db, _db.recentFound);
  $$LyricShiftsTableTableManager get lyricShifts =>
      $$LyricShiftsTableTableManager(_db, _db.lyricShifts);
}
