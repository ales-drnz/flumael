import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// A [RequestScope] cancelled when [ref]'s provider is disposed or rebuilt:
/// a detail page closed, an item invalidated. Run the provider's requests
/// in it (`requestScopeOf(ref).run(() => service.getItem(id))`).
///
/// **Only for a provider that is watched.** `ref.read(p.future)` on an
/// auto-dispose provider nobody listens to disposes it at once, while the
/// future is still pending: with a scope, that read would be cancelled
/// before it was answered. A provider read that way (`albumTracksProvider`
/// from a detail page's pager, a card's Play) runs in its *reader's* zone
/// instead — the pager's scope, or none.
RequestScope requestScopeOf(Ref ref) {
  final scope = RequestScope();
  ref.onDispose(scope.cancel);
  return scope;
}
