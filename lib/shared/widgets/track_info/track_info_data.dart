import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/track_details.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/track_info/conversion_status.dart';
import 'package:intl/intl.dart';

/// Where the sound comes from.
enum TrackSourceKind { streaming, offline, local }

/// A value the engine may have converted on its way out: what came in, what
/// went out, and whether that was the user's choice.
class ConversionValue {
  final String source;

  /// Null when nothing was converted — the value passes through.
  final String? output;
  final ConversionStatus status;

  /// What the user asked for in the output settings, when they forced a
  /// value (null on Auto) — said beside a forced value that was refused.
  final String? requested;

  const ConversionValue(
    this.source, {
    this.output,
    required this.status,
    this.requested,
  });

  const ConversionValue.plain(this.source)
    : output = null,
      status = ConversionStatus.passthrough,
      requested = null;

  bool get converted => output != null;

  /// What actually leaves: the output when there is one, else the source.
  String get effective => output ?? source;
}

/// The network whose quality limit made the server convert a track.
enum TranscodeNetwork { wifi, mobile }

/// What happens to the sound on its way out, in one word — the status line
/// at the top of the Info page's playback group. Ranked: the first that
/// holds is the one said.
enum PlaybackVerdict {
  /// A forced output value the device refused.
  unsupported,

  /// The server converts the file before sending it.
  serverConverted,

  /// The engine adapted the output to the device on its own.
  outputConverted,

  /// The output was converted as the user forced it.
  asSet,

  /// Nothing converted, but effects change the sound.
  effects,

  /// The file reaches the output as it is.
  bitPerfect,
}

/// One active effect in the audio chain, and the section of the effects
/// page that sets it.
class ActiveEffect {
  final String id;
  final String value;
  final String section;

  const ActiveEffect(this.id, this.value, this.section);
}

/// Everything the Info view shows, worked out once from the entity, the
/// server's details, the engine's live stats and the playback settings.
///
/// Pure Dart — the view only lays it out, and `test/track_info_data_test.dart`
/// checks the reading of the stats without a widget.
class TrackInfoData {
  final MediaEntity entity;

  /// The track is the one playing: the engine, the effects and the output
  /// are known (they are not for a track opened from a menu).
  final bool playing;
  final TrackSourceKind sourceKind;

  // Source: the file as the server (or the disk) has it.
  final String? container;
  final String? codec;
  final String? bitrate;
  final String? sampleRate;
  final String? bitDepth;
  final String? channels;
  final String? size;

  // Transcoding, when the server converts before sending.
  final bool transcoding;
  final String? transcodeCodec;
  final String? transcodeBitrate;

  // Decoder: what the engine is actually reading.
  final String? engineCodec;
  final String? engineBitrate;

  // Output: what leaves for the speakers.
  final ConversionValue? outSampleRate;
  final ConversionValue? outFormat;
  final ConversionValue? outChannels;

  final List<ActiveEffect> effects;

  /// The output device the settings name (`auto` for the system's), and
  /// whether it is held exclusively. Known only while playing.
  final String? outputDevice;
  final bool exclusive;

  /// Why the server converts: the network whose limit the file exceeds
  /// (null when both limits are exceeded, or neither is known) and that
  /// limit.
  final TranscodeNetwork? transcodeNetwork;
  final AudioQuality? transcodeQuality;

  // Downloaded copy.
  final bool downloaded;
  final String? localCodec;
  final String? localContainer;
  final String? localBitrate;

  /// Tags: label id → value, only those that are known.
  final Map<String, String> tags;

  const TrackInfoData({
    required this.entity,
    required this.playing,
    required this.sourceKind,
    this.container,
    this.codec,
    this.bitrate,
    this.sampleRate,
    this.bitDepth,
    this.channels,
    this.size,
    this.transcoding = false,
    this.transcodeCodec,
    this.transcodeBitrate,
    this.engineCodec,
    this.engineBitrate,
    this.outSampleRate,
    this.outFormat,
    this.outChannels,
    this.effects = const [],
    this.outputDevice,
    this.exclusive = false,
    this.transcodeNetwork,
    this.transcodeQuality,
    this.downloaded = false,
    this.localCodec,
    this.localContainer,
    this.localBitrate,
    this.tags = const {},
  });

  factory TrackInfoData.from({
    required MediaEntity entity,
    PlayableTrack? playable,
    TrackDetails? details,
    Map<String, String> engineStats = const {},
    required PlaybackSettings settings,
    Map<String, dynamic>? download,
    bool knownDownloaded = false,
    bool localLibrary = false,
    String? locale,
  }) {
    final extras = trackInfoFields(entity);
    final d = details;
    final playing = playable != null;
    final offline =
        playable?.playbackSource == 'Offline (Cache)' ||
        (!playing && knownDownloaded);

    String? pick(dynamic fromDetails, dynamic fromExtras) {
      final v = fromDetails ?? fromExtras;
      if (v == null) return null;
      final s = v.toString().trim();
      return s.isEmpty || s == '0' ? null : s;
    }

    final container = _container(pick(d?.container, extras['container']));
    final codec = pick(d?.codec, extras['codec'])?.toUpperCase();

    final requestedBitrate = playable?.requestedBitrate;
    final transcoding =
        playing && !localLibrary && !offline && requestedBitrate != null;

    final tags = <String, String>{};
    void tag(String id, dynamic v) {
      final s = v?.toString().trim();
      if (s != null && s.isNotEmpty && s != '0') tags[id] = s;
    }

    tag(
      'artist',
      d?.artist ??
          (entity.artistNames.isNotEmpty
              ? entity.artistNames.join(', ')
              : entity.artist),
    );
    tag('albumArtist', d?.albumArtist ?? extras['albumArtist']);
    tag('album', d?.album ?? extras['album'] ?? entity.album);
    tag('genre', d?.genre ?? extras['genre']);
    tag('year', d?.year ?? extras['productionYear']);
    tag('releaseDate', d?.releaseDate ?? extras['releaseDate']);
    tag('composer', d?.composer ?? extras['composer']);
    tag('track', d?.trackNumber ?? extras['indexNumber']);
    tag('disc', d?.discNumber ?? extras['parentIndexNumber']);

    final limit = transcoding
        ? transcodeLimit(
            fileBitrate:
                _int(d?.bitrate ?? extras['bitrate']) ?? entity.bitRate,
            wifi: settings.wifiQuality,
            mobile: settings.mobileQuality,
          )
        : null;

    return TrackInfoData(
      entity: entity,
      playing: playing,
      sourceKind: localLibrary
          ? TrackSourceKind.local
          : offline
          ? TrackSourceKind.offline
          : TrackSourceKind.streaming,
      container: container,
      codec: codec,
      bitrate: formatBitrate(d?.bitrate ?? extras['bitrate'], locale: locale),
      sampleRate: formatSampleRate(
        d?.sampleRate ?? extras['sampleRate'],
        locale: locale,
      ),
      bitDepth: formatBitDepth(d?.bitDepth ?? extras['bitDepth']),
      channels: formatChannels(d?.channels ?? extras['channels']),
      size: formatSize(d?.fileSize ?? extras['size'], locale: locale),
      transcoding: transcoding,
      transcodeCodec: transcoding
          ? playable.requestedCodec?.toUpperCase()
          : null,
      transcodeBitrate: transcoding
          ? formatBitrate(requestedBitrate, locale: locale)
          : null,
      engineCodec: playing
          ? _nonEmpty(engineStats['codec'])?.toUpperCase()
          : null,
      engineBitrate: playing
          ? formatBitrate(
              int.tryParse(engineStats['bitrate'] ?? ''),
              locale: locale,
            )
          : null,
      outSampleRate: playing
          ? sampleRateConversion(
              engineStats['samplerate'],
              engineStats['outSamplerate'],
              settings,
              locale: locale,
            )
          : null,
      outFormat: playing
          ? formatConversion(
              engineStats['format'],
              engineStats['outFormat'],
              fileBits: transcoding
                  ? null
                  : _int(d?.bitDepth ?? extras['bitDepth']),
            )
          : null,
      outChannels: playing
          ? channelsConversion(
              engineStats['channels'],
              engineStats['outChannels'],
            )
          : null,
      effects: playing ? activeEffects(settings, locale: locale) : const [],
      outputDevice: playing ? settings.audioDevice : null,
      exclusive: playing && settings.audioExclusive,
      transcodeNetwork: limit?.$1,
      transcodeQuality: limit?.$2,
      downloaded: offline,
      localCodec: offline
          ? (download?['codec']?.toString().toUpperCase() ?? codec)
          : null,
      localContainer: offline
          ? (_container(download?['format']?.toString()) ?? container)
          : null,
      localBitrate: offline
          ? (formatBitrate(download?['bitrate'], locale: locale) ??
                formatBitrate(d?.bitrate ?? extras['bitrate'], locale: locale))
          : null,
      tags: tags,
    );
  }

  /// The output values, in the order they are said.
  List<ConversionValue> get conversions => [
    ?outSampleRate,
    ?outFormat,
    ?outChannels,
  ];

  /// What happens to the sound on its way out; null when the track is not
  /// playing or the engine has not said yet what it outputs.
  PlaybackVerdict? get verdict {
    if (!playing || outFormat == null && outSampleRate == null) return null;
    final c = conversions;
    if (c.any((v) => v.status == ConversionStatus.forcedFailed)) {
      return PlaybackVerdict.unsupported;
    }
    if (transcoding) return PlaybackVerdict.serverConverted;
    if (c.any(
      (v) => v.converted && v.status == ConversionStatus.autoConverted,
    )) {
      return PlaybackVerdict.outputConverted;
    }
    if (c.any((v) => v.converted)) return PlaybackVerdict.asSet;
    if (effects.isNotEmpty) return PlaybackVerdict.effects;
    return PlaybackVerdict.bitPerfect;
  }

  /// Which quality limit makes the server convert a file of [fileBitrate]:
  /// the one network whose limit it exceeds, or — when it exceeds both —
  /// no network and the limit only if both are the same.
  static (TranscodeNetwork?, AudioQuality?)? transcodeLimit({
    required int? fileBitrate,
    required AudioQuality wifi,
    required AudioQuality mobile,
  }) {
    final b = fileBitrate;
    if (b == null || b <= 0) return null;
    final w = wifi.converts(b);
    final m = mobile.converts(b);
    if (m && !w) return (TranscodeNetwork.mobile, mobile);
    if (w && !m) return (TranscodeNetwork.wifi, wifi);
    if (w && m) return (null, wifi == mobile ? wifi : null);
    return null;
  }

  // ── reading the values ──

  static String? _nonEmpty(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  static int? _int(dynamic v) =>
      v == null ? null : (v is int ? v : int.tryParse(v.toString()));

  static String? _container(String? raw) {
    final s = _nonEmpty(raw)?.toLowerCase();
    if (s == null) return null;
    return s.startsWith('.') ? s : '.$s';
  }

  static String? formatBitrate(dynamic v, {String? locale}) {
    final n = _int(v);
    if (n == null || n <= 0) return null;
    if (n >= 1000000) {
      return '${NumberFormat('0.0', locale).format(n / 1000000)} Mbps';
    }
    return '${(n / 1000).round()} kbps';
  }

  static String? formatSampleRate(dynamic v, {String? locale}) {
    final n = _int(v);
    if (n == null || n <= 0) return null;
    return '${NumberFormat('0.#', locale).format(n / 1000)} kHz';
  }

  static String? formatBitDepth(dynamic v) {
    final n = _int(v);
    return (n == null || n <= 0) ? null : '$n bit';
  }

  static String? formatChannels(dynamic v) {
    final n = _int(v);
    if (n == null || n <= 0) return null;
    return switch (n) {
      1 => 'Mono',
      2 => 'Stereo',
      6 => '5.1',
      8 => '7.1',
      _ => '$n ch',
    };
  }

  /// The file's size through the app's one formatter ([formatBytes]), in
  /// [locale] ("12,4 MB" in Italian); null when unknown.
  static String? formatSize(dynamic v, {String? locale}) {
    final n = _int(v);
    if (n == null || n <= 0) return null;
    return formatBytes(n, locale: locale);
  }

  static ConversionValue? _conversion({
    required String display,
    required String? outDisplay,
    required bool same,
    required bool forced,
    required bool Function() forcedOk,
    required bool hasOutput,
    String? requested,
  }) {
    if (!hasOutput) {
      return forced
          ? ConversionValue(
              display,
              output: '?',
              status: ConversionStatus.forcedFailed,
              requested: requested,
            )
          : ConversionValue.plain(display);
    }
    if (forced) {
      return ConversionValue(
        display,
        output: same ? null : outDisplay,
        status: forcedOk()
            ? ConversionStatus.forcedSuccess
            : ConversionStatus.forcedFailed,
        requested: requested,
      );
    }
    if (same) return ConversionValue.plain(display);
    return ConversionValue(
      display,
      output: outDisplay,
      status: ConversionStatus.autoConverted,
    );
  }

  static ConversionValue? sampleRateConversion(
    String? inHz,
    String? outHz,
    PlaybackSettings settings, {
    String? locale,
  }) {
    final i = _int(inHz) ?? 0;
    if (i <= 0) return null;
    final o = _int(outHz) ?? 0;
    return _conversion(
      display: formatSampleRate(i, locale: locale)!,
      outDisplay: formatSampleRate(o, locale: locale),
      same: i == o,
      hasOutput: o > 0,
      forced: settings.audioOutputSampleRate != AudioOutputSampleRate.auto,
      forcedOk: () =>
          o == (int.tryParse(settings.audioOutputSampleRate.value) ?? 0),
      requested: formatSampleRate(
        settings.audioOutputSampleRate.value,
        locale: locale,
      ),
    );
  }

  /// The engine has no format of 24 bits: it holds a file of [fileBits] 24 in
  /// 32, and loses nothing. What is said is the file's own.
  static ConversionValue? formatConversion(
    String? inFmt,
    String? outFmt, {
    int? fileBits,
  }) {
    final i = _nonEmpty(inFmt)?.toLowerCase();
    final o = _nonEmpty(outFmt)?.toLowerCase();
    if (i == null) {
      return o == null ? null : ConversionValue.plain(o.toUpperCase());
    }
    final held = fileBits == 24 && (i == 's32' || i == 's32p');
    final own = held ? 's24' : i;
    return _conversion(
      display: own.toUpperCase(),
      outDisplay: o?.toUpperCase(),
      same: i == o || own == o,
      hasOutput: o != null,
      forced: false,
      forcedOk: () => true,
    );
  }

  static ConversionValue? channelsConversion(String? inCh, String? outCh) {
    String? norm(String? s) {
      final v = _nonEmpty(s)?.toLowerCase();
      if (v == null) return null;
      if (v == 'mono' || v == '1' || v == '1.0') return 'Mono';
      if (v == 'stereo' || v == '2' || v == '2.0') return 'Stereo';
      if (v == '6' || v == '5.1') return '5.1';
      if (v == '8' || v == '7.1') return '7.1';
      return v.toUpperCase();
    }

    final i = norm(inCh);
    if (i == null) return null;
    final o = norm(outCh);
    if (o == null || o == i) return ConversionValue.plain(i);
    return ConversionValue(
      i,
      output: o,
      status: ConversionStatus.autoConverted,
    );
  }

  /// The effects that change the sound right now, with the value that says
  /// how. Ids are resolved to labels by the view.
  static List<ActiveEffect> activeEffects(
    PlaybackSettings s, {
    String? locale,
  }) => [
    if (s.eqEnabled) ActiveEffect('eq', s.activeEqLabel, 'equalizer'),
    if (s.playbackRate != 1.0)
      ActiveEffect('speed', speedLabel(locale, s.playbackRate), 'speed'),
    if (s.playbackSemitones != 0)
      ActiveEffect(
        'pitch',
        '${s.playbackSemitones > 0 ? '+' : ''}${s.playbackSemitones} st',
        'pitch',
      ),
    if (s.crossfeedEnabled) const ActiveEffect('crossfeed', '', 'filters'),
    if (s.monoEnabled) const ActiveEffect('mono', '', 'filters'),
    if (s.drcEnabled)
      ActiveEffect(
        'compressor',
        '${decimalLabel(locale, s.drcRatio)}:1',
        'compressor',
      ),
    if (s.loudnormEnabled)
      ActiveEffect(
        'loudness',
        '${s.loudnormIntegratedLoudness.toStringAsFixed(0)} LUFS',
        'loudness',
      ),
    if (s.extraStereoEnabled)
      ActiveEffect(
        'stereo',
        '${decimalLabel(locale, s.extraStereoAmount)}×',
        'stereo',
      ),
    if (s.crystalizerEnabled)
      ActiveEffect(
        'crystalizer',
        decimalLabel(locale, s.crystalizerIntensity),
        'crystalizer',
      ),
  ];
}
