import 'dart:async';

import 'package:flumael/infrastructure/domain/request_scope.dart';
import 'package:flutter/foundation.dart';

/// The pages of a long list that are past what its `PagedDataController` has
/// read, one at a time as their rows are built: a jump to the middle reads
/// what is there, not what is before it.
///
/// Only the last pages asked for are read, once the rows have stopped going
/// by: a list thrown from one end to the other asks for the end.
class FarPages<T> extends ChangeNotifier {
  FarPages({
    required Future<List<T>> Function(int startIndex) fetchPage,
    this.pageSize = 50,
    void Function(Object error, StackTrace stack)? onError,
  }) : _fetchPage = fetchPage,
       _onError = onError;

  final Future<List<T>> Function(int startIndex) _fetchPage;
  final int pageSize;
  final void Function(Object error, StackTrace stack)? _onError;

  /// More than a screen of rows and what is built round it can touch.
  static const int _most = 3;
  static const Duration _settles = Duration(milliseconds: 80);

  final Map<int, List<T>> _pages = {};
  final Set<int> _reading = {};
  final Set<int> _asked = {};
  Timer? _timer;
  RequestScope _scope = RequestScope();

  /// The item at [index], or null while it is not here.
  T? at(int index) {
    final page = _pages[index ~/ pageSize];
    final i = index % pageSize;
    return page != null && i < page.length ? page[i] : null;
  }

  /// Asks for the page [index] is on.
  void want(int index) {
    final page = index ~/ pageSize;
    if (_pages.containsKey(page) || _reading.contains(page)) return;
    // Asked again, it is the last.
    _asked
      ..remove(page)
      ..add(page);
    if (_asked.length > _most) _asked.remove(_asked.first);
    _timer?.cancel();
    _timer = Timer(_settles, _readAsked);
  }

  void _readAsked() {
    final pages = [..._asked];
    _asked.clear();
    for (final page in pages) {
      unawaited(_read(page));
    }
  }

  Future<void> _read(int page) async {
    final scope = _scope;
    _reading.add(page);
    try {
      final items = await scope.run(() => _fetchPage(page * pageSize));
      if (scope.isCancelled) return;
      _reading.remove(page);
      _pages[page] = items;
      notifyListeners();
    } catch (e, s) {
      if (scope.isCancelled) return;
      // Asked for again only as its rows are built again.
      _reading.remove(page);
      _onError?.call(e, s);
    }
  }

  void _stop() {
    _timer?.cancel();
    _scope.cancel();
    _reading.clear();
    _asked.clear();
  }

  /// Forgets everything: the list is another one.
  void clear() {
    _stop();
    _scope = RequestScope();
    _pages.clear();
  }

  @override
  void dispose() {
    _stop();
    super.dispose();
  }
}
