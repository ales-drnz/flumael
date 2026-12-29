// Friends on the album page hold still: the aside is one row of one height
// whether a friend is listening now or only listened before, so the track list
// does not move when Marco presses play or stops.
import 'package:flumael/infrastructure/friends/friend_protocol.dart';
import 'package:flumael/infrastructure/friends/friend_store.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/player/audio/models/playable_track.dart';
import 'package:flumael/player/audio/models/playback_snapshot.dart';
import 'package:flumael/player/audio/providers/player_controller_provider.dart';
import 'package:flumael/player/audio/providers/player_state_providers.dart';
import 'package:flumael/player/friends/friends_controller.dart';
import 'package:flumael/shared/providers/library_data_providers.dart';
import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/track_row.dart';
import 'package:flumael/theme/app_theme.dart';
import 'package:flumael/views/friends/listening_friends.dart';
import 'package:flumael/views/library/pages/album_page.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/real_fonts.dart';
import 'friend_fakes.dart';

class _StubPlayerController extends PlayerController {
  @override
  Stream<PlaybackSnapshot> build() =>
      Stream<PlaybackSnapshot>.value(const PlaybackSnapshot());
}

const _album = MediaEntity(
  id: 'al1',
  name: 'Glass',
  type: MediaItemType.album,
  artist: 'Neon Harbour',
);

final _tracks = [
  for (var i = 1; i <= 6; i++)
    MediaEntity(
      id: 't$i',
      name: 'Track $i',
      type: MediaItemType.song,
      artist: 'Neon Harbour',
      album: 'Glass',
      albumId: 'al1',
      indexNumber: i,
    ),
];

int _hoursAgo(int h) =>
    DateTime.now().subtract(Duration(hours: h)).millisecondsSinceEpoch;

final _marco = friend(
  1,
  'Marco',
  history: [
    FriendPlay(
      title: 'Track 2',
      artist: 'Neon Harbour',
      album: 'Glass',
      atMs: _hoursAgo(2),
    ),
  ],
);
final _sara = friend(
  2,
  'Sara',
  history: [
    FriendPlay(
      title: 'Track 1',
      artist: 'Neon Harbour',
      album: 'Glass',
      atMs: _hoursAgo(3),
    ),
  ],
);

/// Marco and Sara listened before; with [marcoLive] Marco plays it now.
FriendsState _state({required bool marcoLive}) => FriendsState(
  loaded: true,
  data: FriendData(friends: [_marco, _sara]),
  online: {
    if (marcoLive)
      _marco.id: playing('Marco', artist: 'Neon Harbour', album: 'Glass'),
  },
);

Future<FakeFriends> _pumpAlbum(
  WidgetTester tester, {
  required double width,
  required FriendsState state,
  double textScale = 1,
}) async {
  tester.view.physicalSize = Size(width, 1400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues(<String, Object>{});
  final prefs = await SharedPreferences.getInstance();
  final fake = FakeFriends(state);
  await tester.pumpWidget(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        currentServerIdProvider.overrideWithValue(null),
        ownServerIdProvider.overrideWithValue(null),
        playerControllerProvider.overrideWith(_StubPlayerController.new),
        currentTrackProvider.overrideWith(
          (ref) => Stream<PlayableTrack?>.value(null),
        ),
        friendsControllerProvider.overrideWith(() => fake),
        itemEntityProvider.overrideWith((ref, id) async => _album),
        albumTracksProvider.overrideWith((ref, id) async => _tracks),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: const AlbumPage(id: 'al1', album: _album),
      ),
    ),
  );
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  return fake;
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 10; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  // Real faces: whether a line is cut depends on their widths.
  setUpAll(loadRealFonts);

  // 390: a round button. 900 and 1280: labelled.
  for (final width in [390.0, 900.0, 1280.0]) {
    for (final scale in [1.0, 1.3]) {
      testWidgets('the track list holds still when a friend starts and '
          'stops listening ($width pt, ${scale}x)', (tester) async {
        final fake = await _pumpAlbum(
          tester,
          width: width,
          state: _state(marcoLive: false),
          textScale: scale,
        );
        final firstTrack = find.byType(TrackRow).first;
        final aside = find.byType(ListeningFriends);
        expect(aside, findsOneWidget);
        final trackIdle = tester.getRect(firstTrack);
        final asideIdle = tester.getRect(aside);

        fake.value = _state(marcoLive: true);
        await _settle(tester);
        expect(find.textContaining('Marco is listening now'), findsOneWidget);
        expect(tester.getRect(firstTrack), trackIdle, reason: 'Marco live');
        expect(tester.getRect(aside), asideIdle, reason: 'Marco live');

        fake.value = _state(marcoLive: false);
        await _settle(tester);
        expect(find.textContaining('Marco is listening now'), findsNothing);
        expect(tester.getRect(firstTrack), trackIdle, reason: 'Marco left');
        expect(tester.getRect(aside), asideIdle, reason: 'Marco left');
        expect(tester.takeException(), isNull);
      });
    }
  }

  testWidgets('idle: the latest listen whole, then who else, on two lines', (
    tester,
  ) async {
    await _pumpAlbum(tester, width: 1280, state: _state(marcoLive: false));
    final title = find.textContaining('Marco played it');
    final also = find.textContaining('Also Sara, ');
    expect(title, findsOneWidget);
    expect(also, findsOneWidget);
    expect(tester.getRect(also).top, greaterThan(tester.getRect(title).top));
    // Neither line is cut.
    for (final f in [title, also]) {
      expect(
        tester.renderObject<RenderParagraph>(f).didExceedMaxLines,
        isFalse,
      );
    }
  });

  testWidgets('a live friend\'s line is whole', (tester) async {
    await _pumpAlbum(tester, width: 1280, state: _state(marcoLive: true));
    for (final text in ['Marco is listening now', 'Sara played it']) {
      final f = find.textContaining(text);
      expect(f, findsOneWidget);
      expect(
        tester.renderObject<RenderParagraph>(f).didExceedMaxLines,
        isFalse,
        reason: text,
      );
    }
  });

  testWidgets('the offer is in the row, at its end', (tester) async {
    await _pumpAlbum(tester, width: 900, state: _state(marcoLive: true));
    final aside = tester.getRect(find.byType(ListeningFriends));
    final offer = tester.getRect(find.text('Listen with Marco'));
    // In the same row: vertically centred on it, at its end.
    expect(offer.center.dy, moreOrLessEquals(aside.center.dy, epsilon: 1));
    expect(offer.right, greaterThan(aside.center.dx));
    expect(offer.right, lessThanOrEqualTo(aside.right));
  });

  testWidgets('the offer is announced with the friend\'s name, at every '
      'width', (tester) async {
    for (final width in [390.0, 1280.0]) {
      await _pumpAlbum(tester, width: width, state: _state(marcoLive: true));
      final handle = tester.ensureSemantics();
      // A labelled button reads its label; the glyph its tooltip.
      final node = tester.getSemantics(
        find.descendant(
          of: find.byType(ListeningFriends),
          matching: find.byIcon(AppIcons.headphones),
        ),
      );
      final data = node.getSemanticsData();
      expect(
        '${data.label} ${data.tooltip}',
        contains('Listen with Marco'),
        reason: '$width pt',
      );
      expect(data.hasAction(SemanticsAction.tap), isTrue, reason: '$width pt');
      handle.dispose();
    }
  });
}
