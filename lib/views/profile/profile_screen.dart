import 'package:flumael/infrastructure/music_service_controller/music_service_controller.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/music_service_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/player/room/room_settings.dart';
import 'package:flumael/shared/services/device_name.dart';
import 'package:flumael/shared/utils/breakpoints.dart';
import 'package:flumael/shared/widgets/app_menu/app_menu.dart';
import 'package:flumael/shared/widgets/collection/collection_file.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/on_edge.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/flumael/page_scroll.dart';
import 'package:flumael/shared/widgets/flumael/section_change.dart';
import 'package:flumael/shared/widgets/flumael/section_tabs.dart';
import 'package:flumael/shared/widgets/flumael/touch_room.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flumael/views/friends/my_avatar_editor.dart';
import 'package:flumael/views/my_music/my_music_view.dart';
import 'package:flumael/views/profile/listening_view.dart';
import 'package:flumael/views/profile/name_editor.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// The user's own page: who they are here and what they have been listening
/// to. What others see of it is in the settings (`SharingPage`).
/// `/profile?tab=music` opens a given section.
class ProfileScreen extends ConsumerStatefulWidget {
  final String? tab;

  const ProfileScreen({super.key, this.tab});

  static const String location = '/profile';
  static const List<String> tabIds = ['listening', 'music'];

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  static const int _listening = 0;
  static const int _music = 1;

  /// Null: the first there is.
  int? _chosen;

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(ProfileScreen old) {
    super.didUpdateWidget(old);
    if (widget.tab != old.tab) _follow();
  }

  /// Goes where the link says, over nothing, then back to the section's
  /// plain location, so the same link asks again.
  void _follow() {
    final i = ProfileScreen.tabIds.indexOf(widget.tab ?? '');
    if (i < 0) return;
    _chosen = i;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      Navigator.of(context).popUntil((r) => r.isFirst);
      GoRouter.maybeOf(context)?.go(ProfileScreen.location);
    });
  }

  void _show(int tab) => setState(() => _chosen = tab);

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    // Where the Library is all the server has, there is nothing of one's own to
    // say of it.
    final tabs = [
      if (ref.watch(collectingProvider))
        (_music, AppLocalizations.of(context).collectionMine),
      (_listening, l10n.profileTabListening),
    ];
    final tab = tabs.any((t) => t.$1 == _chosen) ? _chosen! : tabs.first.$1;
    return Scaffold(
      body: PageScroll(
        slivers: [
          // Air under the bar that names the page.
          if (!PageOpener.hasSidebar(context))
            const SliverToBoxAdapter(
              child: SizedBox(height: FlumaelTokens.inlineGap),
            ),
          const PageSliver(child: _Who()),
          if (tabs.length == 1)
            const SliverToBoxAdapter(
              child: SizedBox(height: FlumaelTokens.sectionGapDense),
            )
          else
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.only(
                  top: FlumaelTokens.sectionGapDense,
                  bottom: FlumaelTokens.titleGap,
                ),
                child: TouchRoom(
                  child: SectionTabs(
                    labels: [for (final (_, label) in tabs) label],
                    selected: tabs.indexWhere((t) => t.$1 == tab),
                    onSelected: (i) => _show(tabs[i].$1),
                  ),
                ),
              ),
            ),
          SectionChange.slivers(
            of: tab,
            place: tabs.indexWhere((t) => t.$1 == tab),
            slivers: [
              if (tab == _music) const MyMusicView() else const ListeningView(),
            ],
          ),
        ],
      ),
    );
  }
}

/// The picture and the name, each changed where it stands.
class _Who extends ConsumerWidget {
  const _Who();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final (name, color) = ref.watch(
      roomSettingsControllerProvider.select((s) => (s.displayName, s.color)),
    );
    final device = ref.watch(deviceNameProvider).kind;
    final wide = context.isWide;
    return Row(
      children: [
        MyAvatarEditor(
          key: const ValueKey('profile_avatar'),
          name: name,
          color: color,
          size: wide ? 96 : 72,
        ),
        SizedBox(width: wide ? 20 : FlumaelTokens.itemGap),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              NameEditor(role: wide ? TitleRole.page : TitleRole.headline),
              const SizedBox(height: 2),
              Text(
                l10n.profileDeviceLine(device),
                style: FlumaelTokens.meta(
                  color: FlumaelTokens.of(context).inkMuted,
                ),
              ),
            ],
          ),
        ),
        if (ref.watch(collectingProvider)) ...[
          const SizedBox(width: FlumaelTokens.inlineGap),
          const _LibraryFile(),
        ],
      ],
    );
  }
}

/// The Library's file, taken out and in: rare enough for a menu.
class _LibraryFile extends ConsumerWidget {
  const _LibraryFile();

  @override
  Widget build(BuildContext context, WidgetRef ref) => OnEdge.glyph(
    size: FlumaelTokens.controlL,
    child: MenuDrop(
      builder: (context, toggle) => FlumaelIconButton(
        icon: AppIcons.more_horiz,
        size: FlumaelTokens.controlL,
        tooltip: AppLocalizations.of(
          context,
        ).menuMoreOptionsFor(AppLocalizations.of(context).navLibrary),
        onTap: toggle,
      ),
      menuBuilder: (_) => [
        AppMenuItem(
          icon: AppIcons.upload,
          label: AppLocalizations.of(context).collectionExport,
          onPressed: () => exportCollection(context, ref),
        ),
        AppMenuItem(
          icon: AppIcons.file_open,
          label: AppLocalizations.of(context).collectionImport,
          onPressed: () => importCollection(
            context,
            ref,
            server:
                ref
                    .read(musicServiceControllerProvider)
                    .value
                    ?.currentServer
                    ?.name ??
                '',
          ),
        ),
      ],
    ),
  );
}
