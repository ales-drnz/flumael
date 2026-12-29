import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

/// An `http.Client` whose requests wait to be answered by the test, and
/// that sees them aborted: for asserting that a request in flight is
/// cancelled on the wire, not only ignored when it lands.
///
/// [answer] replies at once to the URIs it returns a body for (the
/// lookups a call makes before the request under test); every other
/// request hangs until [HangingRequest.respond], or until its abort
/// trigger fires (`dart_plex` / `dart_jellyfin` send `AbortableRequest`s
/// and abort them when their cancel token is cancelled).
class HangingHttpClient extends http.BaseClient {
  HangingHttpClient({this.answer});

  String? Function(Uri uri)? answer;

  /// Every request sent, answered at once or not.
  final List<HangingRequest> requests = [];

  /// The requests still waiting for an answer.
  List<HangingRequest> get pending =>
      requests.where((r) => !r.isDone).toList(growable: false);

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) {
    final hanging = HangingRequest._(request.url);
    requests.add(hanging);
    final body = answer?.call(request.url);
    if (body != null) {
      hanging.respond(body);
      return hanging._done.future;
    }
    if (request case http.Abortable(:final abortTrigger?)) {
      unawaited(
        abortTrigger.then((_) {
          if (hanging.isDone) return;
          hanging.aborted = true;
          hanging._done.completeError(
            http.RequestAbortedException(request.url),
          );
        }),
      );
    }
    return hanging._done.future;
  }
}

class HangingRequest {
  HangingRequest._(this.url);

  final Uri url;

  /// Whether the client aborted it before it was answered.
  bool aborted = false;

  final Completer<http.StreamedResponse> _done = Completer();

  bool get isDone => _done.isCompleted;

  /// Answers 200 with [body] (JSON).
  void respond(String body) {
    if (isDone) return;
    _done.complete(
      http.StreamedResponse(
        Stream.value(utf8.encode(body)),
        200,
        headers: const {'content-type': 'application/json'},
      ),
    );
  }
}
