import 'dart:ui' as ui;

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_bytes_provider.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_ref.dart';
import 'package:flumael/shared/providers/keep_alive_for.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/utils/cover_color.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// How long a cover's colour outlives its last listener. Mutable only for
/// tests.
@visibleForTesting
Duration coverColorGrace = const Duration(minutes: 2);

/// The colour a cover is remembered by ([coverColorOf]), as it is in the
/// picture; `fieldFor` turns it into a surface text can stand on.
///
/// Reads the bytes the cover on screen already holds. Null for a composite
/// cover: its colour is whichever quadrant wins, and changes with the blend.
final coverColorProvider = FutureProvider.autoDispose
    .family<ui.Color?, ArtworkRef?>((ref, artwork) async {
      keepAliveFor(ref, coverColorGrace);
      if (artwork == null || artwork is CompositeArtworkRef) return null;
      final bytes = await ref.watch(artworkBytesProvider(artwork).future);
      if (bytes == null || bytes.isEmpty) return null;
      try {
        return await coverColorOf(bytes);
      } catch (e, s) {
        ErrorReporter.reportOnce(
          e,
          s,
          source: 'artwork',
          key: 'cover-color',
          context: 'reading the colour of $artwork',
        );
        return null;
      }
    });
