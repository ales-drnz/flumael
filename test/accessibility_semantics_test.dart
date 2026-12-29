// Accessibility semantics for the two surfaces where a screen-reader user
// gets nothing from the pixels: artwork, and the transport controls.
//
// Both are easy to break without any visible symptom, which is why they are
// pinned here rather than checked by hand:
//
//   * Artwork is **decorative by default**. Almost every cover in this app
//     sits next to a `Text` with the same name, so annotating it would make
//     TalkBack read "Sinceramente, image, Sinceramente". The label is opt-in,
//     and when it is passed exactly one node must carry it — `CommonImage`
//     deliberately does NOT wrap its `ArtworkImage` branch, because that
//     widget annotates its own subtree and two nested nodes with the same
//     label are read out twice.
//   * The transport buttons are glyph-only. `AnimatedIcon` contributes no
//     semantics at all, so without a tooltip the single most important control
//     in the app announces nothing. The state-aware ones (shuffle, play/pause,
//     repeat) must also *change* with state: the only visual cue that shuffle
//     is on is the button's fill, which is exactly the cue that is unavailable.
//
// The assertions below are deliberately structural ("these two states produce
// different, non-empty tooltips") rather than comparisons with English copy,
// which is translated. The one exception is the repeat wording, which is
// asserted against `TrackRepeatMode.accessibilityLabel`: that method exists
// precisely so two repeat buttons cannot drift apart, and comparing against it
// pins the wiring without pinning the words.

import 'dart:typed_data';

import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/models/track_repeat_mode.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/widgets/player/player_controls.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Every node in the rendered semantics tree, root first.
List<SemanticsNode> _allSemanticsNodes(WidgetTester tester) {
  final nodes = <SemanticsNode>[];
  void visit(SemanticsNode node) {
    nodes.add(node);
    node.visitChildren((child) {
      visit(child);
      return true;
    });
  }

  final root = _rootSemanticsNode(tester);
  if (root != null) visit(root);
  return nodes;
}

/// The semantics root, found by walking the `PipelineOwner` tree.
///
/// `WidgetTester.binding.pipelineOwner` is the one-liner for this and is
/// deprecated; the owner that actually holds a `SemanticsOwner` is a *child*
/// of `rootPipelineOwner` (one per view), so it has to be searched for.
SemanticsNode? _rootSemanticsNode(WidgetTester tester) {
  SemanticsNode? found;
  void visitOwner(PipelineOwner owner) {
    found ??= owner.semanticsOwner?.rootSemanticsNode;
    owner.visitChildren(visitOwner);
  }

  visitOwner(tester.binding.rootPipelineOwner);
  return found;
}

/// Nodes flagged `isImage`. Counted rather than merely found, because the bug
/// this guards against is *two* nodes for one cover, not zero.
List<SemanticsData> _imageNodes(WidgetTester tester) =>
    _allSemanticsNodes(tester)
        .map((n) => n.getSemanticsData())
        .where((d) => d.flagsCollection.isImage)
        .toList();

/// Every non-empty tooltip in the tree, in traversal order.
List<String> _tooltips(WidgetTester tester) => _allSemanticsNodes(
  tester,
).map((n) => n.getSemanticsData().tooltip).where((t) => t.isNotEmpty).toList();

/// The `AppLocalizations` the widget under test actually resolved, read back
/// out of the tree rather than loaded separately. The repeat assertions are
/// about the *wiring* — a second, independently-loaded instance would let the
/// two drift and still agree.
AppLocalizations _l10n(WidgetTester tester) =>
    AppLocalizations.of(tester.element(find.byType(Scaffold)));

/// The tooltip on the semantics node enclosing [finder].
String tooltipOf(WidgetTester tester, Finder finder) =>
    tester.getSemantics(finder).getSemanticsData().tooltip;

Widget _app(Widget child) => ProviderScope(
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  ),
);

/// `PlayerController` with its `build` replaced — the real one reaches for
/// mpv, the taskbar, the dock menu and the artwork pipeline.
class _StubPlayerController extends PlayerController {
  _StubPlayerController(this.snapshot);

  final PlaybackSnapshot snapshot;

  @override
  Stream<PlaybackSnapshot> build() => Stream<PlaybackSnapshot>.value(snapshot);
}

/// The transport rows only need the snapshot; `currentTrack` / `playerQueue`
/// are overridden because their real bodies read `playbackServiceProvider`,
/// which throws unless a live engine was injected.
///
/// The override list is built inline rather than in a typed helper: Riverpod's
/// `Override` type is not part of the package's public export surface, so it
/// cannot be named here — only inferred.
Widget _playerApp(Widget child, PlaybackSnapshot snapshot) => ProviderScope(
  // Keyed on the snapshot so a re-pump with a different one REMOUNTS the
  // scope. Without this, Riverpod keeps the notifier the first override
  // created and every later state reads back as the first one — the tests
  // below would then compare a value against itself and pass on nothing.
  key: ValueKey<PlaybackSnapshot>(snapshot),
  // The root scope (this helper's result goes to pumpWidget); the lint only
  // sees a scope as root when it is written inside runApp / pumpWidget.
  overrides: [
    // ignore: riverpod_lint/scoped_providers_should_specify_dependencies -- root scope
    playerControllerProvider.overrideWith(
      () => _StubPlayerController(snapshot),
    ),
    // A track is loaded, so the transport is enabled — a disabled button
    // announcing correctly proves less.
    // ignore: riverpod_lint/scoped_providers_should_specify_dependencies -- root scope
    currentTrackProvider.overrideWith(
      (ref) => Stream<PlayableTrack?>.value(_track),
    ),
    // ignore: riverpod_lint/scoped_providers_should_specify_dependencies -- root scope
    playerQueueProvider.overrideWith(
      (ref) => Stream<List<PlayableTrack>>.value(const <PlayableTrack>[]),
    ),
  ],
  child: MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: Center(child: child)),
  ),
);

const _track = PlayableTrack(
  track: MediaEntity(id: 't1', name: 'Sinceramente', type: MediaItemType.song),
  mediaId: 'm1',
  playSessionId: 'p1',
  playbackSource: 'Streaming',
);

/// `testWidgets` with the semantics tree enabled for the duration of the body.
///
/// The handle must be disposed *inside* the test: the framework's
/// "was every SemanticsHandle disposed?" check runs before `addTearDown`
/// callbacks, so registering the dispose there fails every test that uses it.
void semanticsTest(
  String description,
  Future<void> Function(WidgetTester tester) body,
) {
  testWidgets(description, (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await body(tester);
    } finally {
      handle.dispose();
    }
  });
}

void main() {
  group('CommonImage is decorative unless labelled', () {
    semanticsTest('a placeholder with no label adds no image node', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(const CommonImage(placeholderIcon: AppIcons.album, width: 64)),
      );

      expect(
        _imageNodes(tester),
        isEmpty,
        reason:
            'artwork nearly always sits beside a Text with the same name — an '
            'unconditional node makes a screen reader read the album twice',
      );
    });

    semanticsTest('a placeholder with a label adds exactly one', (
      tester,
    ) async {
      await tester.pumpWidget(
        _app(
          const CommonImage(
            placeholderIcon: AppIcons.album,
            width: 64,
            semanticLabel: 'Nuovo Range',
          ),
        ),
      );

      final images = _imageNodes(tester);
      expect(images, hasLength(1));
      expect(images.single.label, 'Nuovo Range');
    });

    semanticsTest('the imageBytes branch behaves the same way', (tester) async {
      // Deliberately not a decodable image: `Image.memory`'s errorBuilder
      // falls back to the placeholder, and the point is that the label sits on
      // the wrapper so both renderings read identically.
      final bytes = Uint8List.fromList(<int>[1, 2, 3, 4]);

      await tester.pumpWidget(
        _app(
          CommonImage(
            placeholderIcon: AppIcons.album,
            width: 64,
            imageBytes: bytes,
          ),
        ),
      );
      await tester.pump();
      expect(_imageNodes(tester), isEmpty);

      await tester.pumpWidget(
        _app(
          CommonImage(
            placeholderIcon: AppIcons.album,
            width: 64,
            imageBytes: bytes,
            semanticLabel: 'Nuovo Range',
          ),
        ),
      );
      await tester.pump();

      final images = _imageNodes(tester);
      expect(
        images,
        hasLength(1),
        reason:
            'Image.memory is built with excludeFromSemantics: true so the '
            'wrapper owns the single node — drop that and the image and its '
            'error placeholder each contribute one',
      );
      expect(images.single.label, 'Nuovo Range');
    });

    semanticsTest('a label survives the auto-radius LayoutBuilder path', (
      tester,
    ) async {
      // No `width`, so `build` defers to a LayoutBuilder before annotating.
      await tester.pumpWidget(
        _app(
          const SizedBox(
            width: 120,
            height: 120,
            child: CommonImage(
              placeholderIcon: AppIcons.album,
              semanticLabel: 'Nuovo Range',
            ),
          ),
        ),
      );

      expect(_imageNodes(tester), hasLength(1));
    });
  });

  group('transport tooltips', () {
    Future<void> pump(WidgetTester tester, PlaybackSnapshot snapshot) async {
      await tester.pumpWidget(
        _playerApp(const Column(children: [PlayerTransport.wide()]), snapshot),
      );
      await tester.pumpAndSettle();
    }

    semanticsTest('every button carries one', (tester) async {
      await pump(tester, const PlaybackSnapshot());

      expect(
        _tooltips(tester),
        hasLength(5),
        reason:
            'shuffle, previous, play/pause, next, repeat — these glyphs carry '
            'no text and no semantics of their own',
      );
    });

    semanticsTest('no button announces itself twice', (tester) async {
      await pump(tester, const PlaybackSnapshot());

      for (final node in _allSemanticsNodes(tester)) {
        final d = node.getSemanticsData();
        if (d.tooltip.isEmpty) continue;
        expect(
          d.label,
          isNot(contains(d.tooltip)),
          reason:
              'a label equal to the tooltip is read out as "Next, Next" — '
              'the tooltip alone is the announcement',
        );
      }
    });

    semanticsTest('shuffle announces its state, not its action', (
      tester,
    ) async {
      await pump(tester, const PlaybackSnapshot());
      final off = tooltipOf(tester, find.byIcon(AppIcons.shuffle));

      await pump(tester, const PlaybackSnapshot(shuffle: true));
      final on = tooltipOf(tester, find.byIcon(AppIcons.shuffle));

      expect(off, isNotEmpty);
      expect(on, isNotEmpty);
      expect(
        on,
        isNot(off),
        reason:
            'the only visual cue that shuffle is on is the button\'s fill, '
            'which is exactly the cue a screen-reader user does not get',
      );
    });

    semanticsTest('play and pause do not share a tooltip', (tester) async {
      await pump(tester, const PlaybackSnapshot());
      final idle = tooltipOf(tester, find.byIcon(AppIcons.play_arrow));

      await pump(tester, const PlaybackSnapshot(playWhenReady: true));
      final playing = tooltipOf(tester, find.byIcon(AppIcons.pause));

      expect(idle, isNotEmpty);
      expect(playing, isNotEmpty);
      expect(playing, isNot(idle));
    });

    semanticsTest('repeat reads TrackRepeatMode.accessibilityLabel', (
      tester,
    ) async {
      final seen = <TrackRepeatMode, String>{};
      for (final mode in TrackRepeatMode.values) {
        await pump(tester, PlaybackSnapshot(repeatMode: mode));
        seen[mode] = tooltipOf(tester, find.byIcon(_repeatIcon(mode)));
      }

      for (final mode in TrackRepeatMode.values) {
        expect(
          seen[mode],
          mode.accessibilityLabel(_l10n(tester)),
          reason:
              'the wording lives on the enum so every repeat button reads the '
              'same — assert against it, do not retype it',
        );
      }
      expect(
        seen.values.toSet(),
        hasLength(3),
        reason: 'a three-way cycle needs three distinct announcements',
      );
    });
  });
}

IconData _repeatIcon(TrackRepeatMode mode) => switch (mode) {
  TrackRepeatMode.one => AppIcons.repeat_one,
  _ => AppIcons.repeat,
};
