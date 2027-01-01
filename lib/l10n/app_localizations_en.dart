// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get variousArtists => 'Various Artists';

  @override
  String trackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String albumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count albums',
      one: '1 album',
    );
    return '$_temp0';
  }

  @override
  String songCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String genreCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count genres',
      one: '1 genre',
    );
    return '$_temp0';
  }

  @override
  String get noAlbums => 'No albums';

  @override
  String get emptyPlaylist => 'Empty playlist';

  @override
  String get refresh => 'Refresh';

  @override
  String get noConnection => 'No connection';

  @override
  String get noConnectionMessage => 'Check your network and try again.';

  @override
  String get shuffleOn => 'Shuffle on';

  @override
  String get shuffleOff => 'Shuffle off';

  @override
  String get previousTrack => 'Previous song';

  @override
  String get nextTrack => 'Next song';

  @override
  String get play => 'Play';

  @override
  String get pause => 'Pause';

  @override
  String playButtonLoading(String action) {
    return '$action, loading';
  }

  @override
  String get repeatOff => 'Repeat off';

  @override
  String get repeatOne => 'Repeat one song';

  @override
  String get repeatAll => 'Repeat all songs';

  @override
  String get commonBackToTop => 'Back to the top';

  @override
  String get commonBack => 'Back';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonUndo => 'Undo';

  @override
  String get commonDone => 'Done';

  @override
  String get commonSave => 'Save';

  @override
  String get commonAdd => 'Add';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonConnect => 'Connect';

  @override
  String get commonCreate => 'Create';

  @override
  String get commonRename => 'Rename';

  @override
  String get commonDelete => 'Delete';

  @override
  String get commonClose => 'Close';

  @override
  String get commonCopyDetails => 'Copy details';

  @override
  String get commonCopied => 'Copied';

  @override
  String get commonStop => 'Stop';

  @override
  String get commonEmpty => 'Empty';

  @override
  String get commonShuffle => 'Shuffle';

  @override
  String get commonTryAgain => 'Try again';

  @override
  String get commonOpenAlbum => 'Open album';

  @override
  String get commonGoToArtist => 'Go to artist';

  @override
  String get commonViewMode => 'View mode';

  @override
  String get commonRenamePlaylist => 'Rename playlist';

  @override
  String get navHome => 'Home';

  @override
  String get navSearch => 'Search';

  @override
  String get navSettings => 'Settings';

  @override
  String get navLibrary => 'Library';

  @override
  String get commonSongs => 'Songs';

  @override
  String get commonAlbums => 'Albums';

  @override
  String get commonArtists => 'Artists';

  @override
  String get commonPlaylists => 'Playlists';

  @override
  String get commonGenres => 'Genres';

  @override
  String get commonFavorites => 'Favourites';

  @override
  String get commonForYou => 'For You';

  @override
  String get commonServer => 'Server';

  @override
  String get homeRecentlyAdded => 'Recently added';

  @override
  String get settingsAppearanceTitle => 'Appearance';

  @override
  String get settingsGroupListening => 'Listening';

  @override
  String get settingsGroupSpace => 'Storage and friends';

  @override
  String get settingsGroupApp => 'App';

  @override
  String get settingsQualityTitle => 'Quality and lyrics';

  @override
  String settingsQualityNow(String wifi, String mobile) {
    return '$wifi on Wi-Fi, $mobile on mobile data';
  }

  @override
  String get settingsLookTitle => 'Look and language';

  @override
  String settingsLookNow(String theme, String language) {
    String _temp0 = intl.Intl.selectLogic(theme, {
      'light': 'Light theme',
      'dark': 'Dark theme',
      'other': 'System theme',
    });
    return '$_temp0, $language';
  }

  @override
  String settingsStorageNow(String size) {
    return '$size used';
  }

  @override
  String settingsHomeNow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sections',
      one: '1 section',
      zero: 'No section',
    );
    return '$_temp0';
  }

  @override
  String settingsFriendsNow(String on) {
    String _temp0 = intl.Intl.selectLogic(on, {
      'yes': 'Friends on',
      'other': 'Friends off',
    });
    return '$_temp0';
  }

  @override
  String settingsDiscordNow(String on) {
    String _temp0 = intl.Intl.selectLogic(on, {
      'yes': 'Discord on',
      'other': 'Discord off',
    });
    return '$_temp0';
  }

  @override
  String settingsNotificationsNow(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'on': 'On',
      'missing': 'The system has not allowed them',
      'other': 'Off',
    });
    return '$_temp0';
  }

  @override
  String get settingsAboutNow => 'Version, guide and privacy';

  @override
  String get settingsNoServerNow => 'None in use';

  @override
  String get settingsPlaybackTitle => 'Playback';

  @override
  String get settingsStorageTitle => 'Storage';

  @override
  String get settingsAboutTitle => 'About';

  @override
  String get settingsEqualizerPresetsTitle => 'Equaliser presets';

  @override
  String get settingsAppearanceThemeSection => 'Theme';

  @override
  String get settingsAppearanceDiscordRpcSubtitle =>
      'People on Discord see it on your profile';

  @override
  String get settingsAppearanceThemeModeSystem => 'System';

  @override
  String get settingsAppearanceThemeModeLight => 'Light';

  @override
  String get settingsAppearanceThemeModeDark => 'Dark';

  @override
  String get settingsForYouHistorySection => 'Listening history';

  @override
  String get settingsForYouClearHistoryTitle => 'Clear history';

  @override
  String get settingsForYouClearHistorySubtitle =>
      'Of the server in use. Your mixes and statistics are made from it';

  @override
  String get historyCardTitle => 'Kept on this device';

  @override
  String get historyTimeWord => 'listened';

  @override
  String get settingsForYouHistoryFootnote =>
      'Flumael records the songs you play, their artists and how much of each song you listened to, for your mixes and profile statistics. The history stays on this device. If you turn on Friends, your friends see what you play.';

  @override
  String get settingsForYouClearHistoryDialogTitle =>
      'Clear listening history?';

  @override
  String get settingsForYouClearHistoryDialogBody =>
      'This clears the listening history this device keeps for the server in use. Your mixes no longer count what you played, and your profile statistics start again from zero. This cannot be undone.';

  @override
  String get settingsForYouHistoryClearedSnackbar =>
      'Listening history cleared';

  @override
  String get tasteAgainTitle => 'Recalibrate the mixes';

  @override
  String get tasteAgainHint =>
      'Choose again the genres, artists and albums you like. Your history stays';

  @override
  String get tasteAgainAction => 'Recalibrate';

  @override
  String get tasteAgainDone => 'Your mixes will follow the new choices';

  @override
  String get tasteNothingTitle => 'Nothing to choose from';

  @override
  String get tasteNothingMessage =>
      'This library has few artists, and your mixes already draw on all of them.';

  @override
  String get tasteFailedTitle => 'The library could not be read';

  @override
  String settingsInfoVersion(String version) {
    return 'Version $version';
  }

  @override
  String get settingsInfoOpenSourceLicenses => 'Open source licences';

  @override
  String settingsInfoBy(String name) {
    return 'By $name';
  }

  @override
  String get settingsInfoNews => 'What\'s new';

  @override
  String get settingsInfoCode => 'Code';

  @override
  String get settingsInfoCodeHint => 'On GitHub, for anyone to read';

  @override
  String get settingsInfoIssue => 'Report a problem';

  @override
  String get settingsInfoIssueHint => 'Opens a page on GitHub';

  @override
  String get settingsInfoGuide => 'Guide';

  @override
  String get settingsInfoGuideHint => 'How to use each part';

  @override
  String get settingsInfoMore => 'More';

  @override
  String get settingsInfoPageFailed => 'Couldn\'t open the page';

  @override
  String get privacyNothing => 'Nothing goes to the author';

  @override
  String get privacyNothingHint => 'No Flumael account, no advertising';

  @override
  String get privacyKeys => 'Passwords stay here';

  @override
  String get privacyKeysHint => 'In this device\'s keychain';

  @override
  String get privacyOthers => 'Others, only if you want';

  @override
  String get privacyOthersHint =>
      'Friends, rooms and Discord are yours to turn on';

  @override
  String get privacyErase => 'Erase when you like';

  @override
  String get privacyEraseHint => 'A server with its data, or everything';

  @override
  String get privacyFull => 'The full text';

  @override
  String get privacyOnline => 'Privacy policy on the web';

  @override
  String get settingsInfoCopyright => 'Copyright © 2026 Alessandro Di Ronza';

  @override
  String get settingsInfoLicensesTitle => 'Licences';

  @override
  String get settingsInfoNoLicensesFound => 'No licences found';

  @override
  String get homeMostPlayed => 'Most played';

  @override
  String get homeLoadFailedTitle => 'Couldn\'t load Home';

  @override
  String get homeLoadFailedMessage =>
      'The server isn\'t responding. Check the connection and try again.';

  @override
  String get homeNoMusicTitle => 'No music here yet';

  @override
  String get homeNoMusicMessage => 'Once there is some, you\'ll find it here';

  @override
  String get homeChangeLibrary => 'Change library';

  @override
  String get homeAllHiddenTitle => 'You\'ve hidden every section';

  @override
  String get homeNothingTitle => 'Nothing to show yet';

  @override
  String get homeChooseSections => 'Choose what to show';

  @override
  String get searchFailedTitle => 'Search failed';

  @override
  String get searchFailedMessage => 'The server isn\'t responding. Try again.';

  @override
  String searchResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count results',
      one: '1 result',
    );
    return '$_temp0';
  }

  @override
  String searchNoResultsMessage(String query) {
    return 'No results for “$query”';
  }

  @override
  String get searchNoResultsHint => 'Check how it\'s spelt';

  @override
  String get searchBestMatch => 'Best match';

  @override
  String searchResultsForQuery(String category, String query) {
    return '$category for “$query”';
  }

  @override
  String get forYouMixUnavailable => 'This mix is no longer available';

  @override
  String libraryArtistCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count artists',
      one: '1 artist',
    );
    return '$_temp0';
  }

  @override
  String libraryPlaylistCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count playlists',
      one: '1 playlist',
    );
    return '$_temp0';
  }

  @override
  String get libraryNoAlbumsFound => 'No albums found';

  @override
  String get libraryNoArtistsFound => 'No artists found';

  @override
  String get libraryNoSongsFound => 'No songs found';

  @override
  String get libraryNoGenresFound => 'No genres found';

  @override
  String get libraryNoDownloadsYet => 'No downloaded albums';

  @override
  String get libraryNoDownloadsMessage =>
      'Albums you download will appear here and stay available offline.';

  @override
  String get libraryAlbumNotOffline => 'Album not downloaded';

  @override
  String get libraryAlbumNotOfflineMessage =>
      'To play it without a connection, download it while the server is available.';

  @override
  String get libraryNoTracksFound => 'No songs found';

  @override
  String get libraryNoTracksInAlbumMessage => 'This album has no songs.';

  @override
  String get libraryNoAlbumsInArtistMessage => 'This artist has no albums.';

  @override
  String get libraryNoTracksYet => 'No songs yet';

  @override
  String get libraryNoTracksInPlaylistMessage =>
      'Add songs to this playlist from the library.';

  @override
  String get libraryCreatePlaylist => 'Create playlist';

  @override
  String get libraryNoPlaylists => 'No playlists';

  @override
  String get libraryNoPlaylistsMessage => 'Make one with the songs you want';

  @override
  String get libraryNewPlaylist => 'New playlist';

  @override
  String get libraryPlaylistNameHint => 'Playlist name';

  @override
  String libraryDiscNumber(int number) {
    return 'Disc $number';
  }

  @override
  String settingsQualityUse(String quality, String size) {
    return '$quality, up to $size an hour';
  }

  @override
  String get settingsQualityAsIs => 'The file as it is, not converted';

  @override
  String get settingsPlaybackDownloadQualityTitle => 'Download quality';

  @override
  String get settingsPlaybackTranscodingSection => 'Transcoding';

  @override
  String get settingsPlaybackTranscodingContainerTitle =>
      'Transcoding container';

  @override
  String get settingsPlaybackTranscodingCodecTitle => 'Transcoding codec';

  @override
  String get settingsPlaybackTranscodingCodecSubtitle =>
      'Preferred format when the server converts a song';

  @override
  String get settingsPlaybackTranscodingBitrateTitle => 'Transcoding bitrate';

  @override
  String get settingsPlaybackPitchSubtitle => 'In semitones';

  @override
  String get settingsPlaybackTranscodingBitrateAuto =>
      'Follows the quality chosen above';

  @override
  String settingsPlaybackTranscodingBitrateCeiling(String bitrate) {
    return 'At most $bitrate, whatever the quality';
  }

  @override
  String get outputDeviceGone =>
      'The audio device you chose is not connected. The system\'s is in use instead.';

  @override
  String get settingsPlaybackLyricsSection => 'Lyrics';

  @override
  String get settingsPlaybackLyricsTranslationTitle => 'Translation';

  @override
  String get settingsPlaybackLyricsTranslationSubtitle =>
      'For lyrics that include a translation';

  @override
  String get lyricsShiftTitle => 'Move the lyrics';

  @override
  String get lyricsShiftEarlier => 'Earlier';

  @override
  String get lyricsShiftLater => 'Later';

  @override
  String lyricsShiftBy(String seconds) {
    return '$seconds s';
  }

  @override
  String get lyricsShiftNote => 'For this song, on this device';

  @override
  String get lyricsTranslationHidden => 'Hidden';

  @override
  String get lyricsTranslationBelow => 'Under each line';

  @override
  String get lyricsTranslationReplace => 'Instead of the original';

  @override
  String get settingsPlaybackReplayGainModeSubtitle =>
      'Same volume for every song';

  @override
  String get settingsPlaybackReplayGainPreampTitle => 'Preamp';

  @override
  String get settingsPlaybackReplayGainFallbackTitle => 'Fallback gain';

  @override
  String get settingsPlaybackReplayGainClipTitle => 'Allow clipping';

  @override
  String get settingsPlaybackSampleRateTitle => 'Sample rate';

  @override
  String get settingsPlaybackOutputDeviceSection => 'Output device';

  @override
  String get settingsPlaybackExclusiveModeTitle => 'Exclusive audio mode';

  @override
  String get settingsPlaybackExclusiveModeSubtitle =>
      'Sends the sound to the device without the system mixer, for bit-perfect output';

  @override
  String get settingsPlaybackSpeedTitle => 'Playback speed';

  @override
  String get settingsPlaybackCrossfeedTitle => 'Natural headphones';

  @override
  String get settingsPlaybackCrossfeedSubtitle =>
      'Each ear hears a little of the other side, as with speakers';

  @override
  String get settingsPlaybackMonoTitle => 'Mono';

  @override
  String get settingsPlaybackMonoSubtitle => 'The same sound on both sides';

  @override
  String get settingsPlaybackCompressorTitle => 'Night listening';

  @override
  String get settingsPlaybackCompressorSubtitle =>
      'Makes quiet sounds louder and loud sounds quieter';

  @override
  String get settingsPlaybackCompressorThresholdTitle => 'Threshold';

  @override
  String get settingsPlaybackCompressorRatioTitle => 'Ratio';

  @override
  String get settingsPlaybackCompressorAttackTitle => 'Attack';

  @override
  String get settingsPlaybackCompressorReleaseTitle => 'Release';

  @override
  String get settingsPlaybackLoudnessTitle => 'Steady volume';

  @override
  String get settingsPlaybackLoudnessSubtitle =>
      'Keeps the quiet and loud parts of a song at the same level';

  @override
  String get settingsPlaybackLoudnessIntegratedTitle => 'Integrated loudness';

  @override
  String get settingsPlaybackLoudnessTruePeakTitle => 'True peak';

  @override
  String get settingsPlaybackLoudnessRangeTitle => 'Loudness range';

  @override
  String get settingsPlaybackStereoTitle => 'Wider stereo';

  @override
  String get settingsPlaybackStereoSubtitle =>
      'Moves left and right further apart';

  @override
  String get settingsPlaybackStereoWidthTitle => 'Width';

  @override
  String get settingsPlaybackCrystalizerTitle => 'More detail';

  @override
  String get settingsPlaybackCrystalizerSubtitle =>
      'Makes the start of each sound sharper';

  @override
  String get settingsPlaybackCrystalizerIntensityTitle => 'Intensity';

  @override
  String get settingsPlaybackRenamePresetTooltip => 'Rename preset';

  @override
  String get settingsPlaybackDeletePresetTooltip => 'Delete preset';

  @override
  String get settingsPlaybackDeletePresetTitle => 'Delete the preset?';

  @override
  String settingsPlaybackDeletePresetMessage(String name) {
    return '“$name” will be deleted. This cannot be undone.';
  }

  @override
  String get settingsPlaybackNewPresetTitle => 'New preset';

  @override
  String get settingsPlaybackRenamePresetTitle => 'Rename preset';

  @override
  String get settingsPlaybackPresetNameHint => 'Preset name';

  @override
  String get playerNoTrackPlaying => 'No song playing';

  @override
  String get playerLyricsNotAvailable => 'Lyrics not available';

  @override
  String get playerQueueEmpty => 'Queue is empty';

  @override
  String get playerAddToFavorites => 'Add to favourites';

  @override
  String get playerRemoveFromFavorites => 'Remove from favourites';

  @override
  String get playerLyrics => 'Lyrics';

  @override
  String get playerInfo => 'Info';

  @override
  String get playerQueue => 'Queue';

  @override
  String playerAlbumArtworkLabel(String name) {
    return 'Album cover: $name';
  }

  @override
  String get settingsServersStopIndexingConfirmTitle => 'Stop indexing?';

  @override
  String get settingsServersStopIndexingConfirmMessage =>
      'Songs already indexed stay in the library.';

  @override
  String get settingsServersPreferFolderImages => 'Prefer covers in folders';

  @override
  String get settingsServersPreferFolderImagesSubtitle =>
      'Use cover.jpg or folder.jpg instead of the covers inside the audio files';

  @override
  String get settingsServersChooseLibraryTitle => 'Choose music library';

  @override
  String get settingsServersNoLibrariesOnServer =>
      'No libraries on this server';

  @override
  String get settingsServersNoLibrariesWhy =>
      'Create a music library on the server, then try again.';

  @override
  String get settingsServersLibraryTypeMusic => 'Music';

  @override
  String get settingsServersLibraryTypeMovies => 'Movies';

  @override
  String get settingsServersLibraryTypeTvShows => 'TV shows';

  @override
  String get settingsServersLibraryTypePhotos => 'Photos';

  @override
  String get settingsServersLibraryTypeBooks => 'Books';

  @override
  String get settingsServersLibraryTypeOther => 'Other';

  @override
  String get settingsServersChooseShareTitle => 'Choose share';

  @override
  String get settingsServersHostRequired => 'Enter the address';

  @override
  String get settingsServersPathRequired => 'Choose a folder';

  @override
  String get settingsServersFolderAlreadyAdded =>
      'This folder is already added';

  @override
  String get settingsServersAudioAccess =>
      'Flumael can\'t read your music. Allow access to audio files in Android\'s settings.';

  @override
  String get settingsServersSmbAuthFailed => 'Wrong username or password';

  @override
  String get settingsServersSmbTimeout =>
      'The server isn\'t responding. Check the address.';

  @override
  String get settingsServersSmbUnreachable =>
      'The server isn\'t responding. Check the address and the network.';

  @override
  String get settingsServersUsernameField => 'Username';

  @override
  String get settingsServersPasswordField => 'Password';

  @override
  String get settingsServersShowPassword => 'Show password';

  @override
  String get settingsServersHidePassword => 'Hide password';

  @override
  String get settingsServersChangeFolder => 'Change folder';

  @override
  String get settingsServersChange => 'Change';

  @override
  String get settingsServersUpdate => 'Update';

  @override
  String get menuPlayPlaylist => 'Play playlist';

  @override
  String get menuPlayArtist => 'Play artist';

  @override
  String get menuPlayGenre => 'Play genre';

  @override
  String get menuPlayAlbum => 'Play album';

  @override
  String get menuPlayNext => 'Play next';

  @override
  String get menuPlayLast => 'Add to queue';

  @override
  String get menuViewDetails => 'View details';

  @override
  String get menuOpenPlaylist => 'Open playlist';

  @override
  String get menuOpenArtist => 'Open artist';

  @override
  String get menuOpenGenre => 'Open genre';

  @override
  String get menuAddToPlaylist => 'Add to playlist';

  @override
  String get menuRemoveFromPlaylist => 'Remove from playlist';

  @override
  String get menuCancelDownload => 'Cancel download';

  @override
  String get menuRemoveDownload => 'Remove download';

  @override
  String get menuDeletePlaylist => 'Delete playlist';

  @override
  String get menuSortBy => 'Sort by';

  @override
  String get menuOrder => 'Order';

  @override
  String get menuSortName => 'Name';

  @override
  String get menuSortDateAdded => 'Date added';

  @override
  String get menuSortMostPlayed => 'Most played';

  @override
  String get menuSortRecentlyPlayed => 'Recently played';

  @override
  String get menuSortRandom => 'Random';

  @override
  String get menuOrderFromA => 'From A to Z';

  @override
  String get menuOrderFromZ => 'From Z to A';

  @override
  String get menuOrderNewest => 'Newest first';

  @override
  String get menuOrderOldest => 'Oldest first';

  @override
  String get menuOrderMostPlayed => 'Most played first';

  @override
  String get menuOrderLeastPlayed => 'Least played first';

  @override
  String get menuOrderLastPlayed => 'Latest play first';

  @override
  String get menuOrderLongUnplayed => 'Longest ago first';

  @override
  String menuMoreOptionsFor(String name) {
    return 'More options for $name';
  }

  @override
  String get menuGoToAlbum => 'Go to album';

  @override
  String menuQueuedNext(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs play next',
      one: 'Plays next',
    );
    return '$_temp0';
  }

  @override
  String menuQueuedLast(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs added to the queue',
      one: 'Added to the queue',
    );
    return '$_temp0';
  }

  @override
  String menuPlayFailed(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'song': 'The song didn\'t start',
      'album': 'The album didn\'t start',
      'artist': 'The artist\'s songs didn\'t start',
      'playlist': 'The playlist didn\'t start',
      'genre': 'The genre didn\'t start',
      'other': 'The music didn\'t start',
    });
    return '$_temp0';
  }

  @override
  String get menuQueueFailed => 'Nothing was added to the queue';

  @override
  String get menuStartRadio => 'Start radio';

  @override
  String get menuRadioFailed => 'The radio didn\'t start';

  @override
  String get menuRadioEmpty => 'No songs found for this radio.';

  @override
  String get menuFavoriteFailed => 'The favourites weren\'t updated';

  @override
  String get menuDetailsFailed => 'The details didn\'t load';

  @override
  String menuDeletePlaylistTitle(String name) {
    return 'Delete “$name”?';
  }

  @override
  String get menuDeletePlaylistMessage =>
      'The playlist is deleted from the server. Its songs stay in your library.';

  @override
  String get menuDeletePlaylistTracks => 'Songs in the playlist';

  @override
  String get menuExportPlaylist => 'Export playlist';

  @override
  String get menuExportPlaylistFailed => 'The playlist wasn\'t exported';

  @override
  String get menuPlaylistExported => 'Playlist exported';

  @override
  String get playlistFromFile => 'This playlist is a file in your library';

  @override
  String get menuDeletePlaylistFailed => 'The playlist wasn\'t deleted';

  @override
  String menuRemoveFromPlaylistFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The songs weren\'t removed from the playlist',
      one: 'The song wasn\'t removed from the playlist',
    );
    return '$_temp0';
  }

  @override
  String get menuAddToPlaylistFailed => 'Nothing was added to the playlist';

  @override
  String menuAddToPlaylistPartly(int added, int total, String name) {
    return '$added of $total songs were added to “$name”';
  }

  @override
  String commonSongsAddedToPlaylist(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0 added to “$name”';
  }

  @override
  String get menuDownloadFailed => 'The download didn\'t start';

  @override
  String get menuRemoveDownloadTitle => 'Remove the download?';

  @override
  String removeDownloadOf(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$name”: $count songs will be removed from this device.',
      one: '“$name”: 1 song will be removed from this device.',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadNoneGoes(String name) {
    return '“$name” will leave your downloads.';
  }

  @override
  String removeDownloadKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs stay here',
      one: '1 song stays here',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'They go from your other downloads too',
      one: 'It goes from your other downloads too',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadAlsoIn(int others, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: 'Also in “$name” and in $others more downloads',
      one: 'Also in “$name” and in 1 more download',
      zero: 'Also in “$name”',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadSong(String name) {
    return '“$name” will be removed from this device.';
  }

  @override
  String removeDownloadSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs will be removed from this device.',
      one: '1 song will be removed from this device.',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadOnServer(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'They stay on the server.',
      one: 'It stays on the server.',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadOnShare(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'They stay on the share.',
      one: 'It stays on the share.',
    );
    return '$_temp0';
  }

  @override
  String get menuMoreOptions => 'More options';

  @override
  String get commonSearchPlaylistHint => 'Search playlists';

  @override
  String get commonRemove => 'Remove';

  @override
  String get commonDownload => 'Download';

  @override
  String get commonNoPlaylistsFound => 'No playlists found';

  @override
  String commonNoPlaylistsMatching(String query) {
    return 'No playlists match “$query”';
  }

  @override
  String commonAddedToPlaylist(String name) {
    return 'Added to “$name”';
  }

  @override
  String get commonAnErrorOccurred => 'Couldn\'t load the list';

  @override
  String get commonAuto => 'Auto';

  @override
  String get commonEqualizer => 'Equaliser';

  @override
  String get commonPitch => 'Pitch';

  @override
  String get commonCrossfeed => 'Natural headphones';

  @override
  String get commonMonoOutput => 'Mono';

  @override
  String get commonCompressor => 'Night listening';

  @override
  String get commonLoudnessNorm => 'Steady volume';

  @override
  String get commonStereoWidening => 'Wider stereo';

  @override
  String get commonCrystalizer => 'More detail';

  @override
  String get commonArtist => 'Artist';

  @override
  String get commonAlbumArtist => 'Album artist';

  @override
  String get commonAlbum => 'Album';

  @override
  String get commonGenre => 'Genre';

  @override
  String get commonYear => 'Year';

  @override
  String get commonComposer => 'Composer';

  @override
  String get dialogAdvancedSettings => 'Output settings';

  @override
  String get settingsStorageOfflineSongsTitle => 'Downloaded songs';

  @override
  String get settingsStorageOpenOfflineFolder => 'Open downloads folder';

  @override
  String get settingsStorageOfflineFolderNotFound =>
      'Nothing is downloaded on this device yet.';

  @override
  String get settingsStorageFolderFailed => 'The folder didn\'t open';

  @override
  String get settingsStorageClearImageCacheTitle => 'Clear cached covers?';

  @override
  String get settingsStorageDeleteAllTracksTitle => 'Remove all the downloads?';

  @override
  String get settingsStorageNoOfflineMusicTitle => 'No downloaded songs';

  @override
  String get settingsStorageNoOfflineMusicMessage =>
      'Download songs to listen without a connection.';

  @override
  String get settingsStorageLossless => 'lossless';

  @override
  String get commonViewGrid => 'Grid';

  @override
  String get commonViewList => 'List';

  @override
  String get playerOpen => 'Open player';

  @override
  String get playerPreparingNext => 'Preparing next…';

  @override
  String get playerWaitingForNetwork => 'Waiting for the network…';

  @override
  String get playerGaveUpTitle => 'The music has stopped';

  @override
  String get playerGaveUpMessage =>
      'The server did not answer for five minutes. Check the network, then try again.';

  @override
  String get playerNotOpenedTitle => 'The song couldn\'t be played';

  @override
  String get playerNotOpenedMessage =>
      'It didn\'t open. If it is in a folder on this device, check under Server, in the settings, whether the folder has to be chosen again.';

  @override
  String get queueReplaced => 'Your queue was replaced';

  @override
  String playerNextTrack(String title) {
    return 'Next: $title';
  }

  @override
  String get playerPages => 'Lyrics, queue and info';

  @override
  String get playerUpNext => 'Up next';

  @override
  String get playerSeekPosition => 'Position';

  @override
  String get queueMoveUp => 'Move up';

  @override
  String get queueMoveDown => 'Move down';

  @override
  String get trackInfoTrackSection => 'Song';

  @override
  String get trackInfoAboutConversions => 'Why the sound changes';

  @override
  String get trackInfoNothingPlaying =>
      'Play something to see its audio details.';

  @override
  String get trackInfoEffects => 'Effects';

  @override
  String get trackInfoOutput => 'Output';

  @override
  String get trackInfoPlaybackGroup => 'Playback';

  @override
  String get conversionTitle => 'From the file to the output';

  @override
  String get conversionFile => 'File';

  @override
  String conversionRefused(String value) {
    return '$value is not supported';
  }

  @override
  String conversionRefusedWhy(String value) {
    return 'You chose it in the settings, but this device uses $value.';
  }

  @override
  String get conversionServerWhy =>
      'The file is over the quality you chose, so the server sends a lighter version.';

  @override
  String get conversionOutputWhy =>
      'Flumael adapted the sound to what this output takes. There is nothing to do.';

  @override
  String get conversionSetWhy => 'You asked for it in the output settings.';

  @override
  String get trackInfoFileGroup => 'File';

  @override
  String get trackInfoFormat => 'Format';

  @override
  String get trackInfoResolution => 'Resolution';

  @override
  String get trackInfoBitrate => 'Bitrate';

  @override
  String get trackInfoLocalCopy => 'Copy on this device';

  @override
  String get trackInfoNoEffects => 'None';

  @override
  String get trackInfoServer => 'Server';

  @override
  String get trackInfoVerdictBitPerfect => 'Bit-perfect';

  @override
  String get trackInfoVerdictServer => 'Converted by the server';

  @override
  String get trackInfoVerdictOutput => 'Adapted to the device';

  @override
  String get trackInfoVerdictAsSet => 'Changed by your settings';

  @override
  String get trackInfoVerdictUnsupported => 'Setting not supported';

  @override
  String trackInfoReasonNetworkLimit(String network, String quality) {
    return '$network, $quality limit';
  }

  @override
  String get trackInfoNetworkWifi => 'Wi-Fi';

  @override
  String get trackInfoNetworkMobile => 'Mobile data';

  @override
  String get trackInfoReasonLimit => 'The file exceeds the quality limit';

  @override
  String trackInfoChange(String from, String to) {
    return '$from to $to';
  }

  @override
  String trackInfoReasonUnsupported(String requested, String actual) {
    return 'Asked for $requested, using $actual';
  }

  @override
  String get trackInfoEffectSpeed => 'Speed';

  @override
  String get trackInfoDeviceDefault => 'System output';

  @override
  String trackInfoDeviceExclusive(String device) {
    return '$device, exclusive';
  }

  @override
  String get trackInfoChannels => 'Channels';

  @override
  String get trackInfoSize => 'Size';

  @override
  String get trackInfoWhereStreaming => 'Streamed from the server';

  @override
  String get trackInfoWhereOffline => 'Downloaded to this device';

  @override
  String get trackInfoWhereRoom => 'From the room\'s host';

  @override
  String get trackInfoReleased => 'Released';

  @override
  String get trackInfoPosition => 'Position';

  @override
  String trackInfoDiscTrack(String disc, String track) {
    return 'Disc $disc, track $track';
  }

  @override
  String trackInfoTrackOnly(String track) {
    return 'Track $track';
  }

  @override
  String trackInfoDiscOnly(String disc) {
    return 'Disc $disc';
  }

  @override
  String get trackInfoDetailsUnavailable => 'Details not available';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get settingsAppearanceReduceMotion => 'Reduce motion';

  @override
  String get settingsAppearanceReduceMotionSubtitle =>
      'Pages fade in instead of moving';

  @override
  String get playerPlayed => 'Played';

  @override
  String get commonAll => 'All';

  @override
  String get playerAirPlay => 'Play elsewhere with AirPlay';

  @override
  String get playerVolume => 'Volume';

  @override
  String get searchShowMore => 'Show more';

  @override
  String get settingsServersInUse => 'In use';

  @override
  String get settingsServersYourSources => 'Your sources';

  @override
  String get settingsServersAddSource => 'Add a source';

  @override
  String get settingsServersNoneInUse => 'No music in use. Choose one here.';

  @override
  String get settingsServersNoServersYet =>
      'You haven\'t added any music yet. Add a source below: Plex, Jellyfin, a shared network folder or a folder on this device.';

  @override
  String get settingsServersUse => 'Use';

  @override
  String get settingsServersUseAndUpdate => 'Use and update';

  @override
  String get settingsServersRebuild => 'Rebuild from scratch';

  @override
  String get settingsServersRebuildConfirmTitle =>
      'Rebuild the library from scratch?';

  @override
  String settingsServersRebuildConfirmMessage(String name) {
    return 'Flumael will read every file of $name again, which can take a while. Playlists, favourites and play counts are kept.';
  }

  @override
  String get settingsServersIndexingFootnote =>
      '“Update” reads only new or changed files. “Rebuild” reads them all again.';

  @override
  String get settingsServersRecheck => 'Check again';

  @override
  String get listenFrom => 'Listen from';

  @override
  String get listenMeanwhile => 'Meanwhile, listen from';

  @override
  String get listenAway => 'Not answering';

  @override
  String listenDownloaded(String songs) {
    return '$songs, always here';
  }

  @override
  String listenSettingsOf(String name) {
    return 'Settings of $name';
  }

  @override
  String settingsServersAway(String name) {
    return '$name is not answering';
  }

  @override
  String get settingsServersAwayBody =>
      'It may be off, or have another address.';

  @override
  String get settingsServersAwayFolder => 'Its folder isn\'t there now.';

  @override
  String get settingsServersNewAddress => 'New address';

  @override
  String get settingsServersReadToday => 'Read today';

  @override
  String get settingsServersReadYesterday => 'Read yesterday';

  @override
  String settingsServersReadAt(String time) {
    return 'At $time';
  }

  @override
  String get settingsServersReachable => 'Answering';

  @override
  String get settingsServersUnreachable => 'Not answering';

  @override
  String get settingsServersChecking => 'Checking…';

  @override
  String settingsServersLibraryNamed(String name) {
    return 'Library “$name”';
  }

  @override
  String settingsServersIndexedToday(String time) {
    return 'Read today at $time';
  }

  @override
  String settingsServersIndexedYesterday(String time) {
    return 'Read yesterday at $time';
  }

  @override
  String settingsServersIndexedOn(String date) {
    return 'Read on $date';
  }

  @override
  String get settingsServersReadInPart => 'Not all read yet';

  @override
  String get settingsServersScanning => 'Looking for files…';

  @override
  String get settingsServersUpdating => 'Updating';

  @override
  String settingsServersSongsRead(String read, String total) {
    return '$read of $total songs';
  }

  @override
  String settingsServersFilesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count found',
      one: '1 found',
    );
    return '$_temp0';
  }

  @override
  String get settingsAddPlexHint => 'You have a Plex account';

  @override
  String get settingsAddJellyfinHint => 'You have a Jellyfin server';

  @override
  String get settingsAddSambaHint => 'On a NAS or another computer';

  @override
  String get settingsAddLocalTitle => 'Folder';

  @override
  String get settingsAddLocalHint => 'In a folder you choose';

  @override
  String get settingsServerLibraryRow => 'Music library';

  @override
  String get settingsServerLibraryAuto => 'First music library';

  @override
  String settingsServersChooseLibraryMessage(String name) {
    return 'Choose which library of $name to listen to.';
  }

  @override
  String settingsServersNotMusicLibrary(String type) {
    return '$type, not music';
  }

  @override
  String get settingsServerIndexingSection => 'Indexing';

  @override
  String get settingsServerAccessSection => 'Access';

  @override
  String get settingsServerNameField => 'Name in Flumael';

  @override
  String get settingsServerAddressField => 'Server address';

  @override
  String get settingsServerAddresses => 'Addresses';

  @override
  String get settingsServerAddAddress => 'Add an address';

  @override
  String get settingsServerAddAddressBody =>
      'To reach the same server from outside your home. The first address that answers is used.';

  @override
  String settingsServerAddressOther(String name) {
    return '“$name” doesn\'t answer at this address. Check it and try again.';
  }

  @override
  String settingsServerAddressNotCompared(String name) {
    return '“$name” isn\'t responding at the address it has, so the new one can\'t be checked. Try again when it responds.';
  }

  @override
  String get signedOutTitle => 'Your session has ended';

  @override
  String get signedOutAction => 'Go to servers';

  @override
  String get settingsServerShareField => 'Shared folder';

  @override
  String get settingsServerSaved => 'Saved';

  @override
  String get settingsServerRemoveTitle => 'Remove this server';

  @override
  String settingsServerRemoveConfirmTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String get settingsServerRemoveConfirmMessage =>
      'Flumael will no longer use this source. To get it back, you\'ll need to add it again.';

  @override
  String get settingsServerRemoveDownloads => 'Downloaded songs';

  @override
  String get settingsServerRemoveCovers => 'Cached covers';

  @override
  String get settingsServerRemoveHistory => 'Listening history and mixes';

  @override
  String get settingsServerRemoveDeleted => 'deleted';

  @override
  String get settingsServerRemoveIndexed => 'Indexed library';

  @override
  String get settingsServerRemoveFootnote =>
      'Files on the server itself are not touched.';

  @override
  String settingsServerRemoveNote(String downloads, String covers) {
    return '$downloads of downloads and $covers of covers will be deleted, along with the listening history';
  }

  @override
  String settingsServerRemoveNoteIndexed(String downloads, String covers) {
    return '$downloads of downloads and $covers of covers will be deleted, along with the indexed library, the playlists and the listening history';
  }

  @override
  String get settingsAddContinue => 'Continue';

  @override
  String get settingsAddLibraryFootnote =>
      'You can change it later from the server\'s page';

  @override
  String get settingsAddShareHint =>
      'Open a share, then the folder that holds your music';

  @override
  String settingsAddSharePath(String path) {
    return 'Flumael will read music from $path';
  }

  @override
  String get settingsAddUseThisFolder => 'Use this folder';

  @override
  String get settingsAddLocalPathField => 'Music folder';

  @override
  String get settingsAddChoose => 'Choose';

  @override
  String get settingsPlaybackQualitySection => 'Quality';

  @override
  String get settingsPlaybackWifiTitle => 'On Wi-Fi or cable';

  @override
  String get settingsPlaybackMobileTitle => 'On mobile data';

  @override
  String get qualityMax => 'Max';

  @override
  String settingsPlaybackTranscodingNote(String name) {
    return '$name plays files as they are. These options apply to Plex and Jellyfin.';
  }

  @override
  String get settingsPlaybackTranscodingNoServer =>
      'No server in use. These options apply to Plex and Jellyfin.';

  @override
  String get settingsPlaybackContainerPlexOnly =>
      'The format Plex uses to stream converted songs';

  @override
  String get settingsPlaybackSoundSection => 'Sound';

  @override
  String get settingsEffectsCardTitle => 'Equaliser and effects';

  @override
  String settingsEffectsCardSummary(String situation, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count effects on',
      one: '1 effect on',
      zero: 'no effects on',
    );
    return '$situation, $_temp0';
  }

  @override
  String get settingsOutputTitle => 'Output';

  @override
  String get settingsOutputCardSummary => 'Device and sample rate';

  @override
  String get settingsEqStateOff => 'Off';

  @override
  String get settingsEqNewPreset => 'New';

  @override
  String get settingsEqManagePresets => 'Manage';

  @override
  String settingsEqReset(String preset) {
    return 'Reset $preset';
  }

  @override
  String get settingsEqPresetExists => 'A preset with this name already exists';

  @override
  String get settingsEqPresetEmpty => 'Give it a name';

  @override
  String get settingsEqManageHint =>
      'Drag to reorder. Your own presets can be renamed and deleted.';

  @override
  String get eqPresetFlat => 'Flat';

  @override
  String get eqPresetRock => 'Rock';

  @override
  String get eqPresetPop => 'Pop';

  @override
  String get eqPresetJazz => 'Jazz';

  @override
  String get eqPresetClassical => 'Classical';

  @override
  String get eqPresetDance => 'Dance';

  @override
  String get settingsSpeedPitchTitle => 'Speed and pitch';

  @override
  String get settingsPedalReset => 'Reset';

  @override
  String get replayGainTrack => 'Song';

  @override
  String get replayGainAlbum => 'Album';

  @override
  String get replayGainAuto => 'Auto';

  @override
  String get settingsOutputDesktopOnly =>
      'On phones and tablets, the system chooses the output';

  @override
  String get settingsOutputSignalSection => 'Signal';

  @override
  String get settingsOutputRateAuto => 'Auto uses the song\'s own rate';

  @override
  String get settingsStorageSongsSection => 'Downloaded songs';

  @override
  String get settingsStorageCoversSection => 'Covers';

  @override
  String get settingsStorageDeleteDownloads => 'Remove all downloads';

  @override
  String get settingsStorageOpenFolder => 'Open folder';

  @override
  String settingsStorageShrinkTitle(String limit) {
    return 'Keep $limit at most?';
  }

  @override
  String get settingsStorageShrinkMessage =>
      'Songs the app saved by itself are deleted now, starting from those not played for longest. What you downloaded stays.';

  @override
  String get settingsStorageShrinkAmount => 'To delete';

  @override
  String settingsStorageShrinkAbout(String size) {
    return 'about $size';
  }

  @override
  String get settingsStorageDeleteDownloadsMessage =>
      'You\'ll only be able to stream these songs. You can download them again whenever you like.';

  @override
  String get settingsStorageClearCoversMessage =>
      'Covers are downloaded again when they are needed.';

  @override
  String get settingsHomeSectionsTitle => 'Home sections';

  @override
  String settingsHomeDragHandle(String section) {
    return 'Drag $section';
  }

  @override
  String get playerLyricsLoading => 'Loading lyrics…';

  @override
  String get playerLyricsFailed => 'Couldn\'t load the lyrics.';

  @override
  String get queueRemove => 'Remove from queue';

  @override
  String queueRemoved(String title) {
    return '“$title” removed from the queue';
  }

  @override
  String queueCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs removed from the queue',
      one: 'One song removed from the queue',
    );
    return '$_temp0';
  }

  @override
  String get queueClearUpcoming => 'Clear upcoming';

  @override
  String get queueClearUpcomingTitle => 'Clear upcoming songs?';

  @override
  String queueClearUpcomingMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count songs will be removed from the queue. The one playing stays.',
      one: 'One song will be removed from the queue. The one playing stays.',
    );
    return '$_temp0';
  }

  @override
  String get queueSaveAsPlaylist => 'Save as playlist';

  @override
  String queueSavedAsPlaylist(String name) {
    return 'Saved as “$name”';
  }

  @override
  String trackInfoSampleBits(int bits) {
    return '$bits-bit';
  }

  @override
  String trackInfoSampleFloat(int bits) {
    return '$bits-bit float';
  }

  @override
  String get settingsTabHome => 'Home page';

  @override
  String settingsEqBand(String band) {
    return '$band Hz band';
  }

  @override
  String settingsStorageDownloadsPageTitle(String server) {
    return 'Downloads, $server';
  }

  @override
  String get libraryLoadFailedMessage =>
      'The server didn\'t respond as expected. Try again in a moment.';

  @override
  String get libraryFilterDownloaded => 'Downloaded';

  @override
  String get libraryFilterUnplayed => 'Unplayed';

  @override
  String get libraryFilters => 'Filters';

  @override
  String get libraryPopularTracks => 'Popular songs';

  @override
  String get detailArtistsSection => 'Artists';

  @override
  String detailDurationMinutes(int minutes) {
    return '$minutes min';
  }

  @override
  String detailDurationHours(int hours, int minutes) {
    return '$hours h $minutes min';
  }

  @override
  String detailArtistsAndOthers(String names, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count others',
      one: '1 other',
    );
    return '$names and $_temp0';
  }

  @override
  String get forYouBackHome => 'Back to Home';

  @override
  String get forYouMixUnavailableMessage =>
      'Mixes are rebuilt every day from what you listen to. This one has been replaced.';

  @override
  String forYouPlaylistSaved(String name) {
    return 'Playlist “$name” created';
  }

  @override
  String get libraryAddTracks => 'Add songs';

  @override
  String get libraryAddTracksHint => 'Search songs';

  @override
  String get libraryAddTracksEmpty => 'Type to find songs to add.';

  @override
  String libraryAddTracksNone(String query) {
    return 'No songs found for “$query”';
  }

  @override
  String libraryAddTrackFailed(String title) {
    return '“$title” was not added';
  }

  @override
  String libraryTrackAdded(String name) {
    return 'Added to “$name”';
  }

  @override
  String get downloadsStopAll => 'Stop all';

  @override
  String downloadsStopBatch(String name) {
    return 'Stop $name';
  }

  @override
  String downloadsBatchProgress(int number, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total songs',
      one: '1 song',
    );
    return 'Downloading $number of $_temp0';
  }

  @override
  String downloadsBatchUnnamed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$_temp0';
  }

  @override
  String get downloadsBrowseLibrary => 'Browse the Library';

  @override
  String get downloadsNoSongs => 'No downloaded songs';

  @override
  String get downloadsNoSongsMessage =>
      'Songs you download will appear here, including those downloaded automatically as you listen.';

  @override
  String get downloadsNoPlaylists => 'No downloaded playlists';

  @override
  String get downloadsNoPlaylistsMessage =>
      'Playlists and For You mixes you download will appear here.';

  @override
  String get playlistMoveFailed => 'The song wasn\'t moved';

  @override
  String playlistRemoved(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs removed from the playlist',
      one: '“$title” removed from the playlist',
    );
    return '$_temp0';
  }

  @override
  String playlistRestoreFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The songs weren\'t put back',
      one: 'The song wasn\'t put back',
    );
    return '$_temp0';
  }

  @override
  String get songOrderOwn => 'Playlist order';

  @override
  String get songOrderLastAdded => 'Last added';

  @override
  String get songOrderAddedLast => 'Added last';

  @override
  String get songOrderTitle => 'Title';

  @override
  String playlistFind(String name) {
    return 'Search in “$name”';
  }

  @override
  String get commonOk => 'OK';

  @override
  String get roomTab => 'Together';

  @override
  String get roomListenTogether => 'Listen together';

  @override
  String get roomOpen => 'Open the room';

  @override
  String get roomTabAddress => 'Address';

  @override
  String get roomOnYourNetwork => 'On your network';

  @override
  String get roomSearching => 'Searching…';

  @override
  String get roomNoneNearby => 'No rooms on this network.';

  @override
  String get roomDiscoveryUnavailable =>
      'This device can\'t search the network.';

  @override
  String get roomJoin => 'Join';

  @override
  String roomPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get roomCodeOnly => 'Code only';

  @override
  String get roomVisibleOnNetwork => 'Visible on the network';

  @override
  String roomCodeFor(String room) {
    return 'Code for $room';
  }

  @override
  String get roomCodeHelp =>
      'It has six characters. The host can find it on the Together page.';

  @override
  String get roomCodeInvalid => 'Enter a six-character code.';

  @override
  String get roomCodeNoRooms => 'No room with this code on this network.';

  @override
  String get roomCreate => 'Create';

  @override
  String get roomCreateHint => 'Guests hear what you play';

  @override
  String get roomCreateFailed => 'Couldn\'t open the room on this device.';

  @override
  String roomDefaultName(String name) {
    return '$name\'s room';
  }

  @override
  String get roomRefusedCode => 'Wrong code.';

  @override
  String get roomRefusedTooMany => 'Too many attempts. Try again in a minute.';

  @override
  String get roomRefusedVersion => 'That room runs another version of Flumael.';

  @override
  String get roomRefusedDeclined => 'The host said no.';

  @override
  String get roomUnreachable => 'No room found at that address.';

  @override
  String get roomConnecting => 'Connecting…';

  @override
  String get roomConnectingBody => 'Contacting the host.';

  @override
  String get roomWaitingTitle => 'Waiting for the host';

  @override
  String get roomWaitingBody =>
      'The host sees your request. They may ask you which symbols you see.';

  @override
  String get roomYourFingerprint => 'Your symbols';

  @override
  String get roomYourFingerprintHelp =>
      'The host sees the same symbols next to your name.';

  @override
  String get roomYourRoom => 'Your room';

  @override
  String get roomRename => 'Rename';

  @override
  String get roomNameLabel => 'Room name';

  @override
  String get roomNameRequired => 'Give the room a name.';

  @override
  String get roomEnd => 'End room';

  @override
  String get roomEndConfirmTitle => 'End the room?';

  @override
  String roomEndConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'The $count people listening go back to their own music.',
      one: 'The person listening goes back to their own music.',
      zero: 'Nobody else is in the room.',
    );
    return '$_temp0';
  }

  @override
  String get roomCopyCode => 'Copy code';

  @override
  String roomCodeSemantics(String code) {
    return 'Code $code';
  }

  @override
  String roomPort(int port) {
    return 'port $port';
  }

  @override
  String get roomAskBeforeJoin => 'Ask before letting anyone in';

  @override
  String get roomAskBeforeJoinHelp =>
      'You see their name and symbols, then decide';

  @override
  String get roomRememberedComeIn => 'Remembered devices join without asking';

  @override
  String get roomRememberedComeInHelp => 'They keep the permissions they had';

  @override
  String get roomJoinPermissions => 'Permissions for new guests';

  @override
  String get roomPresetListen => 'Listen only';

  @override
  String get roomPresetAdd => 'Add songs';

  @override
  String get roomPresetAll => 'Everything';

  @override
  String get roomPresetCustom => 'Custom permissions';

  @override
  String roomWantsToJoin(String name) {
    return '$name wants to join';
  }

  @override
  String get roomDecline => 'Decline';

  @override
  String get roomLetIn => 'Let in';

  @override
  String get roomRequestDetails => 'Details';

  @override
  String get roomFingerprint => 'Device symbols';

  @override
  String roomFingerprintHelp(String name) {
    return '$name sees the same symbols on their screen. If they don\'t match, the request isn\'t from their device.';
  }

  @override
  String get roomBesidesListening => 'Permissions';

  @override
  String roomRememberName(String name) {
    return 'Remember $name';
  }

  @override
  String get roomRememberHelp =>
      'Next time they join without asking, with these permissions';

  @override
  String get roomPeopleTitle => 'People';

  @override
  String roomYou(String name) {
    return '$name (you)';
  }

  @override
  String get roomHostSource => 'Shares the music';

  @override
  String get roomHostBadge => 'Host';

  @override
  String get roomRememberDevice => 'Join without asking';

  @override
  String get roomRememberDeviceHelp => 'From next time, with these permissions';

  @override
  String get roomForgetDevice => 'Forget';

  @override
  String get roomRemove => 'Remove from the room';

  @override
  String get roomReconnecting => 'Connection lost, reconnecting…';

  @override
  String get roomLatency => 'Audio delay';

  @override
  String roomLatencyValue(String value) {
    return '$value ms';
  }

  @override
  String get roomLatencyHelp =>
      'Plays this device\'s sound earlier or later than the others';

  @override
  String get roomAddTracks => 'Add songs';

  @override
  String get roomCountListens => 'Count in my listening history';

  @override
  String get roomCountListensHelp =>
      'For You will take these songs into account too';

  @override
  String get roomLeave => 'Leave the room';

  @override
  String get roomLeaveHelp => 'Your queue comes back as it was';

  @override
  String roomLibraryOf(String host) {
    return '$host\'s library';
  }

  @override
  String roomSearchHostLibrary(String host) {
    return 'Search $host\'s library';
  }

  @override
  String get roomSearchFailed => 'The host isn\'t responding. Try again.';

  @override
  String get roomSearchNothing => 'Nothing found.';

  @override
  String get roomAdded => 'Added';

  @override
  String roomAddSong(String title) {
    return 'Add $title';
  }

  @override
  String roomAddAlbum(String title) {
    return 'Add the album $title';
  }

  @override
  String roomAddedBy(String name) {
    return 'added by $name';
  }

  @override
  String get roomSettingsTitle => 'Room settings';

  @override
  String get roomDisplayName => 'Your name';

  @override
  String get roomIdentityTemporary =>
      'Flumael can\'t access the keychain, so this device\'s identity lasts only until you close the app. After that, devices that remember it won\'t recognise it.';

  @override
  String get roomRememberedDevices => 'Remembered devices';

  @override
  String get roomNoticeEndedTitle => 'The room has ended';

  @override
  String roomNoticeEnded(String room) {
    return '$room has ended. Your queue is back as it was.';
  }

  @override
  String get roomNoticeRemovedTitle => 'You\'re no longer in the room';

  @override
  String roomNoticeRemoved(String room) {
    return 'The host removed you from $room.';
  }

  @override
  String get roomNoticeDroppedTitle => 'Connection lost';

  @override
  String get roomRejoin => 'Rejoin';

  @override
  String roomNoticeDropped(String room) {
    return 'Couldn\'t reconnect to $room. Your queue is back as it was.';
  }

  @override
  String get roomNoticeSilentTitle => 'No sound from the room';

  @override
  String roomNoticeTrackRefused(String host) {
    return 'This song can\'t be opened from $host\'s device. Ask $host to play another one.';
  }

  @override
  String roomNoticeTrackLate(String host) {
    return 'This song is taking too long to arrive from $host\'s device. Check that both devices have a good Wi-Fi signal.';
  }

  @override
  String roomNoticeLeftToPlay(String room) {
    return 'You left $room';
  }

  @override
  String get roomNoticeOwnTracksTitle => 'Not available in a room';

  @override
  String roomNoticeOwnTracks(String host) {
    return 'In a room you can only add songs from $host\'s library, because the music plays from there.';
  }

  @override
  String get roomShapeTriangle => 'triangle';

  @override
  String get roomShapeCircle => 'circle';

  @override
  String get roomShapeWave => 'wave';

  @override
  String get roomShapeStar => 'star';

  @override
  String get roomShapeSquare => 'square';

  @override
  String get roomShapeDiamond => 'diamond';

  @override
  String get roomShapePlus => 'cross';

  @override
  String get roomShapeMoon => 'moon';

  @override
  String get roomColorYellow => 'yellow';

  @override
  String get roomColorGreen => 'green';

  @override
  String get roomColorPurple => 'purple';

  @override
  String get roomColorPink => 'pink';

  @override
  String get roomColorBlue => 'blue';

  @override
  String get navDownloads => 'Downloads';

  @override
  String get navFriends => 'Friends';

  @override
  String get friendsPrivateSession => 'Private session';

  @override
  String get friendsPrivateSessionHelp =>
      'While it is on, nobody sees what you play, not even later';

  @override
  String get friendsAdd => 'Add friend';

  @override
  String get friendsOffTitle => 'Friends is off';

  @override
  String get friendsNowGroup => 'Now';

  @override
  String friendsRoomOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Room open, $count people',
      one: 'Room open, 1 person',
    );
    return '$_temp0';
  }

  @override
  String friendsListenWithName(String name) {
    return 'Listen with $name';
  }

  @override
  String get friendsEnterRoom => 'Join';

  @override
  String get friendsOnline => 'Online';

  @override
  String get friendsOnlineIdle => 'Online, not playing';

  @override
  String get friendsNothingShared => 'Nothing shared yet';

  @override
  String friendsSeen(String when) {
    return 'Last seen $when';
  }

  @override
  String get friendsHiddenFrom => 'Can\'t see your activity';

  @override
  String get friendsMayJoin => 'Can join without asking';

  @override
  String get friendsJoinWithoutAskingOn => 'Let them join without asking';

  @override
  String get friendsJoinWithoutAskingOff => 'Ask before they join';

  @override
  String get friendsHideActivity => 'Hide my activity';

  @override
  String get friendsShowActivity => 'Show my activity';

  @override
  String get friendsRemove => 'Remove friend';

  @override
  String friendsRemoveConfirmTitle(String name) {
    return 'Remove $name?';
  }

  @override
  String friendsRemoveConfirmBody(String name) {
    return 'You and $name will no longer see what the other plays. The history they shared with you is deleted from this device.';
  }

  @override
  String friendsFingerprintHelp(String name) {
    return 'Accept only if $name sees the same symbols on their device.';
  }

  @override
  String get friendsAccept => 'Accept';

  @override
  String get friendsWaitingAnswer => 'Waiting for an answer';

  @override
  String get friendsNow => 'Now';

  @override
  String friendsMinutesAgo(int count) {
    return '$count min ago';
  }

  @override
  String friendsHoursAgo(int count) {
    return '$count h ago';
  }

  @override
  String get friendsYesterday => 'Yesterday';

  @override
  String friendsDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days ago',
      one: '1 day ago',
    );
    return '$_temp0';
  }

  @override
  String friendsAskingTitle(String name) {
    return 'Waiting for $name';
  }

  @override
  String friendsAskingBody(String name) {
    return '$name needs to open a room. You\'ll join as soon as they accept.';
  }

  @override
  String get friendsJoinFailedTitle => 'Couldn\'t listen together';

  @override
  String friendsJoinDeclined(String name) {
    return '$name said no, or didn\'t answer.';
  }

  @override
  String friendsJoinUnreachable(String name) {
    return '$name can\'t be reached right now.';
  }

  @override
  String get friendsJoinFailed => 'Couldn\'t connect. Try again.';

  @override
  String friendsJoinAskTitle(String name) {
    return '$name wants to listen with you';
  }

  @override
  String friendsJoinAskBody(String name) {
    return 'If you open a room, $name joins and hears what you play.';
  }

  @override
  String friendsJoinAskBodyHosting(String name) {
    return 'If you accept, $name joins your room.';
  }

  @override
  String get friendsJoinAskOpen => 'Open room';

  @override
  String get friendsJoinAskLetIn => 'Let in';

  @override
  String get friendsAddTitle => 'Add a friend';

  @override
  String get friendsAddNobodyNearby => 'No one found on this network yet';

  @override
  String get friendsAddAsk => 'Add';

  @override
  String get friendsNearYou => 'Near you';

  @override
  String get friendsLinkOrAddress => 'Link or address';

  @override
  String get friendsCopyMyLink => 'Copy your link';

  @override
  String get friendsShare => 'Share';

  @override
  String get friendsShareMyLink => 'Share your link';

  @override
  String get friendsQr => 'QR code of your link';

  @override
  String get friendsAlreadyFriend => 'Friend';

  @override
  String get friendsAddNoLink => 'No network address yet';

  @override
  String get friendsAddInvalid => 'Enter a friend\'s address or link.';

  @override
  String get friendsAddNoAnswer => 'No answer from that address.';

  @override
  String get friendsSentTitle => 'Request sent';

  @override
  String friendsSentBody(String name) {
    return '$name sees your request in Friends.';
  }

  @override
  String friendsSentFingerprintHelp(String name) {
    return '$name should see these same symbols next to your request. If they\'re different, tell them not to accept it.';
  }

  @override
  String friendsAlreadyTitle(String name) {
    return 'Already friends with $name';
  }

  @override
  String friendsAlreadyBody(String name) {
    return '$name is already in your friends.';
  }

  @override
  String get friendsOffBody =>
      'If you turn it on, people on your network can see your name and device, and your friends can see what you play.';

  @override
  String get friendsTurnOn => 'Turn on';

  @override
  String get friendsEnabled => 'Friends';

  @override
  String get friendsEnabledHelp =>
      'They see what you play and have played, and can listen with you';

  @override
  String get friendsDiscoverable => 'Be found on this network';

  @override
  String friendsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count days',
      one: '1 day',
    );
    return '$_temp0';
  }

  @override
  String get friendsNotAFriend => 'This person is no longer among your friends';

  @override
  String get friendsWeekArtists => 'Artists of the week';

  @override
  String get friendsRecentListens => 'Recently played';

  @override
  String get friendsLastPlaying => 'Last played';

  @override
  String friendsOffline(String name) {
    return '$name is offline.';
  }

  @override
  String friendsAlbumNow(String name) {
    return '$name is listening now';
  }

  @override
  String friendsAlbumNowMany(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count others',
      one: '1 other',
    );
    return '$name and $_temp0 are listening now';
  }

  @override
  String friendsAlbumPast(String name, String when) {
    return '$name played it $when';
  }

  @override
  String friendsAlbumPastMany(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count others',
      one: '1 other',
    );
    return '$name and $_temp0 played it lately';
  }

  @override
  String friendsAlsoListened(String name, String when) {
    return 'Also $name, $when';
  }

  @override
  String friendsAlsoListenedMany(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count others',
      one: '1 other',
    );
    return 'Also $name and $_temp0';
  }

  @override
  String friendsArtistPast(String name, String when) {
    return '$name listened $when';
  }

  @override
  String friendsArtistPastMany(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count others',
      one: '1 other',
    );
    return '$name and $_temp0 listened lately';
  }

  @override
  String friendsTrackMark(String name, String when) {
    return '$name, $when';
  }

  @override
  String menuOrderViewTooltipCurrent(String current) {
    return 'Sort and view options: $current';
  }

  @override
  String get trackDownloaded => 'Downloaded';

  @override
  String get trackDownloading => 'Downloading…';

  @override
  String trackDownloadingPercent(int percent) {
    return 'Downloading, $percent%';
  }

  @override
  String get friendsWithYou => 'With you';

  @override
  String friendsInRoomOf(String name) {
    return 'In a room hosted by $name';
  }

  @override
  String friendsJoinInRoom(String name) {
    return '$name is listening in a room. To join, ask the host.';
  }

  @override
  String get roomSwitchLibrary => 'Change library';

  @override
  String get roomLibraryMine => 'My library';

  @override
  String get roomLibraryHostHint => 'Songs you choose are added to the room';

  @override
  String get roomLibraryMineHint => 'If you play from it, you leave the room';

  @override
  String roomSearchFrom(String host) {
    return 'Search $host\'s music';
  }

  @override
  String roomBrowsingLibraryOf(String host) {
    return 'You\'re browsing $host\'s library';
  }

  @override
  String homeMostPlayedBy(String host) {
    return '$host\'s most played';
  }

  @override
  String get roomAddToRoom => 'Add to the room';

  @override
  String get roomPlayNext => 'Play next';

  @override
  String get roomPlayNow => 'Play now';

  @override
  String get roomAddToRoomQueue => 'Add to the room\'s queue';

  @override
  String get roomLeaveToPlayTitle => 'Leave the room?';

  @override
  String roomLeaveToPlayBody(String host, String title, String room) {
    return '$host can\'t play your songs. To listen to “$title”, you need to leave $room. Your previous queue comes back as it was.';
  }

  @override
  String roomLeaveToPlayBodyAny(String host, String room) {
    return '$host can\'t play your songs. To listen to them, you need to leave $room. Your previous queue comes back as it was.';
  }

  @override
  String get roomStay => 'Stay';

  @override
  String get roomLeaveAndPlay => 'Leave and play';

  @override
  String roomNotAllowedTitle(String host) {
    return 'Ask $host';
  }

  @override
  String roomNotAllowedAdd(String host) {
    return '$host hasn\'t let you add songs to the room.';
  }

  @override
  String roomNotAllowedControl(String host) {
    return '$host hasn\'t let you control playback in the room.';
  }

  @override
  String get roomShareLibrary => 'Guests can browse your library';

  @override
  String get roomShareLibraryHelp =>
      'They can add songs from it to the room, but can\'t change it';

  @override
  String get roomSharePlaylists => 'Show your playlists';

  @override
  String roomAddedToRoom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs added to the room',
      one: 'Added to the room',
    );
    return '$_temp0';
  }

  @override
  String roomAddedNext(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs play next in the room',
      one: 'Plays next in the room',
    );
    return '$_temp0';
  }

  @override
  String discordRoomCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return 'in a room, $_temp0';
  }

  @override
  String discordRoomWithOne(String a) {
    return 'with $a';
  }

  @override
  String discordRoomWithTwo(String a, String b) {
    return 'with $a and $b';
  }

  @override
  String discordRoomWithMany(String a, String b, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count others',
      one: 'one other',
    );
    return 'with $a, $b and $_temp0';
  }

  @override
  String get settingsAppearanceDiscordRoomNamesTitle =>
      'Show the names of who is in the room';

  @override
  String get discordAccountTitle => 'Discord account';

  @override
  String get discordAccountOptional =>
      'Connect it to show what you play even when Discord is closed';

  @override
  String get discordAccountNeeded =>
      'On this device, you need to connect it to show what you play';

  @override
  String get discordAccountLinking => 'Waiting for you to confirm on Discord';

  @override
  String get discordAccountLinked => 'Connected to this device';

  @override
  String get discordAccountLink => 'Connect';

  @override
  String get discordAccountUnlink => 'Disconnect';

  @override
  String get discordAccountFailed => 'The Discord account didn\'t change';

  @override
  String get discordAccountFailedWhy => 'Try again in a moment.';

  @override
  String get discordBadgeRoom => 'In a listening room';

  @override
  String get discordBadgeLocal => 'Local folder';

  @override
  String get discordRepoButton => 'Flumael on GitHub';

  @override
  String get wheelNotChosen => 'Not chosen';

  @override
  String get discordAboutTitle => 'Turn on Discord?';

  @override
  String get discordAboutBody => 'Your profile will show what you are playing.';

  @override
  String get discordAboutGets => 'What Discord receives';

  @override
  String get discordAboutGetsBody =>
      'The song, artist and album, the kind of library, and statistics about how its software is used.';

  @override
  String get discordAboutBirth => 'First, your date of birth';

  @override
  String get discordAboutTurnOn => 'Turn on';

  @override
  String get discordBirthTitle => 'When were you born?';

  @override
  String get discordBirthBody => 'It is checked on this device and not kept.';

  @override
  String get discordBirthMonth => 'Month';

  @override
  String get discordBirthYear => 'Year';

  @override
  String get discordTooYoungTitle => 'Discord cannot be turned on';

  @override
  String get discordTooYoungBody =>
      'In Flumael, Discord is only for people aged 16 or over. Everything else works.';

  @override
  String get settingsTabNotifications => 'Notifications';

  @override
  String get notifyMainTitle => 'System notifications';

  @override
  String get notifyMainDesc => 'When Flumael is in the background';

  @override
  String get notifyPermissionTitle => 'System permission';

  @override
  String get notifyPermissionDenied => 'Not granted';

  @override
  String get notifyPermissionUnknown => 'Not asked yet';

  @override
  String get notifyTest => 'Test';

  @override
  String get notifyTestBody => 'Notifications work.';

  @override
  String get notifyGroupFriends => 'Friends';

  @override
  String get notifyGroupHostRoom => 'Your room';

  @override
  String get notifyGroupGuest => 'When you are a guest';

  @override
  String get notifyGroupFriendsDesc =>
      'Friend requests, and who wants to listen with you';

  @override
  String get notifyGroupHostRoomDesc => 'Someone asks to join';

  @override
  String get notifyGroupGuestDesc =>
      'The host\'s answer, and when the room ends or the connection is lost';

  @override
  String get notifyAskTitle => 'Flumael\'s notifications';

  @override
  String get notifyAskLater => 'Not now';

  @override
  String get notifyKindGeneral => 'General';

  @override
  String notifyFriendRequestTitle(String name) {
    return '$name wants to be your friend';
  }

  @override
  String notifyGuestInTitle(String room) {
    return 'You are in $room';
  }

  @override
  String get notifyGuestInBody => 'You\'re listening together';

  @override
  String notifyGuestRefusedTitle(String room) {
    return 'Couldn\'t rejoin $room';
  }

  @override
  String profileDeviceLine(String device) {
    return '$device, this device';
  }

  @override
  String get profilePictureChoose => 'Choose picture';

  @override
  String get profilePictureChange => 'Change picture';

  @override
  String get profilePictureRemove => 'Remove picture';

  @override
  String get profilePictureNotAnImage =>
      'Flumael can\'t open this picture. Choose another.';

  @override
  String get profilePictureTooLarge =>
      'This picture is too large. Choose one under 25 MB.';

  @override
  String get profilePictureUnchanged => 'The picture didn\'t change';

  @override
  String roomRemoveConfirmTitle(String name) {
    return 'Remove $name from the room?';
  }

  @override
  String roomRemoveConfirmBody(String name) {
    return '$name stops listening. To come back, they have to ask again.';
  }

  @override
  String get roomHostLibrary => 'The host\'s library';

  @override
  String get roomSearchHostLibraryGeneric => 'Search the host\'s library';

  @override
  String get settingsInfoLicensesLoadFailed => 'Couldn\'t load the licences.';

  @override
  String get searchRecent => 'Recent searches';

  @override
  String searchRecentRemove(String query) {
    return 'Remove “$query” from recent searches';
  }

  @override
  String get searchForgetFound => 'Remove from recent searches';

  @override
  String get kindPlaylist => 'Playlist';

  @override
  String get kindSong => 'Song';

  @override
  String get searchSuggestions => 'Suggestions';

  @override
  String get homeShortcuts => 'Pick up where you left off';

  @override
  String get homeFriendsListening => 'Friends listening';

  @override
  String friendsRoomCount(String room, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$room, $_temp0';
  }

  @override
  String get friendsInRoomShort => 'in a room';

  @override
  String friendsInRoomWith(String name) {
    return 'In a room with $name';
  }

  @override
  String get friendsListeningGroup => 'Listening';

  @override
  String get friendsOthersGroup => 'Others';

  @override
  String get friendsAsksYou => 'Wants to be friends';

  @override
  String get playerPauseHere => 'Pause here';

  @override
  String get playerResumeHere => 'Resume here';

  @override
  String get playerRoomPaused => 'The room is paused';

  @override
  String get settingsServersConnectFailed =>
      'Couldn\'t connect. Check that the server is on, then its address and your password.';

  @override
  String settingsServersUseFailed(String name) {
    return 'Couldn\'t use $name';
  }

  @override
  String get settingsServersIndexFailed => 'The library wasn\'t updated';

  @override
  String get settingsServersLibrariesFailed => 'Couldn\'t load the libraries';

  @override
  String get settingsServersAddressKept => 'The address wasn\'t removed';

  @override
  String get settingsServersUnsaved => 'The changes weren\'t saved';

  @override
  String get settingsServersFolderFailed =>
      'Couldn\'t open this folder. Check that it still exists.';

  @override
  String get settingsServersChooseAgain => 'Folder to choose again';

  @override
  String settingsServersOtherFolder(String name, String path) {
    return '$name is in $path. To use another folder, change it on its page.';
  }

  @override
  String get settingsAppearanceInterfaceSection => 'Interface';

  @override
  String get playerNoTrack => 'No song';

  @override
  String get playerNothingNext => 'Nothing else';

  @override
  String get friendsOffLine => 'Friends are off.';

  @override
  String get libraryCreatePlaylistFailed =>
      'Couldn\'t create the playlist. Try again.';

  @override
  String get libraryRenamePlaylistFailed =>
      'Couldn\'t rename the playlist. Try again.';

  @override
  String trackCountOf(int here, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs',
      one: '1 song',
    );
    return '$here of $_temp0';
  }

  @override
  String get detailTracksFailed => 'Couldn\'t load the songs.';

  @override
  String get artistFailed => 'Couldn\'t load the artist';

  @override
  String get settingsServersSignInRequired =>
      'The session has expired. Type the password again in the server settings.';

  @override
  String get pinned => 'Pinned';

  @override
  String get pinItem => 'Pin';

  @override
  String get unpinItem => 'Unpin';

  @override
  String get pinnedEmpty =>
      'Drag an album or a playlist here, or pin it from its menu';

  @override
  String get pinnedGoneAlbum => 'This album is no longer in the library';

  @override
  String get pinnedGonePlaylist => 'This playlist is no longer in the library';

  @override
  String get pinnedGoneMessage => 'It is still among the pinned ones.';

  @override
  String get homeSourcesTitle => 'Where is your music?';

  @override
  String get homeSourcesFirst => 'You can add more later.';

  @override
  String get homeSourcesSaved => 'Use one of your sources, or add another.';

  @override
  String get settingsAddSambaTitle => 'Network folder';

  @override
  String get settingsAddDeviceTitle => 'On this device';

  @override
  String get settingsAddLibraryQuestion =>
      'Which library do you want to listen to?';

  @override
  String get settingsAddPlexAccount => 'Your Plex account';

  @override
  String get settingsServersUserRequired => 'Enter the username';

  @override
  String get settingsServersAddressInvalid =>
      'Enter an address such as 192.168.1.20';

  @override
  String get settingsServersNotJellyfin => 'No Jellyfin server at this address';

  @override
  String get settingsServersPlexTvUnreachable =>
      'Plex isn\'t responding. Check your internet connection.';

  @override
  String get roomSyncIn => 'in sync';

  @override
  String get roomSyncAligning => 'syncing…';

  @override
  String get roomSyncArriving => 'joining';

  @override
  String get roomHeldHere => 'paused on this device';

  @override
  String get inviteShowQr => 'Show the QR code';

  @override
  String get roomShareInvite => 'Share the invite';

  @override
  String get roomCopyLink => 'Copy link';

  @override
  String get roomQr => 'QR code of the invite';

  @override
  String get roomQrHint => 'Point the other phone\'s camera at it';

  @override
  String get roomCopyInviteLink => 'Copy invite link';

  @override
  String get roomMayAdd => 'Can add songs';

  @override
  String get roomMayQueue => 'Can change the queue';

  @override
  String get roomMayControl => 'Can control the player';

  @override
  String get roomGrantAddHelp =>
      'At the end of the queue or right after the current song';

  @override
  String get roomGrantQueueHelp => 'Move and remove songs';

  @override
  String get roomGrantControlHelp => 'Pause, skip and seek';

  @override
  String roomGuestListen(String host) {
    return 'You can only listen. The queue and the player are up to $host. Pausing stops only this device.';
  }

  @override
  String roomGuestAdd(String host) {
    return 'You can add songs. Skipping is up to $host. Pausing stops only this device.';
  }

  @override
  String roomGuestQueue(String host) {
    return 'You can move and remove songs. New songs and skipping are up to $host. Pausing stops only this device.';
  }

  @override
  String roomGuestAddQueue(String host) {
    return 'You can add songs and change the queue. Skipping is up to $host. Pausing stops only this device.';
  }

  @override
  String roomGuestControl(String host) {
    return 'You can pause and skip. The queue is up to $host.';
  }

  @override
  String roomGuestAddControl(String host) {
    return 'You can add songs, pause and skip. The order of the queue is up to $host.';
  }

  @override
  String roomGuestQueueControl(String host) {
    return 'You can change the queue, pause and skip. New songs are up to $host.';
  }

  @override
  String roomGuestAll(String host) {
    return 'You can add songs, change the queue, pause and skip. Shuffle and repeat are up to $host.';
  }

  @override
  String get roomThisDevice => 'This device';

  @override
  String get roomAsksCode => 'needs a code';

  @override
  String roomPlays(String track) {
    return 'playing $track';
  }

  @override
  String get roomCodeOrLink => 'Code or invite link';

  @override
  String get roomCodeOrLinkHelp =>
      'You can also enter an address, such as 192.168.1.20';

  @override
  String get roomCodeOrLinkInvalid =>
      'Type a six-character code or paste an invite link.';

  @override
  String get roomWordUnreachable =>
      'No room found with this name. If it\'s a code, check its six characters.';

  @override
  String get roomInvite => 'Invite';

  @override
  String get roomVisibilityThis => 'How people join';

  @override
  String artistAllTracks(int count) {
    return 'All $count';
  }

  @override
  String artistTracksTitle(String artist) {
    return 'Songs by $artist';
  }

  @override
  String get artistNewestFirst => 'Newest first';

  @override
  String downloadsWaiting(int count) {
    return '$count waiting';
  }

  @override
  String downloadsFromServer(String server) {
    return 'from $server';
  }

  @override
  String get downloadsStop => 'Stop';

  @override
  String get roomNotAnswering => 'That room isn\'t responding.';

  @override
  String get playerClose => 'Close player';

  @override
  String get sidebarCollapseLibrary => 'Hide sections';

  @override
  String get sidebarExpandLibrary => 'Show sections';

  @override
  String get sidebarCollapse => 'Collapse sidebar';

  @override
  String get sidebarExpand => 'Expand sidebar';

  @override
  String get playerShowCover => 'Back to the cover';

  @override
  String get playerFold => 'Collapse player';

  @override
  String get playerUnfold => 'Expand player';

  @override
  String sidebarProfile(String name) {
    return '$name, your profile';
  }

  @override
  String get sidebarServerAway => 'Server unreachable';

  @override
  String get navProfile => 'Profile';

  @override
  String get profileTabListening => 'Listening';

  @override
  String get sharingSymbolsHint => 'Check that a friend sees the same symbols';

  @override
  String get sharingSeenListening => 'Listening now';

  @override
  String get sharingSeenPaused => 'Paused';

  @override
  String get sharingSeenDiscord => 'Listening to Flumael';

  @override
  String get sharingSeenDiscordPaused => 'Shown only while it plays';

  @override
  String get sharingSeenPrivate => 'Hidden, the session is private';

  @override
  String get sharingSeenOff => 'Off, nobody sees you';

  @override
  String get sharingSeenNoAccount => 'Not shown until you connect an account';

  @override
  String get settingsSharingTitle => 'Sharing';

  @override
  String get profileNameEdit => 'Change name';

  @override
  String get profilePeriodYear => '12 months';

  @override
  String profileHours(int hours) {
    final intl.NumberFormat hoursNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hoursString hours',
      one: '1 hour',
    );
    return '$_temp0';
  }

  @override
  String profileMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes minutes',
      one: '1 minute',
    );
    return '$_temp0';
  }

  @override
  String profileHoursAndMinutes(String hours, String minutes) {
    return '$hours and $minutes';
  }

  @override
  String get profileNoListens => 'Nothing played';

  @override
  String profileInDays(int days) {
    return 'In the last $days days';
  }

  @override
  String get profileInYear => 'In the last 12 months';

  @override
  String profileMoreThanBefore(String duration, int days) {
    return '$duration more than in the $days days before';
  }

  @override
  String profileLessThanBefore(String duration, int days) {
    return '$duration less than in the $days days before';
  }

  @override
  String profileSameAsBefore(int days) {
    return 'As much as in the $days days before';
  }

  @override
  String trackPlays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString plays',
      one: '1 play',
    );
    return '$_temp0';
  }

  @override
  String profilePlaysWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'plays',
      one: 'play',
    );
    return '$_temp0';
  }

  @override
  String profileArtistsWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'artists',
      one: 'artist',
    );
    return '$_temp0';
  }

  @override
  String profileTracksWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'songs',
      one: 'song',
    );
    return '$_temp0';
  }

  @override
  String get profileByDay => 'Day by day';

  @override
  String get profileByMonth => 'Month by month';

  @override
  String profileMost(String when, String duration) {
    return 'Highest: $when, $duration';
  }

  @override
  String get recentListensTitle => 'Recent listens';

  @override
  String get recentListensToday => 'Today';

  @override
  String get recentListensYesterday => 'Yesterday';

  @override
  String get profileTopArtists => 'Most played artists';

  @override
  String get profileTopAlbums => 'Most played albums';

  @override
  String get profileTopTracks => 'Most played songs';

  @override
  String get profileTopGenres => 'Most played genres';

  @override
  String get profileEmptyTitle => 'Nothing played yet';

  @override
  String get profileEmptyBody =>
      'Here you\'ll see how much and when you listen, and what you play most.';

  @override
  String get profileStatsFailed => 'Couldn\'t load your statistics';

  @override
  String get profileNothingThen => 'nothing played';

  @override
  String get welcomeLater => 'Later';

  @override
  String get welcomeLaterWhere =>
      'You can choose what you like at any time, in the Home settings';

  @override
  String get welcomeLaterChoose => 'Choose';

  @override
  String get welcomeSkip => 'Skip';

  @override
  String get welcomeConnecting => 'Connecting…';

  @override
  String get welcomeConnected => 'Connected';

  @override
  String welcomeCode(String address) {
    return 'Type this code at $address.';
  }

  @override
  String welcomeCodeLetters(String letters) {
    return 'Code: $letters';
  }

  @override
  String welcomeCodeOpen(String address) {
    return 'Open $address';
  }

  @override
  String get welcomeCodeWaits => 'Waiting for the code';

  @override
  String get welcomeByPassword => 'Use address and password';

  @override
  String get welcomeNoServers => 'This account has no server.';

  @override
  String get welcomeServer => 'Choose the server';

  @override
  String get welcomeServerOwn => 'Your server';

  @override
  String get welcomeServerShared => 'Shared with you';

  @override
  String get welcomeLibrary => 'Choose the library';

  @override
  String get welcomeAddressHelp => 'The one you use in the browser';

  @override
  String get welcomeOptionalSignIn =>
      'Enter a username and password only if needed.';

  @override
  String get welcomeReading => 'Looking for songs…';

  @override
  String welcomeFound(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString songs found',
      one: '1 song found',
    );
    return '$_temp0';
  }

  @override
  String get welcomeNothingFound => 'There are no songs in this folder.';

  @override
  String get welcomeAnotherFolder => 'Choose another';

  @override
  String get welcomeGenres => 'Choose genres';

  @override
  String get welcomeArtists => 'Choose artists';

  @override
  String get welcomeAlbums => 'Choose albums';

  @override
  String get welcomeFindArtist => 'Find an artist';

  @override
  String get welcomeNoArtist => 'No artist with this name.';

  @override
  String get languageTitle => 'Language';

  @override
  String get privacyTitle => 'Privacy';

  @override
  String get privacyBody =>
      'Flumael sends nothing to its author. It has no account of its own and no advertising. Some data goes to the services you choose, as told here.\n\nIt connects to the servers you add with the sign-in details you enter, which stay in this device\'s keychain. Plex and Jellyfin also receive the app\'s version, the name or model of this device and an identifier made for this installation. What goes to an address that starts with http:// is not encrypted, sign-in included. Signing in to Plex goes through plex.tv. While you add a network folder or a Jellyfin server, the app asks the local network which ones are there. The question says nothing about you. Your listening history, your recent searches, your Library, playlists and downloads stay on this device; your server is also told what you play. A backup you make of an iPhone, an iPad or a Mac holds the history, the playlists and the settings too.\n\nFriends and rooms connect devices directly to each other, and only when you turn them on. While Friends is on, or a room you host is open, your name, at first that of this device, can be seen on the local network. The audio and the pictures of a room travel on it without encryption. Friends see what you play and what you have played, unless you turn on a private session. Whom you block is kept on this device alone, and nobody is told. Discord shows what you play only if you turn it on, through its app on this device or an account you link, whose sign-in stays in the keychain too. In a room it also learns how many people are listening, or their names if you choose so. While it is on, its software may also send Discord statistics about how it is used. The author does not receive them. Discord is only for people aged 16 or over: the date of birth you may be asked for is checked on this device and not kept.\n\nWhere the law makes every app ask for it, the app reads the age range that your Apple or Google account shares. It only serves to keep Discord off for people under 16, and is neither kept nor sent to anyone.\n\nRemoving a server deletes what the app kept for it. “Erase all data”, in the settings, deletes everything.';

  @override
  String commonAddedToPlaylists(int count) {
    return 'Added to $count playlists';
  }

  @override
  String playerQueueFrom(String name) {
    return 'From $name';
  }

  @override
  String get menuFavoriteAdded => 'Added to favourites';

  @override
  String get menuFavoriteRemoved => 'Removed from favourites';

  @override
  String get menuFavoriteAddedLater =>
      'Added to favourites. The server will know when it answers';

  @override
  String get menuFavoriteRemovedLater =>
      'Removed from favourites. The server will know when it answers';

  @override
  String menuBarAbout(String app) {
    return 'About $app';
  }

  @override
  String get menuBarSettings => 'Settings…';

  @override
  String get menuBarServices => 'Services';

  @override
  String menuBarHide(String app) {
    return 'Hide $app';
  }

  @override
  String get menuBarHideOthers => 'Hide Others';

  @override
  String get menuBarShowAll => 'Show All';

  @override
  String menuBarQuit(String app) {
    return 'Quit $app';
  }

  @override
  String get menuBarEdit => 'Edit';

  @override
  String get menuBarRedo => 'Redo';

  @override
  String get menuBarForward => 'Forward 10 seconds';

  @override
  String get menuBarBack => 'Back 10 seconds';

  @override
  String get menuBarLouder => 'Turn the volume up';

  @override
  String get menuBarQuieter => 'Turn the volume down';

  @override
  String get playerRepeatAll => 'Repeat all';

  @override
  String get playerRepeatOne => 'Repeat song';

  @override
  String get menuBarRepeat => 'Repeat';

  @override
  String get menuBarRepeatOff => 'Off';

  @override
  String get menuBarRepeatAll => 'All';

  @override
  String get menuBarRepeatOne => 'One';

  @override
  String get menuBarView => 'View';

  @override
  String get menuBarPlayer => 'Full-window player';

  @override
  String get menuBarFullScreen => 'Enter Full Screen';

  @override
  String get menuBarWindow => 'Window';

  @override
  String get menuBarMinimise => 'Minimise';

  @override
  String get menuBarZoom => 'Zoom';

  @override
  String get menuBarFront => 'Bring All to Front';

  @override
  String get menuBarHelp => 'Help';

  @override
  String get shortcutsTitle => 'Keyboard shortcuts';

  @override
  String get shortcutsPlayback => 'Playback';

  @override
  String get shortcutsApp => 'App';

  @override
  String get shortcutPlayPause => 'Play or pause';

  @override
  String get shortcutTracks => 'Previous or next song';

  @override
  String get shortcutSeek => '10 seconds back or ahead';

  @override
  String get shortcutBack => 'Back';

  @override
  String get shortcutPanes => 'Between sidebar, page and player';

  @override
  String get shortcutRefresh => 'Refresh the page';

  @override
  String get shortcutSections => 'The sections';

  @override
  String get shortcutSelectAll => 'Select all the songs in the list';

  @override
  String get shortcutMenu => 'Menu of the selected item';

  @override
  String get shortcutThis => 'These shortcuts';

  @override
  String get shortcutQueueMove => 'Move the selected song';

  @override
  String get keySpace => 'Space';

  @override
  String get keyShift => 'Shift';

  @override
  String get keyDelete => 'Del';

  @override
  String get keyLeft => 'Left arrow';

  @override
  String get keyRight => 'Right arrow';

  @override
  String get keyUp => 'Up arrow';

  @override
  String get keyDown => 'Down arrow';

  @override
  String get keyCommand => 'Command';

  @override
  String get keyOption => 'Option';

  @override
  String get keyBackspace => 'Backspace';

  @override
  String shelfPrevious(String shelf) {
    return 'Previous in $shelf';
  }

  @override
  String shelfNext(String shelf) {
    return 'Next in $shelf';
  }

  @override
  String get settingsAppearanceAlbumColour => 'Album colour';

  @override
  String get settingsAppearanceAlbumColourOff => 'Off';

  @override
  String get settingsAppearanceAlbumColourPlayer => 'Player';

  @override
  String get settingsAppearanceAlbumColourEverywhere => 'Everywhere';

  @override
  String get settingsAppearanceAlbumColourOffBody =>
      'The app and the player stay grey';

  @override
  String get settingsAppearanceAlbumColourPlayerBody =>
      'Only the player and page headers take the colour';

  @override
  String get settingsAppearanceAlbumColourEverywhereBody =>
      'The whole app takes on the colour of the album that is playing';

  @override
  String get librarySelect => 'Select';

  @override
  String get libraryDeselect => 'Deselect';

  @override
  String get libraryLetters => 'Letters';

  @override
  String get librarySelectAllFailed => 'Could not select the whole list';

  @override
  String get librarySelectionClear => 'Clear selection';

  @override
  String get eraseAll => 'Erase all data';

  @override
  String get eraseAllSection => 'Start again';

  @override
  String get eraseAllHint =>
      'The music on your servers and in your folders stays where it is';

  @override
  String eraseAllServersWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'servers',
      one: 'server',
    );
    return '$_temp0';
  }

  @override
  String get eraseAllSavedWord => 'saved';

  @override
  String eraseAllFriendsWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'friends',
      one: 'friend',
    );
    return '$_temp0';
  }

  @override
  String get eraseAllTitle => 'Erase all of Flumael\'s data?';

  @override
  String get eraseAllMessage =>
      'The music on your servers and in your folders stays where it is.';

  @override
  String get eraseAllLocalLists =>
      'Playlists, favourites and play counts for local and network folders are kept only on this device, so they will be lost.';

  @override
  String get eraseAllPartServers => 'Servers and sign-ins';

  @override
  String get eraseAllPartLibrary => 'Your library';

  @override
  String get eraseAllPartDownloads => 'Downloaded songs';

  @override
  String get eraseAllPartHistory => 'History';

  @override
  String get eraseAllPartSettings => 'Settings';

  @override
  String get eraseAllContinue => 'Continue';

  @override
  String get eraseAllSureTitle => 'Erase everything?';

  @override
  String get eraseAllSureMessage =>
      'The data is erased now and cannot be recovered.';

  @override
  String get eraseAllConfirm => 'Erase everything';

  @override
  String get eraseAllIncomplete => 'Close and reopen Flumael, then try again.';

  @override
  String get eraseAllIncompleteTitle => 'Couldn\'t erase some of the data';

  @override
  String get collectionEverything => 'Everything';

  @override
  String get collectionWhatToShow => 'What to show';

  @override
  String get collectionOnlyChosen => 'Only what I choose';

  @override
  String get collectionOnlyChosenBody =>
      'The Library shows only what you add. You\'ll find the rest in Search.';

  @override
  String get collectionSettingBody =>
      'This only affects Flumael. Nothing changes on the server.';

  @override
  String get collectionAddTo => 'Add to Library';

  @override
  String get collectionAddArtist => 'Add all albums';

  @override
  String get collectionMoveToStart => 'Move to the start';

  @override
  String get collectionAdd => 'Add';

  @override
  String get collectionIsInShort => 'In Library';

  @override
  String get collectionMine => 'My music';

  @override
  String get collectionArrived => 'New arrivals';

  @override
  String get collectionNear => 'Similar to your music';

  @override
  String get collectionNearPlayed => 'Similar to what you listen to';

  @override
  String get collectionRemove => 'Remove from Library';

  @override
  String get collectionOtherAlbums => 'Other albums';

  @override
  String get collectionDontSuggest => 'Don\'t suggest';

  @override
  String get collectionEmptyTitle => 'Your Library is empty';

  @override
  String get collectionEmptyBody =>
      'Albums, artists and songs you add will appear here.';

  @override
  String get collectionExport => 'Export Library';

  @override
  String get collectionExported => 'Library exported';

  @override
  String get collectionImport => 'Import Library';

  @override
  String get collectionImportButton => 'Import';

  @override
  String get collectionImportMissingBody =>
      'You can add them once they\'re on the server.';

  @override
  String get collectionAddToMine => 'Add to mine';

  @override
  String get collectionReplace => 'Replace';

  @override
  String get collectionImported => 'Library imported';

  @override
  String get collectionTurnedOff =>
      'The Library shows everything. Your choices are kept.';

  @override
  String get collectionSongs => 'Songs';

  @override
  String get collectionSongsBody => 'The ones you added one by one';

  @override
  String get collectionOpenArtist => 'Open artist';

  @override
  String get collectionOpenAlbum => 'Open album';

  @override
  String get collectionOpenPlaylist => 'Open playlist';

  @override
  String get collectionOpenSongs => 'Open songs';

  @override
  String get collectionFromFile => 'From a file';

  @override
  String get collectionFromFileBody => 'A Library exported from Flumael';

  @override
  String collectionEverythingOn(String server) {
    return 'Everything on $server';
  }

  @override
  String collectionBecause(String name) {
    return 'Because you have $name';
  }

  @override
  String collectionBecausePlayed(String name) {
    return 'Because you listen to $name';
  }

  @override
  String albumOthersOf(String name) {
    return 'More albums by $name';
  }

  @override
  String get artistSingles => 'Singles and EPs';

  @override
  String artistSinglesTitle(String name) {
    return 'Singles and EPs by $name';
  }

  @override
  String collectionSimilarTo(String name) {
    return 'Similar to $name';
  }

  @override
  String collectionIsIn(String name) {
    return '$name is in your Library';
  }

  @override
  String collectionArtistIsIn(String name) {
    return '$name is in your Library, including any future albums';
  }

  @override
  String collectionIsOut(String name) {
    return '$name is no longer in your Library';
  }

  @override
  String collectionNotSuggested(String name) {
    return '$name won\'t be suggested again';
  }

  @override
  String collectionSearching(String server) {
    return 'Searching $server…';
  }

  @override
  String collectionFound(int found, int total) {
    return 'Found $found of $total';
  }

  @override
  String collectionNotFoundOn(String server) {
    return 'Not found on $server';
  }

  @override
  String collectionNothingOn(String server) {
    return 'Nothing from this Library is on $server';
  }

  @override
  String get collectionFileNotOne => 'This file is not a Flumael Library.';

  @override
  String get collectionFileTooNew =>
      'This file was made by a newer version of Flumael. Update the app and try again.';

  @override
  String get collectionFileTooLarge => 'This file is too large.';

  @override
  String get collectionFileUnread => 'Couldn\'t open the file';

  @override
  String get collectionFileUnreadWhy => 'Choose another file and try again.';

  @override
  String get collectionFileUnsaved => 'Couldn\'t save the file';

  @override
  String get collectionFileUnsavedWhy => 'Choose another folder and try again.';

  @override
  String collectionSearchFailed(String server) {
    return '$server isn\'t responding. Try again in a while.';
  }

  @override
  String get settingsReplayGainBody =>
      'No song starts louder than the one before';

  @override
  String get settingsEqBody => 'Adjust bass, mids and treble';

  @override
  String get settingsEqBass => 'Bass';

  @override
  String get settingsEqMids => 'Mids';

  @override
  String get settingsEqTreble => 'Treble';

  @override
  String get effectLight => 'Light';

  @override
  String get effectMedium => 'Medium';

  @override
  String get effectStrong => 'Strong';

  @override
  String get effectQuiet => 'Quiet';

  @override
  String get effectLoud => 'Loud';

  @override
  String get settingsEffectByHand => 'Adjust by hand';

  @override
  String get discordPreviewTitle => 'Song title';

  @override
  String get discordPreviewArtist => 'Artist';

  @override
  String get effectAuto => 'Auto';

  @override
  String get settingsServersNotInUse => 'Not in use';

  @override
  String get settingsServerPlexCode => 'Signed in through plex.tv';

  @override
  String get settingsServerPlexCodeBody => 'This server needs no password';

  @override
  String get settingsServerUsePassword => 'Use a password';

  @override
  String get libraryEmptyMessage =>
      'Once there is something on the server, it will appear here.';

  @override
  String get libraryNoMatchMessage => 'Nothing matches these filters.';

  @override
  String get libraryRemoveFilters => 'Remove the filters';

  @override
  String get settingsForYouClearHistoryConfirm => 'Clear';

  @override
  String get collectionSearchFailedTitle => 'Search failed';

  @override
  String get roomNoticeNotReadmitted =>
      'The host didn\'t let you back in. Your queue is back as it was.';

  @override
  String get roomRefusedIdentity => 'Couldn\'t verify this device\'s identity.';

  @override
  String fingerprintSymbol(String color, String shape) {
    return '$color $shape';
  }

  @override
  String get homeYourArtists => 'Artists you listen to';

  @override
  String get homeSuggestions => 'Suggestions';

  @override
  String get homeBecausePlayed => 'Because you listen to';

  @override
  String get homeBecauseHave => 'Because you have';

  @override
  String get mixKindDaily => 'Today\'s mix';

  @override
  String get mixKindRotation => 'What you play most';

  @override
  String get mixKindRediscover => 'From a while ago';

  @override
  String get mixKindDeepCuts => 'Songs you\'ve never played';

  @override
  String get mixKindFresh => 'Just added';

  @override
  String get mixesFirstTitle => 'Your mixes are on their way';

  @override
  String get mixesFirstBody => 'The first time takes a few moments';

  @override
  String get mixKindGenre => 'A genre for you';

  @override
  String mixArtistsMore(String names) {
    return '$names and more';
  }

  @override
  String mixOpen(String name) {
    return 'Show $name';
  }

  @override
  String downloadFailedTitle(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs were not downloaded',
      one: '“$name” was not downloaded',
    );
    return '$_temp0';
  }

  @override
  String get downloadFailedNotMusic =>
      'The network sent something else in place of the music. If this Wi-Fi asks you to sign in, do so and try again.';

  @override
  String get downloadFailedBusy =>
      'The server did not send the music. Try again later.';

  @override
  String get downloadFailedMissing => 'The server no longer has this music.';

  @override
  String get downloadFailedRefused =>
      'The server does not let this user download.';

  @override
  String get downloadFailedOther =>
      'The download stopped with an error. Try again.';

  @override
  String get downloadNoSpaceTitle => 'No space left';

  @override
  String get downloadNoSpaceMessage =>
      'There is no space left on this device. Free some, and the downloads go on by themselves.';

  @override
  String get downloadsWaitNetwork => 'Waiting for a connection';

  @override
  String get downloadsWaitWifi => 'Waiting for Wi-Fi';

  @override
  String get downloadsWaitServer =>
      'The server is not sending the music, another try soon';

  @override
  String get downloadsWaitSpace => 'Waiting for space on the device';

  @override
  String get sleepTitle => 'Stop the music';

  @override
  String sleepIn(int minutes) {
    return 'In $minutes minutes';
  }

  @override
  String get sleepInHour => 'In an hour';

  @override
  String get sleepAtEnd => 'At the end of the song';

  @override
  String get sleepOff => 'Don\'t stop it';

  @override
  String sleepStopsIn(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Stops in $minutes minutes',
      one: 'Stops in a minute',
    );
    return '$_temp0';
  }

  @override
  String get sleepStopsAtEnd => 'Stops at the end of the song';

  @override
  String sleepAndSpeed(String stops, String speed) {
    return '$stops, speed $speed';
  }

  @override
  String get speedTitle => 'Speed';

  @override
  String speedNow(String speed) {
    return 'Speed $speed';
  }

  @override
  String get speedInRoom => 'In a room the speed is the usual one';

  @override
  String get situationMenu => 'How you are listening';

  @override
  String get situationAll => 'All the settings';

  @override
  String get similarMusic => 'Go on with similar music';

  @override
  String get similarMusicWhen => 'When the queue ends';

  @override
  String get similarMusicRepeat => 'The queue repeats';

  @override
  String get similarMusicRepeatOne => 'The song repeats';

  @override
  String get similarMusicTitle => 'Similar music';

  @override
  String get situationQuestion => 'How are you listening?';

  @override
  String get situationAsRecorded => 'As recorded';

  @override
  String get situationAsRecordedBody => 'No effects';

  @override
  String get situationAsRecordedChanged => 'With what you added';

  @override
  String get situationHeadphones => 'On headphones';

  @override
  String get situationHeadphonesBody => 'More natural, less tiring';

  @override
  String get situationNight => 'At night';

  @override
  String get situationNightBody => 'You hear everything at low volume';

  @override
  String get situationNoise => 'With noise around';

  @override
  String get situationNoiseBody => 'In the car, on a train, in the kitchen';

  @override
  String get situationSmallSpeakers => 'On small speakers';

  @override
  String get situationSmallSpeakersBody => 'Phone, laptop, radio';

  @override
  String get situationOneEar => 'With one earbud';

  @override
  String get situationOneEarBody => 'You do not miss the other side';

  @override
  String get situationChanges => 'What changes';

  @override
  String get situationNothing =>
      'The sound stays as it is. You can add an effect.';

  @override
  String get settingsEqByHand => 'Adjusted by hand';

  @override
  String settingsEffectMore(String effect) {
    return 'Adjust $effect';
  }

  @override
  String settingsEffectLess(String effect) {
    return 'Close $effect';
  }

  @override
  String get favouriteSongs => 'Favourite songs';

  @override
  String get favouriteSongsEmpty => 'No favourite songs yet';

  @override
  String get favouriteSongsEmptyBody =>
      'The songs you give a heart to are kept here.';

  @override
  String get favouritesPlace => 'Favourites';

  @override
  String get favouritesOnServer => 'On the server';

  @override
  String get favouritesOnServerBody => 'You find them on every device';

  @override
  String get favouritesOnDevice => 'Only here';

  @override
  String get favouritesOnDeviceBody => 'The server is not told of them';

  @override
  String get favouritesWhere => 'Where to keep them';

  @override
  String get favouritesStart => 'Where to start from';

  @override
  String get favouritesStartBody =>
      'The server\'s are copied here, then each goes its own way.';

  @override
  String get favouritesFromServer => 'From the server\'s';

  @override
  String get favouritesFromNothing => 'From nothing';

  @override
  String get favouritesCopyFailed => 'The favourites were not copied';

  @override
  String get settingsServerSignInAgain => 'Sign in again';

  @override
  String get settingsServerSignInAgainBody =>
      'For when the server no longer accepts the sign-in';

  @override
  String get settingsServerNewCode => 'New code';

  @override
  String get settingsServerSignedIn => 'Signed in';

  @override
  String get settingsServerRemoveFavourites => 'Favourites on this device';

  @override
  String get settingsServerRemovePlaylists => 'Playlists on this device';

  @override
  String get settingsServerRemoveChosen => 'Music chosen for the Library';

  @override
  String get eraseAllFavourites =>
      'The favourites you keep on this device will be lost too.';

  @override
  String settingsServerNotInAccount(String name) {
    return 'This account can\'t open $name.';
  }

  @override
  String get playlistSmart => 'This playlist updates by itself';

  @override
  String get menuDeletePlaylistMessageHere =>
      'The playlist is deleted from this device. Its songs stay in your library.';

  @override
  String get offlineTitle => 'You are offline';

  @override
  String get offlineMessage => 'What you downloaded still plays.';

  @override
  String get offlineDownloads => 'Go to Downloads';

  @override
  String get menuKeepUpToDate => 'Keep up to date';

  @override
  String get menuKeepUpToDateHint =>
      'Downloads new songs, removes those taken out';

  @override
  String get settingsStorageUsed => 'used by Flumael';

  @override
  String settingsStorageUsedFree(String free) {
    return 'used by Flumael, $free free';
  }

  @override
  String get settingsStorageAutoSection => 'Saved automatically';

  @override
  String get settingsStorageHeardTitle => 'Last songs played';

  @override
  String settingsStorageHeardOn(String size) {
    return 'They stay here for when there is no network, $size now';
  }

  @override
  String get settingsStorageHeardOff => 'They are not saved';

  @override
  String get settingsStorageHeardNone => 'No';

  @override
  String get settingsStorageFigureDownloaded => 'downloaded';

  @override
  String get settingsStorageFigureHeard => 'played';

  @override
  String get settingsStorageFigureCovers => 'covers';

  @override
  String get settingsStorageCounting => 'Being counted';

  @override
  String get settingsStorageShrinkTitleNone =>
      'Stop saving the songs you play?';

  @override
  String downloadNoRoomTitle(String name) {
    return '“$name” does not fit';
  }

  @override
  String get downloadNoRoomTitleSongs => 'These songs do not fit';

  @override
  String downloadNoRoomMessage(String needed, String free) {
    return 'About $needed are needed, and $free can be used on this device.';
  }

  @override
  String get downloadNoRoomNote =>
      'Some space always stays free for the device.';

  @override
  String get downloadNoRoomOpen => 'Go to Downloads';

  @override
  String get downloadMobileTitle => 'Download on mobile data?';

  @override
  String downloadMobileMessage(String size) {
    return 'It is about $size.';
  }

  @override
  String get downloadMobileNow => 'Download now';

  @override
  String get downloadMobileWait => 'Wait for Wi-Fi';

  @override
  String playlistLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs not downloaded, there is no space',
      one: '1 song not downloaded, there is no space',
    );
    return '$_temp0';
  }

  @override
  String get homeReadingTitle => 'Your library';

  @override
  String homeReadingSongs(int count, String number) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$number songs',
      one: '$number song',
    );
    return '$_temp0';
  }

  @override
  String homeReadingRest(
    int albums,
    String albumsNumber,
    int artists,
    String artistsNumber,
  ) {
    String _temp0 = intl.Intl.pluralLogic(
      albums,
      locale: localeName,
      other: '$albumsNumber albums',
      one: '$albumsNumber album',
    );
    String _temp1 = intl.Intl.pluralLogic(
      artists,
      locale: localeName,
      other: '$artistsNumber artists',
      one: '$artistsNumber artist',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String settingsAddAt(int step, int steps, String name) {
    return '$step of $steps, $name';
  }

  @override
  String get settingsAddPartServer => 'Server';

  @override
  String get settingsAddPartFolder => 'Folder';

  @override
  String get settingsAddPartAccount => 'Account';

  @override
  String get settingsAddPartAccess => 'Sign-in';

  @override
  String get settingsAddPartLibrary => 'Library';

  @override
  String get settingsAddFound => 'Found on your network';

  @override
  String get settingsAddOrAddress => 'Or type the address';

  @override
  String get settingsAddWhichServer => 'Which is your server?';

  @override
  String get settingsAddOpenShares =>
      'Leave the name and password empty if the folder is open to everyone';

  @override
  String get settingsAddWhere => 'Where is the music?';

  @override
  String settingsAddEnter(String name) {
    return 'Sign in to $name';
  }

  @override
  String settingsAddSongsHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count songs here',
      one: '1 song here',
    );
    return '$_temp0';
  }

  @override
  String settingsAddConnected(String name) {
    return '$name is connected';
  }

  @override
  String get settingsAddConnectedReading => 'Flumael is reading your songs';

  @override
  String get settingsAddConnectedHome => 'Opening Home';

  @override
  String settingsAddCode(String address) {
    return 'Type the code at $address';
  }

  @override
  String get settingsAddCodeAnywhere => 'Any device will do, your phone too';

  @override
  String get settingsAddServerQuestion =>
      'Which server do you want to listen to?';

  @override
  String get settingsAddFolderQuestion => 'Which folder holds the music?';

  @override
  String get settingsAddNoFolder => 'No folder chosen';

  @override
  String get settingsAddComputerMusic => 'Music on this computer';

  @override
  String get settingsAddDeviceMusic => 'Music on this device';

  @override
  String get settingsAddChooseFolder => 'Choose folder';

  @override
  String get settingsAddChangeFolder => 'Change';

  @override
  String get settingsServersCoverUsed => 'Used';

  @override
  String get settingsServersCoverElse => 'If there is no other';

  @override
  String get settingsAddCodeTaken => 'Code accepted';

  @override
  String get carOffline => 'You are offline. Only what you downloaded plays.';

  @override
  String get carServerAway => 'The server can\'t be reached right now.';

  @override
  String get carNoServer => 'No music has been added yet.';

  @override
  String get carInRoom =>
      'You are listening in a room, so no other music can be played.';

  @override
  String get carSignIn =>
      'The session has expired, so the server can\'t be used.';

  @override
  String get carNotPlayed => 'This can\'t be played right now.';

  @override
  String get blockPerson => 'Block';

  @override
  String get blockUndo => 'Unblock';

  @override
  String blockConfirmTitle(String name) {
    return 'Block $name?';
  }

  @override
  String get blockEndsFriendship =>
      'You will no longer be friends, and the history they shared with you is deleted.';

  @override
  String blockEndsRoom(String name) {
    return '$name leaves the room.';
  }

  @override
  String blockEndsBoth(String name) {
    return '$name leaves the room. You will no longer be friends, and the history they shared with you is deleted.';
  }

  @override
  String get blockLeavesRoom => 'You will leave their room.';

  @override
  String blockConfirmBody(String name) {
    return 'Their device can\'t send you requests or join your rooms. Flumael doesn\'t tell $name, but they may notice.';
  }

  @override
  String get blockedPeople => 'Blocked people';

  @override
  String get blockedPeopleHelp =>
      'A block covers one device. From another, or after erasing Flumael\'s data, the same person can come back. Unblocking someone doesn\'t make you friends again.';

  @override
  String get blockedNobody => 'Nobody is blocked';

  @override
  String get blockedNoLonger => 'No longer blocked';

  @override
  String get blockedByYou => 'You blocked this person';

  @override
  String get rulesTitle => 'Sharing rules';

  @override
  String get rulesWhere => 'They apply to Friends and to rooms.';

  @override
  String get rulesContent => 'Names and pictures';

  @override
  String get rulesContentBody => 'Nothing sexual, violent, hateful or illegal.';

  @override
  String get rulesOthers => 'Your identity';

  @override
  String get rulesOthersBody => 'Don\'t use someone else\'s name or picture.';

  @override
  String get rulesHarassment => 'Respect';

  @override
  String get rulesHarassmentBody => 'Don\'t harass or threaten anyone.';

  @override
  String get rulesBlock => 'Blocking someone';

  @override
  String get rulesBlockBody =>
      'You can block friends, anyone who sends you a request and anyone in your room.';

  @override
  String get rulesAccept => 'Accept and continue';

  @override
  String get carNotFound => 'That isn\'t in your music.';

  @override
  String get permissionNetworkTitle => 'Your server is on your home network';

  @override
  String permissionNetworkLine(String server, String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'mac': 'Your Mac',
      'ipad': 'Your iPad',
      'other': 'Your iPhone',
    });
    return 'To reach $server, Flumael uses the local network. $_temp0 will ask you if that is all right.';
  }

  @override
  String get permissionNetworkSearchTitle =>
      'Flumael looks on your home network';

  @override
  String permissionNetworkSearchLine(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'mac': 'Your Mac',
      'ipad': 'Your iPad',
      'other': 'Your iPhone',
    });
    return 'To find your servers, Flumael uses the local network. $_temp0 will ask you if that is all right.';
  }

  @override
  String permissionNetworkOpen(String server) {
    return 'Connecting to $server';
  }

  @override
  String get permissionNetworkRefusedTitle =>
      'Flumael can\'t use the local network';

  @override
  String permissionNetworkRefusedLine(String server) {
    return 'Turn on “Local Network” in Settings, then come back here: Flumael connects to $server by itself.';
  }

  @override
  String get permissionNetworkError =>
      'Flumael can\'t use the local network. Turn it on for Flumael in your device\'s settings.';

  @override
  String get permissionNetworkOff => 'Local network not allowed';

  @override
  String permissionNetworkOffServer(String server) {
    return '$server is on your home network, and Flumael can\'t use it.';
  }

  @override
  String get permissionNetworkOffPeople =>
      'Without it, Flumael can\'t find who is near you';

  @override
  String get permissionNetworkOffServers =>
      'Without it, Flumael can\'t find your servers';

  @override
  String get permissionFromInternet => 'Try over the internet';

  @override
  String get permissionOtherAddress => 'Change the address';

  @override
  String get permissionOpenSettings => 'Open Settings';

  @override
  String get permissionAskAgain => 'Ask again';

  @override
  String get permissionMusicTitle => 'The music on this device';

  @override
  String get permissionMusicLine =>
      'Android will ask you for access to music and audio. Flumael reads only those: no photos, no documents.';

  @override
  String get permissionMusicRefusedTitle => 'Flumael can\'t read your music';

  @override
  String get permissionMusicRefusedLine =>
      'Without this permission, the folder looks empty.';

  @override
  String get permissionMusicBlockedLine =>
      'In Settings open Permissions, then “Music and audio”, and choose “Allow”. When you come back, Flumael goes on by itself.';

  @override
  String get permissionUseServer => 'Use a server';

  @override
  String get permissionsTitle => 'Permissions';

  @override
  String permissionsWhere(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'mac': 'On this Mac',
      'ipad': 'On this iPad',
      'other': 'On this phone',
    });
    return '$_temp0';
  }

  @override
  String permissionsNow(int missing) {
    String _temp0 = intl.Intl.pluralLogic(
      missing,
      locale: localeName,
      other: '$missing to give',
      one: 'One to give',
      zero: 'All given',
    );
    return '$_temp0';
  }

  @override
  String get permissionsNetwork => 'Local network';

  @override
  String get permissionsNetworkDesc =>
      'For your servers, and friends and rooms near you';

  @override
  String get permissionsMusic => 'Music and audio';

  @override
  String get permissionsMusicDesc => 'To read this device\'s folders';

  @override
  String get permissionsNotificationsDesc => 'For who asks to listen with you';

  @override
  String get permissionGiven => 'Given';

  @override
  String get permissionGive => 'Turn on';

  @override
  String notifyAskLine(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'mac': 'Your Mac',
      'ipad': 'Your iPad',
      'android': 'Android',
      'other': 'Your iPhone',
    });
    return '$_temp0 will ask you if Flumael may send you notifications.';
  }

  @override
  String get notifyAskFriends => 'When someone wants to listen with you';

  @override
  String get notifyAskRoom => 'When someone asks to come in';

  @override
  String get notifyAskDownloadsRow => 'Downloads';

  @override
  String get notifyAskDownloadsLine =>
      'How far they are, with a button to stop them';
}
