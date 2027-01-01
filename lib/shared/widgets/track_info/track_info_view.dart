import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/models/track_details.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/navigation/settings_pages.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/playback_settings_provider.dart';
import 'package:flumael/player/providers/player_view_requests.dart';
import 'package:flumael/player/room/room_library.dart';
import 'package:flumael/player/widgets/player/playing_choices.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/loading.dart';
import 'package:flumael/shared/widgets/rows/list_segments.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/shared/widgets/track_info/conversion_sheet.dart';
import 'package:flumael/shared/widgets/track_info/conversion_status.dart';
import 'package:flumael/shared/widgets/track_info/track_info_data.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

part 'track_info_header.dart';
part 'track_info_rows.dart';

/// Shows the Info of [track], from its menu or a download's row: in the
/// player's column where there is one, beside what one is looking at, else in
/// a sheet. [shell] for a [context] that is over it, as a menu's is.
Future<void> showTrackInfo(
  BuildContext context,
  MediaEntity track, {
  PageOpener? shell,
  bool downloaded = false,
  bool hostLibrary = false,
}) {
  shell ??= context.getInheritedWidgetOfExactType<PageOpener>();
  if (shell?.sidebar ?? false) {
    requestTrackInfo(
      InfoTrack(track, downloaded: downloaded, hostLibrary: hostLibrary),
    );
    return Future.value();
  }
  // The sheet is on the root navigator, above the shell: its own context
  // cannot reach the shell's PageOpener, so the opener is taken here.
  final opener = shell?.open;
  return showFlumaelSheet<void>(
    context,
    builder: (sheetContext) => TrackInfoView(
      track: track,
      knownDownloaded: downloaded,
      hostLibrary: hostLibrary,
      inSheet: true,
      onOpenPage: opener == null
          ? null
          : (page) {
              Navigator.of(sheetContext).pop();
              opener(page);
            },
    ),
  );
}

/// A track's Info, in plain rows: the file and the server it comes from, by
/// name; of the track that plays, what happens to its sound on the way to the
/// output; then what else is known of it. A row that a setting decides leads
/// to it.
///
/// Side by side where there is room for two columns of
/// [TrackInfoView.minColumnWidth], stacked otherwise. What the server and the
/// engine say later waits as a grey shape of its own height, so nothing moves
/// when it lands.
///
/// The player's own page follows the playing track ([TrackInfoView.player]),
/// or is about another one that was asked for ([infoTrack]).
class TrackInfoView extends ConsumerStatefulWidget {
  /// Null with [followPlayer]: whatever is playing.
  final MediaEntity? track;
  final bool followPlayer;
  final bool knownDownloaded;

  /// Laid out as a sheet's content (no scroll view of its own).
  final bool inSheet;

  /// A track of the room host's library (room mode): its ids are the
  /// host's, so there are no server details and no download of it here —
  /// the tags the entity carries are all there is.
  final bool hostLibrary;

  /// Opens the page a row leads to. Null in a sheet with no shell to open it
  /// in (the names are then plain text); the player's page opens through
  /// `openPage`.
  final ValueChanged<Widget>? onOpenPage;

  const TrackInfoView({
    super.key,
    required MediaEntity this.track,
    this.knownDownloaded = false,
    this.inSheet = false,
    this.hostLibrary = false,
    this.onOpenPage,
  }) : followPlayer = false,
       onClose = null;

  /// Leaves the player's page while it is about another track than its own.
  final VoidCallback? onClose;

  const TrackInfoView.player({super.key, this.onClose})
    : track = null,
      followPlayer = true,
      knownDownloaded = false,
      inSheet = false,
      hostLibrary = false,
      onOpenPage = null;

  /// The narrowest a group's column may be before the groups stack (at
  /// text scale 1; it grows with the scale up to 1.3×). A label and a value
  /// such as "Opus, 320 kbps, 48 kHz" share a row at this width.
  static const double minColumnWidth = 300;

  /// Whether the groups stand in two columns in [width]: the file beside the
  /// song and what happens to it.
  static bool besideIn(double width, {required double textScale}) =>
      (width - FlumaelTokens.sectionGap) / 2 >=
      minColumnWidth * textScale.clamp(1.0, 1.3);

  @override
  ConsumerState<TrackInfoView> createState() => _TrackInfoViewState();
}

class _TrackInfoViewState extends ConsumerState<TrackInfoView> {
  TrackDetails? _details;
  String? _detailsFor;
  bool _detailsFailed = false;

  @override
  void initState() {
    super.initState();
    if (widget.followPlayer) infoTrack.addListener(_turn);
  }

  @override
  void dispose() {
    infoTrack.removeListener(_turn);
    super.dispose();
  }

  void _turn() => setState(() {});

  /// Fetches the server's details once per track (the player's page changes
  /// track under it). A failure is reported and shown as unknown values,
  /// never as an endless wait.
  void _ensureDetails(String id) {
    if (_detailsFor == id || id.isEmpty) return;
    _detailsFor = id;
    _details = null;
    _detailsFailed = false;
    final service = ref.read(musicServiceProvider);
    unawaited(
      Future<TrackDetails>.sync(() => service.fetchTrackDetails(id)).then(
        (d) {
          if (mounted && _detailsFor == id) setState(() => _details = d);
        },
        onError: (Object e, StackTrace s) {
          ErrorReporter.report(e, s, source: 'track-info', context: id);
          if (mounted && _detailsFor == id) {
            setState(() => _detailsFailed = true);
          }
        },
      ),
    );
  }

  void _open(Widget page) =>
      widget.inSheet ? widget.onOpenPage?.call(page) : openPage(context, page);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final current = ref.watch(currentTrackProvider).value;
    final about = widget.followPlayer ? infoTrack.value : null;
    final entity = about?.track ?? widget.track ?? current?.track;
    final playable = current != null && current.itemId == entity?.id
        ? current
        : null;
    final settings = ref.watch(playbackSettingsControllerProvider);
    final stats = playable != null
        ? ref.watch(engineStatsProvider)
        : const <String, String>{};

    final dummy = entity == null;
    // A listening room's track: its ids are the host's. This device's
    // server has no details for it and no download of it, and its pages are
    // the host's library's.
    final roomServerId = playable?.room?.serverId;
    final inRoom = roomServerId != null;
    // No details and no download for a room's track, nor for one of the
    // host's library.
    final hostLibrary = about?.hostLibrary ?? widget.hostLibrary;
    final hostIds = inRoom || hostLibrary;
    // Once per track; the answer lands with a setState of its own.
    if (!dummy && !hostIds) _ensureDetails(entity.id);
    final loading = !dummy && !hostIds && _details == null && !_detailsFailed;

    final data = TrackInfoData.from(
      entity:
          entity ??
          const MediaEntity(id: '', name: '', type: MediaItemType.song),
      playable: dummy ? null : playable,
      details: _details,
      engineStats: stats,
      settings: settings,
      download: dummy || hostIds
          ? null
          : ref
                .read(downloadServiceProvider.notifier)
                .getDownloadInfo(entity.id),
      knownDownloaded: about?.downloaded ?? widget.knownDownloaded,
      localLibrary: ref.read(musicServiceProvider).capabilities.indexed,
      locale: Localizations.localeOf(context).toString(),
    );

    // Links only where a page can be opened: the player's own page, or a
    // sheet that was given the shell's opener.
    final opens = !inRoom || ref.watch(roomPagesOpenProvider(roomServerId));
    final open = !opens || dummy
        ? null
        : widget.inSheet
        ? widget.onOpenPage == null
              ? null
              : (MediaEntity e) {
                  if (detailPageFor(e) case final page?) _open(page);
                }
        : (MediaEntity e) => openEntity(context, e);

    return LayoutBuilder(
      builder: (context, c) {
        final gutter = widget.inSheet ? 0.0 : PageInset.of(context);
        // The room the groups have, measured here — not the window: a
        // sheet on a desktop is narrower than the view.
        final width = c.maxWidth - 2 * gutter;
        final close = widget.onClose == null
            ? null
            : FlumaelIconButton(
                icon: AppIcons.close,
                size: FlumaelTokens.controlS,
                tooltip: l10n.commonClose,
                onTap: widget.onClose,
              );
        // The player names its own track; any other is named here.
        final named = widget.inSheet || !dummy && playable == null;
        final file = _Group(
          title: l10n.trackInfoFileGroup,
          child: RowGroup(
            children: _fileRows(
              context,
              data,
              dummy: dummy,
              loading: loading,
              fromHost: hostIds,
              serverId: playable?.sourceServerId(
                ref.watch(currentServerIdProvider),
              ),
            ),
          ),
        );
        final playback = !dummy && !data.playing
            ? null
            : _Group(
                title: l10n.trackInfoPlaybackGroup,
                sign: !dummy && data.verdict == PlaybackVerdict.bitPerfect
                    ? const _BitPerfect()
                    : null,
                trailing: !dummy && _converts(data)
                    ? FlumaelIconButton(
                        icon: AppIcons.help,
                        size: FlumaelTokens.controlS,
                        tooltip: l10n.trackInfoAboutConversions,
                        onTap: () =>
                            showConversions(context, data, open: _open),
                      )
                    : null,
                child: RowGroup(
                  children: _playbackRows(
                    context,
                    data,
                    settings,
                    dummy: dummy,
                  ),
                ),
              );
        final rest = _Group(
          title: l10n.trackInfoTrackSection,
          child: RowGroup(
            children: _trackRows(context, data, dummy: dummy, loading: loading),
          ),
        );
        final beside = TrackInfoView.besideIn(
          width,
          textScale: MediaQuery.textScalerOf(context).scale(1),
        );
        Widget body = Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (named) ...[
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: _Header(
                      data: data,
                      open: open,
                      serverId: roomServerId,
                    ),
                  ),
                  if (close != null)
                    OnEdge.glyph(size: FlumaelTokens.controlS, child: close),
                ],
              ),
              const SizedBox(height: FlumaelTokens.sectionGapDense),
            ],
            if (beside)
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: FlumaelTokens.sectionGap,
                children: [
                  Expanded(child: file),
                  Expanded(child: _stack([rest, ?playback])),
                ],
              )
            else
              _stack([?playback, file, rest]),
          ],
        );
        if (dummy) {
          // Nothing playing: the page itself, inert, as the player does —
          // grey shapes where the values go, not a faded copy — read as
          // one line.
          body = Semantics(
            label: l10n.trackInfoNothingPlaying,
            child: ExcludeSemantics(
              child: ExcludeFocus(child: IgnorePointer(child: body)),
            ),
          );
        }
        if (widget.inSheet) return body;
        return ListView(
          padding: EdgeInsets.symmetric(
            horizontal: gutter,
            vertical: FlumaelTokens.titleGap,
          ),
          children: [body],
        );
      },
    );
  }

  static Widget _stack(List<Widget> groups) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: FlumaelTokens.sectionGapDense,
    children: groups,
  );

  // ── File ──

  /// Where it comes from, by name.
  _SpecRow _serverRow(
    AppLocalizations l10n,
    TrackInfoData d, {
    required bool dummy,
    required bool fromHost,
    required String? serverId,
  }) {
    final label = l10n.trackInfoServer;
    if (dummy) return _SpecRow(label: label, value: null);
    if (fromHost) return _SpecRow(label: label, value: l10n.trackInfoWhereRoom);
    final id = serverId ?? ref.watch(currentServerIdProvider);
    final name = ref.watch(
      musicServiceControllerProvider.select(
        (s) => s.value?.servers
            .where((server) => server.id == id)
            .firstOrNull
            ?.name,
      ),
    );
    final offline = d.sourceKind == TrackSourceKind.offline;
    return _SpecRow(
      label: label,
      // A server that was removed plays on from the queue.
      value:
          name ??
          (offline ? l10n.trackInfoWhereOffline : l10n.trackInfoWhereStreaming),
      note: offline && name != null ? l10n.trackInfoWhereOffline : null,
    );
  }

  List<Widget> _fileRows(
    BuildContext context,
    TrackInfoData d, {
    required bool dummy,
    required bool loading,
    required bool fromHost,
    required String? serverId,
  }) {
    final l10n = AppLocalizations.of(context);
    return [
      _serverRow(l10n, d, dummy: dummy, fromHost: fromHost, serverId: serverId),
      for (final (label, value) in [
        (l10n.trackInfoFormat, _format(d.codec, d.container)),
        (l10n.trackInfoResolution, _joinOrNull([d.bitDepth, d.sampleRate])),
        (l10n.trackInfoBitrate, d.bitrate),
        (l10n.trackInfoChannels, d.channels),
        (l10n.trackInfoSize, d.size),
      ])
        // Of a host's track there is nothing to wait for.
        if (!fromHost || value != null)
          _SpecRow(
            label: label,
            value: dummy || (loading && value == null) ? null : value ?? '—',
            muted: value == null,
          ),
      if (!dummy && _ownCopy(d))
        _SpecRow(
          label: l10n.trackInfoLocalCopy,
          value: _join([
            _format(d.localCodec, d.localContainer),
            d.localBitrate,
          ]),
        ),
    ];
  }

  /// Whether what is on this device is another file than the server's.
  static bool _ownCopy(TrackInfoData d) =>
      d.downloaded &&
      d.localCodec != null &&
      (d.localCodec != d.codec || d.localBitrate != d.bitrate);

  /// A container that says something the codec does not (ALAC in .m4a) is
  /// kept; FLAC in .flac is said once.
  static String? _format(String? codec, String? container) {
    final plain = container?.replaceAll('.', '').toUpperCase();
    return codec == null
        ? plain
        : plain == null || plain == codec
        ? codec
        : _join([codec, container]);
  }

  /// Whether the output row shows a conversion, which the heading's "?"
  /// explains.
  static bool _converts(TrackInfoData d) =>
      d.verdict != null &&
      d.conversions.any(
        (c) => c.converted || c.status == ConversionStatus.forcedFailed,
      );

  // ── Playback ──

  /// What happens to the track that plays: the server's conversion, the
  /// effects, the output.
  List<Widget> _playbackRows(
    BuildContext context,
    TrackInfoData d,
    PlaybackSettings settings, {
    required bool dummy,
  }) {
    final l10n = AppLocalizations.of(context);
    // The engine says what it outputs a moment after a track starts.
    final verdict = dummy ? null : d.verdict;

    String effectName(ActiveEffect e) => switch (e.id) {
      'eq' => l10n.commonEqualizer,
      'speed' => l10n.trackInfoEffectSpeed,
      'pitch' => l10n.commonPitch,
      'crossfeed' => l10n.commonCrossfeed,
      'mono' => l10n.commonMonoOutput,
      'compressor' => l10n.commonCompressor,
      'loudness' => l10n.commonLoudnessNorm,
      'stereo' => l10n.commonStereoWidening,
      _ => l10n.commonCrystalizer,
    };
    String effectValue(ActiveEffect e) =>
        e.id == 'eq' ? eqPresetLabel(l10n, settings.eqProfileId) : e.value;

    String asIs(String s) => s;
    String format(String s) => sampleFormatLabel(l10n, s);
    final conversions = <(ConversionValue, String Function(String))>[
      if (d.outSampleRate case final v?) (v, asIs),
      if (d.outFormat case final v?) (v, format),
      // Channels are said only when the output changed them (a downmix).
      if (d.outChannels case final v? when v.converted) (v, asIs),
    ];

    final effects = d.effects;
    final refused = verdict == PlaybackVerdict.unsupported;
    final output = switch (verdict) {
      PlaybackVerdict.unsupported => l10n.trackInfoVerdictUnsupported,
      _
          when d.conversions.any(
            (c) => c.converted && c.status == ConversionStatus.autoConverted,
          ) =>
        l10n.trackInfoVerdictOutput,
      _ when d.conversions.any((c) => c.converted) =>
        l10n.trackInfoVerdictAsSet,
      _ => null,
    };
    return [
      if (!dummy && d.transcoding)
        _SpecRow(
          label: l10n.trackInfoVerdictServer,
          value: _join([d.transcodeCodec, d.transcodeBitrate]),
          note: _limit(l10n, d),
          onTap: () => _open(playbackSettings(section: 'transcoding')),
        ),
      MenuDrop(
        menuBuilder: (_) => [
          SituationChoices(
            onAll: () => _open(
              soundSettings(
                section: effects.length == 1 ? effects.single.section : null,
              ),
            ),
          ),
        ],
        builder: (context, toggle) => _SpecRow(
          label: l10n.trackInfoEffects,
          value: dummy
              ? null
              : effects.isEmpty
              ? l10n.trackInfoNoEffects
              : [
                  for (final e in effects)
                    '${_keep(effectName(e))} ${_keep(effectValue(e))}'.trim(),
                ].join(_separator),
          onTap: dummy ? null : toggle,
        ),
      ),
      _SpecRow(
        label: l10n.trackInfoOutput,
        value: dummy ? null : _deviceLabel(l10n, d),
        note: verdict == null
            ? null
            : [
                ?output,
                if (refused)
                  _refused(l10n, d)
                else
                  _conversionText(l10n, conversions),
              ].join('\n'),
        noteWaits: verdict == null,
        failed: refused,
        onTap: dummy ? null : () => _open(outputSettings()),
      ),
    ];
  }

  String _deviceLabel(AppLocalizations l10n, TrackInfoData d) {
    final raw = d.outputDevice;
    // mpv names a device "<api>/<id>" ("pulse/alsa_output.pci-…"): the id
    // after the API says which one; "auto" leaves it to the system.
    final name = raw == null || raw.isEmpty || raw == 'auto'
        ? l10n.trackInfoDeviceDefault
        : raw.split('/').last;
    return d.exclusive ? l10n.trackInfoDeviceExclusive(name) : name;
  }

  /// The value the device would not take, and what it has in its place.
  static String _refused(AppLocalizations l10n, TrackInfoData d) {
    final c = d.conversions.firstWhere(
      (c) => c.status == ConversionStatus.forcedFailed,
    );
    String label(String raw) =>
        identical(c, d.outFormat) ? sampleFormatLabel(l10n, raw) : raw;
    final actual = c.output == null || c.output == '?' ? c.source : c.output!;
    return l10n.trackInfoReasonUnsupported(
      _keep(label(c.requested ?? '?')),
      _keep(label(actual)),
    );
  }

  /// Why the server converts.
  static String _limit(AppLocalizations l10n, TrackInfoData d) {
    final network = d.transcodeNetwork;
    final quality = d.transcodeQuality;
    if (network == null || quality == null) return l10n.trackInfoReasonLimit;
    return l10n.trackInfoReasonNetworkLimit(
      network == TranscodeNetwork.mobile
          ? l10n.trackInfoNetworkMobile
          : l10n.trackInfoNetworkWifi,
      _keep(qualityLabel(l10n, quality)),
    );
  }

  // ── Track ──

  List<Widget> _trackRows(
    BuildContext context,
    TrackInfoData d, {
    required bool dummy,
    required bool loading,
  }) {
    final l10n = AppLocalizations.of(context);
    final tags = d.tags;
    final date = DateTime.tryParse(tags['releaseDate'] ?? '');
    final released = date != null
        ? DateFormat.yMMMMd(l10n.localeName).format(date)
        : tags['year'] ?? tags['releaseDate'];
    final disc = tags['disc'];
    final track = tags['track'];
    final position = disc != null && track != null
        ? l10n.trackInfoDiscTrack(disc, track)
        : track != null
        ? l10n.trackInfoTrackOnly(track)
        : disc != null
        ? l10n.trackInfoDiscOnly(disc)
        : null;
    final albumArtist = tags['albumArtist'];
    final rows = <(String, String?)>[
      // A date and a position are kept whole, like "96 kHz".
      (l10n.trackInfoPosition, position == null ? null : _keepParts(position)),
      (l10n.trackInfoReleased, released == null ? null : _keep(released)),
      (l10n.commonGenre, tags['genre']),
      (l10n.commonComposer, tags['composer']),
      // Said only when it differs from the artist the header names.
      if (albumArtist != tags['artist']) (l10n.commonAlbumArtist, albumArtist),
    ];
    final all = [
      // The four that nearly every track has wait as shapes; the album artist,
      // rare, is not reserved.
      if (dummy || loading)
        for (final (label, value) in rows.take(4))
          _SpecRow(label: label, value: dummy ? null : value)
      else
        for (final (label, value) in rows)
          if (value != null) _SpecRow(label: label, value: value),
    ];
    return all.isNotEmpty
        ? all
        : [
            _SpecRow(
              label: l10n.trackInfoDetailsUnavailable,
              value: '—',
              muted: true,
            ),
          ];
  }
}

/// A value's parts, kept whole: a line breaks after a comma, never inside
/// "96 kHz" or "320 kbps".
String _join(List<String?> parts) => parts
    .whereType<String>()
    .where((s) => s.isNotEmpty)
    .map(_keep)
    .join(_separator);

String? _joinOrNull(List<String?> parts) {
  final s = _join(parts);
  return s.isEmpty ? null : s;
}

/// Between a value's parts.
const String _separator = ', ';

/// [s] with its spaces made non-breaking.
String _keep(String s) => s.replaceAll(' ', '\u00A0');

/// A localized value already joined with commas ("Disc 1, track 3"), kept whole
/// part by part like [_join]'s.
String _keepParts(String s) => _join(s.split(', '));

/// "A to B", each value kept whole.
String _change(AppLocalizations l10n, String from, String to) =>
    l10n.trackInfoChange(_keep(from), _keep(to));

/// The output's values, "A to B" where it changed. A refused forced value
/// keeps the source: the status line says what was asked for.
String _conversionText(
  AppLocalizations l10n,
  List<(ConversionValue, String Function(String))> values,
) => values.isEmpty
    ? '—'
    : [
        for (final (v, label) in values)
          v.converted && v.output != '?'
              ? _change(l10n, label(v.source), label(v.output!))
              : _keep(label(v.source)),
      ].join(_separator);
