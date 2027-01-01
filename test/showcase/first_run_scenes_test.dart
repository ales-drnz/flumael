@Tags(['showcase'])
library;

import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/infrastructure/servers/shared/indexing/indexing_state.dart';
import 'package:flumael/shared/widgets/sheets/cover_wall.dart';
import 'package:flumael/views/welcome/taste/artist_wall.dart';
import 'package:flumael/views/welcome/welcome_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../tool/showcase/showcase.dart';
import 'first_run_library.dart';
import 'showcase_app.dart';
import 'showcase_player.dart';

/// The first run, from the first launch to Home: its stills, and its movements
/// as frames. `ONLY` names them, apart by commas, such as `1-codice_390_dark`.
final _only = (Platform.environment['ONLY'] ?? '').split(',');

/// A person in front of it: a finger or a pointer.
class Hand {
  Hand(this.t, this.s);

  final WidgetTester t;
  final Scene s;

  bool get phone => s.touch;

  Future<void> on(Finder f, {bool quick = false}) async {
    if (f.hitTestable().evaluate().isEmpty) {
      await s.still('perso');
      // ignore: avoid_print
      print('$f: ${f.evaluate().length}');
    }
    final target = f.hitTestable().first;
    if (phone) {
      await s.tapOn(target);
    } else {
      await s.moveOnto(target, ms: quick ? 300 : null);
      await s.click(settleMs: quick ? 60 : 140);
    }
    await s.settleImages();
  }

  Future<void> name(String text, {bool quick = false}) => on(
    find.bySemanticsLabel(RegExp('^${RegExp.escape(text)}(,.*)?\$')),
    quick: quick,
  );

  Future<void> say(String text, {bool quick = false}) =>
      on(find.text(text), quick: quick);

  Future<void> go() => say('Continua');
  Future<void> skip() => say('Salta');

  static const genres = ['Folk', 'Electronic', 'Jazz'];

  Future<void> pickGenres() async {
    for (final g in genres) {
      await name(g, quick: true);
      await s.wait(160);
    }
  }

  /// The nth on the wall that a hand can reach: which ones it shows is the
  /// survey's own choice.
  Future<void> _pick(Iterable<String> names, int nth) async {
    final within = names.where(
      (n) => find
          .bySemanticsLabel(RegExp('^${RegExp.escape(n)}(,.*)?\$'))
          .hitTestable()
          .evaluate()
          .isNotEmpty,
    );
    await name(within.elementAt(nth), quick: true);
  }

  Future<void> pickArtists([int? count]) async {
    for (final nth in [5, 1, 9, 14].take(count ?? (phone ? 3 : 4))) {
      final wall = t.widget<ArtistWall>(find.byType(ArtistWall));
      await _pick(wall.places.all.map((a) => a.name), phone ? nth ~/ 2 : nth);
      await s.wait(850);
    }
  }

  Future<void> pickAlbums() async {
    for (final nth in [0, 2, 4]) {
      await _pick(
        t
            .widgetList<CoverChoice>(find.byType(CoverChoice))
            .map((c) => c.entity.name),
        nth,
      );
      await s.wait(200);
    }
  }

  Future<void> code() async {
    await say('Plex');
    await s.wait(900);
  }

  /// To the genres, the wall gone.
  Future<void> connected() async {
    await code();
    await say('Apri plex.tv/link');
    for (var i = 0; i < 11; i++) {
      await s.wait(1000);
      await s.settleImages();
    }
  }

  /// As far as [step], everything picked on the way: 0 is the genres.
  Future<void> upTo(int step) async {
    await connected();
    if (step > 0) {
      await pickGenres();
      await go();
      await s.wait(1100);
    }
    if (step > 1) {
      await pickArtists();
      await go();
      await s.wait(1100);
    }
    if (step > 2) {
      await pickAlbums();
      await go();
      await s.wait(1100);
    }
    if (step > 3) {
      await go();
      await s.wait(1100);
    }
  }
}

class _Picker extends FilePickerPlatform {
  @override
  Future<String?> getDirectoryPath({
    String? dialogTitle,
    String? initialDirectory,
    Object? androidOptions,
    Object? linuxOptions,
    Object? webOptions,
    Object? windowsOptions,
  }) async => '/home/robin/Musica';
}

typedef Act = Future<void> Function(Hand h);

void main() {
  setUpAll(loadShowcaseFonts);

  void run(
    String name, {
    required Act ready,
    Act? play,
    List<String> sizes = const ['1440', '390'],
    bool light = false,
    double scale = 1,
    bool still = false,
    int servers = 1,
    bool answers = true,
    Size? size,
  }) {
    for (final w in sizes) {
      for (final dark in [true, if (light) false]) {
        final file = play == null
            ? '${name}_${w}_${dark ? 'dark' : 'light'}'
            : '${name}_$w';
        if (!_only.contains(file)) continue;
        final phone = w == '390';
        testWidgets(
          file,
          (t) async {
            final dir = play == null ? showcaseOut! : '$showcaseOut/$file';
            Directory(dir).createSync(recursive: true);
            final s = Scene(
              t,
              outDir: dir,
              fps: play == null ? 25 : null,
              touch: phone,
            );
            await pumpShowcaseApp(
              t,
              ShowcasePlayer(const [], playing: false),
              scene: s,
              size:
                  size ??
                  (phone ? const Size(390, 844) : const Size(1440, 900)),
              dark: dark,
              textScale: scale,
              still: still,
              firstRun: FirstRun(servers: servers, answers: answers),
            );
            if (!phone) {
              FocusManager.instance.highlightStrategy =
                  FocusHighlightStrategy.alwaysTraditional;
              addTearDown(
                () => FocusManager.instance.highlightStrategy =
                    FocusHighlightStrategy.automatic,
              );
              await s.showPointer(const Offset(1300, 700));
            }
            final h = Hand(t, s);
            await ready(h);
            await s.settleImages();
            await s.wait(500);
            if (play == null) {
              await s.still(file);
            } else {
              s.record();
              await play(h);
              s.stop();
              if (still) await s.still(file);
            }
          },
          variant: TargetPlatformVariant.only(
            phone ? TargetPlatform.android : TargetPlatform.linux,
          ),
        );
      }
    }
  }

  Future<void> away(Hand h) async {
    if (!h.phone) await h.s.moveTo(const Offset(1424, 884), ms: 200);
  }

  Future<void> wallUp(Hand h) async {
    await h.code();
    await h.say('Apri plex.tv/link');
    await away(h);
    for (var i = 0; i < 80; i++) {
      await h.s.wait(100);
      await h.s.settleImages();
      if (find.bySemanticsLabel('Collegato').evaluate().isNotEmpty) break;
    }
    await h.s.wait(700);
  }

  Future<void> jellyfin(Hand h, {bool goOn = true}) async {
    await h.say('Jellyfin');
    await h.s.wait(600);
    if (h.phone) {
      final low = h.t.view.physicalSize.height < 400;
      h.t.view.viewInsets = FakeViewPadding(bottom: low ? 180 : 280);
    }
    if (!goOn) return;
    await h.s.type('http://nas.local:8096');
    // On a short screen the keyboard's own key is the only one.
    await h.t.testTextInput.receiveAction(TextInputAction.go);
    await h.s.wait(1600);
    await away(h);
  }

  run('01-dove', light: true, ready: away);
  run(
    '02-codice',
    light: true,
    ready: (h) async {
      await h.code();
      await away(h);
    },
  );
  run('03-muro', light: true, ready: wallUp);
  run(
    '04-generi',
    light: true,
    ready: (h) async {
      await h.connected();
      await h.pickGenres();
      await away(h);
    },
  );
  run(
    '05-artisti',
    light: true,
    ready: (h) async {
      await h.upTo(1);
      await h.pickArtists();
      await away(h);
    },
  );
  run(
    '06-cerca-un-artista',
    ready: (h) async {
      await h.upTo(1);
      await h.say('Cerca un artista');
      await h.s.wait(300);
      if (h.phone) h.t.view.viewInsets = const FakeViewPadding(bottom: 280);
      await h.s.type('mar');
      await h.s.settleImages();
      await h.s.wait(600);
    },
  );
  run(
    '07-album',
    light: true,
    ready: (h) async {
      await h.upTo(2);
      await h.pickAlbums();
      await away(h);
    },
  );
  Future<void> chosen(Hand h) async {
    await h.say('Solo quello che scelgo');
    await h.s.wait(400);
  }

  run(
    '08-cosa-mostrare',
    light: true,
    ready: (h) async {
      await h.upTo(3);
      await away(h);
    },
  );
  run(
    '08-solo-quello-che-scelgo',
    ready: (h) async {
      await h.upTo(3);
      await chosen(h);
      await away(h);
    },
  );
  run('09-home', light: true, ready: (h) => h.upTo(4));
  run(
    '09-home-con-le-mie-cose',
    ready: (h) async {
      await h.upTo(3);
      await chosen(h);
      await h.go();
      for (var i = 0; i < 4; i++) {
        await h.s.wait(700);
        await h.s.settleImages();
      }
    },
  );
  run(
    'due-server',
    servers: 2,
    ready: (h) async {
      await h.code();
      await h.say('Apri plex.tv/link');
      await h.s.wait(5000);
      await away(h);
    },
  );
  run('jellyfin', ready: (h) => jellyfin(h, goOn: false));
  run('jellyfin-utente', ready: jellyfin);
  run('server-non-risponde', answers: false, ready: jellyfin);
  run(
    'plex-con-password',
    ready: (h) async {
      await h.code();
      await h.say('Usa indirizzo e password');
      await h.s.wait(600);
      await away(h);
    },
  );
  run(
    'cartella-di-rete',
    ready: (h) async {
      await h.say('Cartella di rete');
      await h.s.wait(600);
      await away(h);
    },
  );

  run(
    'cartella-letta',
    ready: (h) async {
      // Through the plugin, also on a Mac.
      FolderBookmarks.debugIsNeeded = false;
      FilePickerPlatform.instance = _Picker();
      await h.say('Su questo dispositivo');
      await h.s.wait(900);
      final container = ProviderScope.containerOf(
        h.t.element(find.byType(WelcomePage)),
      );
      container.read(localIndexingProvider.notifier)
        ..startIndexing('first')
        ..updateProgress(scanned: 0, total: 3480);
      final library =
          container.read(musicServiceControllerProvider.notifier).service!
              as FirstRunLibrary;
      library.read = 34;
      for (var i = 0; i < 4; i++) {
        await h.s.wait(700);
        await h.s.settleImages();
      }
      await away(h);
    },
  );

  // Large words, and other windows.
  for (final (tag, size, scale) in const [
    ('testo200', null, 2.0),
    ('orizzontale', Size(740, 360), 1.0),
    ('orizzontale-200', Size(740, 360), 2.0),
    ('piccolo', Size(320, 568), 1.0),
    ('tablet', Size(834, 1112), 1.0),
    ('basso', Size(1000, 560), 1.0),
    ('media', Size(957, 753), 1.0),
    ('schiacciata', Size(1280, 640), 1.0),
    ('grande', Size(1920, 1080), 1.0),
  ]) {
    final sizes = size == null
        ? const ['1440', '390']
        : [if (size.width > 900) '1440' else '390'];
    for (final (name, ready) in <(String, Act)>[
      ('dove', away),
      ('codice', (h) => h.code()),
      ('jellyfin', jellyfin),
      ('generi', (h) => h.connected()),
      (
        'artisti',
        (h) async {
          await h.connected();
          await h.skip();
          await h.s.wait(1100);
        },
      ),
      (
        'album',
        (h) async {
          await h.connected();
          await h.skip();
          await h.s.wait(1100);
          await h.skip();
          await h.s.wait(1100);
        },
      ),
      (
        'mostrare',
        (h) async {
          await h.connected();
          for (var i = 0; i < 3; i++) {
            await h.skip();
            await h.s.wait(1100);
          }
        },
      ),
    ]) {
      run('$tag-$name', size: size, scale: scale, sizes: sizes, ready: ready);
    }
  }

  // What follows is in motion.

  Future<void> path(Hand h) async {
    // A pointer takes its time on the way; a finger waits instead.
    Future<void> read(int ms) => h.s.wait(h.phone ? ms * 3 ~/ 2 : ms);
    await read(1000);
    await h.say('Plex');
    await read(700);
    await h.say('Apri plex.tv/link');
    // The code, the wall, its moment, the genres.
    for (var i = 0; i < 70; i++) {
      await h.s.wait(100);
      if (find.text('Scegli i generi').evaluate().isNotEmpty) break;
    }
    await h.s.wait(1300);
    for (final g in Hand.genres) {
      await h.name(g, quick: true);
      await read(120);
    }
    await read(200);
    await h.on(find.text('Continua'), quick: true);
    await read(1000);
    await h.pickArtists(2);
    await h.on(find.text('Continua'), quick: true);
    await read(1000);
    await h.pickAlbums();
    await read(200);
    await h.on(find.text('Continua'), quick: true);
    await read(1200);
    await h.on(find.text('Solo quello che scelgo'), quick: true);
    await read(500);
    await h.on(find.text('Continua'), quick: true);
    await read(2200);
  }

  run('percorso', ready: (h) async {}, play: path);
  run(
    'giunta-muro',
    ready: (h) async {
      await h.code();
      await h.say('Apri plex.tv/link');
      await away(h);
      await h.s.wait(2200);
    },
    play: (h) => h.s.wait(5200),
  );
  run(
    'giunta-artisti',
    ready: (h) async {
      await h.connected();
      await h.pickGenres();
    },
    play: (h) async {
      await h.s.wait(200);
      await h.go();
      await h.s.wait(1200);
    },
  );
  run(
    'giunta-album',
    ready: (h) async {
      await h.upTo(1);
      await h.pickArtists();
    },
    play: (h) async {
      await h.s.wait(200);
      await h.go();
      await h.s.wait(1200);
    },
  );
  run(
    'giunta-home',
    ready: (h) => h.upTo(3),
    play: (h) async {
      await h.s.wait(200);
      await h.go();
      await h.s.wait(1500);
    },
  );
}
