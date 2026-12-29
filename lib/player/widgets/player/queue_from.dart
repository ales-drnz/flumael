import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/models/queue_source.dart';
import 'package:flumael/player/room/room_guest.dart';
import 'package:flumael/shared/providers/entity_optimistic_state.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What the queue was started from, or null where there is no page to open:
/// in someone else's room, whose queue is the host's, with another server in
/// use, or once it was deleted.
QueueSource? watchQueueSource(WidgetRef ref) {
  final source = ref.watch(queueSourceProvider);
  if (source == null ||
      ref.watch(roomGuestProvider.select((g) => g?.joined ?? false)) ||
      ref.watch(ownServerIdProvider) != source.serverId ||
      ref.watch(
        deletedEntityIdsProvider.select((d) => d.contains(source.id)),
      )) {
    return null;
  }
  return source;
}

/// "From Night drive", a link to it.
class QueueFrom extends StatelessWidget {
  final QueueSource source;

  const QueueFrom(this.source, {super.key});

  @override
  Widget build(BuildContext context) => TextLink(
    AppLocalizations.of(context).playerQueueFrom(source.name),
    style: FlumaelTokens.meta(color: FlumaelTokens.of(context).inkMuted),
    onTap: () => openQueueSource(context, source),
  );
}
