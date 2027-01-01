import 'dart:async';
import 'dart:math' as math;

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/infrastructure/music_service_controller/providers/local_server_provider.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/permissions.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/widgets/flumael/equal_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/page_parts.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/permissions/network_refused_row.dart';
import 'package:flumael/theme/flumael_shape.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// What a page says when it has nothing to show: empty, failed, not set up.
/// Where a page has little room left for it ([SliverPageMessage]) it goes
/// without its icon.
class PageMessage extends StatelessWidget {
  static const double maxWidth = 400;

  final IconData icon;
  final String title;
  final String? message;

  /// A failure: a lost connection gets its own words, a session that ended
  /// its own and the way to the servers, anything else
  /// [title] and [message], never the raw exception.
  final Object? error;

  /// The way forward: retry, unless [actionLabel] says something else.
  final VoidCallback? onAction;
  final String? actionLabel;

  /// Another way forward, beside [onAction].
  final (String label, VoidCallback onTap)? second;

  const PageMessage({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.error,
    this.onAction,
    this.actionLabel,
    this.second,
  });

  /// The way to [location]; null outside the shell.
  static VoidCallback? _to(BuildContext context, String location) {
    final go = context.getInheritedWidgetOfExactType<PageOpener>()?.go;
    return go == null ? null : () => go(location);
  }

  /// Why something could not be read, in plain words.
  static String reasonOf(AppLocalizations l10n, Object error) =>
      isNetworkFailure(error)
      ? l10n.noConnectionMessage
      : isSignInRefused(error)
      ? l10n.settingsServersSignInRequired
      : l10n.libraryLoadFailedMessage;

  @override
  Widget build(BuildContext context) =>
      error != null && isNetworkFailure(error!)
      ? Consumer(
          builder: (context, ref, _) => _build(
            context,
            offline: true,
            refused: ref.watch(localNetworkRefusedProvider)
                ? ref.watch(localServerProvider).value
                : null,
            onAllow: () => unawaited(
              ref.read(permissionsProvider.notifier).openSettings(),
            ),
            // The server may be the one that is away.
            noNetwork: ref.watch(deviceOfflineProvider).value ?? false,
            downloads:
                ref.watch(
                  downloadServiceProvider.select(
                    (s) => s.fullyDownloadedIds.isNotEmpty,
                  ),
                )
                ? _to(context, '/downloads')
                : null,
          ),
        )
      : _build(context);

  Widget _build(
    BuildContext context, {
    bool offline = false,
    bool noNetwork = false,
    VoidCallback? downloads,
    String? refused,
    VoidCallback? onAllow,
  }) {
    // No network at all comes first: nothing else would help.
    final off = refused != null && !noNetwork;
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final low = _Low.of(context);
    final signedOut = error != null && isSignInRefused(error!);
    final servers = signedOut ? _to(context, '/settings/server') : null;
    final words = off
        ? l10n.permissionNetworkOffServer(refused)
        : noNetwork && downloads != null
        ? l10n.offlineMessage
        : offline || signedOut || message == null && error != null
        ? reasonOf(l10n, error!)
        : message;
    FlumaelButton way(String label, VoidCallback onTap, {bool first = true}) =>
        FlumaelButton(
          label: label,
          style: first ? FlumaelButtonStyle.primary : FlumaelButtonStyle.soft,
          onTap: onTap,
        );
    final again = off
        ? way(l10n.permissionOpenSettings, onAllow!)
        : onAction == null
        ? null
        : way(
            actionLabel ?? l10n.commonTryAgain,
            onAction!,
            first: downloads == null || !noNetwork,
          );
    final ways = [
      ?again,
      if (downloads != null)
        way(l10n.offlineDownloads, downloads, first: noNetwork || again == null)
      else if (second case (final label, final onTap))
        way(label, onTap, first: false),
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: low
              ? const EdgeInsets.symmetric(
                  horizontal: FlumaelTokens.sheetPad,
                  vertical: FlumaelTokens.inlineGap,
                )
              : const EdgeInsets.all(FlumaelTokens.sheetPad),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!low) ...[
                Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: t.secondaryContainer,
                    borderRadius: BorderRadius.circular(FlumaelShape.xl),
                  ),
                  child: Icon(
                    offline ? AppIcons.wifi_off : icon,
                    size: 32,
                    color: t.onSecondaryContainer,
                  ),
                ),
                const SizedBox(height: FlumaelTokens.titleGap),
              ],
              TitleText(
                off
                    ? l10n.permissionNetworkOff
                    : noNetwork
                    ? l10n.offlineTitle
                    : offline
                    ? l10n.noConnection
                    : signedOut
                    ? l10n.signedOutTitle
                    : title,
                role: TitleRole.section,
                textAlign: TextAlign.center,
              ),
              if (words != null) ...[
                const SizedBox(height: FlumaelTokens.subtitleGap),
                Text(
                  words,
                  textAlign: TextAlign.center,
                  style: FlumaelTokens.bodyL(color: t.inkMuted),
                ),
              ],
              if (servers != null) ...[
                const SizedBox(height: FlumaelTokens.itemGap),
                FlumaelButton(label: l10n.signedOutAction, onTap: servers),
              ] else if (ways.isNotEmpty) ...[
                const SizedBox(height: FlumaelTokens.itemGap),
                EqualButtons(
                  middle: true,
                  // With no network at all, trying again is the second thing.
                  children: noNetwork ? ways.reversed.toList() : ways,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Tells the [PageMessage] in it that there is no room for its icon.
class _Low extends InheritedWidget {
  final bool low;

  const _Low({required this.low, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Low>()?.low ?? false;

  @override
  bool updateShouldNotify(_Low old) => low != old.low;
}

/// A [PageMessage] in the middle of what is left of a page of slivers, over a
/// phone's dock and the keyboard: with all it has where there is room, low
/// under a page's header. Never put one in a box under a title: it would stand
/// against it, with all of the page empty below.
class SliverPageMessage extends StatelessWidget {
  /// How tall a message is with its icon and a button, at the usual text.
  static const double _whole = 300;

  final Widget child;

  const SliverPageMessage({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    builder: (context, c) {
      final room =
          c.viewportMainAxisExtent -
          c.precedingScrollExtent -
          MediaQuery.paddingOf(context).bottom -
          MediaQuery.viewInsetsOf(context).bottom;
      final low = room < MediaQuery.textScalerOf(context).scale(_whole);
      // The page's end comes after it: as much is kept over the message, which
      // stays in the middle, and a page with nothing does not scroll.
      final end = low ? 0.0 : PageEnd.height;
      return SliverToBoxAdapter(
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: math.max(0, room - end)),
          child: Padding(
            padding: EdgeInsets.only(top: end),
            child: _Low(low: low, child: child),
          ),
        ),
      );
    },
  );
}
