import 'dart:async';
import 'dart:io';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flumael/infrastructure/servers/shared/artwork/artwork_cache_limit.dart';
import 'package:flumael/infrastructure/servers/shared/artwork/artwork_transcoder.dart';
import 'package:flumael/infrastructure/storage/server_storage_paths.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

/// Pure blender for composite (4-quadrant) artwork.
///
/// Input contract: callers (typically `artworkPathProvider` for
/// `CompositeArtworkRef`) resolve each source to a local file path via
/// the unified pipeline first, then hand the paths here for blending.
/// Fetching is intentionally kept out of this layer — that means:
///
/// - source bytes share the unified per-server cache (no double fetch)
/// - source resolution benefits from the negative cache + family dedup
/// - this class is a pure, testable image-processing function
///
/// Output lives at `<cache>/<serverId>/composites/<compositeId>.jpg`,
/// JPEG quality `artworkJpegQuality`, dimensions `artworkCacheSize`²
/// — same constants as single artwork. Per-server isolation gives free
/// cleanup on `ServerStoragePaths.deleteServer`.
///
/// Concurrency: identical to `ArtworkCacheService.getOrFetch` — a
/// keyed `_inflight` map shares the in-flight Future across concurrent
/// callers so two widgets requesting the same composite at the same
/// moment do ONE blend, not two. Without this guard the duplicate
/// blends would race on `writeAsBytes` (last writer wins, partial-byte
/// reads possible during the overlap).
///
/// Atomicity: write goes to `<final>.<rand>.tmp` then `rename(final)`.
/// Crash mid-write leaves only the temp behind (re-tried on next
/// access via the inflight Future on subsequent call). Without
/// rename-atomic, a kill mid-`writeAsBytes` would leave a truncated
/// JPEG that `cachedPath()` then happily serves to the decoder for
/// the rest of the cache lifetime.
class CompositeArtworkBlender {
  CompositeArtworkBlender._();

  /// Per-composite in-flight blend map. Keyed by
  /// `'<serverId> <compositeId>'` so the same compositeId across
  /// servers doesn't cross-talk.
  static final Map<String, Future<String?>> _inflight = {};

  /// Returns the on-disk composite path if one already exists for
  /// [compositeId] on [serverId]. Otherwise null. Pure file check —
  /// never blends, never fetches.
  static Future<String?> cachedPath({
    required String serverId,
    required String compositeId,
  }) async {
    final path = await ServerStoragePaths.compositePath(serverId, compositeId);
    final st = await FileStat.stat(path);
    if (st.type == FileSystemEntityType.notFound) return null;
    ArtworkCacheLimit.touchIfStale(path, st.modified);
    return path;
  }

  // ─── Negative memo ────────────────────────────────────────────────────────

  /// Composites known to have nothing to blend, `'<serverId> <compositeId>'`
  /// → when that was found (epoch ms). Without it a playlist or genre whose
  /// sources have no cover would ask again on every mount: four source
  /// lookups and, when files exist but none decodes, four decodes.
  ///
  /// In memory only, bounded ([missingMaxEntries], oldest out first) and
  /// short-lived ([missingTtl]): the sources' own "no cover" is the
  /// persisted, seven-day fact; this only saves re-deriving it. A change of
  /// sources is a new composite id (`CompositeTagCodec`'s digest), so it is
  /// never hidden by an old entry. **Only a confirmed absence is recorded**
  /// (`artworkPathProvider` decides): a source that failed for a transient
  /// reason leaves no entry, so the next render retries — the same rule as
  /// the single covers' negative cache.
  static final Map<String, int> _missing = {};

  @visibleForTesting
  static const missingTtl = Duration(minutes: 30);

  @visibleForTesting
  static const missingMaxEntries = 512;

  /// Whether [compositeId] on [serverId] was found to have nothing to
  /// blend within [missingTtl].
  static bool isKnownMissing({
    required String serverId,
    required String compositeId,
    DateTime? now,
  }) {
    final key = '$serverId $compositeId';
    final at = _missing[key];
    if (at == null) return false;
    final t = (now ?? DateTime.now()).millisecondsSinceEpoch;
    if (t - at > missingTtl.inMilliseconds) {
      _missing.remove(key);
      return false;
    }
    return true;
  }

  /// Records that [compositeId] has nothing to blend.
  static void recordMissing({
    required String serverId,
    required String compositeId,
    DateTime? now,
  }) {
    final key = '$serverId $compositeId';
    _missing.remove(key);
    _missing[key] = (now ?? DateTime.now()).millisecondsSinceEpoch;
    while (_missing.length > missingMaxEntries) {
      _missing.remove(_missing.keys.first);
    }
  }

  /// Drops the memo for [serverId], or all of it. Called with the single
  /// covers' `ArtworkCacheService.forgetMissing`.
  static void forgetMissing({String? serverId}) {
    if (serverId == null) {
      _missing.clear();
    } else {
      _missing.removeWhere((k, _) => k.startsWith('$serverId '));
    }
  }

  @visibleForTesting
  static int get debugMissingCount => _missing.length;

  /// Blends [sourcePaths] (up to 4) into a 2x2 grid at
  /// `artworkCacheSize` resolution and saves the result. Returns the
  /// path on success, null if the blend failed (no decodable images,
  /// I/O error). Idempotent — if the file already exists, returns it
  /// without re-blending.
  ///
  /// Pads short lists by repeating: 1→same image x4, 2→ABAB,
  /// 3→ABCC, 4→ABCD.
  static Future<String?> generateAndSave({
    required String serverId,
    required String compositeId,
    required List<String> sourcePaths,
  }) async {
    if (sourcePaths.isEmpty) return null;

    final outPath = await ServerStoragePaths.compositePath(
      serverId,
      compositeId,
    );

    // Fast path: already on disk. Cheaper than acquiring the inflight
    // slot just to drop it.
    final st = await FileStat.stat(outPath);
    if (st.type != FileSystemEntityType.notFound) {
      ArtworkCacheLimit.touchIfStale(outPath, st.modified);
      return outPath;
    }

    final key = '$serverId $compositeId';
    final inflight = _inflight[key];
    if (inflight != null) return inflight;

    final future = _doBlend(
      serverId: serverId,
      compositeId: compositeId,
      outPath: outPath,
      sourcePaths: sourcePaths,
    );
    _inflight[key] = future;
    try {
      return await future;
    } finally {
      unawaited(_inflight.remove(key));
    }
  }

  static Future<String?> _doBlend({
    required String serverId,
    required String compositeId,
    required String outPath,
    required List<String> sourcePaths,
  }) async {
    // Re-check inside the inflight slot — a concurrent blend may have
    // landed the file while we were queued.
    if (await File(outPath).exists()) return outPath;

    final List<ui.Image> images = [];
    try {
      // Decode each source — clamped to 4. Skip any that fail to
      // decode (corrupt file, unsupported format) and pad below.
      for (final path in sourcePaths.take(4)) {
        ui.Codec? codec;
        try {
          final bytes = await File(path).readAsBytes();
          if (bytes.isEmpty) continue;
          // Only the shortest side is bounded, so the aspect ratio
          // survives the decode and `drawScaled` crops it to the square
          // (BoxFit.cover). Passing both 256 × 256 would squash every
          // non-square cover before the crop could see it.
          final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
          codec = await ui.instantiateImageCodecWithSize(
            buffer,
            getTargetSize: quadrantDecodeSize,
          );
          final frame = await codec.getNextFrame();
          images.add(frame.image);
        } catch (e, s) {
          ErrorReporter.reportOnce(
            e,
            s,
            source: 'artwork',
            key: 'composite-decode',
            context: 'decoding blend source $path',
          );
        } finally {
          codec?.dispose();
        }
      }

      if (images.isEmpty) {
        // Every source file is there and none decodes: that will not
        // change by asking again.
        recordMissing(serverId: serverId, compositeId: compositeId);
        return null;
      }

      // Pad to 4 by repeating the available images.
      final List<ui.Image> fill;
      if (images.length == 1) {
        fill = [images[0], images[0], images[0], images[0]];
      } else if (images.length == 2) {
        fill = [images[0], images[1], images[0], images[1]];
      } else if (images.length == 3) {
        fill = [images[0], images[1], images[2], images[2]];
      } else {
        fill = [images[0], images[1], images[2], images[3]];
      }

      // Render the 2x2 grid offscreen.
      final size = artworkCacheSize.toDouble();
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder, Rect.fromLTWH(0, 0, size, size));
      final paint = ui.Paint()..filterQuality = ui.FilterQuality.high;

      void drawScaled(ui.Image image, Rect rect) {
        final src = Rect.fromLTWH(
          0,
          0,
          image.width.toDouble(),
          image.height.toDouble(),
        );
        final fitParams = applyBoxFit(BoxFit.cover, src.size, rect.size);
        final sourceRect = Alignment.center.inscribe(fitParams.source, src);
        final destRect = Alignment.center.inscribe(fitParams.destination, rect);

        canvas.save();
        canvas.clipRect(rect);
        canvas.drawImageRect(image, sourceRect, destRect, paint);
        canvas.restore();
      }

      final half = size / 2;
      drawScaled(fill[0], Rect.fromLTWH(0, 0, half, half));
      drawScaled(fill[1], Rect.fromLTWH(half, 0, half, half));
      drawScaled(fill[2], Rect.fromLTWH(0, half, half, half));
      drawScaled(fill[3], Rect.fromLTWH(half, half, half, half));

      final picture = recorder.endRecording();
      ui.Image? finalImage;
      try {
        finalImage = await picture.toImage(size.toInt(), size.toInt());

        // Convert raw RGBA to JPEG so the file matches its `.jpg`
        // extension AND every other artwork in the cache. PNG output
        // here would be 3-5x larger, balloon the cache budget, and
        // confuse the LRU scanner that sizes things by extension.
        final byteData = await finalImage.toByteData();
        if (byteData == null) return null;

        // JPEG encoding runs in a background isolate to keep the UI
        // thread responsive — encoding a 512x512 RGBA buffer takes
        // ~30-60ms which would otherwise stall a frame on lower-end
        // devices.
        final rgba = byteData.buffer.asUint8List();
        final side = size.toInt();
        final jpegBytes = await encodeRgbaAsJpegOffThread(rgba, side, side);

        // Atomic write: tmp + rename, same pattern as
        // `ArtworkCacheService._writeBytes`. Crash mid-`writeAsBytes`
        // on the temp leaves only the temp behind; the final path is
        // never observed in a torn state by concurrent readers.
        final tmpPath =
            '$outPath.${Random().nextInt(0xFFFFFF).toRadixString(16)}.tmp';
        final tmpFile = File(tmpPath);
        try {
          // A Clear cache may have removed the composites dir while this
          // blend ran (same defence as `ArtworkCacheService._writeBytes`).
          await tmpFile.parent.create(recursive: true);
          // No `flush`: an evictable cache (see `_writeBytes` in
          // `ArtworkCacheService`); the rename keeps it atomic.
          await tmpFile.writeAsBytes(jpegBytes);
          await tmpFile.rename(outPath);
          ArtworkCacheLimit.noteWrite();
        } catch (e, s) {
          ErrorReporter.reportOnce(
            e,
            s,
            source: 'artwork',
            key: 'composite-write',
            context: 'writing blend $outPath',
          );
          try {
            await tmpFile.delete();
          } catch (_) {}
          return null;
        }
      } finally {
        picture.dispose();
        finalImage?.dispose();
      }

      return outPath;
    } catch (e, s) {
      ErrorReporter.reportOnce(
        e,
        s,
        source: 'artwork',
        key: 'composite-generate',
        context: 'blending a composite cover',
      );
      return null;
    } finally {
      // Ensure ALL decoded sources are disposed regardless of which
      // exit path is taken — early return on `images.isEmpty`, normal
      // success, mid-blend exception, etc.
      for (final image in images) {
        image.dispose();
      }
    }
  }
}

/// Decode size of one quadrant source: its shortest side at half the
/// cache size, aspect ratio kept, never upscaled.
@visibleForTesting
ui.TargetImageSize quadrantDecodeSize(int width, int height) {
  const side = artworkCacheSize ~/ 2;
  final shortest = width < height ? width : height;
  if (shortest <= side) return ui.TargetImageSize(width: width, height: height);
  final scale = side / shortest;
  return ui.TargetImageSize(
    width: (width * scale).round().clamp(1, width),
    height: (height * scale).round().clamp(1, height),
  );
}

/// Top-level isolate-friendly JPEG encoder. Receives raw RGBA pixels
/// from `ui.Image.toByteData(rawRgba)` and produces a JPEG byte array
/// at the shared `artworkJpegQuality`. Returns null on decode failure
/// (corrupt buffer, mismatched dimensions).
