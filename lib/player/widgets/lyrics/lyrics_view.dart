import 'package:flumael/infrastructure/domain/lyrics.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/providers/lyric_shift_provider.dart';
import 'package:flumael/player/widgets/lyrics/lyric_line.dart';
import 'package:flumael/player/widgets/lyrics/lyric_tools.dart';
import 'package:flumael/player/widgets/lyrics/synced_lyrics_view.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The playing track's lyrics.
class LyricsView extends ConsumerStatefulWidget {
  const LyricsView({super.key});

  @override
  ConsumerState<LyricsView> createState() => _LyricsViewState();
}

class _LyricsViewState extends ConsumerState<LyricsView> {
  LyricsDocument? _document;
  String? _raw;

  /// Parsed once per text, the same instance on every rebuild:
  /// [SyncedLyricsView] compares documents by identity.
  LyricsDocument _parse(String raw) {
    if (raw != _raw || _document == null) {
      _raw = raw;
      _document = parseLyrics(raw);
    }
    return _document!;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final track = ref.watch(currentTrackProvider.select((s) => s.value));
    if (track == null) return const SizedBox.shrink();
    void retry() => ref.read(playerControllerProvider.notifier).reloadDetails();
    if (track.detailsFailed) {
      return _Message(
        key: const ValueKey('lyrics_failed'),
        text: l10n.playerLyricsFailed,
        onRetry: retry,
      );
    }
    final inset = PageInset.of(context);
    return LayoutBuilder(
      builder: (context, c) {
        final fontSize = lyricFontSize(c.maxWidth - inset * 2);
        // The lyrics arrive a moment after the track does.
        if (!track.detailsLoaded) {
          return _Loading(fontSize: fontSize, inset: inset);
        }
        final raw = track.lyrics;
        final document = raw == null ? LyricsDocument.empty : _parse(raw);
        if (document.isEmpty) {
          // A server that fails quietly answers "none": asking again stays
          // at hand.
          return _Message(
            key: const ValueKey('lyrics_empty'),
            text: l10n.playerLyricsNotAvailable,
            onRetry: retry,
          );
        }
        final middle = document.isSynced ? c.maxHeight * 0.4 : 0.0;
        final shift = document.isSynced ? ref.watch(lyricShiftProvider) : null;
        final lines = _FadedEdges(
          child: SyncedLyricsView(
            key: const ValueKey('lyrics_view'),
            document: document,
            shift: shift ?? Duration.zero,
            fontSize: fontSize,
            padding: EdgeInsets.fromLTRB(
              inset,
              // The first line starts at the top, clear of the fading edge:
              // the sung one goes down to the middle and stays there.
              _FadedEdges.height,
              // What the line being sung grows by.
              inset + (c.maxWidth - inset * 2) * (1 - 1 / lyricSungScale),
              middle + FlumaelTokens.sectionGap,
            ),
          ),
        );
        return shift == null
            ? lines
            : LyricTools(
                inset: inset,
                translated: document.hasTranslations,
                child: lines,
              );
      },
    );
  }
}

/// Lines leave at the top and the bottom through the surface's own colour,
/// painted over them: no line is cut through its letters.
class _FadedEdges extends StatelessWidget {
  final Widget child;

  const _FadedEdges({required this.child});

  static const double height = 24;

  @override
  Widget build(BuildContext context) {
    final ground = FlumaelTokens.of(context).ground;
    Widget edge(Alignment from) => Align(
      alignment: from,
      child: IgnorePointer(
        child: Container(
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: from,
              end: -from,
              colors: [ground, ground.withValues(alpha: 0)],
            ),
          ),
        ),
      ),
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        edge(Alignment.topCenter),
        edge(Alignment.bottomCenter),
      ],
    );
  }
}

class _Message extends StatelessWidget {
  final String text;
  final VoidCallback onRetry;

  const _Message({super.key, required this.text, required this.onRetry});

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          text,
          textAlign: TextAlign.center,
          style: FlumaelTokens.titleL(color: FlumaelTokens.of(context).ink),
        ),
        const SizedBox(height: FlumaelTokens.itemGap),
        FlumaelButton(
          icon: AppIcons.refresh,
          label: AppLocalizations.of(context).commonTryAgain,
          style: FlumaelButtonStyle.soft,
          onTap: onRetry,
        ),
      ],
    ),
  );
}

/// The shape of a few lines, still.
class _Loading extends StatelessWidget {
  final double fontSize;
  final double inset;

  const _Loading({required this.fontSize, required this.inset});

  static const _widths = [0.78, 0.62, 0.86, 0.54, 0.7];

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Semantics(
      key: const ValueKey('lyrics_loading'),
      label: AppLocalizations.of(context).playerLyricsLoading,
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(inset, _FadedEdges.height, inset, 0),
        children: [
          for (final w in _widths)
            Padding(
              padding: EdgeInsets.symmetric(vertical: fontSize * 0.42),
              child: FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: w,
                child: Container(
                  height: fontSize * 0.85,
                  decoration: BoxDecoration(
                    color: t.soft,
                    borderRadius: BorderRadius.circular(FlumaelShape.s),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
