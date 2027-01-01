import 'dart:io';

import 'package:flumael/infrastructure/domain/music_server.dart';
import 'package:flumael/infrastructure/servers/local/folder_bookmarks.dart';
import 'package:flumael/infrastructure/servers/samba/samba_indexing_service.dart';
import 'package:flumael/infrastructure/servers/samba/samba_path.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:riverpod_annotation/riverpod_annotation.dart';

part 'server_ping_provider.g.dart';

@riverpod
Future<bool> serverPing(Ref ref, MusicServer server) async {
  debugPrint('PingProvider: Pinging server ${server.name} at ${server.url}');

  if (server.type == 'local') {
    return Directory(server.url).existsSync() ||
        // Moved or renamed: its bookmark still finds it.
        await FolderBookmarks.resolveBookmark(server.id) != null;
  }

  if (server.type == 'samba') {
    final (host, path) = SambaPath.parseUrl(server.url);
    return SambaIndexingService.testConnection(
      host: host,
      share: path.share ?? '',
      username: server.username ?? '',
      password: server.password ?? '',
    );
  }

  await Future.delayed(const Duration(milliseconds: 600));

  // At any of its addresses.
  final answers = await Future.wait([
    for (final url in server.addresses) _answers(url, type: server.type),
  ]);
  return answers.contains(true);
}

/// Whether the folder of [server] is there and has to be chosen again, which
/// is no server away. Asked again with the ping.
final folderToChooseProvider = FutureProvider.autoDispose
    .family<bool, MusicServer>((ref, server) async {
      if (server.type != 'local') return false;
      await ref.watch(serverPingProvider(server).future);
      return FolderBookmarks.needsChoosing(server.id, server.url);
    });

Future<bool> _answers(String url, {required String type}) async {
  // Any HTTP answer, even an error status, means the server is up (a
  // Jellyfin is asked its public info and must say 200). No answer within
  // the timeout is the "offline" the server list shows — not a failure.
  final client = http.Client();
  try {
    if (type == 'jellyfin') {
      final response = await client
          .get(Uri.parse('$url/System/Info/Public'))
          .timeout(_pingTimeout);
      final isOnline = response.statusCode == 200;
      debugPrint(
        'PingProvider: a Jellyfin online status: $isOnline (Status code: ${response.statusCode})',
      );
      return isOnline;
    }

    final response = await client.get(Uri.parse(url)).timeout(_pingTimeout);
    debugPrint(
      'PingProvider: a server online (Status code: ${response.statusCode})',
    );
    return true;
  } catch (_) {
    // Unreachable (refused, timed out, not a URL): offline, as above.
    return false;
  } finally {
    client.close();
  }
}

/// How long a ping waits for the server to answer at all.
const _pingTimeout = Duration(seconds: 3);
