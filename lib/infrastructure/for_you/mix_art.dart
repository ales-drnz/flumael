import 'package:flumael/infrastructure/for_you/for_you_feed.dart';

/// The album whose cover each mix has, never the same twice where one of its
/// others will do.
List<String?> stageCoverIds(List<ForYouMixResult> mixes) {
  final taken = <String>{};
  return [
    for (final mix in mixes)
      if (mix.coverAlbumIds.where((id) => !taken.contains(id)).firstOrNull ??
              mix.coverAlbumIds.firstOrNull
          case final id?)
        () {
          taken.add(id);
          return id;
        }()
      else
        null,
  ];
}
