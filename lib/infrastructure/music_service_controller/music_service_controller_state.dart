import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:freezed_annotation/freezed_annotation.dart';

part 'music_service_controller_state.freezed.dart';

/// State of the Music Service Controller.
/// Contains the list of configured servers and the currently active one.
@freezed
abstract class MusicServiceControllerState with _$MusicServiceControllerState {
  const factory MusicServiceControllerState({
    @Default([]) List<MusicServer> servers,
    MusicServer? currentServer,
    String? deviceId,
  }) = _MusicServiceControllerState;
}
