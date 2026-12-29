import 'package:flumael/infrastructure/models/media_entity.dart';
import 'package:flumael/l10n/app_localizations.dart';
import 'package:flumael/shared/widgets/flumael/flumael_buttons.dart';
import 'package:flumael/shared/widgets/flumael/flumael_loading.dart';
import 'package:flumael/shared/widgets/icons/app_icons.dart';
import 'package:flumael/shared/widgets/states/page_message.dart';
import 'package:flumael/shared/widgets/states/sliver_beneath.dart';
import 'package:flumael/theme/flumael_motion.dart';
import 'package:flumael/theme/flumael_tokens.dart';
import 'package:infinite_scroll_pagination/infinite_scroll_pagination.dart'
    as isp;
import 'package:material_ui/material_ui.dart';

/// A paged list through all its states: on its way, failed, empty, there —
/// and, under what is there, the next page's own state.
///
/// A list read again (another order, a filter, a refresh) keeps its old rows,
/// dimmed and out of reach, until the new one's first page is in. Give it
/// another key where the old rows must go at once: another library's.
class SliverPaged extends StatefulWidget {
  final isp.PagingState<int, MediaEntity> state;

  /// What is shown of [state]: the same items, or with this app's own
  /// changes laid over them.
  final List<MediaEntity> items;

  /// A sliver in the shape of the content.
  final Widget loading;
  final PageMessage empty;
  final VoidCallback onRetry;
  final Widget Function(BuildContext context) builder;

  const SliverPaged({
    super.key,
    required this.state,
    required this.items,
    required this.loading,
    required this.empty,
    required this.onRetry,
    required this.builder,
  });

  @override
  State<SliverPaged> createState() => _SliverPagedState();
}

class _SliverPagedState extends State<SliverPaged>
    with SingleTickerProviderStateMixin {
  /// The first rows arriving over the shapes that held their place; null
  /// where there were none.
  AnimationController? _arrival;
  late CurvedAnimation _arriving;

  @override
  void dispose() {
    if (_arrival != null) _arriving.dispose();
    _arrival?.dispose();
    super.dispose();
  }

  /// The rows last shown; null once a failure or an empty list replaced them.
  Widget? _rows;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = widget.state;
    final error = state.error;
    final old = !state.hasFetched && error == null;
    if (!old) {
      _rows = widget.items.isEmpty ? null : widget.builder(context);
    }
    final rows = _rows;
    if (rows == null) {
      if (old) {
        if (_arrival == null) {
          _arrival = AnimationController(vsync: this);
          _arriving = CurvedAnimation(
            parent: _arrival!,
            curve: FlumaelMotion.curve,
          );
        }
        return widget.loading;
      }
      return SliverPageMessage(
        // A failure is not an empty list.
        child: error == null
            ? widget.empty
            : PageMessage(
                icon: AppIcons.cloud_off,
                title: l10n.commonAnErrorOccurred,
                error: error,
                onAction: widget.onRetry,
              ),
      );
    }
    final list = SliverAnimatedOpacity(
      opacity: old ? 0.55 : 1,
      duration: FlumaelMotion.state,
      sliver: SliverIgnorePointer(
        ignoring: old,
        sliver: SliverMainAxisGroup(
          slivers: [
            rows,
            if (state.isLoading && !old)
              const SliverToBoxAdapter(child: _More())
            else if (error != null)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(top: FlumaelTokens.itemGap),
                  child: Column(
                    children: [
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          PageMessage.reasonOf(l10n, error),
                          textAlign: TextAlign.center,
                          style: FlumaelTokens.bodyL(
                            color: FlumaelTokens.of(context).inkMuted,
                          ),
                        ),
                      ),
                      const SizedBox(height: FlumaelTokens.subtitleGap),
                      FlumaelButton(
                        label: l10n.commonTryAgain,
                        style: FlumaelButtonStyle.plain,
                        onTap: widget.onRetry,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
    final arrival = _arrival;
    if (arrival == null) return list;
    if (arrival.value == 0 && !arrival.isAnimating) {
      arrival
        ..duration = FlumaelMotion.swap(context, FlumaelMotion.swapIn)
        ..forward();
    }
    return AnimatedBuilder(
      animation: arrival,
      child: SliverFadeTransition(opacity: _arriving, sliver: list),
      builder: (context, child) => SliverBeneath(
        // The shapes stay as they are under the rows, which are on the same
        // slices: only the words and the covers seem to come.
        beneath: arrival.isCompleted ? null : widget.loading,
        child: child!,
      ),
    );
  }
}

/// The next page on its way.
class _More extends StatelessWidget {
  const _More();

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(top: FlumaelTokens.itemGap),
    child: Center(child: FlumaelLoading()),
  );
}
