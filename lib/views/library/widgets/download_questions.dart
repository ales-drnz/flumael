import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/utils/format_bytes.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_sheet.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

String _size(BuildContext context, int bytes) =>
    formatBytes(bytes, locale: Localizations.localeOf(context).toString());

/// Says what a download needs and what there is. True: the user wants to see
/// the downloads, to make room.
Future<bool> showNoRoom(BuildContext context, DownloadNoRoom noRoom) {
  final l10n = AppLocalizations.of(context);
  final name = noRoom.name;
  return showConfirmSheet(
    context,
    title: name == null
        ? l10n.downloadNoRoomTitleSongs
        : l10n.downloadNoRoomTitle(name),
    message: [
      l10n.downloadNoRoomMessage(
        _size(context, noRoom.neededBytes),
        _size(context, noRoom.freeBytes),
      ),
      l10n.downloadNoRoomNote,
    ].join('\n\n'),
    confirmLabel: l10n.downloadNoRoomOpen,
  );
}

/// Whether to use mobile data now for something large, or to wait for Wi-Fi.
/// Its size follows what else is asked for meanwhile. Null: closed without an
/// answer.
Future<bool?> showAskMobile(BuildContext context) =>
    showFlumaelSheet<bool>(context, builder: (_) => const _AskMobile());

class _AskMobile extends ConsumerStatefulWidget {
  const _AskMobile();

  @override
  ConsumerState<_AskMobile> createState() => _AskMobileState();
}

class _AskMobileState extends ConsumerState<_AskMobile> {
  int _bytes = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final asked = ref.watch(
      downloadServiceProvider.select((s) => s.askMobile?.bytes),
    );
    // Answered already, while the sheet leaves.
    _bytes = asked ?? _bytes;
    return FlumaelSheetBody(
      title: l10n.downloadMobileTitle,
      message: l10n.downloadMobileMessage(_size(context, _bytes)),
      actions: [
        FlumaelButton(
          label: l10n.downloadMobileNow,
          style: FlumaelButtonStyle.soft,
          onTap: () => Navigator.pop(context, true),
        ),
        FlumaelButton(
          label: l10n.downloadMobileWait,
          onTap: () => Navigator.pop(context, false),
        ),
      ],
    );
  }
}

/// On the page of a playlist kept up to date: how many of its songs had no
/// room here. Nothing where all of them are.
class LeftOutLine extends ConsumerWidget {
  final String playlistId;
  final TextStyle style;
  final TextAlign? textAlign;

  const LeftOutLine(
    this.playlistId, {
    super.key,
    required this.style,
    this.textAlign,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final count = ref.watch(
      downloadServiceProvider.select((s) => s.leftOut[playlistId]),
    );
    if (count == null || count == 0) return const SizedBox.shrink();
    return Text(
      AppLocalizations.of(context).playlistLeftOut(count),
      textAlign: textAlign,
      style: style,
    );
  }
}
