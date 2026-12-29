import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/widgets/flumael/fill_level.dart';
import 'package:flumael/shared/widgets/flumael/pressable.dart';
import 'package:flumael/shared/widgets/icons/server_mark.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/settings/pages/servers/add_server_page.dart';
import 'package:flumael/views/settings/pages/servers/server_actions.dart';
import 'package:material_ui/material_ui.dart';

/// The kinds of source that can be added, a tile each: four in a line, or two
/// and two. Each opens its form in the section the user is in.
class AddSourceTiles extends StatelessWidget {
  const AddSourceTiles({super.key});

  /// From here the four stand in one line.
  static const double _line = 680;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final tiles = [
      for (final (type, hint) in [
        ('plex', l10n.settingsAddPlexHint),
        ('jellyfin', l10n.settingsAddJellyfinHint),
        ('samba', l10n.settingsAddSambaHint),
        ('local', l10n.settingsAddLocalHint),
      ])
        _Tile(type: type, hint: hint),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final across =
            c.maxWidth >= MediaQuery.textScalerOf(context).scale(_line) ? 4 : 2;
        return Column(
          spacing: FlumaelTokens.paneGap,
          children: [
            for (var i = 0; i < tiles.length; i += across)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: FlumaelTokens.paneGap,
                  children: [
                    for (final tile in tiles.skip(i).take(across))
                      Expanded(child: tile),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

class _Tile extends StatelessWidget {
  final String type;
  final String hint;

  const _Tile({required this.type, required this.hint});

  @override
  Widget build(BuildContext context) {
    final t = FlumaelTokens.of(context);
    return Pressable(
      onTap: () => openPage(context, AddServerPage(type: type)),
      // Concentric with the mark in its corner.
      shape: const ControlShape.rounded(FlumaelShape.pane),
      pressedShape: const ControlShape.rounded(FlumaelShape.lPlus),
      pressedScale: 1,
      fill: FillLevel.segment(context),
      overlayColor: t.ink,
      child: FillLevel(
        surface: FillSurface.segment,
        child: Padding(
          padding: const EdgeInsets.all(FlumaelTokens.boxPad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ServerMark(type),
              const SizedBox(height: FlumaelTokens.itemGap),
              Text(
                sourceTitle(AppLocalizations.of(context), type),
                style: FlumaelTokens.titleM(color: t.ink),
              ),
              const SizedBox(height: 2),
              Text(hint, style: FlumaelTokens.meta(color: t.inkMuted)),
            ],
          ),
        ),
      ),
    );
  }
}
