import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/settings_pages.dart';
import 'package:flumael/shared/utils/playback_labels.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/icons/icon_mark.dart';
import 'package:flumael/shared/widgets/track_info/conversion_status.dart';
import 'package:flumael/shared/widgets/track_info/track_info_data.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:material_ui/material_ui.dart';

/// What happens to the sound of [data], the playing track, from its file to
/// the output, and why; [open] opens the settings that decide it.
void showConversions(
  BuildContext context,
  TrackInfoData data, {
  required ValueChanged<Widget> open,
}) => showFlumaelSheet<void>(
  context,
  builder: (context) {
    final l10n = AppLocalizations.of(context);
    final reasons = _reasons(l10n, data);
    // The server alone does it: its limit is a quality, not an output.
    final quality =
        data.transcoding &&
        !data.conversions.any(
          (c) => c.converted || c.status == ConversionStatus.forcedFailed,
        );
    return FlumaelSheetBody(
      title: l10n.conversionTitle,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: FlumaelTokens.itemGap,
        children: [
          _FromTo(_steps(l10n, data)),
          for (final (title, why, :wrong) in reasons)
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  title,
                  style: FlumaelTokens.titleM(
                    color: wrong
                        ? FlumaelTokens.of(context).danger
                        : FlumaelTokens.of(context).ink,
                  ),
                ),
                Text(
                  why,
                  style: FlumaelTokens.body(
                    color: FlumaelTokens.of(context).inkMuted,
                  ),
                ),
              ],
            ),
        ],
      ),
      actions: [
        FlumaelButton(
          label: quality
              ? l10n.settingsPlaybackQualitySection
              : l10n.dialogAdvancedSettings,
          style: FlumaelButtonStyle.soft,
          onTap: () {
            Navigator.pop(context);
            open(
              quality
                  ? playbackSettings(section: 'streaming')
                  : outputSettings(),
            );
          },
        ),
        FlumaelButton(
          label: l10n.commonClose,
          autofocus: true,
          onTap: () => Navigator.pop(context),
        ),
      ],
    );
  },
);

/// One property of the sound, in the file and at the output.
typedef _Step = ({String from, String to, bool wrong});

List<_Step> _steps(AppLocalizations l10n, TrackInfoData d) {
  _Step? step(
    ConversionValue? c, {
    String? file,
    String Function(String)? label,
  }) {
    if (c == null) return null;
    final say = label ?? (s) => s;
    final out = c.output == null || c.output == '?' ? c.source : c.output!;
    return (
      from: file ?? say(c.source),
      to: say(out),
      wrong: c.status == ConversionStatus.forcedFailed,
    );
  }

  _Step? sent(String? file, String? server) => file == null || server == null
      ? null
      : (from: file, to: server, wrong: false);

  // What the server sends has a codec and a bitrate, not a depth.
  return [
    if (d.transcoding) ...[
      ?sent(d.codec, d.transcodeCodec),
      ?sent(d.bitrate, d.transcodeBitrate),
    ] else
      ?step(d.outFormat, label: (raw) => sampleFormatLabel(l10n, raw)),
    ?step(d.outSampleRate, file: d.transcoding ? d.sampleRate : null),
    ?step(d.outChannels, file: d.transcoding ? d.channels : null),
  ];
}

List<(String title, String why, {bool wrong})> _reasons(
  AppLocalizations l10n,
  TrackInfoData d,
) {
  final refused = d.conversions
      .where((c) => c.status == ConversionStatus.forcedFailed)
      .firstOrNull;
  String said(String raw) =>
      identical(refused, d.outFormat) ? sampleFormatLabel(l10n, raw) : raw;
  final changed = d.conversions.where((c) => c.converted);
  return [
    if (refused != null)
      (
        l10n.conversionRefused(said(refused.requested ?? '?')),
        l10n.conversionRefusedWhy(
          said(
            refused.output == null || refused.output == '?'
                ? refused.source
                : refused.output!,
          ),
        ),
        wrong: true,
      ),
    if (d.transcoding)
      (l10n.trackInfoVerdictServer, l10n.conversionServerWhy, wrong: false),
    if (refused == null && changed.isNotEmpty)
      changed.any((c) => c.status == ConversionStatus.autoConverted)
          ? (
              l10n.trackInfoVerdictOutput,
              l10n.conversionOutputWhy,
              wrong: false,
            )
          : (l10n.trackInfoVerdictAsSet, l10n.conversionSetWhy, wrong: false),
  ];
}

/// The file and the output side by side, an arrow from one to the other: what
/// changes on the way stands out.
class _FromTo extends StatelessWidget {
  final List<_Step> steps;

  const _FromTo(this.steps);

  static const double _mark = FlumaelTokens.controlS;

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    const outer = Radius.circular(FlumaelShape.l);
    const inner = Radius.circular(FlumaelShape.xs);

    Widget side(IconData icon, String title, {required bool out}) => Expanded(
      child: Container(
        padding: EdgeInsetsDirectional.fromSTEB(
          // Clear of the arrow, as the other side is.
          FlumaelTokens.rowInset + (out ? _mark / 2 : 0),
          FlumaelTokens.rowInset,
          FlumaelTokens.rowInset + (out ? 0 : _mark / 2),
          FlumaelTokens.rowInset,
        ),
        decoration: BoxDecoration(
          color: FillLevel.of(context) == FillSurface.dialog
              ? FillLevel.segment(context)
              : t.surfaceContainerHigh,
          borderRadius: BorderRadiusDirectional.horizontal(
            start: out ? inner : outer,
            end: out ? outer : inner,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // On a part of its own: it is seen, and stands on the words' line.
            FillLevel(
              surface: FillSurface.segment,
              child: IconMark(icon, size: _mark),
            ),
            const SizedBox(height: FlumaelTokens.controlGap),
            Text(title, style: FlumaelTokens.meta(color: t.inkMuted)),
            for (final s in steps)
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  out ? s.to : s.from,
                  maxLines: 1,
                  style: FlumaelTokens.titleL(
                    color: out && s.wrong
                        ? t.danger
                        : s.from == s.to
                        ? t.inkMuted
                        : t.ink,
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return Stack(
      alignment: Alignment.topCenter,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: FlumaelTokens.segmentGap,
            children: [
              side(AppIcons.audio_file, l10n.conversionFile, out: false),
              side(AppIcons.speaker, l10n.trackInfoOutput, out: true),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: FlumaelTokens.rowInset),
          child: Container(
            width: _mark,
            height: _mark,
            decoration: BoxDecoration(color: t.primary, shape: BoxShape.circle),
            child: Icon(AppIcons.arrow_forward, size: 22, color: t.onPrimary),
          ),
        ),
      ],
    );
  }
}
