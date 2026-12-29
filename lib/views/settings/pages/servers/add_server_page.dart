import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/views/settings/pages/servers/add_folder_form.dart';
import 'package:flumael/views/settings/pages/servers/connect_form.dart';
import 'package:flumael/views/settings/pages/servers/plex_code_form.dart';
import 'package:material_ui/material_ui.dart';

/// The next free default name of a server — "Plex Server 1", "Plex Server 2"…
/// A folder has its own ([folderName]).
///
/// English on purpose: it is persisted into `MusicServer.name`, and a
/// localized default would mint a different name per locale.
String defaultServerName(String type, List<MusicServer> existing) {
  final prefix = switch (type) {
    'jellyfin' => 'Jellyfin Server',
    'plex' => 'Plex Server',
    _ => 'Server',
  };
  for (var i = 1; ; i++) {
    final name = '$prefix $i';
    if (!existing.any((s) => s.name == name)) return name;
  }
}

/// The name a folder at [path] is added with: its own, with a number after it
/// when there is one already ("Music", "Music 2"…). [none] is for one that has
/// no name to be known by: a whole disk, or all of a phone's memory.
String folderName(
  String path,
  List<MusicServer> existing, {
  required String none,
}) {
  final own = path
      .split(RegExp(r'[/\\]'))
      .lastWhere((p) => p.isNotEmpty, orElse: () => '');
  final base = own.isEmpty || _nameless.hasMatch(path) ? none : own;
  for (var i = 1; ; i++) {
    final name = i == 1 ? base : '$base $i';
    if (!existing.any((s) => s.name == name)) return name;
  }
}

/// `D:\`, Android's memory and its cards, and an iPhone's own files.
final _nameless = RegExp(
  r'(^[A-Za-z]:|^/storage/emulated/\d+|^/storage/[0-9A-F]{4}-[0-9A-F]{4}|'
  r'/File Provider Storage)[/\\]*$',
);

/// Adds a source of a [type]: a Plex server with a code typed in a browser, or
/// with its address and a password, a Jellyfin server in one form, a
/// folder (Samba, or on this device) a step at a time.
class AddServerPage extends StatelessWidget {
  final String type;

  const AddServerPage({super.key, required this.type});

  @override
  Widget build(BuildContext context) => switch (type) {
    'samba' || 'local' => AddFolderForm(type: type),
    'plex' => const PlexCodeForm(),
    _ => ConnectForm(type: type),
  };
}
