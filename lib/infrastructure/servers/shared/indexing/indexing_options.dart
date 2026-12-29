import 'dart:convert';

import 'package:flumael/shared/providers/shared_preferences_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Per-server indexing configuration.
class IndexingOptions {
  /// The front cover in a folder (cover.jpg, folder.jpg) before the one inside
  /// its files.
  final bool preferFolderImages;

  const IndexingOptions({this.preferFolderImages = false});

  IndexingOptions copyWith({bool? preferFolderImages}) {
    return IndexingOptions(
      preferFolderImages: preferFolderImages ?? this.preferFolderImages,
    );
  }

  Map<String, dynamic> toJson() => {'preferFolderImages': preferFolderImages};

  factory IndexingOptions.fromJson(Map<String, dynamic> json) {
    return IndexingOptions(
      preferFolderImages: json['preferFolderImages'] as bool? ?? false,
    );
  }
}

/// Storage key for a server's options. Private on purpose: every read and
/// write goes through [indexingOptionsProvider] / [writeIndexingOptions], so
/// the key format exists in exactly one place.
String _keyFor(String serverId) => 'indexing_options_$serverId';

IndexingOptions _read(SharedPreferences prefs, String serverId) {
  final raw = prefs.getString(_keyFor(serverId));
  if (raw != null) {
    return IndexingOptions.fromJson(jsonDecode(raw) as Map<String, dynamic>);
  }
  return const IndexingOptions();
}

/// Provides [IndexingOptions] for a given server ID.
/// Invalidate after writing to pick up changes.
final indexingOptionsProvider = Provider.family<IndexingOptions, String>((
  ref,
  serverId,
) {
  final prefs = ref.read(sharedPreferencesProvider);
  return _read(prefs, serverId);
});

/// Persists [options] for [serverId].
///
/// The **only** supported write path. Callers hand-rolling the key and the
/// JSON is how a rename here silently starts writing to a key nothing reads.
///
/// Callers must `ref.invalidate(indexingOptionsProvider(serverId))` afterwards
/// to pick the new value up; this function takes [SharedPreferences] rather
/// than a `Ref` so it is callable from both provider and widget scopes.
Future<void> writeIndexingOptions(
  SharedPreferences prefs,
  String serverId,
  IndexingOptions options,
) async {
  await prefs.setString(_keyFor(serverId), jsonEncode(options.toJson()));
}

/// Lets go of the options of a server that is removed.
Future<void> forgetIndexingOptions(SharedPreferences prefs, String serverId) =>
    prefs.remove(_keyFor(serverId));
