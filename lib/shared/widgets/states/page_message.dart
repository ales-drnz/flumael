import 'dart:math' as math;

import 'package:flumael/infrastructure/downloads/download_service.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/navigation/open_page.dart';
import 'package:flumael/shared/providers/retry_policy.dart';
import 'package:flumael/shared/services/network_service.dart';
import 'package:flumael/shared/widgets/flumael/equal_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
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

  const PageMessage({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.error,
    this.onAction,
    this.actionLabel,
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
  }) {
    final t = FlumaelTokens.of(context);
    final l10n = AppLocalizations.of(context);
    final low = _Low.of(context);
    final signedOut = error != null && isSignInRefused(error!);
    final servers = signedOut ? _to(context, '/settings/server') : null;
    final words = noNetwork && downloads != null
        ? l10n.offlineMessage
        : offline || signedOut || message == null && error != null
        ? reasonOf(l10n, error!)
        : message;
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
                noNetwork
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
              ] else if (downloads != null) ...[
                const SizedBox(height: FlumaelTokens.itemGap),
                // With no network at all, trying again is the second thing.
                EqualButtons(
                  middle: true,
                  children: [
                    if (onAction != null)
                      FlumaelButton(
                        label: actionLabel ?? l10n.commonTryAgain,
                        style: noNetwork
                            ? FlumaelButtonStyle.soft
                            : FlumaelButtonStyle.primary,
                        onTap: onAction,
                      ),
                    FlumaelButton(
                      label: l10n.offlineDownloads,
                      style: noNetwork || onAction == null
                          ? FlumaelButtonStyle.primary
                          : FlumaelButtonStyle.soft,
                      onTap: downloads,
                    ),
                  ],
                ),
              ] else if (onAction != null) ...[
                const SizedBox(height: FlumaelTokens.itemGap),
                FlumaelButton(
                  label: actionLabel ?? l10n.commonTryAgain,
                  onTap: onAction,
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

/// A [PageMessage] in what is left of a page of slivers, over a phone's dock:
/// with all it has where there is room, low under a page's header.
class SliverPageMessage extends StatelessWidget {
  /// How tall a message is with its icon and a button, at the usual text.
  static const double _whole = 300;

  final Widget child;

  const SliverPageMessage({super.key, required this.child});

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
    // The sliver asks how tall the message is at its own width: narrowed
    // here, or the lines that wrap in the message are not counted.
    builder: (context, c) => SliverPadding(
      padding: EdgeInsets.symmetric(
        horizontal: math.max(0, (c.crossAxisExtent - PageMessage.maxWidth) / 2),
      ),
      sliver: SliverFillRemaining(
        hasScrollBody: false,
        // In the middle of what a phone's dock leaves.
        child: Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.paddingOf(context).bottom,
          ),
          child: _Low(
            low:
                c.viewportMainAxisExtent -
                    c.precedingScrollExtent -
                    MediaQuery.paddingOf(context).bottom <
                MediaQuery.textScalerOf(context).scale(_whole),
            child: child,
          ),
        ),
      ),
    ),
  );
}
