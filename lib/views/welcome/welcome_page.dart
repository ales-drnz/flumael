import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flumael/infrastructure/domain/sort_field.dart';
import 'package:flumael/infrastructure/for_you/for_you_feed.dart';
import 'package:flumael/infrastructure/for_you/taste_answers.dart';
import 'package:flumael/infrastructure/for_you/taste_survey.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/infrastructure/null_music_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/settings_pages.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/providers/taste_answers_provider.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/collection/collection_file.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/piece_flights.dart';
import 'package:flumael/shared/widgets/sheets/cover_wall.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/shared/widgets/wall/wall_covers.dart';
import 'package:flumael/shared/widgets/wall/wall_grid.dart';
import 'package:flumael/shared/widgets/wall/wall_view.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/welcome/source/connecting.dart';
import 'package:flumael/views/welcome/source/source_tiles.dart';
import 'package:flumael/views/welcome/taste/artist_wall.dart';
import 'package:flumael/views/welcome/taste/genre_wall.dart';
import 'package:flumael/views/welcome/taste/taste_dock.dart';
import 'package:flumael/views/welcome/taste/what_to_show.dart';
import 'package:flumael/views/welcome/welcome_gate.dart';
import 'package:flumael/views/welcome/welcome_head.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// In their order. One more goes in here, in [_WelcomePageState._has] and in
/// [_WelcomePageState._view]; after the last comes Home.
enum _Step { source, wall, genres, artists, albums, show }

/// The first run: where the music is, then what the listener likes of it. One
/// wall from the first frame on: its squares are the four sources, the letters
/// of a code, the listener's own covers, the genres those covers are of. What
/// is picked goes into the dock at its foot, what is not becomes the next
/// step's. Each step can be passed, and one with nothing to ask is never seen.
class WelcomePage extends ConsumerStatefulWidget {
  const WelcomePage({super.key}) : again = false;

  /// The questions alone, of the server in use, asked again from the settings:
  /// they begin from what was answered before, and the new answers take its
  /// place. Nothing is put in the Library. It closes with true once they were
  /// given, and any other way out changes nothing.
  const WelcomePage.again({super.key}) : again = true;

  final bool again;

  static const String location = '/welcome';

  @override
  ConsumerState<WelcomePage> createState() => _WelcomePageState();
}

class _WelcomePageState extends ConsumerState<WelcomePage>
    with TickerProviderStateMixin {
  static const int _artistsAsked = 30;
  static const int _artistsAskedNarrow = 23;
  static const int _albumsAsked = 32;

  late _Step _step = widget.again ? _Step.wall : _Step.source;

  /// The next step is being asked for.
  bool _waiting = false;

  /// On the way to Home.
  bool _leaving = false;

  /// The keyboard's place in each step before anything in it is reached.
  final _keys = FocusNode(debugLabel: 'welcome', skipTraversal: true);

  /// Where each step was left.
  final Map<_Step, double> _offsets = {};
  ScrollController _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    _ask.addListener(_onAsk);
    if (widget.again) {
      // There is no wall of covers to wait on.
      _wallUp = false;
      _bare = true;
      unawaited(_askAgain());
    }
  }

  @override
  void dispose() {
    _scope.cancel();
    _rest?.cancel();
    _patience?.cancel();
    _typed?.cancel();
    _ask
      ..removeListener(_onAsk)
      ..dispose();
    _covers.dispose();
    _scroll.dispose();
    _going.dispose();
    _turning.dispose();
    _name.dispose();
    _keys.dispose();
    super.dispose();
  }

  // The source and the wall.

  late final Connecting _ask = Connecting(
    ref,
    onReady: () => unawaited(_connected()),
  );
  late final WallCovers _covers = WallCovers(ref);

  /// Everything asked of the server, given up with the page.
  final _scope = RequestScope();
  String? _server;
  TasteSurvey? _survey;

  /// Whether there is anything to ask; it answers with [_genres] read.
  Future<bool>? _worth;
  List<GenreChoice> _genres = const [];

  /// For the wall: the most played come first.
  List<MediaEntity> _found = const [];

  /// The squares that become genres.
  Set<WallCell> _stay = const {};
  WallGrid? _hungOn;

  /// Nothing stands on the covers: no title, no button.
  bool _bare = false;

  /// The wall is full, and the questions are still on their way.
  bool _slow = false;

  /// Until the genres are whole.
  bool _wallUp = true;
  Timer? _rest;
  Timer? _patience;

  late final AnimationController _going = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  /// [_going] in seconds, for the genres' tiles; null when they are whole.
  final ValueNotifier<double?> _turning = ValueNotifier(null);

  /// How long the wall stands full: there is nothing to read on it, and
  /// nothing to press. A touch anywhere goes on at once.
  static const Duration _stands = Duration(milliseconds: 1100);

  /// The longest it is waited for: the first cover, then the others.
  static const Duration _toBegin = Duration(milliseconds: 1500);
  static const Duration _toFill = Duration(milliseconds: 1900);

  static WallGrid _grid(BuildContext context) =>
      WallGrid.of(MediaQuery.sizeOf(context), WelcomeHead.heightOf(context));

  SourceStep _asked = SourceStep.choose;

  void _onAsk() {
    final step = _ask.step;
    if (step == SourceStep.reading) {
      if (_step == _Step.source && _ask.albums.isNotEmpty) {
        _found = _ask.albums;
        _hang();
      }
    } else if (_asked == SourceStep.reading) {
      _covers.takeDown();
    }
    if (_asked != step) {
      _asked = step;
      _toKeys(typing: _ask.typing);
    }
  }

  /// Each step begins at its first control: before it, or in its field.
  void _toKeys({bool typing = false}) {
    if (typing) {
      // A field takes the keyboard by itself only where nothing has it.
      FocusManager.instance.primaryFocus?.unfocus();
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _keys.requestFocus();
    });
  }

  /// Hangs what was found: round the folder that is being read, then over all
  /// of the window, the genres' own covers in their places.
  void _hang() {
    final grid = _hungOn = _grid(context);
    final reading = _step == _Step.source && _survey == null;
    final under = reading
        ? SourceTiles.placesOf(
            context,
            grid,
            _ask,
            _room(context, grid),
          ).nonNulls.firstOrNull
        : null;
    final cells = [
      for (final c in grid.cells)
        if (!reading ||
            c.$2 >= 0 && !(under?.overlaps(grid.rect(c).deflate(1)) ?? false))
          c,
    ];
    final first = {
      for (final (i, g) in _genres.indexed)
        if (g.covers.firstOrNull case final cover?)
          if (GenreWall.cellOf(context, grid, i) case final cell
              when cells.contains(cell))
            cell: cover,
    };
    _stay = first.keys.toSet();
    _covers.hang(grid, first: first, others: _found, cells: cells);
  }

  Future<void> _connected() async {
    if (_step != _Step.source || _survey != null) return;
    final controller = ref.read(musicServiceControllerProvider.notifier);
    final service = controller.service;
    final server = _server = ref
        .read(musicServiceControllerProvider)
        .value
        ?.currentServer
        ?.id;
    if (service == null || server == null) return _finish();
    // What was saved is read now: later it would undo what is kept.
    ref.read(tasteAnswersControllerProvider);
    FocusManager.instance.primaryFocus?.unfocus();
    final survey = _survey = TasteSurvey(
      service,
      serverId: server,
      day: ForYouFeed.dayOf(DateTime.now()),
    );
    final worth = _worth = _open(survey);
    final most = _grid(context).cells.length + 24;
    final albums = _scope
        .run(() => service.getAlbums(limit: most, sortBy: SortField.playCount))
        .timeout(const Duration(seconds: 6))
        .catchError((Object e, StackTrace s) {
          if (!isRequestCancelled(e) && mounted) {
            ErrorReporter.reportOnce(
              e,
              s,
              source: 'library',
              key: 'first-albums',
              context: 'the covers of the first run',
            );
          }
          return const <MediaEntity>[];
        });
    // Whoever is still in the browser misses none of it.
    final (found, _) = await (albums, _inFront()).wait;
    // The genres' covers in their places from the start, where they are quick.
    await worth.timeout(
      const Duration(milliseconds: 600),
      onTimeout: () => false,
    );
    if (!mounted || _leaving) return;
    _found = [..._found, ...found, ...survey.pool];
    _hang();
    unawaited(
      worth.then((asks) {
        // Later than the others: they still have their squares.
        if (mounted && asks && _step == _Step.wall && !_waiting) _hang();
      }),
    );
    await _until(() => _covers.shown > 0 || _covers.isDone, _toBegin);
    if (_leaving) return;
    setState(() {
      _step = _Step.wall;
      _bare = true;
    });
    _toKeys();
    if (_covers.isEmpty) return _pass();
    await _until(() => _covers.isDone, _toFill);
    _rest = Timer(_stands, _pass);
  }

  Future<bool> _open(TasteSurvey survey) => _scope.run(() async {
    if (!await survey.worthAsking || survey.failed) {
      _nothing = true;
      return false;
    }
    final genres = await survey.genres();
    if (mounted) _genres = genres;
    return true;
  });

  /// The server has nothing to choose between, or did not answer.
  bool _nothing = false;

  Future<void> _askAgain() async {
    _patience = Timer(const Duration(milliseconds: 400), () {
      if (mounted) setState(() => _slow = true);
    });
    await ref.read(musicServiceControllerProvider.future);
    if (!mounted) return;
    final server = _server = ref.read(ownServerIdProvider);
    final service = ref.read(musicServiceControllerProvider.notifier).service;
    final before = await ref.read(tasteAnswersControllerProvider.future);
    if (!mounted) return;
    final survey = _survey = TasteSurvey(
      service ?? NullMusicService(),
      serverId: server ?? '',
      day: ForYouFeed.dayOf(DateTime.now()),
    );
    final asks = await _open(survey);
    _patience?.cancel();
    if (!mounted) return;
    setState(() => _slow = false);
    if (!asks) return;
    _answers = before;
    // One picked before can be let go, also where the wall would not have it.
    final here = {for (final g in _genres) g.key};
    _genres = [
      ..._genres,
      for (final MapEntry(:key, value: name) in before.genres.entries)
        if (!here.contains(key)) GenreChoice(key: key, name: name),
    ];
    await _goTo(_Step.genres.index);
  }

  /// What stands in the questions' place while they are not there.
  Widget _instead(BuildContext context) {
    if (_slow) return const Center(child: FlumaelLoading());
    if (!_nothing) return const SizedBox.expand();
    final l10n = AppLocalizations.of(context);
    final failure = _survey?.failure;
    return failure == null
        ? PageMessage(
            icon: AppIcons.tune,
            title: l10n.tasteNothingTitle,
            message: l10n.tasteNothingMessage,
          )
        : PageMessage(
            icon: AppIcons.cloud_off,
            title: l10n.tasteFailedTitle,
            error: failure,
            onAction: () {
              setState(() => _nothing = false);
              unawaited(_askAgain());
            },
          );
  }

  /// Until [done], as the covers come, and no longer than [most].
  Future<void> _until(bool Function() done, Duration most) async {
    final over = Completer<void>();
    void look() {
      if (done() && !over.isCompleted) over.complete();
    }

    _patience = Timer(most, () {
      if (!over.isCompleted) over.complete();
    });
    _covers.addListener(look);
    look();
    await over.future;
    _patience?.cancel();
    if (mounted) _covers.removeListener(look);
  }

  /// When the app is the one being looked at.
  static Future<void> _inFront() async {
    final now = WidgetsBinding.instance.lifecycleState;
    if (now == null ||
        now == AppLifecycleState.resumed ||
        // A desktop's window that is seen but has not the keyboard.
        now == AppLifecycleState.inactive) {
      return;
    }
    final back = Completer<void>();
    final listener = AppLifecycleListener(onResume: back.complete);
    await back.future;
    listener.dispose();
  }

  bool _passing = false;

  Future<void> _pass() async {
    _rest?.cancel();
    if (_step != _Step.wall || _passing) return;
    _passing = true;
    _patience?.cancel();
    _patience = Timer(const Duration(seconds: 2), () {
      if (mounted) setState(() => _slow = true);
    });
    final asks = await _worth!;
    _patience?.cancel();
    if (!mounted || _leaving) return;
    if (_slow) setState(() => _slow = false);
    unawaited(asks ? _goTo(_Step.genres.index) : _finish());
  }

  /// The wall gives way: all but the covers the next step begins with.
  Future<void> _clear() async {
    if (FlumaelMotion.reduced(context)) {
      _going.value = 1;
      _bare = false;
    } else {
      void tell() => _turning.value =
          _going.value * _going.duration!.inMilliseconds / 1000;
      _turning.value = 0;
      _rest = Timer(const Duration(milliseconds: 300), () {
        if (mounted) setState(() => _bare = false);
      });
      _going.addListener(tell);
      await _going.forward();
      if (!mounted) return;
      _going.removeListener(tell);
      _turning.value = null;
    }
    setState(() => _wallUp = false);
    _covers.takeDown();
  }

  // The questions.

  /// Kept once, at the end.
  TasteAnswers _answers = TasteAnswers.none;
  ArtistPlaces? _artists;
  List<MediaEntity> _albums = const [];

  /// What the artists and the albums were asked for: the same again on the way
  /// back and forth.
  String? _artistsFor;
  String? _albumsFor;

  void _answer(TasteAnswers answers) => setState(() => _answers = answers);

  /// Whether [step] has something to show; it is there when this answers.
  Future<bool> _has(_Step step) async => switch (step) {
    _Step.source || _Step.wall => true,
    _Step.genres => _genres.isNotEmpty,
    _Step.artists => await _readArtists(),
    _Step.albums => await _readAlbums(),
    // Never alone: a server that answers nothing leads Home.
    _Step.show =>
      !widget.again &&
          (_genres.isNotEmpty ||
              _albums.isNotEmpty ||
              (_artists?.all.isNotEmpty ?? false)),
  };

  Future<bool> _readArtists() async {
    final asked = _answers.genres.keys.join(',');
    if (_artists == null || _artistsFor != asked) {
      final narrow = !WallGrid.isWide(MediaQuery.sizeOf(context));
      // The ones picked keep their place at the front.
      final picked = _answers.artists;
      final found = await _scope.run(
        () => _survey!.artists(
          _answers,
          shown: {for (final a in picked) a.id},
          count: (narrow ? _artistsAskedNarrow : _artistsAsked) - picked.length,
        ),
      );
      _artists = ArtistPlaces([...picked, ...found]);
      _artistsFor = asked;
      _offsets.remove(_Step.artists);
    }
    return _artists!.all.isNotEmpty;
  }

  Future<bool> _readAlbums() async {
    final asked = [
      ..._answers.genres.keys,
      ..._answers.artists.map((a) => a.id),
    ].join(',');
    if (_albumsFor != asked) {
      final picked = _answers.albums;
      final found = await _scope.run(
        () => _survey!.albums(
          _answers,
          shown: {for (final a in picked) a.id},
          count: _albumsAsked - picked.length,
        ),
      );
      _albums = [...picked, ...found];
      _albumsFor = asked;
      _offsets.remove(_Step.albums);
    }
    return _albums.isNotEmpty;
  }

  /// The ones that stand somewhere else in [to] than they do now: on the wall
  /// of their own step, in the dock of the others.
  List<String> _travelling(_Step from, _Step to) => [
    for (final (kind, ids) in [
      (
        _Step.genres,
        [
          for (final g in _genres)
            if (_answers.hasGenre(g.key)) genrePiece(g),
        ],
      ),
      (_Step.artists, [for (final a in _answers.artists) a.id]),
      (_Step.albums, [for (final a in _answers.albums) a.id]),
    ])
      if ((from == kind) != (to == kind)) ...ids,
  ];

  /// To the step at [index], or the next one that way that has something to
  /// ask; past the last, Home.
  Future<void> _goTo(int index) async {
    final from = _step;
    if (_waiting || _leaving) return;
    setState(() => _waiting = true);
    final way = index < from.index ? -1 : 1;
    var at = index;
    while (at < _Step.values.length && !await _has(_Step.values[at])) {
      if (!mounted) return;
      at += way;
    }
    if (!mounted || _leaving) return;
    if (at >= _Step.values.length) return _finish();
    final to = _Step.values[at];
    if (to.index <= _Step.wall.index) {
      // Nothing before this one after all.
      return setState(() => _waiting = false);
    }
    if (_scroll.hasClients) _offsets[from] = _scroll.offset;
    final old = _scroll;
    if (_finding) _find(false);
    final window = MediaQuery.sizeOf(context);
    PieceFlights.instance.carry(
      context,
      _travelling(from, to),
      // What the dock covers, or the title, does not travel.
      within: from == _Step.wall
          ? null
          : Rect.fromLTRB(
              0,
              WelcomeHead.heightOf(context),
              window.width,
              window.height - _footOf(context) - TasteDock.height,
            ),
      change: () => setState(() {
        _waiting = false;
        _scroll = ScrollController(initialScrollOffset: _offsets[to] ?? 0);
        _step = to;
      }),
    );
    // The step on its way out still has it.
    Timer(const Duration(seconds: 1), old.dispose);
    _toKeys();
    if (from == _Step.wall) await _clear();
  }

  static double _footOf(BuildContext context) =>
      math.max(
        MediaQuery.paddingOf(context).bottom,
        MediaQuery.viewInsetsOf(context).bottom,
      ) +
      switch (MediaQuery.sizeOf(context)) {
        final w when WallGrid.isLow(w) => 12,
        final w when WallGrid.isWide(w) => 24,
        _ => 8,
      };

  /// What the keyboard and the button over it take from what is typed in.
  static double _keyboardOf(BuildContext context) {
    final keys = MediaQuery.viewInsetsOf(context).bottom;
    return keys == 0 || _cramped(context)
        ? keys
        : _footOf(context) + TasteDock.height;
  }

  /// Whether the keyboard leaves no room for the button too: its own key goes
  /// on as well.
  static bool _cramped(BuildContext context) {
    final keys = MediaQuery.viewInsetsOf(context).bottom;
    return keys > 0 &&
        MediaQuery.sizeOf(context).height -
                keys -
                WelcomeHead.heightOf(context) <
            TasteDock.height + 120;
  }

  bool get _byPassword =>
      _step == _Step.source &&
      (_ask.step == SourceStep.plex || _ask.step == SourceStep.servers);

  Widget _passwordButton(BuildContext context) => FlumaelButton(
    label: AppLocalizations.of(context).welcomeByPassword,
    style: FlumaelButtonStyle.soft,
    onTap: _ask.busy ? null : _ask.byPassword,
  );

  /// From the wall's first row to the button.
  static double _room(BuildContext context, WallGrid grid) =>
      grid.window.height -
      grid.top -
      _footOf(context) -
      TasteDock.height -
      FlumaelTokens.controlGap;

  // Someone who is not on the wall.

  final _name = TextEditingController();
  bool _finding = false;
  ArtistPlaces? _named;

  /// The server did not answer: not the same as nobody.
  bool _unheard = false;
  int _look = 0;
  Timer? _typed;

  void _find(bool on) {
    _typed?.cancel();
    setState(() {
      _finding = on;
      _named = null;
      _unheard = false;
      _look++;
      _name.clear();
    });
    _toKeys(typing: on);
  }

  void _lookFor(String name) {
    final mine = ++_look;
    _typed?.cancel();
    if (name.trim().isEmpty) {
      return setState(() {
        _named = null;
        _unheard = false;
      });
    }
    _typed = Timer(const Duration(milliseconds: 250), () async {
      List<MediaEntity>? found;
      try {
        found = await _scope.run(() => _survey!.artistsNamed(name.trim()));
      } catch (e, s) {
        if (!mounted || isRequestCancelled(e)) return;
        ErrorReporter.report(e, s, source: 'search', context: 'an artist');
      }
      if (!mounted || mine != _look) return;
      setState(() {
        _named = ArtistPlaces(found ?? const []);
        _unheard = found == null;
      });
    });
  }

  /// Chosen from what was found, they stand on the wall with the others.
  bool _takeFound(MediaEntity artist) {
    _answer(_answers.toggleArtist(artist));
    final on = _answers.has(artist);
    if (on) {
      _artists!.bring(artist, _answers.has);
      final mine = _look;
      _typed = Timer(const Duration(milliseconds: 650), () {
        if (mounted && mine == _look) _find(false);
      });
    }
    return on;
  }

  // Forth, back and out.

  void _on() {
    if (_step == _Step.source) return _ask.act();
    if (_step == _Step.wall) return unawaited(_finish());
    if (_step == _Step.show && _onlyChosen) _choose();
    unawaited(_goTo(_step.index + 1));
  }

  // What the Library shows.

  /// Everything, unless the listener says otherwise.
  bool _onlyChosen = false;

  /// What was picked is the Library's beginning.
  void _choose() {
    final collection = ref.read(collectionProvider.notifier);
    final picked = [..._answers.artists, ..._answers.albums];
    unawaited(() async {
      try {
        await collection.whenLoaded();
      } catch (_) {
        // Said where it was read: the Library stays whole.
        return;
      }
      await collection.addAll(picked);
      await collection.turn(on: true);
    }());
  }

  Future<void> _fromFile() async {
    final server = ref.read(musicServiceControllerProvider).value;
    final took = await importCollection(
      context,
      ref,
      server: server?.currentServer?.name ?? '',
    );
    if (took && mounted) await _finish(told: true);
  }

  bool get _canGoBack => switch (_step) {
    _Step.source => _ask.canGoBack && _survey == null,
    _Step.wall || _Step.genres => false,
    _Step.artists => _finding || _genres.isNotEmpty,
    _Step.albums || _Step.show => true,
  };

  void _back() {
    if (!_canGoBack) {
      if (widget.again) _close();
      return;
    }
    if (_step == _Step.source) return _ask.back();
    if (_finding) return _find(false);
    unawaited(_goTo(_step.index - 1));
  }

  /// Asked again, out of it with everything as it was.
  void _close() => Navigator.of(context).pop();

  /// Asked again and answered.
  void _replace() {
    _leaving = true;
    if (_server case final server?) {
      unawaited(
        ref
            .read(tasteAnswersControllerProvider.notifier)
            .keep(server, _answers.again(DateTime.now())),
      );
    }
    Navigator.of(context).pop(true);
  }

  /// To Home, from wherever it is: what was picked so far is kept. Who leaves
  /// the questions unanswered hears once where they are, unless what they like
  /// was [told] in another way.
  Future<void> _finish({bool told = false}) async {
    if (_leaving) return;
    if (widget.again) return _replace();
    final later = !told && _survey != null && !_nothing && _answers.isEmpty;
    final root = Navigator.of(context, rootNavigator: true);
    final messenger = ScaffoldMessenger.of(context);
    final l10n = AppLocalizations.of(context);
    setState(() => _leaving = true);
    _scope.cancel();
    _ask.leave();
    unawaited(ref.read(welcomeGateProvider.notifier).finish());
    final server = _server;
    if (server != null && !_answers.isEmpty) {
      unawaited(
        ref
            .read(tasteAnswersControllerProvider.notifier)
            .keep(server, _answers),
      );
    }
    // The wall goes, then Home comes.
    if (!FlumaelMotion.reduced(context)) {
      await Future<void>.delayed(_goes);
      if (!mounted) return;
    }
    context.go('/');
    if (!later) return;
    // Home is there, or it would go with this page.
    Timer(const Duration(milliseconds: 600), () {
      showAppMessage(
        messenger,
        l10n.welcomeLaterWhere,
        action: l10n.welcomeLaterChoose,
        onUndo: () => unawaited(askTasteAgain(root, messenger)),
        duration: const Duration(seconds: 10),
      );
    });
  }

  static const Duration _goes = Duration(milliseconds: 160);

  bool get _pickedHere => switch (_step) {
    _Step.genres => _answers.genres.isNotEmpty,
    _Step.artists => _answers.artists.isNotEmpty,
    _Step.albums => _answers.albums.isNotEmpty,
    _ => true,
  };

  @override
  Widget build(BuildContext context) {
    _ask.l10n = AppLocalizations.of(context);
    final grid = _grid(context);
    if (_hungOn != null && _hungOn != grid && _wallUp && !_going.isAnimating) {
      // The window changed: the same covers on the new squares.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _wallUp && _hungOn != _grid(context)) _hang();
      });
    }
    return TokenScope(
      tokens: FlumaelTokens.frame(context),
      child: Builder(builder: _scene),
    );
  }

  Widget _scene(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _back},
      child: Focus(
        focusNode: _keys,
        autofocus: true,
        child: ListenableBuilder(
          listenable: _ask,
          builder: (context, _) => PopScope(
            canPop: !_canGoBack,
            onPopInvokedWithResult: (popped, _) {
              if (!popped) _back();
            },
            child: Scaffold(
              backgroundColor: t.surfaceContainer,
              // The dock rides over the keyboard, and the wall stays.
              resizeToAvoidBottomInset: false,
              body: AnimatedOpacity(
                opacity: _leaving ? 0 : 1,
                duration: FlumaelMotion.swap(context, _goes),
                child: _stack(context, t),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _stack(BuildContext context, FlumaelTokens t) {
    final step = _step;
    final gutter = WallGrid.gutterOf(MediaQuery.sizeOf(context));
    final foot = _footOf(context);
    final docked =
        _slow && !widget.again ||
        !_bare &&
            !_cramped(context) &&
            (step != _Step.source || _ask.action != null);
    // Little height: under the code there is only the button's own line.
    final beside =
        _byPassword &&
        _ask.action != null &&
        WallGrid.isLow(MediaQuery.sizeOf(context));
    // Behind the tiles until there are covers, then over the genres, which
    // come out from under it.
    final over = step.index > _Step.wall.index;
    final wall = _wallUp ? _wall(context) : null;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (!over) ?wall,
        AnimatedSwitcher(
          duration: FlumaelMotion.swap(
            context,
            const Duration(milliseconds: 360),
          ),
          reverseDuration: FlumaelMotion.swap(
            context,
            const Duration(milliseconds: 140),
          ),
          switchInCurve: const Interval(0.3, 1, curve: Curves.easeOut),
          layoutBuilder: (current, previous) => Stack(
            fit: StackFit.expand,
            children: [
              // Nothing can be reached in what is going. The same widgets
              // round what is there, or it would be built again as it goes.
              for (final child in [...previous, ?current])
                IgnorePointer(
                  key: child.key,
                  ignoring: child != current,
                  child: ExcludeFocus(
                    excluding: child != current,
                    child: ExcludeSemantics(
                      excluding: child != current,
                      child: child,
                    ),
                  ),
                ),
            ],
          ),
          child: switch (step) {
            _Step.source => _source(context),
            _Step.wall when widget.again => KeyedSubtree(
              key: const ValueKey(_Step.wall),
              child: _instead(context),
            ),
            _Step.wall => GestureDetector(
              key: const ValueKey(_Step.wall),
              behavior: HitTestBehavior.opaque,
              onTap: _pass,
              child: Semantics(
                liveRegion: true,
                label: AppLocalizations.of(context).welcomeConnected,
                child: const SizedBox.expand(),
              ),
            ),
            _ => _view(context, step, gutter, foot),
          },
        ),
        if (over) ?wall,
        WelcomeBar(
          scroll: _scroll,
          shown: widget.again || !_bare,
          first: step == _Step.source && _ask.step == SourceStep.choose,
          onBack: _canGoBack ? _back : null,
          onLater: widget.again ? _close : () => unawaited(_finish()),
          again: widget.again,
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: foot + TasteDock.height + 24,
          child: AnimatedOpacity(
            opacity: docked ? 1 : 0,
            duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
            child: _Fade(t.surfaceContainer),
          ),
        ),
        Positioned(
          left: gutter,
          right: gutter,
          bottom: foot,
          child: IgnorePointer(
            ignoring: !docked,
            child: ExcludeFocus(
              excluding: !docked,
              child: ExcludeSemantics(
                excluding: !docked,
                child: AnimatedOpacity(
                  opacity: docked ? 1 : 0,
                  duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    spacing: FlumaelTokens.itemGap,
                    children: [
                      if (beside) _passwordButton(context),
                      Flexible(
                        key: const ValueKey('dock'),
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(
                            maxWidth: TasteDock.maxWidth,
                          ),
                          child: _dock(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _wall(BuildContext context) => IgnorePointer(
    key: const ValueKey('squares'),
    child: ListenableBuilder(
      listenable: Listenable.merge([_covers, _going]),
      builder: (context, _) {
        final view = WallView(
          grid: _grid(context),
          covers: _covers,
          stay: _genres.isEmpty ? const {} : _stay,
          whole: _step != _Step.source,
          bare: _step != _Step.source,
          going: _step.index > _Step.wall.index
              ? _going.value * _going.duration!.inMilliseconds / 1000
              : null,
        );
        return _step == _Step.source
            ? ScrolledAway(scroll: _scroll, child: view)
            : view;
      },
    ),
  );

  Widget _source(BuildContext context) {
    final grid = _grid(context);
    final room = _room(context, grid);
    final places = SourceTiles.placesOf(context, grid, _ask, room).nonNulls;
    final end = places.map((r) => r.bottom).fold(0.0, math.max);
    final byPassword = _byPassword && !(grid.low && _ask.action != null);
    final keyboard = _keyboardOf(context);
    final quiet = byPassword
        ? FlumaelTokens.controlGap + FlumaelTokens.controlM
        : 0.0;
    return Padding(
      key: const ValueKey(_Step.source),
      padding: EdgeInsets.only(bottom: keyboard),
      child: SingleChildScrollView(
        controller: _scroll,
        child: SizedBox(
          height: math.max(
            grid.window.height - keyboard,
            end +
                quiet +
                FlumaelTokens.controlGap +
                (keyboard > 0
                    ? 0
                    : _footOf(context) +
                          (_ask.action == null ? 0 : TasteDock.height)),
          ),
          child: Stack(
            children: [
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: AnimatedSwitcher(
                  duration: FlumaelMotion.swap(
                    context,
                    const Duration(milliseconds: 260),
                  ),
                  reverseDuration: FlumaelMotion.swap(
                    context,
                    const Duration(milliseconds: 100),
                  ),
                  switchInCurve: const Interval(0.35, 1),
                  child: WelcomeHead(
                    key: ValueKey(_ask.step),
                    title: _ask.title,
                    line: switch (_ask.line) {
                      (final words, final waits) => WelcomeLine(
                        words,
                        waits: waits,
                      ),
                      null => null,
                    },
                  ),
                ),
              ),
              Positioned.fill(
                child: SourceTiles(grid: grid, ask: _ask, room: room),
              ),
              if (byPassword)
                Positioned(
                  top: end + FlumaelTokens.controlGap,
                  left: 0,
                  right: 0,
                  child: Center(child: _passwordButton(context)),
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _said = '';

  Widget _dock(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    if (_step == _Step.source || _step == _Step.wall) {
      // On its way out it says what it did.
      if (_step == _Step.source) _said = _ask.action ?? _said;
      return TasteDock(
        groups: const [],
        label: _slow ? l10n.welcomeSkip : _said,
        quiet: _slow,
        loading: !_slow && (_ask.busy || _survey != null),
        onGo: _on,
      );
    }
    void to(_Step step) => unawaited(_goTo(step.index));
    return TasteDock(
      groups: [
        if (_step != _Step.genres)
          (
            label: l10n.commonGenres,
            pieces: [
              for (final g in _genres)
                if (_answers.hasGenre(g.key)) pieceOfGenre(g),
            ],
            onTap: () => to(_Step.genres),
          ),
        if (_step != _Step.artists)
          (
            label: l10n.commonArtists,
            pieces: [for (final a in _answers.artists) pieceOf(a)],
            onTap: () => to(_Step.artists),
          ),
        if (_step != _Step.albums)
          (
            label: l10n.commonAlbums,
            pieces: [for (final a in _answers.albums) pieceOf(a)],
            onTap: () => to(_Step.albums),
          ),
      ],
      label: widget.again && _step == _Step.albums
          ? l10n.commonDone
          : _pickedHere
          ? l10n.settingsAddContinue
          : l10n.welcomeSkip,
      quiet: !_pickedHere && !(widget.again && _step == _Step.albums),
      loading: _waiting,
      onGo: _on,
    );
  }

  Widget _view(BuildContext context, _Step step, double gutter, double foot) {
    final l10n = AppLocalizations.of(context);
    final width = MediaQuery.sizeOf(context).width;
    final inner = math.min(width - 2 * gutter, WallGrid.maxWidth);
    final inset = (width - inner) / 2;
    Widget box(Widget child) => SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      sliver: SliverToBoxAdapter(child: child),
    );
    return CustomScrollView(
      key: ValueKey(step),
      controller: _scroll,
      slivers: [
        SliverToBoxAdapter(
          child: AnimatedOpacity(
            opacity: _bare ? 0 : 1,
            duration: FlumaelMotion.swap(context, FlumaelMotion.swapIn),
            child: WelcomeHead(
              title: switch (step) {
                _Step.genres => l10n.welcomeGenres,
                _Step.artists => l10n.welcomeArtists,
                _Step.show => l10n.collectionWhatToShow,
                _ => l10n.welcomeAlbums,
              },
              line: step == _Step.artists
                  ? ArtistFinder(
                      open: _finding,
                      name: _name,
                      onOpen: () => _find(true),
                      onClose: () => _find(false),
                      onChanged: _lookFor,
                    )
                  : null,
            ),
          ),
        ),
        switch (step) {
          _Step.genres => box(
            GenreWall(
              grid: _grid(context),
              turning: _turning,
              genres: _genres,
              chosen: (g) => _answers.hasGenre(g.key),
              onTap: (g) => _answer(_answers.toggleGenre(g)),
            ),
          ),
          _Step.artists when _named != null && _named!.all.isEmpty => box(
            WelcomeLine(
              _unheard
                  ? l10n.settingsServersSmbUnreachable
                  : l10n.welcomeNoArtist,
            ),
          ),
          _Step.artists when _named != null => box(
            ArtistWall(
              key: ValueKey(_named),
              places: _named!,
              chosen: (a) => _answers.has(a),
              onTap: _takeFound,
              near: (_, _) async => const [],
            ),
          ),
          _Step.artists => box(
            ArtistWall(
              places: _artists!,
              // Asked again after a wait: never of the answers it was built with.
              chosen: (a) => _answers.has(a),
              onTap: (a) {
                _answer(_answers.toggleArtist(a));
                return _answers.has(a);
              },
              near: (a, count) => _scope.run(
                () => _survey!.artists(
                  _answers,
                  shown: _artists!.ids,
                  count: count,
                  near: a,
                ),
              ),
            ),
          ),
          _Step.show => box(
            WhatToShow(
              server: ref.watch(musicServiceProvider).name,
              covers: _found,
              picked: [..._answers.artists, ..._answers.albums],
              chosen: _onlyChosen,
              onChanged: (v) => setState(() => _onlyChosen = v),
              onFile: () => unawaited(_fromFile()),
            ),
          ),
          _ => PageInset(
            inset: inset,
            child: SliverCoverGrid(
              maxSide: WallGrid.isWide(MediaQuery.sizeOf(context)) ? 148 : 120,
              itemCount: _albums.length,
              itemBuilder: (context, i) => CoverChoice(
                key: ValueKey(_albums[i].id),
                entity: _albums[i],
                chosen: _answers.has(_albums[i]),
                onTap: () => _answer(_answers.toggleAlbum(_albums[i])),
              ),
            ),
          ),
        },
        SliverToBoxAdapter(
          child: SizedBox(height: foot + TasteDock.height + 24),
        ),
      ],
    );
  }
}

/// The wall going into the ground before it reaches the dock.
class _Fade extends StatelessWidget {
  final Color ground;

  const _Fade(this.ground);

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            ground.withValues(alpha: 0),
            ground.withValues(alpha: 0.6),
            ground.withValues(alpha: 0.95),
          ],
          stops: const [0, 0.5, 1],
        ),
      ),
    ),
  );
}
