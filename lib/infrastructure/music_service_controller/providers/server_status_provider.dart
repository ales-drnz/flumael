import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'server_status_provider.g.dart';

/// Represents the current connection status of a server.
enum ServerConnectionStatus { idle, connecting, success, failure }

/// A Riverpod provider to manage the connection status per server ID.
/// Used directly by the UI to show connection loops and feedback.
@Riverpod(keepAlive: true)
class ServerStatus extends _$ServerStatus {
  @override
  Map<String, ServerConnectionStatus> build() => {};

  /// Updates the connection status for a specific server.
  void setStatus(String id, ServerConnectionStatus status) {
    state = {...state, id: status};
  }
}
