import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flumael/infrastructure/collection/collection.dart';
import 'package:flumael/infrastructure/collection/collection_controller.dart';
import 'package:flumael/infrastructure/collection/collection_file.dart';
import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/infrastructure/models/media_entity_artwork_ref.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/error_reporter.dart';
import 'package:flumael/shared/widgets/dialogs/error_dialog.dart';
import 'package:flumael/shared/widgets/flumael/app_message.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flumael/shared/widgets/flumael/height_follow.dart';
import 'package:flumael/shared/widgets/flumael/page_inset.dart';
import 'package:flumael/shared/widgets/flumael/section_header.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/image/common_image.dart';
import 'package:flumael/shared/widgets/library/cover_grid.dart';
import 'package:flumael/shared/widgets/library/entity_row.dart';
import 'package:flumael/shared/widgets/rows/setting_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// The system's own windows for a file. Overridden in tests.
abstract interface class CollectionFiles {
  /// Whether it was saved: false when the user cancelled.
  Future<bool> save(String name, Uint8List bytes);

  /// What the chosen file holds; null when the user cancelled.
  Future<Uint8List?> open();
}

final collectionFilesProvider = Provider<CollectionFiles>(
  (ref) => const _SystemFiles(),
);

class _SystemFiles implements CollectionFiles {
  const _SystemFiles();

  @override
  Future<bool> save(String name, Uint8List bytes) async =>
      await FilePicker.saveFile(
        fileName: name,
        bytes: bytes,
        mimeType: name.endsWith('.m3u8')
            ? 'audio/x-mpegurl'
            : 'application/json',
      ) !=
      null;

  @override
  Future<Uint8List?> open() async {
    // Of any kind: some phones do not know what a .json is, and grey it out.
    final file = await FilePicker.pickFile();
    if (file == null) return null;
    const tooLarge = CollectionFileException(CollectionFileProblem.tooLarge);
    final length = await file.length();
    if (length != null && length > CollectionFile.maxBytes) throw tooLarge;
    return file.readAsBytes();
  }
}

Future<void> exportCollection(BuildContext context, WidgetRef ref) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    final saved = await ref
        .read(collectionFilesProvider)
        .save(
          CollectionFile.nameOn(DateTime.now()),
          CollectionFile.encode(ref.read(collectionProvider)),
        );
    if (saved) showAppMessage(messenger, l10n.collectionExported);
  } catch (e, s) {
    ErrorReporter.report(e, s, source: 'library', context: 'export');
    if (context.mounted) {
      unawaited(
        ErrorDialog.show(
          context,
          l10n.collectionFileUnsaved,
          l10n.collectionFileUnsavedWhy,
        ),
      );
    }
  }
}

/// What a file chosen by the user holds, or null: none was chosen, or it is
/// not one of ours, which is said.
Future<List<CollectionEntry>?> openCollectionFile(
  BuildContext context,
  WidgetRef ref,
) async {
  final l10n = AppLocalizations.of(context);
  try {
    final bytes = await ref.read(collectionFilesProvider).open();
    if (bytes == null) return null;
    final entries = CollectionFile.decode(bytes);
    if (entries.isNotEmpty) return entries;
    if (context.mounted) {
      unawaited(
        ErrorDialog.show(
          context,
          l10n.collectionFileUnread,
          l10n.collectionFileNotOne,
        ),
      );
    }
  } on CollectionFileException catch (e) {
    if (!context.mounted) return null;
    unawaited(
      ErrorDialog.show(context, l10n.collectionFileUnread, switch (e.problem) {
        CollectionFileProblem.notALibrary => l10n.collectionFileNotOne,
        CollectionFileProblem.tooNew => l10n.collectionFileTooNew,
        CollectionFileProblem.tooLarge => l10n.collectionFileTooLarge,
      }),
    );
  } catch (e, s) {
    ErrorReporter.report(e, s, source: 'library', context: 'import');
    if (context.mounted) {
      unawaited(
        ErrorDialog.show(
          context,
          l10n.collectionFileUnread,
          l10n.collectionFileUnreadWhy,
        ),
      );
    }
  }
  return null;
}

/// Whether a collection was taken in.
Future<bool> importCollection(
  BuildContext context,
  WidgetRef ref, {
  required String server,
}) async {
  final l10n = AppLocalizations.of(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  final controller = ref.read(collectionProvider.notifier);
  final entries = await openCollectionFile(context, ref);
  if (entries == null || !context.mounted) return false;
  final chosen =
      await showFlumaelSheet<({Collection before, Collection chosen})>(
        context,
        maxWidth: 560,
        builder: (_) => _ImportSheet(server: server, entries: entries),
      );
  if (chosen == null) return false;
  unawaited(controller.put(chosen.chosen));
  showAppMessage(
    messenger,
    l10n.collectionImported,
    onUndo: () => controller.put(chosen.before),
  );
  return true;
}

/// First the search on the server, then what it found: in the same sheet,
/// which only grows.
class _ImportSheet extends ConsumerStatefulWidget {
  final String server;
  final List<CollectionEntry> entries;

  const _ImportSheet({required this.server, required this.entries});

  @override
  ConsumerState<_ImportSheet> createState() => _ImportSheetState();
}

typedef _Found = ({Collection found, List<CollectionEntry> missing});

class _ImportSheetState extends ConsumerState<_ImportSheet> {
  double _far = 0;
  _Found? _found;
  bool _failed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_search());
  }

  Future<void> _search() async {
    final controller = ref.read(collectionProvider.notifier);
    try {
      // What there is already decides what is asked at the end.
      await controller.whenLoaded();
      final found = await controller.look(
        widget.entries,
        onProgress: (far) {
          if (mounted) setState(() => _far = far);
        },
        stopped: () => !mounted,
      );
      if (mounted) setState(() => _found = found);
    } catch (e, s) {
      if (!isNetworkFailure(e)) {
        ErrorReporter.report(e, s, source: 'library', context: 'import');
      }
      if (mounted) setState(() => _failed = true);
    }
  }

  void _again() {
    setState(() {
      _failed = false;
      _far = 0;
    });
    unawaited(_search());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final t = FlumaelTokens.of(context);
    if (_failed) {
      return FlumaelSheetBody(
        title: l10n.collectionSearchFailedTitle,
        body: Text(
          l10n.collectionSearchFailed(widget.server),
          style: FlumaelTokens.body(color: t.inkMuted),
        ),
        actions: [
          FlumaelButton(
            label: l10n.commonClose,
            style: FlumaelButtonStyle.soft,
            onTap: () => Navigator.pop(context),
          ),
          FlumaelButton(label: l10n.commonTryAgain, onTap: _again),
        ],
      );
    }
    final found = _found;
    if (found == null) {
      return FlumaelSheetBody(
        title: l10n.collectionSearching(widget.server),
        body: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: FlumaelTokens.inlineGap,
          ),
          child: LinearProgressIndicator(
            value: _far,
            minHeight: 4,
            color: t.primary,
            backgroundColor: t.surfaceContainerHighest,
            stopIndicatorColor: t.primary,
            // ignore: deprecated_member_use
            year2023: false,
          ),
        ),
        actions: [
          FlumaelButton(
            label: l10n.commonCancel,
            style: FlumaelButtonStyle.soft,
            onTap: () => Navigator.pop(context),
          ),
        ],
      );
    }
    final mine = ref.watch(collectionProvider);
    final fresh = found.found;
    final pieces = fresh.pieces;
    final total = pieces.length + found.missing.length;
    void close(Collection with_) =>
        Navigator.pop(context, (before: mine, chosen: with_));
    return FlumaelSheetBody(
      title: pieces.isEmpty
          ? l10n.collectionNothingOn(widget.server)
          : l10n.collectionFound(pieces.length, total),
      body: HeightFollow(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (pieces.isNotEmpty) _FoundCovers(pieces: pieces),
            if (found.missing.isNotEmpty) ...[
              const SizedBox(height: FlumaelTokens.sectionGapDense),
              SectionHeader(l10n.collectionNotFoundOn(widget.server)),
              const SizedBox(height: FlumaelTokens.controlGap),
              RowGroup(
                corner: FlumaelShape.lPlus,
                children: [
                  for (final e in found.missing)
                    SizedBox(
                      height: MediaQuery.textScalerOf(context).scale(56),
                      child: Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: RowWords(e.name, subtitle: e.artist),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: FlumaelTokens.inlineGap),
              Text(
                l10n.collectionImportMissingBody,
                style: FlumaelTokens.meta(color: t.inkMuted),
              ),
            ],
          ],
        ),
      ),
      actions: [
        if (pieces.isEmpty)
          FlumaelButton(
            label: l10n.commonClose,
            style: FlumaelButtonStyle.soft,
            onTap: () => Navigator.pop(context),
          )
        else if (mine.isEmpty)
          FlumaelButton(
            label: l10n.collectionImportButton,
            onTap: () => close(fresh),
          )
        else ...[
          FlumaelButton(
            label: l10n.collectionReplace,
            style: FlumaelButtonStyle.soft,
            onTap: () => close(fresh),
          ),
          FlumaelButton(
            label: l10n.collectionAddToMine,
            onTap: () => close(mine.copyWith(on: true).joining(fresh)),
          ),
        ],
      ],
    );
  }
}

/// What was found, as small covers in one row out to the sheet's edge.
class _FoundCovers extends StatelessWidget {
  final List<MediaEntity> pieces;

  const _FoundCovers({required this.pieces});

  static const double _side = 72;

  @override
  Widget build(BuildContext context) => PageInset(
    inset: 0,
    child: ClipRRect(
      borderRadius: BorderRadius.circular(FlumaelShape.l),
      child: Rail(
        itemCount: pieces.length,
        itemExtent: _side,
        height: _side,
        gap: 6,
        itemBuilder: (context, i) => Consumer(
          builder: (context, ref, _) => CommonImage(
            artwork: pieces[i].toArtworkRef(ref.watch(currentServerIdProvider)),
            placeholderIcon: AppIcons.album,
            shape: pieces[i].type == MediaItemType.artist
                ? BoxShape.circle
                : BoxShape.rectangle,
            width: _side,
            height: _side,
          ),
        ),
      ),
    ),
  );
}
