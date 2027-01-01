import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:material_ui/material_ui.dart' show GlobalMaterialLocalizations;
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_it.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegates.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        ...GlobalMaterialLocalizations.delegates,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('it'),
  ];

  /// Shown as the artist of a compilation album whose tracks have many different artists.
  ///
  /// In en, this message translates to:
  /// **'Various Artists'**
  String get variousArtists;

  /// Number of tracks on an album or in a playlist.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song} other{{count} songs}}'**
  String trackCount(int count);

  /// Number of albums by an artist or in a collection.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 album} other{{count} albums}}'**
  String albumCount(int count);

  /// Number of songs in a playlist or storage bucket.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song} other{{count} songs}}'**
  String songCount(int count);

  /// Number of genres in the library.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 genre} other{{count} genres}}'**
  String genreCount(int count);

  /// Subtitle for an artist whose album count is zero or unknown.
  ///
  /// In en, this message translates to:
  /// **'No albums'**
  String get noAlbums;

  /// Subtitle for a playlist that contains no songs.
  ///
  /// In en, this message translates to:
  /// **'Empty playlist'**
  String get emptyPlaylist;

  /// Button that reloads the current view.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refresh;

  /// Title shown when a request fails for network reasons.
  ///
  /// In en, this message translates to:
  /// **'No connection'**
  String get noConnection;

  /// Body accompanying noConnection.
  ///
  /// In en, this message translates to:
  /// **'Check your network and try again.'**
  String get noConnectionMessage;

  /// Accessibility label for the shuffle button when shuffle is enabled.
  ///
  /// In en, this message translates to:
  /// **'Shuffle on'**
  String get shuffleOn;

  /// Accessibility label for the shuffle button when shuffle is disabled.
  ///
  /// In en, this message translates to:
  /// **'Shuffle off'**
  String get shuffleOff;

  /// Accessibility label for the skip-previous button.
  ///
  /// In en, this message translates to:
  /// **'Previous song'**
  String get previousTrack;

  /// Accessibility label for the skip-next button.
  ///
  /// In en, this message translates to:
  /// **'Next song'**
  String get nextTrack;

  /// Accessibility label for the play button.
  ///
  /// In en, this message translates to:
  /// **'Play'**
  String get play;

  /// Accessibility label for the pause button.
  ///
  /// In en, this message translates to:
  /// **'Pause'**
  String get pause;

  /// Label of the play/pause disc while the track is loading or buffering: the button's own action (Play or Pause) followed by the loading state.
  ///
  /// In en, this message translates to:
  /// **'{action}, loading'**
  String playButtonLoading(String action);

  /// Accessibility label for the repeat button, repeat disabled.
  ///
  /// In en, this message translates to:
  /// **'Repeat off'**
  String get repeatOff;

  /// Accessibility label for the repeat button, repeating the current track.
  ///
  /// In en, this message translates to:
  /// **'Repeat one song'**
  String get repeatOne;

  /// Accessibility label for the repeat button, repeating the whole queue.
  ///
  /// In en, this message translates to:
  /// **'Repeat all songs'**
  String get repeatAll;

  /// Tooltip of the button that scrolls a page back to its top
  ///
  /// In en, this message translates to:
  /// **'Back to the top'**
  String get commonBackToTop;

  /// Tooltip and accessibility label for the app bar back button.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get commonBack;

  /// Button that dismisses a dialog or aborts an operation.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get commonCancel;

  /// The button of a snackbar that takes back what was just done.
  ///
  /// In en, this message translates to:
  /// **'Undo'**
  String get commonUndo;

  /// Button that ends an editing mode.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get commonDone;

  /// Button that commits the changes in a dialog.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get commonSave;

  /// No description provided for @commonAdd.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get commonAdd;

  /// Button that empties a cache or a stored history.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get commonClear;

  /// Button that starts a connection to a media server.
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get commonConnect;

  /// Button that creates a new item, such as a playlist.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get commonCreate;

  /// Button that confirms a rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get commonRename;

  /// Button that deletes an item.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get commonDelete;

  /// Button that closes a sheet or dialog.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get commonClose;

  /// Button of an error sheet: copies the technical text of the failure.
  ///
  /// In en, this message translates to:
  /// **'Copy details'**
  String get commonCopyDetails;

  /// A copy button for two seconds after it was pressed, also said by a screen reader.
  ///
  /// In en, this message translates to:
  /// **'Copied'**
  String get commonCopied;

  /// Button that halts a running operation such as indexing.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get commonStop;

  /// Placeholder shown where a folder or list has no contents.
  ///
  /// In en, this message translates to:
  /// **'Empty'**
  String get commonEmpty;

  /// Menu entry that plays the selection in random order.
  ///
  /// In en, this message translates to:
  /// **'Shuffle'**
  String get commonShuffle;

  /// Button that retries a failed page load.
  ///
  /// In en, this message translates to:
  /// **'Try again'**
  String get commonTryAgain;

  /// Menu entry that navigates to the album of the current track.
  ///
  /// In en, this message translates to:
  /// **'Open album'**
  String get commonOpenAlbum;

  /// Menu entry that navigates to the artist of the current track.
  ///
  /// In en, this message translates to:
  /// **'Go to artist'**
  String get commonGoToArtist;

  /// Header of the menu that switches between list and grid layouts.
  ///
  /// In en, this message translates to:
  /// **'View mode'**
  String get commonViewMode;

  /// Menu entry and dialog title for renaming a playlist.
  ///
  /// In en, this message translates to:
  /// **'Rename playlist'**
  String get commonRenamePlaylist;

  /// Navigation destination for the home screen.
  ///
  /// In en, this message translates to:
  /// **'Home'**
  String get navHome;

  /// Navigation destination for the search screen.
  ///
  /// In en, this message translates to:
  /// **'Search'**
  String get navSearch;

  /// Navigation destination for the settings screen.
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get navSettings;

  /// Navigation destination for the library screen.
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get navLibrary;

  /// Section title for a list of songs.
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get commonSongs;

  /// Section title for a list of albums.
  ///
  /// In en, this message translates to:
  /// **'Albums'**
  String get commonAlbums;

  /// Section title for a list of artists.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get commonArtists;

  /// Section title for a list of playlists.
  ///
  /// In en, this message translates to:
  /// **'Playlists'**
  String get commonPlaylists;

  /// Section title for a list of genres.
  ///
  /// In en, this message translates to:
  /// **'Genres'**
  String get commonGenres;

  /// Section title for the user's favourited items.
  ///
  /// In en, this message translates to:
  /// **'Favourites'**
  String get commonFavorites;

  /// Title of the personalised recommendations section.
  ///
  /// In en, this message translates to:
  /// **'For You'**
  String get commonForYou;

  /// Label for the media server a value came from.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get commonServer;

  /// Home screen section title for the newest albums in the library.
  ///
  /// In en, this message translates to:
  /// **'Recently added'**
  String get homeRecentlyAdded;

  /// Settings destination covering theme, colour and styles.
  ///
  /// In en, this message translates to:
  /// **'Appearance'**
  String get settingsAppearanceTitle;

  /// Heading in the list of settings on a phone, over the quality and the sound
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get settingsGroupListening;

  /// Heading in the list of settings on a phone, over the storage and the sharing
  ///
  /// In en, this message translates to:
  /// **'Storage and friends'**
  String get settingsGroupSpace;

  /// Heading in the list of settings on a phone, over the look, the Home page, the notifications and the information about the app
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get settingsGroupApp;

  /// Settings on a phone: the page of the streaming quality and the lyrics, and its row
  ///
  /// In en, this message translates to:
  /// **'Quality and lyrics'**
  String get settingsQualityTitle;

  /// Under the row of the quality: what is chosen, such as "Max on Wi-Fi, 320 on mobile data"
  ///
  /// In en, this message translates to:
  /// **'{wifi} on Wi-Fi, {mobile} on mobile data'**
  String settingsQualityNow(String wifi, String mobile);

  /// Settings on a phone: the page of the theme and the language, and its row
  ///
  /// In en, this message translates to:
  /// **'Look and language'**
  String get settingsLookTitle;

  /// Under the row of the look: the theme and the language in use
  ///
  /// In en, this message translates to:
  /// **'{theme, select, light{Light theme} dark{Dark theme} other{System theme}}, {language}'**
  String settingsLookNow(String theme, String language);

  /// Under the row of the storage: what the app takes on the device
  ///
  /// In en, this message translates to:
  /// **'{size} used'**
  String settingsStorageNow(String size);

  /// Under the row of the Home page: how many sections it shows
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{No section} =1{1 section} other{{count} sections}}'**
  String settingsHomeNow(int count);

  /// Under the row of the sharing: whether friends see what is played
  ///
  /// In en, this message translates to:
  /// **'{on, select, yes{Friends on} other{Friends off}}'**
  String settingsFriendsNow(String on);

  /// Under the row of the sharing, after the friends: whether Discord shows what is played
  ///
  /// In en, this message translates to:
  /// **'{on, select, yes{Discord on} other{Discord off}}'**
  String settingsDiscordNow(String on);

  /// Under the row of the notifications: whether they arrive
  ///
  /// In en, this message translates to:
  /// **'{state, select, on{On} missing{The system has not allowed them} other{Off}}'**
  String settingsNotificationsNow(String state);

  /// Under the row of the information about the app: what its page holds
  ///
  /// In en, this message translates to:
  /// **'Version, guide and privacy'**
  String get settingsAboutNow;

  /// Under the row of the server, while none of those added is in use
  ///
  /// In en, this message translates to:
  /// **'None in use'**
  String get settingsNoServerNow;

  /// Settings destination covering streaming quality and audio.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get settingsPlaybackTitle;

  /// Settings destination covering caches and offline downloads.
  ///
  /// In en, this message translates to:
  /// **'Storage'**
  String get settingsStorageTitle;

  /// Settings destination showing app version and credits.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get settingsAboutTitle;

  /// Settings destination listing saved equalizer presets.
  ///
  /// In en, this message translates to:
  /// **'Equaliser presets'**
  String get settingsEqualizerPresetsTitle;

  /// Section header above the light/dark/system choice on the Appearance page.
  ///
  /// In en, this message translates to:
  /// **'Theme'**
  String get settingsAppearanceThemeSection;

  /// Subtitle of the Discord Rich Presence switch.
  ///
  /// In en, this message translates to:
  /// **'People on Discord see it on your profile'**
  String get settingsAppearanceDiscordRpcSubtitle;

  /// Theme mode that follows the operating system setting. Display label only; ThemeMode.system is the persisted identifier.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get settingsAppearanceThemeModeSystem;

  /// Light theme mode. Display label only.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get settingsAppearanceThemeModeLight;

  /// Dark theme mode. Display label only.
  ///
  /// In en, this message translates to:
  /// **'Dark'**
  String get settingsAppearanceThemeModeDark;

  /// Section header above the rebuild and clear-history actions on the For You settings page.
  ///
  /// In en, this message translates to:
  /// **'Listening history'**
  String get settingsForYouHistorySection;

  /// The button of the card that deletes the locally recorded play events.
  ///
  /// In en, this message translates to:
  /// **'Clear history'**
  String get settingsForYouClearHistoryTitle;

  /// Under the title of the card with the listening history.
  ///
  /// In en, this message translates to:
  /// **'Of the server in use. Your mixes and statistics are made from it'**
  String get settingsForYouClearHistorySubtitle;

  /// Title of the card with the figures of the listening history
  ///
  /// In en, this message translates to:
  /// **'Kept on this device'**
  String get historyCardTitle;

  /// The word under the time listened to, such as 42 h
  ///
  /// In en, this message translates to:
  /// **'listened'**
  String get historyTimeWord;

  /// Privacy footnote at the bottom of the For You settings page. Flumael is the app name and stays untranslated.
  ///
  /// In en, this message translates to:
  /// **'Flumael records the songs you play, their artists and how much of each song you listened to, for your mixes and profile statistics. The history stays on this device. If you turn on Friends, your friends see what you play.'**
  String get settingsForYouHistoryFootnote;

  /// Title of the confirmation dialog for deleting the listening history.
  ///
  /// In en, this message translates to:
  /// **'Clear listening history?'**
  String get settingsForYouClearHistoryDialogTitle;

  /// Body of the confirmation dialog for deleting the listening history.
  ///
  /// In en, this message translates to:
  /// **'This clears the listening history this device keeps for the server in use. Your mixes no longer count what you played, and your profile statistics start again from zero. This cannot be undone.'**
  String get settingsForYouClearHistoryDialogBody;

  /// Success message shown after the listening history has been deleted.
  ///
  /// In en, this message translates to:
  /// **'Listening history cleared'**
  String get settingsForYouHistoryClearedSnackbar;

  /// A row under the listening history: opens the questions of the first run again
  ///
  /// In en, this message translates to:
  /// **'Recalibrate the mixes'**
  String get tasteAgainTitle;

  /// Under "Recalibrate the mixes"
  ///
  /// In en, this message translates to:
  /// **'Choose again the genres, artists and albums you like. Your history stays'**
  String get tasteAgainHint;

  /// The button of "Recalibrate the mixes"
  ///
  /// In en, this message translates to:
  /// **'Recalibrate'**
  String get tasteAgainAction;

  /// Message shown once the questions were answered again
  ///
  /// In en, this message translates to:
  /// **'Your mixes will follow the new choices'**
  String get tasteAgainDone;

  /// Title shown instead of the questions when the library is too small for them
  ///
  /// In en, this message translates to:
  /// **'Nothing to choose from'**
  String get tasteNothingTitle;

  /// Under "Nothing to choose from"
  ///
  /// In en, this message translates to:
  /// **'This library has few artists, and your mixes already draw on all of them.'**
  String get tasteNothingMessage;

  /// Title shown instead of the questions when the server did not answer
  ///
  /// In en, this message translates to:
  /// **'The library could not be read'**
  String get tasteFailedTitle;

  /// App version, shown on the About page and as the subtitle of the About tile on the Settings root.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String settingsInfoVersion(String version);

  /// Tooltip of the About page action that opens the licenses list.
  ///
  /// In en, this message translates to:
  /// **'Open source licences'**
  String get settingsInfoOpenSourceLicenses;

  /// Under the version on the About page: who makes the app.
  ///
  /// In en, this message translates to:
  /// **'By {name}'**
  String settingsInfoBy(String name);

  /// Button on the About page: opens the list of changes in the browser.
  ///
  /// In en, this message translates to:
  /// **'What\'s new'**
  String get settingsInfoNews;

  /// Tile on the About page: the project's page.
  ///
  /// In en, this message translates to:
  /// **'Code'**
  String get settingsInfoCode;

  /// Under settingsInfoCode.
  ///
  /// In en, this message translates to:
  /// **'On GitHub, for anyone to read'**
  String get settingsInfoCodeHint;

  /// Tile on the About page.
  ///
  /// In en, this message translates to:
  /// **'Report a problem'**
  String get settingsInfoIssue;

  /// Under settingsInfoIssue.
  ///
  /// In en, this message translates to:
  /// **'Opens a page on GitHub'**
  String get settingsInfoIssueHint;

  /// Tile on the About page: the user's guide.
  ///
  /// In en, this message translates to:
  /// **'Guide'**
  String get settingsInfoGuide;

  /// Under settingsInfoGuide.
  ///
  /// In en, this message translates to:
  /// **'How to use each part'**
  String get settingsInfoGuideHint;

  /// Title of the last group on the About page.
  ///
  /// In en, this message translates to:
  /// **'More'**
  String get settingsInfoMore;

  /// Title of the error when no browser opened.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the page'**
  String get settingsInfoPageFailed;

  /// Privacy in short, one of four.
  ///
  /// In en, this message translates to:
  /// **'Nothing goes to the author'**
  String get privacyNothing;

  /// Under privacyNothing.
  ///
  /// In en, this message translates to:
  /// **'No Flumael account, no advertising'**
  String get privacyNothingHint;

  /// Privacy in short, one of four.
  ///
  /// In en, this message translates to:
  /// **'Passwords stay here'**
  String get privacyKeys;

  /// Under privacyKeys.
  ///
  /// In en, this message translates to:
  /// **'In this device\'s keychain'**
  String get privacyKeysHint;

  /// Privacy in short, one of four.
  ///
  /// In en, this message translates to:
  /// **'Others, only if you want'**
  String get privacyOthers;

  /// Under privacyOthers.
  ///
  /// In en, this message translates to:
  /// **'Friends, rooms and Discord are yours to turn on'**
  String get privacyOthersHint;

  /// Privacy in short, one of four.
  ///
  /// In en, this message translates to:
  /// **'Erase when you like'**
  String get privacyErase;

  /// Under privacyErase.
  ///
  /// In en, this message translates to:
  /// **'A server with its data, or everything'**
  String get privacyEraseHint;

  /// Row that opens the whole privacy text.
  ///
  /// In en, this message translates to:
  /// **'The full text'**
  String get privacyFull;

  /// Row that opens the privacy policy in the browser.
  ///
  /// In en, this message translates to:
  /// **'Privacy policy on the web'**
  String get privacyOnline;

  /// Copyright line at the bottom of the About page.
  ///
  /// In en, this message translates to:
  /// **'Copyright © 2026 Alessandro Di Ronza'**
  String get settingsInfoCopyright;

  /// App bar title of the open-source licenses page.
  ///
  /// In en, this message translates to:
  /// **'Licences'**
  String get settingsInfoLicensesTitle;

  /// Empty state of the licenses page.
  ///
  /// In en, this message translates to:
  /// **'No licences found'**
  String get settingsInfoNoLicensesFound;

  /// Home screen section title for the most played tracks.
  ///
  /// In en, this message translates to:
  /// **'Most played'**
  String get homeMostPlayed;

  /// Title of Home's error state, shown when every section failed to load from the server.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load Home'**
  String get homeLoadFailedTitle;

  /// Message of Home's error state, under homeLoadFailedTitle, above a Retry button.
  ///
  /// In en, this message translates to:
  /// **'The server isn\'t responding. Check the connection and try again.'**
  String get homeLoadFailedMessage;

  /// Title of Home when the server in use has no music.
  ///
  /// In en, this message translates to:
  /// **'No music here yet'**
  String get homeNoMusicTitle;

  /// Under homeNoMusicTitle. No full stop.
  ///
  /// In en, this message translates to:
  /// **'Once there is some, you\'ll find it here'**
  String get homeNoMusicMessage;

  /// Second button under homeNoMusicTitle: chooses another library of the server in use.
  ///
  /// In en, this message translates to:
  /// **'Change library'**
  String get homeChangeLibrary;

  /// Title of Home when the user turned all its sections off.
  ///
  /// In en, this message translates to:
  /// **'You\'ve hidden every section'**
  String get homeAllHiddenTitle;

  /// Title of Home when the sections the user kept are all empty, but there is music.
  ///
  /// In en, this message translates to:
  /// **'Nothing to show yet'**
  String get homeNothingTitle;

  /// Button on a Home with nothing on it: opens the settings of Home's sections.
  ///
  /// In en, this message translates to:
  /// **'Choose what to show'**
  String get homeChooseSections;

  /// Title shown in the search results area when the server could not answer the search.
  ///
  /// In en, this message translates to:
  /// **'Search failed'**
  String get searchFailedTitle;

  /// Message under searchFailedTitle, above a Retry button.
  ///
  /// In en, this message translates to:
  /// **'The server isn\'t responding. Try again.'**
  String get searchFailedMessage;

  /// Announced to a screen reader when a search's results arrive, while the focus stays in the search field.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 result} other{{count} results}}'**
  String searchResultsCount(int count);

  /// The one line of a search that found nothing, naming the query that was run. No full stop.
  ///
  /// In en, this message translates to:
  /// **'No results for “{query}”'**
  String searchNoResultsMessage(String query);

  /// Under searchNoResultsMessage, above the last searches. No full stop.
  ///
  /// In en, this message translates to:
  /// **'Check how it\'s spelt'**
  String get searchNoResultsHint;

  /// Heading above the single most relevant search result.
  ///
  /// In en, this message translates to:
  /// **'Best match'**
  String get searchBestMatch;

  /// App bar title of the search results screen, e.g. 'Albums for "blue"'.
  ///
  /// In en, this message translates to:
  /// **'{category} for “{query}”'**
  String searchResultsForQuery(String category, String query);

  /// Shown when a For You detail screen is opened for a mix that has aged out of the feed.
  ///
  /// In en, this message translates to:
  /// **'This mix is no longer available'**
  String get forYouMixUnavailable;

  /// Number of artists in the library, shown as the Artists screen subtitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 artist} other{{count} artists}}'**
  String libraryArtistCount(int count);

  /// Number of playlists in the library, shown as the Playlists screen subtitle.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 playlist} other{{count} playlists}}'**
  String libraryPlaylistCount(int count);

  /// Empty-state title on the Albums screen and on an artist's album list.
  ///
  /// In en, this message translates to:
  /// **'No albums found'**
  String get libraryNoAlbumsFound;

  /// Empty-state title on the Artists screen.
  ///
  /// In en, this message translates to:
  /// **'No artists found'**
  String get libraryNoArtistsFound;

  /// Empty-state title on the Songs screen.
  ///
  /// In en, this message translates to:
  /// **'No songs found'**
  String get libraryNoSongsFound;

  /// Empty-state title on the Genres screen.
  ///
  /// In en, this message translates to:
  /// **'No genres found'**
  String get libraryNoGenresFound;

  /// Empty-state title on the Downloads screen.
  ///
  /// In en, this message translates to:
  /// **'No downloaded albums'**
  String get libraryNoDownloadsYet;

  /// Empty-state body on the Downloads screen.
  ///
  /// In en, this message translates to:
  /// **'Albums you download will appear here and stay available offline.'**
  String get libraryNoDownloadsMessage;

  /// Empty-state title shown when a downloaded album's snapshot is missing.
  ///
  /// In en, this message translates to:
  /// **'Album not downloaded'**
  String get libraryAlbumNotOffline;

  /// Empty-state body shown when a downloaded album's snapshot is missing.
  ///
  /// In en, this message translates to:
  /// **'To play it without a connection, download it while the server is available.'**
  String get libraryAlbumNotOfflineMessage;

  /// Empty-state title on an album detail screen with no tracks.
  ///
  /// In en, this message translates to:
  /// **'No songs found'**
  String get libraryNoTracksFound;

  /// Empty-state body on an album detail screen with no tracks.
  ///
  /// In en, this message translates to:
  /// **'This album has no songs.'**
  String get libraryNoTracksInAlbumMessage;

  /// Empty-state body on an artist detail screen with no albums.
  ///
  /// In en, this message translates to:
  /// **'This artist has no albums.'**
  String get libraryNoAlbumsInArtistMessage;

  /// Empty-state title on a playlist detail screen with no tracks.
  ///
  /// In en, this message translates to:
  /// **'No songs yet'**
  String get libraryNoTracksYet;

  /// Empty-state body on a playlist detail screen with no tracks.
  ///
  /// In en, this message translates to:
  /// **'Add songs to this playlist from the library.'**
  String get libraryNoTracksInPlaylistMessage;

  /// Tooltip of the add button on the Playlists screen and title of the create-playlist dialog.
  ///
  /// In en, this message translates to:
  /// **'Create playlist'**
  String get libraryCreatePlaylist;

  /// Title in the Library's Playlists when the user has made none.
  ///
  /// In en, this message translates to:
  /// **'No playlists'**
  String get libraryNoPlaylists;

  /// Under libraryNoPlaylists. No full stop.
  ///
  /// In en, this message translates to:
  /// **'Make one with the songs you want'**
  String get libraryNoPlaylistsMessage;

  /// Button under libraryNoPlaylists: opens the create-playlist dialog.
  ///
  /// In en, this message translates to:
  /// **'New playlist'**
  String get libraryNewPlaylist;

  /// Hint text of the name field in the create- and rename-playlist dialogs.
  ///
  /// In en, this message translates to:
  /// **'Playlist name'**
  String get libraryPlaylistNameHint;

  /// Header separating the tracks of one disc from another on a multi-disc album detail screen.
  ///
  /// In en, this message translates to:
  /// **'Disc {number}'**
  String libraryDiscNumber(int number);

  /// What a streaming or download quality uses at most in an hour of music.
  ///
  /// In en, this message translates to:
  /// **'{quality}, up to {size} an hour'**
  String settingsQualityUse(String quality, String size);

  /// What the Max quality does.
  ///
  /// In en, this message translates to:
  /// **'The file as it is, not converted'**
  String get settingsQualityAsIs;

  /// Settings row and picker title for the quality of downloaded tracks.
  ///
  /// In en, this message translates to:
  /// **'Download quality'**
  String get settingsPlaybackDownloadQualityTitle;

  /// Section header above the server-side transcoding rows.
  ///
  /// In en, this message translates to:
  /// **'Transcoding'**
  String get settingsPlaybackTranscodingSection;

  /// Settings row and picker title for the streaming container (DASH or HLS).
  ///
  /// In en, this message translates to:
  /// **'Transcoding container'**
  String get settingsPlaybackTranscodingContainerTitle;

  /// Settings row and picker title for the audio codec the server transcodes to.
  ///
  /// In en, this message translates to:
  /// **'Transcoding codec'**
  String get settingsPlaybackTranscodingCodecTitle;

  /// Subtitle of the transcoding codec row.
  ///
  /// In en, this message translates to:
  /// **'Preferred format when the server converts a song'**
  String get settingsPlaybackTranscodingCodecSubtitle;

  /// Settings row and picker title for the bitrate the server transcodes to.
  ///
  /// In en, this message translates to:
  /// **'Transcoding bitrate'**
  String get settingsPlaybackTranscodingBitrateTitle;

  /// Under the Pitch slider: the unit it moves in.
  ///
  /// In en, this message translates to:
  /// **'In semitones'**
  String get settingsPlaybackPitchSubtitle;

  /// Under Transcoding bitrate while it is on Auto.
  ///
  /// In en, this message translates to:
  /// **'Follows the quality chosen above'**
  String get settingsPlaybackTranscodingBitrateAuto;

  /// Under Transcoding bitrate when a number is chosen: it only lowers the quality.
  ///
  /// In en, this message translates to:
  /// **'At most {bitrate}, whatever the quality'**
  String settingsPlaybackTranscodingBitrateCeiling(String bitrate);

  /// Message when the output device chosen in the settings is unplugged or missing.
  ///
  /// In en, this message translates to:
  /// **'The audio device you chose is not connected. The system\'s is in use instead.'**
  String get outputDeviceGone;

  /// Section header above the lyrics rows on the Playback page.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get settingsPlaybackLyricsSection;

  /// Title of the row choosing how a translated lyrics file is displayed.
  ///
  /// In en, this message translates to:
  /// **'Translation'**
  String get settingsPlaybackLyricsTranslationTitle;

  /// Subtitle of the lyrics translation row: a monolingual file looks the same whatever is chosen.
  ///
  /// In en, this message translates to:
  /// **'For lyrics that include a translation'**
  String get settingsPlaybackLyricsTranslationSubtitle;

  /// Button over the synced lyrics, and the heading of its card: shows them earlier or later.
  ///
  /// In en, this message translates to:
  /// **'Move the lyrics'**
  String get lyricsShiftTitle;

  /// Tooltip of the minus that shows the lyrics half a second earlier.
  ///
  /// In en, this message translates to:
  /// **'Earlier'**
  String get lyricsShiftEarlier;

  /// Tooltip of the plus that shows the lyrics half a second later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get lyricsShiftLater;

  /// How much later the lyrics are shown, in seconds, with its sign: +0.5 s.
  ///
  /// In en, this message translates to:
  /// **'{seconds} s'**
  String lyricsShiftBy(String seconds);

  /// Under the figure of lyricsShiftTitle.
  ///
  /// In en, this message translates to:
  /// **'For this song, on this device'**
  String get lyricsShiftNote;

  /// Lyrics translation option: never show the translation.
  ///
  /// In en, this message translates to:
  /// **'Hidden'**
  String get lyricsTranslationHidden;

  /// Lyrics translation option: show the translation smaller beneath the original line.
  ///
  /// In en, this message translates to:
  /// **'Under each line'**
  String get lyricsTranslationBelow;

  /// Lyrics translation option: show the translation in place of the original words.
  ///
  /// In en, this message translates to:
  /// **'Instead of the original'**
  String get lyricsTranslationReplace;

  /// Subtitle of the ReplayGain mode control.
  ///
  /// In en, this message translates to:
  /// **'Same volume for every song'**
  String get settingsPlaybackReplayGainModeSubtitle;

  /// Slider for the gain applied before ReplayGain normalization.
  ///
  /// In en, this message translates to:
  /// **'Preamp'**
  String get settingsPlaybackReplayGainPreampTitle;

  /// Slider for the gain used when a track carries no ReplayGain tags.
  ///
  /// In en, this message translates to:
  /// **'Fallback gain'**
  String get settingsPlaybackReplayGainFallbackTitle;

  /// Switch permitting clipping while ReplayGain normalizes.
  ///
  /// In en, this message translates to:
  /// **'Allow clipping'**
  String get settingsPlaybackReplayGainClipTitle;

  /// Settings row and picker title for the output sample rate.
  ///
  /// In en, this message translates to:
  /// **'Sample rate'**
  String get settingsPlaybackSampleRateTitle;

  /// Section header above the audio output device rows.
  ///
  /// In en, this message translates to:
  /// **'Output device'**
  String get settingsPlaybackOutputDeviceSection;

  /// Switch that takes exclusive control of the audio device.
  ///
  /// In en, this message translates to:
  /// **'Exclusive audio mode'**
  String get settingsPlaybackExclusiveModeTitle;

  /// Subtitle of the audio exclusive mode switch.
  ///
  /// In en, this message translates to:
  /// **'Sends the sound to the device without the system mixer, for bit-perfect output'**
  String get settingsPlaybackExclusiveModeSubtitle;

  /// Slider for the playback rate multiplier.
  ///
  /// In en, this message translates to:
  /// **'Playback speed'**
  String get settingsPlaybackSpeedTitle;

  /// Switch enabling the headphone crossfeed filter. Crossfeed is an audio term of art.
  ///
  /// In en, this message translates to:
  /// **'Natural headphones'**
  String get settingsPlaybackCrossfeedTitle;

  /// Subtitle of the crossfeed switch.
  ///
  /// In en, this message translates to:
  /// **'Each ear hears a little of the other side, as with speakers'**
  String get settingsPlaybackCrossfeedSubtitle;

  /// Switch that downmixes stereo to a single channel.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get settingsPlaybackMonoTitle;

  /// Subtitle of the mono output switch.
  ///
  /// In en, this message translates to:
  /// **'The same sound on both sides'**
  String get settingsPlaybackMonoSubtitle;

  /// Switch enabling the dynamic range compressor.
  ///
  /// In en, this message translates to:
  /// **'Night listening'**
  String get settingsPlaybackCompressorTitle;

  /// Subtitle of the compressor switch.
  ///
  /// In en, this message translates to:
  /// **'Makes quiet sounds louder and loud sounds quieter'**
  String get settingsPlaybackCompressorSubtitle;

  /// Slider for the compressor threshold, in dB.
  ///
  /// In en, this message translates to:
  /// **'Threshold'**
  String get settingsPlaybackCompressorThresholdTitle;

  /// Slider for the compression ratio.
  ///
  /// In en, this message translates to:
  /// **'Ratio'**
  String get settingsPlaybackCompressorRatioTitle;

  /// Slider for the compressor attack time, in milliseconds.
  ///
  /// In en, this message translates to:
  /// **'Attack'**
  String get settingsPlaybackCompressorAttackTitle;

  /// Slider for the compressor release time, in milliseconds.
  ///
  /// In en, this message translates to:
  /// **'Release'**
  String get settingsPlaybackCompressorReleaseTitle;

  /// Switch enabling EBU R128 loudness normalization.
  ///
  /// In en, this message translates to:
  /// **'Steady volume'**
  String get settingsPlaybackLoudnessTitle;

  /// Subtitle of the loudness normalization switch. EBU R128 is a standard name.
  ///
  /// In en, this message translates to:
  /// **'Keeps the quiet and loud parts of a song at the same level'**
  String get settingsPlaybackLoudnessSubtitle;

  /// Slider for the integrated loudness target, in LUFS.
  ///
  /// In en, this message translates to:
  /// **'Integrated loudness'**
  String get settingsPlaybackLoudnessIntegratedTitle;

  /// Slider for the maximum true-peak level, in dBTP.
  ///
  /// In en, this message translates to:
  /// **'True peak'**
  String get settingsPlaybackLoudnessTruePeakTitle;

  /// Slider for the target loudness range, in LU.
  ///
  /// In en, this message translates to:
  /// **'Loudness range'**
  String get settingsPlaybackLoudnessRangeTitle;

  /// Switch enabling the stereo widening filter.
  ///
  /// In en, this message translates to:
  /// **'Wider stereo'**
  String get settingsPlaybackStereoTitle;

  /// Subtitle of the stereo widening switch.
  ///
  /// In en, this message translates to:
  /// **'Moves left and right further apart'**
  String get settingsPlaybackStereoSubtitle;

  /// Slider for the stereo widening amount.
  ///
  /// In en, this message translates to:
  /// **'Width'**
  String get settingsPlaybackStereoWidthTitle;

  /// Switch enabling the crystalizer filter.
  ///
  /// In en, this message translates to:
  /// **'More detail'**
  String get settingsPlaybackCrystalizerTitle;

  /// Subtitle of the crystalizer switch.
  ///
  /// In en, this message translates to:
  /// **'Makes the start of each sound sharper'**
  String get settingsPlaybackCrystalizerSubtitle;

  /// Slider for the crystalizer strength.
  ///
  /// In en, this message translates to:
  /// **'Intensity'**
  String get settingsPlaybackCrystalizerIntensityTitle;

  /// Tooltip of the per-row button that renames a user equalizer preset.
  ///
  /// In en, this message translates to:
  /// **'Rename preset'**
  String get settingsPlaybackRenamePresetTooltip;

  /// Tooltip of the per-row button that deletes a user equalizer preset.
  ///
  /// In en, this message translates to:
  /// **'Delete preset'**
  String get settingsPlaybackDeletePresetTooltip;

  /// Title of the confirmation dialog for deleting an equalizer preset.
  ///
  /// In en, this message translates to:
  /// **'Delete the preset?'**
  String get settingsPlaybackDeletePresetTitle;

  /// Body of the confirmation dialog for deleting an equalizer preset. The name is user-entered preset data and is not translated.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will be deleted. This cannot be undone.'**
  String settingsPlaybackDeletePresetMessage(String name);

  /// Title of the dialog that creates an equalizer preset.
  ///
  /// In en, this message translates to:
  /// **'New preset'**
  String get settingsPlaybackNewPresetTitle;

  /// Title of the dialog that renames an equalizer preset.
  ///
  /// In en, this message translates to:
  /// **'Rename preset'**
  String get settingsPlaybackRenamePresetTitle;

  /// Hint text of the equalizer preset name field, in both the create and rename dialogs.
  ///
  /// In en, this message translates to:
  /// **'Preset name'**
  String get settingsPlaybackPresetNameHint;

  /// Placeholder title shown in the mini-player and the full player where the track name would go, when the queue is empty.
  ///
  /// In en, this message translates to:
  /// **'No song playing'**
  String get playerNoTrackPlaying;

  /// Empty state of the lyrics view when the track carries no lyrics tag.
  ///
  /// In en, this message translates to:
  /// **'Lyrics not available'**
  String get playerLyricsNotAvailable;

  /// Empty state of the queue view in the player sheet.
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get playerQueueEmpty;

  /// Tooltip for the heart button in the full player when the current track is not favourited.
  ///
  /// In en, this message translates to:
  /// **'Add to favourites'**
  String get playerAddToFavorites;

  /// Tooltip for the heart button in the full player when the current track is already favourited.
  ///
  /// In en, this message translates to:
  /// **'Remove from favourites'**
  String get playerRemoveFromFavorites;

  /// Player sheet bottom bar control that switches to the lyrics view.
  ///
  /// In en, this message translates to:
  /// **'Lyrics'**
  String get playerLyrics;

  /// Player sheet bottom bar control that opens the track info sheet.
  ///
  /// In en, this message translates to:
  /// **'Info'**
  String get playerInfo;

  /// Player sheet bottom bar control that switches to the queue view.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get playerQueue;

  /// Accessibility label for the large cover in the full player. Names the release the cover belongs to, falling back to the track title when the backend gave us no album.
  ///
  /// In en, this message translates to:
  /// **'Album cover: {name}'**
  String playerAlbumArtworkLabel(String name);

  /// Title of the confirmation dialog shown before cancelling a running library scan.
  ///
  /// In en, this message translates to:
  /// **'Stop indexing?'**
  String get settingsServersStopIndexingConfirmTitle;

  /// Body of the stop-indexing confirmation dialog.
  ///
  /// In en, this message translates to:
  /// **'Songs already indexed stay in the library.'**
  String get settingsServersStopIndexingConfirmMessage;

  /// Same setting as Folder Images, worded for the page that adds a Samba server, where the choice is made for the first time.
  ///
  /// In en, this message translates to:
  /// **'Prefer covers in folders'**
  String get settingsServersPreferFolderImages;

  /// Explanation under the Prefer Folder Images switch. cover.jpg and folder.jpg are literal file names and must stay as they are.
  ///
  /// In en, this message translates to:
  /// **'Use cover.jpg or folder.jpg instead of the covers inside the audio files'**
  String get settingsServersPreferFolderImagesSubtitle;

  /// Title of the picker that attaches the app to one library of a Plex or Jellyfin server.
  ///
  /// In en, this message translates to:
  /// **'Choose music library'**
  String get settingsServersChooseLibraryTitle;

  /// Error shown when the user tries to change the library of a server that reports none.
  ///
  /// In en, this message translates to:
  /// **'No libraries on this server'**
  String get settingsServersNoLibrariesOnServer;

  /// What to do when a server has no library, under settingsServersNoLibrariesOnServer.
  ///
  /// In en, this message translates to:
  /// **'Create a music library on the server, then try again.'**
  String get settingsServersNoLibrariesWhy;

  /// Kind of a remote library, shown under its name in the library picker. Music libraries are the only selectable kind.
  ///
  /// In en, this message translates to:
  /// **'Music'**
  String get settingsServersLibraryTypeMusic;

  /// Kind of a remote library, shown under its name in the library picker.
  ///
  /// In en, this message translates to:
  /// **'Movies'**
  String get settingsServersLibraryTypeMovies;

  /// Kind of a remote library, shown under its name in the library picker.
  ///
  /// In en, this message translates to:
  /// **'TV shows'**
  String get settingsServersLibraryTypeTvShows;

  /// Kind of a remote library, shown under its name in the library picker.
  ///
  /// In en, this message translates to:
  /// **'Photos'**
  String get settingsServersLibraryTypePhotos;

  /// Kind of a remote library, shown under its name in the library picker.
  ///
  /// In en, this message translates to:
  /// **'Books'**
  String get settingsServersLibraryTypeBooks;

  /// Kind of a remote library the app does not recognise, shown under its name in the library picker.
  ///
  /// In en, this message translates to:
  /// **'Other'**
  String get settingsServersLibraryTypeOther;

  /// Title of the Samba browser while it is listing the shares of a server.
  ///
  /// In en, this message translates to:
  /// **'Choose share'**
  String get settingsServersChooseShareTitle;

  /// Error shown when the Samba login form is submitted with an empty host field.
  ///
  /// In en, this message translates to:
  /// **'Enter the address'**
  String get settingsServersHostRequired;

  /// Error shown when the local-folder form is submitted with an empty path field.
  ///
  /// In en, this message translates to:
  /// **'Choose a folder'**
  String get settingsServersPathRequired;

  /// Error shown when the chosen folder or share is already registered as a server.
  ///
  /// In en, this message translates to:
  /// **'This folder is already added'**
  String get settingsServersFolderAlreadyAdded;

  /// Error when a folder of the device is added or read again and Android's permission for audio files was refused.
  ///
  /// In en, this message translates to:
  /// **'Flumael can\'t read your music. Allow access to audio files in Android\'s settings.'**
  String get settingsServersAudioAccess;

  /// Error shown when a Samba server rejects the supplied credentials.
  ///
  /// In en, this message translates to:
  /// **'Wrong username or password'**
  String get settingsServersSmbAuthFailed;

  /// Error shown when a Samba server does not answer in time.
  ///
  /// In en, this message translates to:
  /// **'The server isn\'t responding. Check the address.'**
  String get settingsServersSmbTimeout;

  /// Error shown when a Samba host cannot be reached at all.
  ///
  /// In en, this message translates to:
  /// **'The server isn\'t responding. Check the address and the network.'**
  String get settingsServersSmbUnreachable;

  /// Text field for the account name used to sign in to a server.
  ///
  /// In en, this message translates to:
  /// **'Username'**
  String get settingsServersUsernameField;

  /// Text field for the account password used to sign in to a server. Also its own placeholder text.
  ///
  /// In en, this message translates to:
  /// **'Password'**
  String get settingsServersPasswordField;

  /// Accessibility label for the eye button while the password is masked.
  ///
  /// In en, this message translates to:
  /// **'Show password'**
  String get settingsServersShowPassword;

  /// Accessibility label for the eye button while the password is visible.
  ///
  /// In en, this message translates to:
  /// **'Hide password'**
  String get settingsServersHidePassword;

  /// Button that opens the folder picker to replace a server's already-chosen folder or share.
  ///
  /// In en, this message translates to:
  /// **'Change folder'**
  String get settingsServersChangeFolder;

  /// Button beside the name of the library in use, on a Plex or Jellyfin server: opens the library picker.
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get settingsServersChange;

  /// Button beside when a network share or a folder was last indexed: reads it again.
  ///
  /// In en, this message translates to:
  /// **'Update'**
  String get settingsServersUpdate;

  /// Context menu entry that plays every track of a playlist.
  ///
  /// In en, this message translates to:
  /// **'Play playlist'**
  String get menuPlayPlaylist;

  /// Context menu entry that plays every track by an artist.
  ///
  /// In en, this message translates to:
  /// **'Play artist'**
  String get menuPlayArtist;

  /// Context menu entry that plays every track in a genre.
  ///
  /// In en, this message translates to:
  /// **'Play genre'**
  String get menuPlayGenre;

  /// Context menu entry that plays every track of an album.
  ///
  /// In en, this message translates to:
  /// **'Play album'**
  String get menuPlayAlbum;

  /// Context menu entry that inserts the track right after the current one.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get menuPlayNext;

  /// Context menu entry that appends the track(s) to the end of the queue.
  ///
  /// In en, this message translates to:
  /// **'Add to queue'**
  String get menuPlayLast;

  /// Context menu entry that opens the track info sheet.
  ///
  /// In en, this message translates to:
  /// **'View details'**
  String get menuViewDetails;

  /// Context menu entry that navigates to the playlist detail screen.
  ///
  /// In en, this message translates to:
  /// **'Open playlist'**
  String get menuOpenPlaylist;

  /// Context menu entry that navigates to the artist detail screen.
  ///
  /// In en, this message translates to:
  /// **'Open artist'**
  String get menuOpenArtist;

  /// Context menu entry that navigates to the genre detail screen.
  ///
  /// In en, this message translates to:
  /// **'Open genre'**
  String get menuOpenGenre;

  /// Context menu entry that opens the add-to-playlist sheet.
  ///
  /// In en, this message translates to:
  /// **'Add to playlist'**
  String get menuAddToPlaylist;

  /// Context menu entry that removes the track from the playlist being viewed.
  ///
  /// In en, this message translates to:
  /// **'Remove from playlist'**
  String get menuRemoveFromPlaylist;

  /// Context menu entry that aborts an in-progress track download.
  ///
  /// In en, this message translates to:
  /// **'Cancel download'**
  String get menuCancelDownload;

  /// Context menu entry that deletes the offline copy of a track.
  ///
  /// In en, this message translates to:
  /// **'Remove download'**
  String get menuRemoveDownload;

  /// Context menu entry that deletes the playlist.
  ///
  /// In en, this message translates to:
  /// **'Delete playlist'**
  String get menuDeletePlaylist;

  /// Header of the menu group that picks the library sort field.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get menuSortBy;

  /// Header of the menu group that picks ascending or descending order.
  ///
  /// In en, this message translates to:
  /// **'Order'**
  String get menuOrder;

  /// Library sort option: alphabetically by name.
  ///
  /// In en, this message translates to:
  /// **'Name'**
  String get menuSortName;

  /// Library sort option: by the date the item was added to the library.
  ///
  /// In en, this message translates to:
  /// **'Date added'**
  String get menuSortDateAdded;

  /// Library sort option: by play count, highest first.
  ///
  /// In en, this message translates to:
  /// **'Most played'**
  String get menuSortMostPlayed;

  /// Library sort option: by the most recent play, newest first.
  ///
  /// In en, this message translates to:
  /// **'Recently played'**
  String get menuSortRecentlyPlayed;

  /// Library sort option: shuffled order.
  ///
  /// In en, this message translates to:
  /// **'Random'**
  String get menuSortRandom;

  /// Sort direction, for names.
  ///
  /// In en, this message translates to:
  /// **'From A to Z'**
  String get menuOrderFromA;

  /// Sort direction, for names.
  ///
  /// In en, this message translates to:
  /// **'From Z to A'**
  String get menuOrderFromZ;

  /// Sort direction, for a year or the day something was added.
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get menuOrderNewest;

  /// Sort direction, for a year or the day something was added.
  ///
  /// In en, this message translates to:
  /// **'Oldest first'**
  String get menuOrderOldest;

  /// Sort direction, for how many times something was played.
  ///
  /// In en, this message translates to:
  /// **'Most played first'**
  String get menuOrderMostPlayed;

  /// Sort direction, for how many times something was played.
  ///
  /// In en, this message translates to:
  /// **'Least played first'**
  String get menuOrderLeastPlayed;

  /// Sort direction, for when something was last played.
  ///
  /// In en, this message translates to:
  /// **'Latest play first'**
  String get menuOrderLastPlayed;

  /// Sort direction, for when something was last played.
  ///
  /// In en, this message translates to:
  /// **'Longest ago first'**
  String get menuOrderLongUnplayed;

  /// Tooltip of the per-track overflow button; name is the track title.
  ///
  /// In en, this message translates to:
  /// **'More options for {name}'**
  String menuMoreOptionsFor(String name);

  /// Context menu entry that opens the album the track belongs to.
  ///
  /// In en, this message translates to:
  /// **'Go to album'**
  String get menuGoToAlbum;

  /// Snackbar after 'Play next'; count is how many tracks were queued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Plays next} other{{count} songs play next}}'**
  String menuQueuedNext(int count);

  /// Snackbar after 'Add to queue'; count is how many tracks were queued.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added to the queue} other{{count} songs added to the queue}}'**
  String menuQueuedLast(int count);

  /// Title of the error sheet when Play or Shuffle fails; kind is what was to be played.
  ///
  /// In en, this message translates to:
  /// **'{kind, select, song{The song didn\'t start} album{The album didn\'t start} artist{The artist\'s songs didn\'t start} playlist{The playlist didn\'t start} genre{The genre didn\'t start} other{The music didn\'t start}}'**
  String menuPlayFailed(String kind);

  /// Title of the error sheet when adding songs to the queue fails.
  ///
  /// In en, this message translates to:
  /// **'Nothing was added to the queue'**
  String get menuQueueFailed;

  /// Entity menu row: play a radio (an instant mix of related tracks) built from this track, album, artist, genre or playlist.
  ///
  /// In en, this message translates to:
  /// **'Start radio'**
  String get menuStartRadio;

  /// Title of the error sheet when the server could not build a radio.
  ///
  /// In en, this message translates to:
  /// **'The radio didn\'t start'**
  String get menuRadioFailed;

  /// Shown when a radio came back with no tracks.
  ///
  /// In en, this message translates to:
  /// **'No songs found for this radio.'**
  String get menuRadioEmpty;

  /// Title of the error sheet when changing a favourite fails.
  ///
  /// In en, this message translates to:
  /// **'The favourites weren\'t updated'**
  String get menuFavoriteFailed;

  /// Title of the error sheet when the track info cannot be loaded.
  ///
  /// In en, this message translates to:
  /// **'The details didn\'t load'**
  String get menuDetailsFailed;

  /// Title of the delete-playlist confirmation; name is the playlist.
  ///
  /// In en, this message translates to:
  /// **'Delete “{name}”?'**
  String menuDeletePlaylistTitle(String name);

  /// Message of the delete-playlist confirmation.
  ///
  /// In en, this message translates to:
  /// **'The playlist is deleted from the server. Its songs stay in your library.'**
  String get menuDeletePlaylistMessage;

  /// Label of the track-count row in the delete-playlist confirmation.
  ///
  /// In en, this message translates to:
  /// **'Songs in the playlist'**
  String get menuDeletePlaylistTracks;

  /// Menu entry: saves the playlist as an M3U file
  ///
  /// In en, this message translates to:
  /// **'Export playlist'**
  String get menuExportPlaylist;

  /// Title of the error when saving a playlist as a file fails
  ///
  /// In en, this message translates to:
  /// **'The playlist wasn\'t exported'**
  String get menuExportPlaylistFailed;

  /// Message after saving a playlist as a file
  ///
  /// In en, this message translates to:
  /// **'Playlist exported'**
  String get menuPlaylistExported;

  /// Under the figures of a playlist read from an M3U file: it cannot be changed in the app
  ///
  /// In en, this message translates to:
  /// **'This playlist is a file in your library'**
  String get playlistFromFile;

  /// Title of the error sheet when deleting a playlist fails; the playlist reappears.
  ///
  /// In en, this message translates to:
  /// **'The playlist wasn\'t deleted'**
  String get menuDeletePlaylistFailed;

  /// Title of the error sheet when removing songs from a playlist fails.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The song wasn\'t removed from the playlist} other{The songs weren\'t removed from the playlist}}'**
  String menuRemoveFromPlaylistFailed(int count);

  /// Title of the error sheet when adding songs to a playlist fails.
  ///
  /// In en, this message translates to:
  /// **'Nothing was added to the playlist'**
  String get menuAddToPlaylistFailed;

  /// Title of an error: a long list went in only in part.
  ///
  /// In en, this message translates to:
  /// **'{added} of {total} songs were added to “{name}”'**
  String menuAddToPlaylistPartly(int added, int total, String name);

  /// Message after several songs went into one playlist.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song} other{{count} songs}} added to “{name}”'**
  String commonSongsAddedToPlaylist(int count, String name);

  /// Title of the error sheet when the list of songs to download cannot be read.
  ///
  /// In en, this message translates to:
  /// **'The download didn\'t start'**
  String get menuDownloadFailed;

  /// Title of the remove-download confirmation.
  ///
  /// In en, this message translates to:
  /// **'Remove the download?'**
  String get menuRemoveDownloadTitle;

  /// Remove-download confirmation, first sentence, for an album or a playlist.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{“{name}”: 1 song will be removed from this device.} other{“{name}”: {count} songs will be removed from this device.}}'**
  String removeDownloadOf(int count, String name);

  /// Remove-download confirmation for an album or a playlist whose songs all stay, since another download has them.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will leave your downloads.'**
  String removeDownloadNoneGoes(String name);

  /// Remove-download confirmation: how many of its songs stay on this device; under it, which other download has them.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song stays here} other{{count} songs stay here}}'**
  String removeDownloadKept(int count);

  /// Remove-download confirmation: its songs are here because of other downloads, which lose them; under it, which.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It goes from your other downloads too} other{They go from your other downloads too}}'**
  String removeDownloadMissing(int count);

  /// Remove-download confirmation: a downloaded album or playlist that has the same songs, and how many more do.
  ///
  /// In en, this message translates to:
  /// **'{others, plural, =0{Also in “{name}”} =1{Also in “{name}” and in 1 more download} other{Also in “{name}” and in {others} more downloads}}'**
  String removeDownloadAlsoIn(int others, String name);

  /// Remove-download confirmation, first sentence, for one song.
  ///
  /// In en, this message translates to:
  /// **'“{name}” will be removed from this device.'**
  String removeDownloadSong(String name);

  /// Remove-download confirmation, first sentence, for songs picked one by one.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song will be removed from this device.} other{{count} songs will be removed from this device.}}'**
  String removeDownloadSongs(int count);

  /// Remove-download confirmation, last sentence: nothing is deleted from the server.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It stays on the server.} other{They stay on the server.}}'**
  String removeDownloadOnServer(int count);

  /// Remove-download confirmation, last sentence: the songs stay on the shared folder they came from.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{It stays on the share.} other{They stay on the share.}}'**
  String removeDownloadOnShare(int count);

  /// Screen reader action on a row or card that opens its context menu.
  ///
  /// In en, this message translates to:
  /// **'More options'**
  String get menuMoreOptions;

  /// Placeholder of the search field in the add-to-playlist sheet.
  ///
  /// In en, this message translates to:
  /// **'Search playlists'**
  String get commonSearchPlaylistHint;

  /// Button that deletes the offline copies of an album's tracks.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get commonRemove;

  /// Button and menu entry that saves an item for offline playback.
  ///
  /// In en, this message translates to:
  /// **'Download'**
  String get commonDownload;

  /// Shown in the add-to-playlist sheet when the library has no playlists at all.
  ///
  /// In en, this message translates to:
  /// **'No playlists found'**
  String get commonNoPlaylistsFound;

  /// Shown in the add-to-playlist sheet when the search query matched no playlist.
  ///
  /// In en, this message translates to:
  /// **'No playlists match “{query}”'**
  String commonNoPlaylistsMatching(String query);

  /// Snackbar confirming a track was appended to a playlist; name is the playlist name.
  ///
  /// In en, this message translates to:
  /// **'Added to “{name}”'**
  String commonAddedToPlaylist(String name);

  /// Title of the generic failure state in a list or grid view.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the list'**
  String get commonAnErrorOccurred;

  /// Value shown where no explicit target was requested and the server decides.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get commonAuto;

  /// Track info row label for the active equalizer preset.
  ///
  /// In en, this message translates to:
  /// **'Equaliser'**
  String get commonEqualizer;

  /// Row label for the pitch shift in octaves and semitones.
  ///
  /// In en, this message translates to:
  /// **'Pitch'**
  String get commonPitch;

  /// Row label for the headphone crossfeed filter.
  ///
  /// In en, this message translates to:
  /// **'Natural headphones'**
  String get commonCrossfeed;

  /// Row label for the filter that downmixes playback to a single channel.
  ///
  /// In en, this message translates to:
  /// **'Mono'**
  String get commonMonoOutput;

  /// Row label for the dynamic range compressor.
  ///
  /// In en, this message translates to:
  /// **'Night listening'**
  String get commonCompressor;

  /// Abbreviated row label for loudness normalisation. Keep it short — it shares a narrow table column.
  ///
  /// In en, this message translates to:
  /// **'Steady volume'**
  String get commonLoudnessNorm;

  /// Row label for the extra-stereo filter.
  ///
  /// In en, this message translates to:
  /// **'Wider stereo'**
  String get commonStereoWidening;

  /// Row label for the crystalizer filter. This is the filter's proper name — leave untranslated unless the language has an established rendering.
  ///
  /// In en, this message translates to:
  /// **'More detail'**
  String get commonCrystalizer;

  /// Metadata tag label for the track's performing artist.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get commonArtist;

  /// Metadata tag label for the album's credited artist.
  ///
  /// In en, this message translates to:
  /// **'Album artist'**
  String get commonAlbumArtist;

  /// Metadata tag label for the album a track belongs to.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get commonAlbum;

  /// Metadata tag label for the track's genre.
  ///
  /// In en, this message translates to:
  /// **'Genre'**
  String get commonGenre;

  /// Metadata tag label for the production year, and the library sort option of the same name.
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get commonYear;

  /// Metadata tag label for the composer.
  ///
  /// In en, this message translates to:
  /// **'Composer'**
  String get commonComposer;

  /// Button in the conversions dialog that opens the advanced playback settings page.
  ///
  /// In en, this message translates to:
  /// **'Output settings'**
  String get dialogAdvancedSettings;

  /// App bar title of the page that lists downloaded songs per server.
  ///
  /// In en, this message translates to:
  /// **'Downloaded songs'**
  String get settingsStorageOfflineSongsTitle;

  /// Desktop-only app bar button tooltip that reveals the downloaded-songs directory in the OS file manager.
  ///
  /// In en, this message translates to:
  /// **'Open downloads folder'**
  String get settingsStorageOpenOfflineFolder;

  /// Why the folder of the downloads did not open, under settingsStorageFolderFailed: it does not exist yet.
  ///
  /// In en, this message translates to:
  /// **'Nothing is downloaded on this device yet.'**
  String get settingsStorageOfflineFolderNotFound;

  /// Title of the error when the folder of the downloads cannot be shown. Its message is settingsStorageOfflineFolderNotFound.
  ///
  /// In en, this message translates to:
  /// **'The folder didn\'t open'**
  String get settingsStorageFolderFailed;

  /// Title of the confirmation dialog for deleting cached artwork.
  ///
  /// In en, this message translates to:
  /// **'Clear cached covers?'**
  String get settingsStorageClearImageCacheTitle;

  /// Title of the confirmation dialog for deleting every downloaded song.
  ///
  /// In en, this message translates to:
  /// **'Remove all the downloads?'**
  String get settingsStorageDeleteAllTracksTitle;

  /// Empty state title on the per-server downloaded songs page.
  ///
  /// In en, this message translates to:
  /// **'No downloaded songs'**
  String get settingsStorageNoOfflineMusicTitle;

  /// Empty state body on the per-server downloaded songs page.
  ///
  /// In en, this message translates to:
  /// **'Download songs to listen without a connection.'**
  String get settingsStorageNoOfflineMusicMessage;

  /// Badge on a downloaded track whose codec is lossless, shown where a bitrate like "320kbps" would otherwise be.
  ///
  /// In en, this message translates to:
  /// **'lossless'**
  String get settingsStorageLossless;

  /// Menu option that lays a collection out as a grid of cards.
  ///
  /// In en, this message translates to:
  /// **'Grid'**
  String get commonViewGrid;

  /// Menu option that lays a collection out as a vertical list.
  ///
  /// In en, this message translates to:
  /// **'List'**
  String get commonViewList;

  /// Opens the player over the whole window.
  ///
  /// In en, this message translates to:
  /// **'Open player'**
  String get playerOpen;

  /// Between the two times of the player's bar, a light passing over it, while the next track is being loaded ahead. Short.
  ///
  /// In en, this message translates to:
  /// **'Preparing next…'**
  String get playerPreparingNext;

  /// In the player, in place of the artist or between the two times of its bar, while the music holds until the network is back. Short.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the network…'**
  String get playerWaitingForNetwork;

  /// Title of the message shown when the player stopped trying to reach the server and paused.
  ///
  /// In en, this message translates to:
  /// **'The music has stopped'**
  String get playerGaveUpTitle;

  /// Under playerGaveUpTitle, over a button that tries again from the same point of the song.
  ///
  /// In en, this message translates to:
  /// **'The server did not answer for five minutes. Check the network, then try again.'**
  String get playerGaveUpMessage;

  /// Title of the message shown when Play was pressed and the song did not open, so that nothing plays.
  ///
  /// In en, this message translates to:
  /// **'The song couldn\'t be played'**
  String get playerNotOpenedTitle;

  /// Under playerNotOpenedTitle, over a button that tries again. The state it points to is settingsServersChooseAgain.
  ///
  /// In en, this message translates to:
  /// **'It didn\'t open. If it is in a folder on this device, check under Server, in the settings, whether the folder has to be chosen again.'**
  String get playerNotOpenedMessage;

  /// Message, with an Undo button, after Play put other songs in the place of a queue the user had made up by hand.
  ///
  /// In en, this message translates to:
  /// **'Your queue was replaced'**
  String get queueReplaced;

  /// On the edge of the open player's sheet, on a phone: the track that plays after this one.
  ///
  /// In en, this message translates to:
  /// **'Next: {title}'**
  String playerNextTrack(String title);

  /// What the sheet at the bottom of a phone's open player holds: said by its edge to a screen reader, and shown when nothing plays next.
  ///
  /// In en, this message translates to:
  /// **'Lyrics, queue and info'**
  String get playerPages;

  /// Heading above the next track in the expanded player.
  ///
  /// In en, this message translates to:
  /// **'Up next'**
  String get playerUpNext;

  /// Screen-reader label of the progress/seek bar; its value is the elapsed time.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get playerSeekPosition;

  /// Screen-reader action (and Alt+Up) on a song in the queue: moves it one place earlier.
  ///
  /// In en, this message translates to:
  /// **'Move up'**
  String get queueMoveUp;

  /// Screen-reader action (and Alt+Down) on a song in the queue: moves it one place later.
  ///
  /// In en, this message translates to:
  /// **'Move down'**
  String get queueMoveDown;

  /// Section title: the track's tags (artist, album, year…).
  ///
  /// In en, this message translates to:
  /// **'Song'**
  String get trackInfoTrackSection;

  /// Button/tooltip that opens the explanation of the conversion badges.
  ///
  /// In en, this message translates to:
  /// **'Why the sound changes'**
  String get trackInfoAboutConversions;

  /// Info view when nothing is playing.
  ///
  /// In en, this message translates to:
  /// **'Play something to see its audio details.'**
  String get trackInfoNothingPlaying;

  /// Signal-path station: the active audio effects.
  ///
  /// In en, this message translates to:
  /// **'Effects'**
  String get trackInfoEffects;

  /// Signal-path station: what leaves for the speakers.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get trackInfoOutput;

  /// Group title in the track Info view: what happens to the sound while it plays.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get trackInfoPlaybackGroup;

  /// Title of the sheet that says how the sound of the playing song changes from its file to the speakers.
  ///
  /// In en, this message translates to:
  /// **'From the file to the output'**
  String get conversionTitle;

  /// In the same sheet, over what the file is; beside it is the output.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get conversionFile;

  /// In the same sheet: the value chosen in the settings, such as 192 kHz, that the device refuses.
  ///
  /// In en, this message translates to:
  /// **'{value} is not supported'**
  String conversionRefused(String value);

  /// Under conversionRefused: what the device uses in its place.
  ///
  /// In en, this message translates to:
  /// **'You chose it in the settings, but this device uses {value}.'**
  String conversionRefusedWhy(String value);

  /// In the same sheet: why the server converts the song.
  ///
  /// In en, this message translates to:
  /// **'The file is over the quality you chose, so the server sends a lighter version.'**
  String get conversionServerWhy;

  /// In the same sheet: why the sound was adapted to the device.
  ///
  /// In en, this message translates to:
  /// **'Flumael adapted the sound to what this output takes. There is nothing to do.'**
  String get conversionOutputWhy;

  /// In the same sheet: why the sound changes when a setting asks for it.
  ///
  /// In en, this message translates to:
  /// **'You asked for it in the output settings.'**
  String get conversionSetWhy;

  /// Group title in the track Info view: the file as the server or the disk has it.
  ///
  /// In en, this message translates to:
  /// **'File'**
  String get trackInfoFileGroup;

  /// Row label: the file's codec.
  ///
  /// In en, this message translates to:
  /// **'Format'**
  String get trackInfoFormat;

  /// Row label: bit depth and sample rate.
  ///
  /// In en, this message translates to:
  /// **'Resolution'**
  String get trackInfoResolution;

  /// Row label: the file's bitrate.
  ///
  /// In en, this message translates to:
  /// **'Bitrate'**
  String get trackInfoBitrate;

  /// Row label: the downloaded copy (its format may differ from the server's file).
  ///
  /// In en, this message translates to:
  /// **'Copy on this device'**
  String get trackInfoLocalCopy;

  /// Value of trackInfoEffects when no effect is on.
  ///
  /// In en, this message translates to:
  /// **'None'**
  String get trackInfoNoEffects;

  /// Label of the server a song comes from, by its name.
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get trackInfoServer;

  /// Playback status: the file reaches the output unchanged.
  ///
  /// In en, this message translates to:
  /// **'Bit-perfect'**
  String get trackInfoVerdictBitPerfect;

  /// Playback status: the server converts the file before sending it.
  ///
  /// In en, this message translates to:
  /// **'Converted by the server'**
  String get trackInfoVerdictServer;

  /// Playback status: the audio engine adapted the output to the device on its own.
  ///
  /// In en, this message translates to:
  /// **'Adapted to the device'**
  String get trackInfoVerdictOutput;

  /// Playback status: the output was converted because the user forced a value in the output settings.
  ///
  /// In en, this message translates to:
  /// **'Changed by your settings'**
  String get trackInfoVerdictAsSet;

  /// Playback status: an output value the user forced is refused by the device.
  ///
  /// In en, this message translates to:
  /// **'Setting not supported'**
  String get trackInfoVerdictUnsupported;

  /// Reason under "Converted by the server": the network and its quality limit (e.g. "Mobile data, 128 kbps limit").
  ///
  /// In en, this message translates to:
  /// **'{network}, {quality} limit'**
  String trackInfoReasonNetworkLimit(String network, String quality);

  /// The Wi-Fi network, in the reason a server converts a track.
  ///
  /// In en, this message translates to:
  /// **'Wi-Fi'**
  String get trackInfoNetworkWifi;

  /// The mobile network, in the reason a server converts a track.
  ///
  /// In en, this message translates to:
  /// **'Mobile data'**
  String get trackInfoNetworkMobile;

  /// Reason under "Converted by the server" when it cannot tell which network's limit applies.
  ///
  /// In en, this message translates to:
  /// **'The file exceeds the quality limit'**
  String get trackInfoReasonLimit;

  /// What a conversion did, e.g. "96 kHz to 48 kHz". Stands alone and inside trackInfoReasonDevice and trackInfoReasonAsSet.
  ///
  /// In en, this message translates to:
  /// **'{from} to {to}'**
  String trackInfoChange(String from, String to);

  /// Reason under "Setting not supported": the forced value and the one actually in use.
  ///
  /// In en, this message translates to:
  /// **'Asked for {requested}, using {actual}'**
  String trackInfoReasonUnsupported(String requested, String actual);

  /// Short name of the playback speed effect, on a chip in the track Info view ("Speed, 1.25×").
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get trackInfoEffectSpeed;

  /// The output device when the settings leave it to the system.
  ///
  /// In en, this message translates to:
  /// **'System output'**
  String get trackInfoDeviceDefault;

  /// The output device held in exclusive mode.
  ///
  /// In en, this message translates to:
  /// **'{device}, exclusive'**
  String trackInfoDeviceExclusive(String device);

  /// Row label: stereo, mono, 5.1…
  ///
  /// In en, this message translates to:
  /// **'Channels'**
  String get trackInfoChannels;

  /// Row label: the file's size.
  ///
  /// In en, this message translates to:
  /// **'Size'**
  String get trackInfoSize;

  /// Where: the track plays from the server.
  ///
  /// In en, this message translates to:
  /// **'Streamed from the server'**
  String get trackInfoWhereStreaming;

  /// Where: the track plays from a download.
  ///
  /// In en, this message translates to:
  /// **'Downloaded to this device'**
  String get trackInfoWhereOffline;

  /// Where: a listening room's track, streamed by the host.
  ///
  /// In en, this message translates to:
  /// **'From the room\'s host'**
  String get trackInfoWhereRoom;

  /// Row label: the release date or year.
  ///
  /// In en, this message translates to:
  /// **'Released'**
  String get trackInfoReleased;

  /// Row label: disc and track number.
  ///
  /// In en, this message translates to:
  /// **'Position'**
  String get trackInfoPosition;

  /// Position on the album.
  ///
  /// In en, this message translates to:
  /// **'Disc {disc}, track {track}'**
  String trackInfoDiscTrack(String disc, String track);

  /// Position on the album, no disc number.
  ///
  /// In en, this message translates to:
  /// **'Track {track}'**
  String trackInfoTrackOnly(String track);

  /// Position on the album, no track number.
  ///
  /// In en, this message translates to:
  /// **'Disc {disc}'**
  String trackInfoDiscOnly(String disc);

  /// The server could not give the track's details.
  ///
  /// In en, this message translates to:
  /// **'Details not available'**
  String get trackInfoDetailsUnavailable;

  /// Announced by a button or control while it is busy (screen readers): "Save, Loading".
  ///
  /// In en, this message translates to:
  /// **'Loading…'**
  String get commonLoading;

  /// Switch in Appearance: fewer and shorter animations (pages dissolve instead of moving). Also follows the system setting.
  ///
  /// In en, this message translates to:
  /// **'Reduce motion'**
  String get settingsAppearanceReduceMotion;

  /// Subtitle of the reduce-motion switch.
  ///
  /// In en, this message translates to:
  /// **'Pages fade in instead of moving'**
  String get settingsAppearanceReduceMotionSubtitle;

  /// Heading above the already-played tracks in the player's queue view.
  ///
  /// In en, this message translates to:
  /// **'Played'**
  String get playerPlayed;

  /// Link at the right of a section header that opens the full list.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get commonAll;

  /// What a screen reader says of the player's button, on iPhone and iPad, that opens the system's list of speakers. The output in use follows it.
  ///
  /// In en, this message translates to:
  /// **'Play elsewhere with AirPlay'**
  String get playerAirPlay;

  /// Tooltip of the volume button, and the volume slider's label.
  ///
  /// In en, this message translates to:
  /// **'Volume'**
  String get playerVolume;

  /// Button under a search category that opens the full, paged list.
  ///
  /// In en, this message translates to:
  /// **'Show more'**
  String get searchShowMore;

  /// Server settings: heading over the card of the server currently in use.
  ///
  /// In en, this message translates to:
  /// **'In use'**
  String get settingsServersInUse;

  /// Server settings: heading over the list of the other configured servers.
  ///
  /// In en, this message translates to:
  /// **'Your sources'**
  String get settingsServersYourSources;

  /// Server settings: heading over the four tiles that add a server of each type.
  ///
  /// In en, this message translates to:
  /// **'Add a source'**
  String get settingsServersAddSource;

  /// Shown in place of the active server card after Disconnect.
  ///
  /// In en, this message translates to:
  /// **'No music in use. Choose one here.'**
  String get settingsServersNoneInUse;

  /// Server settings when no server is configured at all.
  ///
  /// In en, this message translates to:
  /// **'You haven\'t added any music yet. Add a source below: Plex, Jellyfin, a shared network folder or a folder on this device.'**
  String get settingsServersNoServersYet;

  /// Button on a server row: switch to this server.
  ///
  /// In en, this message translates to:
  /// **'Use'**
  String get settingsServersUse;

  /// On the page of a Samba/local server that is not in use: switch to it and re-index it.
  ///
  /// In en, this message translates to:
  /// **'Use and update'**
  String get settingsServersUseAndUpdate;

  /// Wipe a Samba/local server's indexed library and read it all again.
  ///
  /// In en, this message translates to:
  /// **'Rebuild from scratch'**
  String get settingsServersRebuild;

  /// Title of the confirmation before a full re-index.
  ///
  /// In en, this message translates to:
  /// **'Rebuild the library from scratch?'**
  String get settingsServersRebuildConfirmTitle;

  /// Confirmation before a full re-index.
  ///
  /// In en, this message translates to:
  /// **'Flumael will read every file of {name} again, which can take a while. Playlists, favourites and play counts are kept.'**
  String settingsServersRebuildConfirmMessage(String name);

  /// Footnote under the indexing group of a server page.
  ///
  /// In en, this message translates to:
  /// **'“Update” reads only new or changed files. “Rebuild” reads them all again.'**
  String get settingsServersIndexingFootnote;

  /// App-bar action on the server settings: ping every server again.
  ///
  /// In en, this message translates to:
  /// **'Check again'**
  String get settingsServersRecheck;

  /// Title of the page where one of the music libraries is chosen.
  ///
  /// In en, this message translates to:
  /// **'Listen from'**
  String get listenFrom;

  /// Title of the libraries that answer, while the one in use does not.
  ///
  /// In en, this message translates to:
  /// **'Meanwhile, listen from'**
  String get listenMeanwhile;

  /// Title of the libraries whose server does not answer.
  ///
  /// In en, this message translates to:
  /// **'Not answering'**
  String get listenAway;

  /// Under the name of the downloads: how many songs, and that they need no server.
  ///
  /// In en, this message translates to:
  /// **'{songs}, always here'**
  String listenDownloaded(String songs);

  /// In the menu of a music library: opens the page of its server.
  ///
  /// In en, this message translates to:
  /// **'Settings of {name}'**
  String listenSettingsOf(String name);

  /// Title of the page when the server in use does not answer.
  ///
  /// In en, this message translates to:
  /// **'{name} is not answering'**
  String settingsServersAway(String name);

  /// Under the title, when the server in use does not answer.
  ///
  /// In en, this message translates to:
  /// **'It may be off, or have another address.'**
  String get settingsServersAwayBody;

  /// Under the title, when the folder in use is not found.
  ///
  /// In en, this message translates to:
  /// **'Its folder isn\'t there now.'**
  String get settingsServersAwayFolder;

  /// Button: gives the server that does not answer another address.
  ///
  /// In en, this message translates to:
  /// **'New address'**
  String get settingsServersNewAddress;

  /// When the folder was last read; the time is under it.
  ///
  /// In en, this message translates to:
  /// **'Read today'**
  String get settingsServersReadToday;

  /// When the folder was last read; the time is under it.
  ///
  /// In en, this message translates to:
  /// **'Read yesterday'**
  String get settingsServersReadYesterday;

  /// The time the folder was last read.
  ///
  /// In en, this message translates to:
  /// **'At {time}'**
  String settingsServersReadAt(String time);

  /// Server status: it answered the last check.
  ///
  /// In en, this message translates to:
  /// **'Answering'**
  String get settingsServersReachable;

  /// Server status: it did not answer the last check.
  ///
  /// In en, this message translates to:
  /// **'Not answering'**
  String get settingsServersUnreachable;

  /// Server status while its reachability check is in flight.
  ///
  /// In en, this message translates to:
  /// **'Checking…'**
  String get settingsServersChecking;

  /// Active server card: which library of the server is played.
  ///
  /// In en, this message translates to:
  /// **'Library “{name}”'**
  String settingsServersLibraryNamed(String name);

  /// When a Samba/local library was last indexed.
  ///
  /// In en, this message translates to:
  /// **'Read today at {time}'**
  String settingsServersIndexedToday(String time);

  /// When a Samba/local library was last indexed.
  ///
  /// In en, this message translates to:
  /// **'Read yesterday at {time}'**
  String settingsServersIndexedYesterday(String time);

  /// When a Samba/local library was last indexed.
  ///
  /// In en, this message translates to:
  /// **'Read on {date}'**
  String settingsServersIndexedOn(String date);

  /// A Samba/local library no reading of which has come to its end.
  ///
  /// In en, this message translates to:
  /// **'Not all read yet'**
  String get settingsServersReadInPart;

  /// Indexing progress, first pass: files are being discovered.
  ///
  /// In en, this message translates to:
  /// **'Looking for files…'**
  String get settingsServersScanning;

  /// Title of a library's row while its files are read again.
  ///
  /// In en, this message translates to:
  /// **'Updating'**
  String get settingsServersUpdating;

  /// How far the reading of a library is, under settingsServersUpdating. Both are formatted numbers.
  ///
  /// In en, this message translates to:
  /// **'{read} of {total} songs'**
  String settingsServersSongsRead(String read, String total);

  /// Indexing progress: audio files found so far.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 found} other{{count} found}}'**
  String settingsServersFilesFound(int count);

  /// Add-a-source tile for Plex.
  ///
  /// In en, this message translates to:
  /// **'You have a Plex account'**
  String get settingsAddPlexHint;

  /// Add-a-source tile for Jellyfin.
  ///
  /// In en, this message translates to:
  /// **'You have a Jellyfin server'**
  String get settingsAddJellyfinHint;

  /// Add-a-source tile for Samba.
  ///
  /// In en, this message translates to:
  /// **'On a NAS or another computer'**
  String get settingsAddSambaHint;

  /// Add-a-source tile for a local folder: its name.
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get settingsAddLocalTitle;

  /// Add-a-source tile for a local folder.
  ///
  /// In en, this message translates to:
  /// **'In a folder you choose'**
  String get settingsAddLocalHint;

  /// Server page: the row that chooses which library of the server to play.
  ///
  /// In en, this message translates to:
  /// **'Music library'**
  String get settingsServerLibraryRow;

  /// Value of the library row when no library was chosen: the first music library is used.
  ///
  /// In en, this message translates to:
  /// **'First music library'**
  String get settingsServerLibraryAuto;

  /// Message of the library choice sheet.
  ///
  /// In en, this message translates to:
  /// **'Choose which library of {name} to listen to.'**
  String settingsServersChooseLibraryMessage(String name);

  /// A server library Flumael cannot play, shown dimmed in the choice sheet.
  ///
  /// In en, this message translates to:
  /// **'{type}, not music'**
  String settingsServersNotMusicLibrary(String type);

  /// Server page: heading over the indexing options (Samba/local).
  ///
  /// In en, this message translates to:
  /// **'Indexing'**
  String get settingsServerIndexingSection;

  /// Server page: heading over name, address and credentials.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get settingsServerAccessSection;

  /// Field: the server's display name.
  ///
  /// In en, this message translates to:
  /// **'Name in Flumael'**
  String get settingsServerNameField;

  /// Field: a Plex/Jellyfin server's URL.
  ///
  /// In en, this message translates to:
  /// **'Server address'**
  String get settingsServerAddressField;

  /// Title of the addresses of one server, on its page.
  ///
  /// In en, this message translates to:
  /// **'Addresses'**
  String get settingsServerAddresses;

  /// Row and sheet that give a server one more address.
  ///
  /// In en, this message translates to:
  /// **'Add an address'**
  String get settingsServerAddAddress;

  /// Under the row that adds an address to a server.
  ///
  /// In en, this message translates to:
  /// **'To reach the same server from outside your home. The first address that answers is used.'**
  String get settingsServerAddAddressBody;

  /// Error: something else, or another server, answers at the address typed.
  ///
  /// In en, this message translates to:
  /// **'“{name}” doesn\'t answer at this address. Check it and try again.'**
  String settingsServerAddressOther(String name);

  /// Error: an address cannot be added while the server is away from the ones it has.
  ///
  /// In en, this message translates to:
  /// **'“{name}” isn\'t responding at the address it has, so the new one can\'t be checked. Try again when it responds.'**
  String settingsServerAddressNotCompared(String name);

  /// Title in the place of a list: the server no longer accepts the sign-in.
  ///
  /// In en, this message translates to:
  /// **'Your session has ended'**
  String get signedOutTitle;

  /// Button under signedOutTitle: goes to the servers in the settings.
  ///
  /// In en, this message translates to:
  /// **'Go to servers'**
  String get signedOutAction;

  /// Samba server page: the share and folder music is read from.
  ///
  /// In en, this message translates to:
  /// **'Shared folder'**
  String get settingsServerShareField;

  /// Snackbar after saving a server's access details.
  ///
  /// In en, this message translates to:
  /// **'Saved'**
  String get settingsServerSaved;

  /// Server page: destructive row.
  ///
  /// In en, this message translates to:
  /// **'Remove this server'**
  String get settingsServerRemoveTitle;

  /// Title of the confirmation before removing a server.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String settingsServerRemoveConfirmTitle(String name);

  /// Confirmation before removing a server.
  ///
  /// In en, this message translates to:
  /// **'Flumael will no longer use this source. To get it back, you\'ll need to add it again.'**
  String get settingsServerRemoveConfirmMessage;

  /// Consequence row when removing a server.
  ///
  /// In en, this message translates to:
  /// **'Downloaded songs'**
  String get settingsServerRemoveDownloads;

  /// Consequence row when removing a server.
  ///
  /// In en, this message translates to:
  /// **'Cached covers'**
  String get settingsServerRemoveCovers;

  /// Consequence row when removing a server.
  ///
  /// In en, this message translates to:
  /// **'Listening history and mixes'**
  String get settingsServerRemoveHistory;

  /// Value of a consequence row: the thing is deleted (no size to give).
  ///
  /// In en, this message translates to:
  /// **'deleted'**
  String get settingsServerRemoveDeleted;

  /// Consequence row when removing a Samba/local server.
  ///
  /// In en, this message translates to:
  /// **'Indexed library'**
  String get settingsServerRemoveIndexed;

  /// Footnote of the remove confirmation.
  ///
  /// In en, this message translates to:
  /// **'Files on the server itself are not touched.'**
  String get settingsServerRemoveFootnote;

  /// Under 'Remove this server' on a server's page: what goes with it, in figures (Plex/Jellyfin). Sizes are already formatted.
  ///
  /// In en, this message translates to:
  /// **'{downloads} of downloads and {covers} of covers will be deleted, along with the listening history'**
  String settingsServerRemoveNote(String downloads, String covers);

  /// Under 'Remove this server' for a Samba/local server: what goes with it, in figures.
  ///
  /// In en, this message translates to:
  /// **'{downloads} of downloads and {covers} of covers will be deleted, along with the indexed library, the playlists and the listening history'**
  String settingsServerRemoveNoteIndexed(String downloads, String covers);

  /// Add-server: next step.
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get settingsAddContinue;

  /// Add-server, library step.
  ///
  /// In en, this message translates to:
  /// **'You can change it later from the server\'s page'**
  String get settingsAddLibraryFootnote;

  /// Add-server, share step, before a share is open.
  ///
  /// In en, this message translates to:
  /// **'Open a share, then the folder that holds your music'**
  String get settingsAddShareHint;

  /// Add-server, share step: where music will be read from.
  ///
  /// In en, this message translates to:
  /// **'Flumael will read music from {path}'**
  String settingsAddSharePath(String path);

  /// Samba folder sheet: pick the folder shown.
  ///
  /// In en, this message translates to:
  /// **'Use this folder'**
  String get settingsAddUseThisFolder;

  /// Add-server (local): the folder field.
  ///
  /// In en, this message translates to:
  /// **'Music folder'**
  String get settingsAddLocalPathField;

  /// Button next to a folder field: open the system folder picker.
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get settingsAddChoose;

  /// Playback settings: heading over the quality ladders.
  ///
  /// In en, this message translates to:
  /// **'Quality'**
  String get settingsPlaybackQualitySection;

  /// Streaming quality on Wi-Fi.
  ///
  /// In en, this message translates to:
  /// **'On Wi-Fi or cable'**
  String get settingsPlaybackWifiTitle;

  /// Streaming quality on mobile data.
  ///
  /// In en, this message translates to:
  /// **'On mobile data'**
  String get settingsPlaybackMobileTitle;

  /// Audio quality: the file as it is on the server, not transcoded. The last step of the quality ladder; as short as the numbers beside it.
  ///
  /// In en, this message translates to:
  /// **'Max'**
  String get qualityMax;

  /// Shown in place of the transcoding options when the server in use does not transcode.
  ///
  /// In en, this message translates to:
  /// **'{name} plays files as they are. These options apply to Plex and Jellyfin.'**
  String settingsPlaybackTranscodingNote(String name);

  /// Shown in place of the transcoding options with no server in use.
  ///
  /// In en, this message translates to:
  /// **'No server in use. These options apply to Plex and Jellyfin.'**
  String get settingsPlaybackTranscodingNoServer;

  /// Description of the Plex-only transcoding container choice.
  ///
  /// In en, this message translates to:
  /// **'The format Plex uses to stream converted songs'**
  String get settingsPlaybackContainerPlexOnly;

  /// Playback settings: heading over the equalizer and output cards.
  ///
  /// In en, this message translates to:
  /// **'Sound'**
  String get settingsPlaybackSoundSection;

  /// Title of the card that opens the equalizer page.
  ///
  /// In en, this message translates to:
  /// **'Equaliser and effects'**
  String get settingsEffectsCardTitle;

  /// Summary under the equalizer card: how the user is listening and how many effects are on.
  ///
  /// In en, this message translates to:
  /// **'{situation}, {count, plural, =0{no effects on} =1{1 effect on} other{{count} effects on}}'**
  String settingsEffectsCardSummary(String situation, int count);

  /// Title of the output page and of the card that opens it.
  ///
  /// In en, this message translates to:
  /// **'Output'**
  String get settingsOutputTitle;

  /// What the output card leads to.
  ///
  /// In en, this message translates to:
  /// **'Device and sample rate'**
  String get settingsOutputCardSummary;

  /// Equalizer page: the equalizer is off.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsEqStateOff;

  /// Chip that creates a new equalizer preset.
  ///
  /// In en, this message translates to:
  /// **'New'**
  String get settingsEqNewPreset;

  /// Chip that opens the preset list to rename, delete and reorder presets.
  ///
  /// In en, this message translates to:
  /// **'Manage'**
  String get settingsEqManagePresets;

  /// Resets the curve to the preset's own values.
  ///
  /// In en, this message translates to:
  /// **'Reset {preset}'**
  String settingsEqReset(String preset);

  /// Error when naming a preset.
  ///
  /// In en, this message translates to:
  /// **'A preset with this name already exists'**
  String get settingsEqPresetExists;

  /// Error when a preset name is empty.
  ///
  /// In en, this message translates to:
  /// **'Give it a name'**
  String get settingsEqPresetEmpty;

  /// Message of the preset management sheet.
  ///
  /// In en, this message translates to:
  /// **'Drag to reorder. Your own presets can be renamed and deleted.'**
  String get settingsEqManageHint;

  /// Equalizer preset name.
  ///
  /// In en, this message translates to:
  /// **'Flat'**
  String get eqPresetFlat;

  /// Equalizer preset name.
  ///
  /// In en, this message translates to:
  /// **'Rock'**
  String get eqPresetRock;

  /// Equalizer preset name.
  ///
  /// In en, this message translates to:
  /// **'Pop'**
  String get eqPresetPop;

  /// Equalizer preset name.
  ///
  /// In en, this message translates to:
  /// **'Jazz'**
  String get eqPresetJazz;

  /// Equalizer preset name.
  ///
  /// In en, this message translates to:
  /// **'Classical'**
  String get eqPresetClassical;

  /// Equalizer preset name.
  ///
  /// In en, this message translates to:
  /// **'Dance'**
  String get eqPresetDance;

  /// Effect card title.
  ///
  /// In en, this message translates to:
  /// **'Speed and pitch'**
  String get settingsSpeedPitchTitle;

  /// Resets an always-on effect card to neutral.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get settingsPedalReset;

  /// ReplayGain mode: per track.
  ///
  /// In en, this message translates to:
  /// **'Song'**
  String get replayGainTrack;

  /// ReplayGain mode: per album.
  ///
  /// In en, this message translates to:
  /// **'Album'**
  String get replayGainAlbum;

  /// ReplayGain mode chip: album gain while an album plays in order, track gain otherwise (shuffle, mixes, playlists).
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get replayGainAuto;

  /// Output page on mobile, in place of the device list.
  ///
  /// In en, this message translates to:
  /// **'On phones and tablets, the system chooses the output'**
  String get settingsOutputDesktopOnly;

  /// Output page: heading over sample rate and format.
  ///
  /// In en, this message translates to:
  /// **'Signal'**
  String get settingsOutputSignalSection;

  /// Description of the sample rate choice.
  ///
  /// In en, this message translates to:
  /// **'Auto uses the song\'s own rate'**
  String get settingsOutputRateAuto;

  /// Storage: heading of the downloads category.
  ///
  /// In en, this message translates to:
  /// **'Downloaded songs'**
  String get settingsStorageSongsSection;

  /// Storage: heading of the cached artwork category.
  ///
  /// In en, this message translates to:
  /// **'Covers'**
  String get settingsStorageCoversSection;

  /// Button: delete every downloaded song.
  ///
  /// In en, this message translates to:
  /// **'Remove all downloads'**
  String get settingsStorageDeleteDownloads;

  /// Button: open the folder in the system file manager (desktop).
  ///
  /// In en, this message translates to:
  /// **'Open folder'**
  String get settingsStorageOpenFolder;

  /// Confirmation before a download limit below what is in use.
  ///
  /// In en, this message translates to:
  /// **'Keep {limit} at most?'**
  String settingsStorageShrinkTitle(String limit);

  /// Confirmation before a download limit below what is in use.
  ///
  /// In en, this message translates to:
  /// **'Songs the app saved by itself are deleted now, starting from those not played for longest. What you downloaded stays.'**
  String get settingsStorageShrinkMessage;

  /// Consequence row: how much the lower limit deletes.
  ///
  /// In en, this message translates to:
  /// **'To delete'**
  String get settingsStorageShrinkAmount;

  /// Consequence value: approximate size to delete.
  ///
  /// In en, this message translates to:
  /// **'about {size}'**
  String settingsStorageShrinkAbout(String size);

  /// Confirmation before deleting every download.
  ///
  /// In en, this message translates to:
  /// **'You\'ll only be able to stream these songs. You can download them again whenever you like.'**
  String get settingsStorageDeleteDownloadsMessage;

  /// Confirmation before clearing the covers cache.
  ///
  /// In en, this message translates to:
  /// **'Covers are downloaded again when they are needed.'**
  String get settingsStorageClearCoversMessage;

  /// Settings → Home: heading over the reorderable list of sections.
  ///
  /// In en, this message translates to:
  /// **'Home sections'**
  String get settingsHomeSectionsTitle;

  /// Accessibility label of a section's drag handle.
  ///
  /// In en, this message translates to:
  /// **'Drag {section}'**
  String settingsHomeDragHandle(String section);

  /// Screen-reader label of the lyrics page while the lyrics load.
  ///
  /// In en, this message translates to:
  /// **'Loading lyrics…'**
  String get playerLyricsLoading;

  /// Lyrics page when the lyrics request failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the lyrics.'**
  String get playerLyricsFailed;

  /// Removes an upcoming track from the play queue (button tooltip and screen-reader action).
  ///
  /// In en, this message translates to:
  /// **'Remove from queue'**
  String get queueRemove;

  /// Message, with an Undo button, after a track is taken out of the queue.
  ///
  /// In en, this message translates to:
  /// **'“{title}” removed from the queue'**
  String queueRemoved(String title);

  /// Message, with an Undo button, after the upcoming tracks are cleared.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One song removed from the queue} other{{count} songs removed from the queue}}'**
  String queueCleared(int count);

  /// Queue button: removes every track after the one playing.
  ///
  /// In en, this message translates to:
  /// **'Clear upcoming'**
  String get queueClearUpcoming;

  /// Title of the confirmation before clearing the upcoming tracks.
  ///
  /// In en, this message translates to:
  /// **'Clear upcoming songs?'**
  String get queueClearUpcomingTitle;

  /// Confirmation message before clearing the upcoming tracks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{One song will be removed from the queue. The one playing stays.} other{{count} songs will be removed from the queue. The one playing stays.}}'**
  String queueClearUpcomingMessage(int count);

  /// Queue button: saves the whole queue as a new playlist.
  ///
  /// In en, this message translates to:
  /// **'Save as playlist'**
  String get queueSaveAsPlaylist;

  /// Snackbar after the queue was saved as a playlist.
  ///
  /// In en, this message translates to:
  /// **'Saved as “{name}”'**
  String queueSavedAsPlaylist(String name);

  /// Audio sample format, integer samples (e.g. 16-bit).
  ///
  /// In en, this message translates to:
  /// **'{bits}-bit'**
  String trackInfoSampleBits(int bits);

  /// Audio sample format, floating-point samples (e.g. 32-bit float).
  ///
  /// In en, this message translates to:
  /// **'{bits}-bit float'**
  String trackInfoSampleFloat(int bits);

  /// Settings tab and page for what the Home screen shows. Not just 'Home', which is a section of the app.
  ///
  /// In en, this message translates to:
  /// **'Home page'**
  String get settingsTabHome;

  /// What a screen reader calls one band of the equalizer curve.
  ///
  /// In en, this message translates to:
  /// **'{band} Hz band'**
  String settingsEqBand(String band);

  /// Title of the page listing one server's downloaded songs.
  ///
  /// In en, this message translates to:
  /// **'Downloads, {server}'**
  String settingsStorageDownloadsPageTitle(String server);

  /// Message of a list or page that failed to load for a reason other than a lost connection (shown instead of the raw error).
  ///
  /// In en, this message translates to:
  /// **'The server didn\'t respond as expected. Try again in a moment.'**
  String get libraryLoadFailedMessage;

  /// Filter chip on a Library tab: only what is downloaded on this device.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get libraryFilterDownloaded;

  /// Filter chip on a Library tab: only what was never played.
  ///
  /// In en, this message translates to:
  /// **'Unplayed'**
  String get libraryFilterUnplayed;

  /// Tooltip of the button that opens the filters of a Library tab, on a phone.
  ///
  /// In en, this message translates to:
  /// **'Filters'**
  String get libraryFilters;

  /// Section title on an artist's page: the artist's most played tracks.
  ///
  /// In en, this message translates to:
  /// **'Popular songs'**
  String get libraryPopularTracks;

  /// Section title on a genre's page, above a row of the artists of its albums.
  ///
  /// In en, this message translates to:
  /// **'Artists'**
  String get detailArtistsSection;

  /// Total length in a detail page's info line, under an hour, e.g. '48 min'.
  ///
  /// In en, this message translates to:
  /// **'{minutes} min'**
  String detailDurationMinutes(int minutes);

  /// Total length in a detail page's info line, an hour or more, e.g. '1 h 32 min'.
  ///
  /// In en, this message translates to:
  /// **'{hours} h {minutes} min'**
  String detailDurationHours(int hours, int minutes);

  /// A playlist's artists under its title: the two most frequent, then how many more, e.g. 'Marta Vela, Luca Brandi and 6 others'.
  ///
  /// In en, this message translates to:
  /// **'{names} and {count, plural, =1{1 other} other{{count} others}}'**
  String detailArtistsAndOthers(String names, int count);

  /// Button on a For You mix page whose mix is no longer available: goes back to Home.
  ///
  /// In en, this message translates to:
  /// **'Back to Home'**
  String get forYouBackHome;

  /// Explanation under the title of a For You mix that is no longer in the feed.
  ///
  /// In en, this message translates to:
  /// **'Mixes are rebuilt every day from what you listen to. This one has been replaced.'**
  String get forYouMixUnavailableMessage;

  /// Success message after saving a For You mix as a playlist.
  ///
  /// In en, this message translates to:
  /// **'Playlist “{name}” created'**
  String forYouPlaylistSaved(String name);

  /// Button on a playlist's page: opens a picker to add songs to the playlist.
  ///
  /// In en, this message translates to:
  /// **'Add songs'**
  String get libraryAddTracks;

  /// Label of the search field in the picker that adds songs to a playlist.
  ///
  /// In en, this message translates to:
  /// **'Search songs'**
  String get libraryAddTracksHint;

  /// Shown in the add-songs picker before anything is typed.
  ///
  /// In en, this message translates to:
  /// **'Type to find songs to add.'**
  String get libraryAddTracksEmpty;

  /// Shown in the add-songs sheet, and inside a playlist, when a search finds no song.
  ///
  /// In en, this message translates to:
  /// **'No songs found for “{query}”'**
  String libraryAddTracksNone(String query);

  /// Line in the add-songs sheet when a song could not be added, with a Try again button.
  ///
  /// In en, this message translates to:
  /// **'“{title}” was not added'**
  String libraryAddTrackFailed(String title);

  /// Success message after a song was added to a playlist from its page.
  ///
  /// In en, this message translates to:
  /// **'Added to “{name}”'**
  String libraryTrackAdded(String name);

  /// Button that stops every running and queued download.
  ///
  /// In en, this message translates to:
  /// **'Stop all'**
  String get downloadsStopAll;

  /// Tooltip of the button that stops one download; name is the album or playlist.
  ///
  /// In en, this message translates to:
  /// **'Stop {name}'**
  String downloadsStopBatch(String name);

  /// Under the name of the album or playlist being downloaded: which of its tracks is on its way
  ///
  /// In en, this message translates to:
  /// **'Downloading {number} of {total, plural, =1{1 song} other{{total} songs}}'**
  String downloadsBatchProgress(int number, int total);

  /// Name of a running download that has no album or playlist name.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song} other{{count} songs}}'**
  String downloadsBatchUnnamed(int count);

  /// Button on an empty Downloads page, and on a Profile with no listens, that opens the Library.
  ///
  /// In en, this message translates to:
  /// **'Browse the Library'**
  String get downloadsBrowseLibrary;

  /// Empty state title of the Downloads page's Songs tab.
  ///
  /// In en, this message translates to:
  /// **'No downloaded songs'**
  String get downloadsNoSongs;

  /// Empty state message of the Downloads page's Songs tab.
  ///
  /// In en, this message translates to:
  /// **'Songs you download will appear here, including those downloaded automatically as you listen.'**
  String get downloadsNoSongsMessage;

  /// Empty state title of the Downloads page's Playlists tab.
  ///
  /// In en, this message translates to:
  /// **'No downloaded playlists'**
  String get downloadsNoPlaylists;

  /// Empty state message of the Downloads page's Playlists tab.
  ///
  /// In en, this message translates to:
  /// **'Playlists and For You mixes you download will appear here.'**
  String get downloadsNoPlaylistsMessage;

  /// Title of the error sheet when moving a song inside a playlist fails; the old order returns.
  ///
  /// In en, this message translates to:
  /// **'The song wasn\'t moved'**
  String get playlistMoveFailed;

  /// Message after songs left a playlist, with an Undo button; title is the song when it is one.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{“{title}” removed from the playlist} other{{count} songs removed from the playlist}}'**
  String playlistRemoved(int count, String title);

  /// Title of the error sheet when Undo cannot put songs back in a playlist.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{The song wasn\'t put back} other{The songs weren\'t put back}}'**
  String playlistRestoreFailed(int count);

  /// The order of a playlist: its own.
  ///
  /// In en, this message translates to:
  /// **'Playlist order'**
  String get songOrderOwn;

  /// The order of the favourite songs: the last added first.
  ///
  /// In en, this message translates to:
  /// **'Last added'**
  String get songOrderLastAdded;

  /// The order of a playlist: its songs from the last one added.
  ///
  /// In en, this message translates to:
  /// **'Added last'**
  String get songOrderAddedLast;

  /// The order of a playlist: by the title of its songs.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get songOrderTitle;

  /// Hint of the field that finds songs inside a long playlist.
  ///
  /// In en, this message translates to:
  /// **'Search in “{name}”'**
  String playlistFind(String name);

  /// Acknowledges a message.
  ///
  /// In en, this message translates to:
  /// **'OK'**
  String get commonOk;

  /// The open player's tab for the listening room, shown only while in one.
  ///
  /// In en, this message translates to:
  /// **'Together'**
  String get roomTab;

  /// Title of the join/create sheet and tooltip of the button that opens it.
  ///
  /// In en, this message translates to:
  /// **'Listen together'**
  String get roomListenTogether;

  /// Tooltip of the listen-together button while in a room.
  ///
  /// In en, this message translates to:
  /// **'Open the room'**
  String get roomOpen;

  /// Join sheet segment: type an address or paste an invite link.
  ///
  /// In en, this message translates to:
  /// **'Address'**
  String get roomTabAddress;

  /// Heading of the list of rooms found nearby.
  ///
  /// In en, this message translates to:
  /// **'On your network'**
  String get roomOnYourNetwork;

  /// Shown while discovery keeps looking for rooms.
  ///
  /// In en, this message translates to:
  /// **'Searching…'**
  String get roomSearching;

  /// Empty nearby list.
  ///
  /// In en, this message translates to:
  /// **'No rooms on this network.'**
  String get roomNoneNearby;

  /// Discovery could not start.
  ///
  /// In en, this message translates to:
  /// **'This device can\'t search the network.'**
  String get roomDiscoveryUnavailable;

  /// Button: join a room.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get roomJoin;

  /// How many people are in a room.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 person} other{{count} people}}'**
  String roomPeople(int count);

  /// A room that needs its code to enter.
  ///
  /// In en, this message translates to:
  /// **'Code only'**
  String get roomCodeOnly;

  /// A room anyone on the network can ask to join.
  ///
  /// In en, this message translates to:
  /// **'Visible on the network'**
  String get roomVisibleOnNetwork;

  /// Label of the code field when a locked room was picked.
  ///
  /// In en, this message translates to:
  /// **'Code for {room}'**
  String roomCodeFor(String room);

  /// Under the field, when a room that needs its code was picked
  ///
  /// In en, this message translates to:
  /// **'It has six characters. The host can find it on the Together page.'**
  String get roomCodeHelp;

  /// Validation error.
  ///
  /// In en, this message translates to:
  /// **'Enter a six-character code.'**
  String get roomCodeInvalid;

  /// A code was typed but no locked room is nearby.
  ///
  /// In en, this message translates to:
  /// **'No room with this code on this network.'**
  String get roomCodeNoRooms;

  /// Button beside 'Your room': opens a room
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get roomCreate;

  /// Under 'Your room'
  ///
  /// In en, this message translates to:
  /// **'Guests hear what you play'**
  String get roomCreateHint;

  /// Creating a room failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the room on this device.'**
  String get roomCreateFailed;

  /// Default name of a new room.
  ///
  /// In en, this message translates to:
  /// **'{name}\'s room'**
  String roomDefaultName(String name);

  /// Join refused: code.
  ///
  /// In en, this message translates to:
  /// **'Wrong code.'**
  String get roomRefusedCode;

  /// Join refused: rate limit.
  ///
  /// In en, this message translates to:
  /// **'Too many attempts. Try again in a minute.'**
  String get roomRefusedTooMany;

  /// Join refused: protocol version.
  ///
  /// In en, this message translates to:
  /// **'That room runs another version of Flumael.'**
  String get roomRefusedVersion;

  /// Join refused by the host.
  ///
  /// In en, this message translates to:
  /// **'The host said no.'**
  String get roomRefusedDeclined;

  /// Could not reach a room.
  ///
  /// In en, this message translates to:
  /// **'No room found at that address.'**
  String get roomUnreachable;

  /// Reaching the host.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get roomConnecting;

  /// Under the connecting title.
  ///
  /// In en, this message translates to:
  /// **'Contacting the host.'**
  String get roomConnectingBody;

  /// The host is deciding.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the host'**
  String get roomWaitingTitle;

  /// Under the waiting title.
  ///
  /// In en, this message translates to:
  /// **'The host sees your request. They may ask you which symbols you see.'**
  String get roomWaitingBody;

  /// This device's symbols.
  ///
  /// In en, this message translates to:
  /// **'Your symbols'**
  String get roomYourFingerprint;

  /// Under the guest fingerprint.
  ///
  /// In en, this message translates to:
  /// **'The host sees the same symbols next to your name.'**
  String get roomYourFingerprintHelp;

  /// Eyebrow of the host view.
  ///
  /// In en, this message translates to:
  /// **'Your room'**
  String get roomYourRoom;

  /// Rename the room.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get roomRename;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Room name'**
  String get roomNameLabel;

  /// Validation error.
  ///
  /// In en, this message translates to:
  /// **'Give the room a name.'**
  String get roomNameRequired;

  /// Close a hosted room.
  ///
  /// In en, this message translates to:
  /// **'End room'**
  String get roomEnd;

  /// Confirm ending.
  ///
  /// In en, this message translates to:
  /// **'End the room?'**
  String get roomEndConfirmTitle;

  /// Consequence of ending a room.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =0{Nobody else is in the room.} =1{The person listening goes back to their own music.} other{The {count} people listening go back to their own music.}}'**
  String roomEndConfirmBody(int count);

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy code'**
  String get roomCopyCode;

  /// Screen reader: the code letter by letter.
  ///
  /// In en, this message translates to:
  /// **'Code {code}'**
  String roomCodeSemantics(String code);

  /// The port in the address line.
  ///
  /// In en, this message translates to:
  /// **'port {port}'**
  String roomPort(int port);

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Ask before letting anyone in'**
  String get roomAskBeforeJoin;

  /// Switch help.
  ///
  /// In en, this message translates to:
  /// **'You see their name and symbols, then decide'**
  String get roomAskBeforeJoinHelp;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Remembered devices join without asking'**
  String get roomRememberedComeIn;

  /// Switch help.
  ///
  /// In en, this message translates to:
  /// **'They keep the permissions they had'**
  String get roomRememberedComeInHelp;

  /// Heading of the default permissions.
  ///
  /// In en, this message translates to:
  /// **'Permissions for new guests'**
  String get roomJoinPermissions;

  /// Permission preset.
  ///
  /// In en, this message translates to:
  /// **'Listen only'**
  String get roomPresetListen;

  /// Permission preset.
  ///
  /// In en, this message translates to:
  /// **'Add songs'**
  String get roomPresetAdd;

  /// Permission preset.
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get roomPresetAll;

  /// A remembered device whose permissions match no preset.
  ///
  /// In en, this message translates to:
  /// **'Custom permissions'**
  String get roomPresetCustom;

  /// A join request.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to join'**
  String roomWantsToJoin(String name);

  /// Turn a request away.
  ///
  /// In en, this message translates to:
  /// **'Decline'**
  String get roomDecline;

  /// Accept a request.
  ///
  /// In en, this message translates to:
  /// **'Let in'**
  String get roomLetIn;

  /// Tooltip: open the request sheet.
  ///
  /// In en, this message translates to:
  /// **'Details'**
  String get roomRequestDetails;

  /// Eyebrow.
  ///
  /// In en, this message translates to:
  /// **'Device symbols'**
  String get roomFingerprint;

  /// Fingerprint help.
  ///
  /// In en, this message translates to:
  /// **'{name} sees the same symbols on their screen. If they don\'t match, the request isn\'t from their device.'**
  String roomFingerprintHelp(String name);

  /// Above the permission switches of a join request
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get roomBesidesListening;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Remember {name}'**
  String roomRememberName(String name);

  /// Switch help.
  ///
  /// In en, this message translates to:
  /// **'Next time they join without asking, with these permissions'**
  String get roomRememberHelp;

  /// Heading.
  ///
  /// In en, this message translates to:
  /// **'People'**
  String get roomPeopleTitle;

  /// This device's own row among the people of a room
  ///
  /// In en, this message translates to:
  /// **'{name} (you)'**
  String roomYou(String name);

  /// Under the host's name among the people of a room
  ///
  /// In en, this message translates to:
  /// **'Shares the music'**
  String get roomHostSource;

  /// Badge.
  ///
  /// In en, this message translates to:
  /// **'Host'**
  String get roomHostBadge;

  /// Switch: remembers a person's device
  ///
  /// In en, this message translates to:
  /// **'Join without asking'**
  String get roomRememberDevice;

  /// Under roomRememberDevice
  ///
  /// In en, this message translates to:
  /// **'From next time, with these permissions'**
  String get roomRememberDeviceHelp;

  /// Menu / button.
  ///
  /// In en, this message translates to:
  /// **'Forget'**
  String get roomForgetDevice;

  /// Makes a person leave the room
  ///
  /// In en, this message translates to:
  /// **'Remove from the room'**
  String get roomRemove;

  /// Guest sync state.
  ///
  /// In en, this message translates to:
  /// **'Connection lost, reconnecting…'**
  String get roomReconnecting;

  /// Slider label.
  ///
  /// In en, this message translates to:
  /// **'Audio delay'**
  String get roomLatency;

  /// Slider value, signed.
  ///
  /// In en, this message translates to:
  /// **'{value} ms'**
  String roomLatencyValue(String value);

  /// Slider help.
  ///
  /// In en, this message translates to:
  /// **'Plays this device\'s sound earlier or later than the others'**
  String get roomLatencyHelp;

  /// Open the add sheet.
  ///
  /// In en, this message translates to:
  /// **'Add songs'**
  String get roomAddTracks;

  /// Switch.
  ///
  /// In en, this message translates to:
  /// **'Count in my listening history'**
  String get roomCountListens;

  /// Switch help.
  ///
  /// In en, this message translates to:
  /// **'For You will take these songs into account too'**
  String get roomCountListensHelp;

  /// Button.
  ///
  /// In en, this message translates to:
  /// **'Leave the room'**
  String get roomLeave;

  /// Under the leave button.
  ///
  /// In en, this message translates to:
  /// **'Your queue comes back as it was'**
  String get roomLeaveHelp;

  /// Whose library the add sheet searches.
  ///
  /// In en, this message translates to:
  /// **'{host}\'s library'**
  String roomLibraryOf(String host);

  /// Search field label.
  ///
  /// In en, this message translates to:
  /// **'Search {host}\'s library'**
  String roomSearchHostLibrary(String host);

  /// Search error.
  ///
  /// In en, this message translates to:
  /// **'The host isn\'t responding. Try again.'**
  String get roomSearchFailed;

  /// Empty search.
  ///
  /// In en, this message translates to:
  /// **'Nothing found.'**
  String get roomSearchNothing;

  /// Tooltip of a done add button.
  ///
  /// In en, this message translates to:
  /// **'Added'**
  String get roomAdded;

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Add {title}'**
  String roomAddSong(String title);

  /// Tooltip.
  ///
  /// In en, this message translates to:
  /// **'Add the album {title}'**
  String roomAddAlbum(String title);

  /// Who queued a track in a room.
  ///
  /// In en, this message translates to:
  /// **'added by {name}'**
  String roomAddedBy(String name);

  /// Settings sheet title.
  ///
  /// In en, this message translates to:
  /// **'Room settings'**
  String get roomSettingsTitle;

  /// Field label.
  ///
  /// In en, this message translates to:
  /// **'Your name'**
  String get roomDisplayName;

  /// Identity not persisted.
  ///
  /// In en, this message translates to:
  /// **'Flumael can\'t access the keychain, so this device\'s identity lasts only until you close the app. After that, devices that remember it won\'t recognise it.'**
  String get roomIdentityTemporary;

  /// Settings group.
  ///
  /// In en, this message translates to:
  /// **'Remembered devices'**
  String get roomRememberedDevices;

  /// Notice title.
  ///
  /// In en, this message translates to:
  /// **'The room has ended'**
  String get roomNoticeEndedTitle;

  /// Notice.
  ///
  /// In en, this message translates to:
  /// **'{room} has ended. Your queue is back as it was.'**
  String roomNoticeEnded(String room);

  /// Notice title.
  ///
  /// In en, this message translates to:
  /// **'You\'re no longer in the room'**
  String get roomNoticeRemovedTitle;

  /// Notice.
  ///
  /// In en, this message translates to:
  /// **'The host removed you from {room}.'**
  String roomNoticeRemoved(String room);

  /// Notice title.
  ///
  /// In en, this message translates to:
  /// **'Connection lost'**
  String get roomNoticeDroppedTitle;

  /// Button on the notice of a lost connection: back in the same listening room.
  ///
  /// In en, this message translates to:
  /// **'Rejoin'**
  String get roomRejoin;

  /// Notice.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t reconnect to {room}. Your queue is back as it was.'**
  String roomNoticeDropped(String room);

  /// Notice title, for a guest who hears nothing while the room plays.
  ///
  /// In en, this message translates to:
  /// **'No sound from the room'**
  String get roomNoticeSilentTitle;

  /// Notice for a guest: the song in the room cannot be opened from the host's device.
  ///
  /// In en, this message translates to:
  /// **'This song can\'t be opened from {host}\'s device. Ask {host} to play another one.'**
  String roomNoticeTrackRefused(String host);

  /// Notice for a guest: the song's audio does not arrive from the host's device.
  ///
  /// In en, this message translates to:
  /// **'This song is taking too long to arrive from {host}\'s device. Check that both devices have a good Wi-Fi signal.'**
  String roomNoticeTrackLate(String host);

  /// Snackbar after playing something of your own.
  ///
  /// In en, this message translates to:
  /// **'You left {room}'**
  String roomNoticeLeftToPlay(String room);

  /// Notice title.
  ///
  /// In en, this message translates to:
  /// **'Not available in a room'**
  String get roomNoticeOwnTracksTitle;

  /// Notice.
  ///
  /// In en, this message translates to:
  /// **'In a room you can only add songs from {host}\'s library, because the music plays from there.'**
  String roomNoticeOwnTracks(String host);

  /// A fingerprint shape, read aloud.
  ///
  /// In en, this message translates to:
  /// **'triangle'**
  String get roomShapeTriangle;

  /// A fingerprint shape, read aloud.
  ///
  /// In en, this message translates to:
  /// **'circle'**
  String get roomShapeCircle;

  /// A fingerprint shape, read aloud.
  ///
  /// In en, this message translates to:
  /// **'wave'**
  String get roomShapeWave;

  /// A fingerprint shape, read aloud.
  ///
  /// In en, this message translates to:
  /// **'star'**
  String get roomShapeStar;

  /// A fingerprint shape, read aloud.
  ///
  /// In en, this message translates to:
  /// **'square'**
  String get roomShapeSquare;

  /// A fingerprint shape, read aloud.
  ///
  /// In en, this message translates to:
  /// **'diamond'**
  String get roomShapeDiamond;

  /// A fingerprint shape, read aloud.
  ///
  /// In en, this message translates to:
  /// **'cross'**
  String get roomShapePlus;

  /// A fingerprint shape, read aloud.
  ///
  /// In en, this message translates to:
  /// **'moon'**
  String get roomShapeMoon;

  /// A fingerprint colour, read before the shape.
  ///
  /// In en, this message translates to:
  /// **'yellow'**
  String get roomColorYellow;

  /// A fingerprint colour, read before the shape.
  ///
  /// In en, this message translates to:
  /// **'green'**
  String get roomColorGreen;

  /// A fingerprint colour, read before the shape.
  ///
  /// In en, this message translates to:
  /// **'purple'**
  String get roomColorPurple;

  /// A fingerprint colour, read before the shape.
  ///
  /// In en, this message translates to:
  /// **'pink'**
  String get roomColorPink;

  /// A fingerprint colour, read before the shape.
  ///
  /// In en, this message translates to:
  /// **'blue'**
  String get roomColorBlue;

  /// The section of what is saved on the device, in the sidebar and in a phone's dock. Short.
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get navDownloads;

  /// Navigation tab and section title: friends.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get navFriends;

  /// Toggle: share nothing and record no history until turned off.
  ///
  /// In en, this message translates to:
  /// **'Private session'**
  String get friendsPrivateSession;

  /// Help under the private session switch.
  ///
  /// In en, this message translates to:
  /// **'While it is on, nobody sees what you play, not even later'**
  String get friendsPrivateSessionHelp;

  /// Button: add a friend.
  ///
  /// In en, this message translates to:
  /// **'Add friend'**
  String get friendsAdd;

  /// Title of the Friends page while the feature is off, over what turning it on shares
  ///
  /// In en, this message translates to:
  /// **'Friends is off'**
  String get friendsOffTitle;

  /// Group title: friends listening right now.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get friendsNowGroup;

  /// A friend hosts a room with this many people.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Room open, 1 person} other{Room open, {count} people}}'**
  String friendsRoomOpen(int count);

  /// Button: listen together with the named friend.
  ///
  /// In en, this message translates to:
  /// **'Listen with {name}'**
  String friendsListenWithName(String name);

  /// Button: enter the room a friend hosts.
  ///
  /// In en, this message translates to:
  /// **'Join'**
  String get friendsEnterRoom;

  /// A friend is connected right now.
  ///
  /// In en, this message translates to:
  /// **'Online'**
  String get friendsOnline;

  /// A friend is connected but plays nothing.
  ///
  /// In en, this message translates to:
  /// **'Online, not playing'**
  String get friendsOnlineIdle;

  /// A friend has shared no listening history.
  ///
  /// In en, this message translates to:
  /// **'Nothing shared yet'**
  String get friendsNothingShared;

  /// When a friend was last connected.
  ///
  /// In en, this message translates to:
  /// **'Last seen {when}'**
  String friendsSeen(String when);

  /// This device shares nothing with that friend.
  ///
  /// In en, this message translates to:
  /// **'Can\'t see your activity'**
  String get friendsHiddenFrom;

  /// This friend may join without asking.
  ///
  /// In en, this message translates to:
  /// **'Can join without asking'**
  String get friendsMayJoin;

  /// Menu: allow a friend to join without asking.
  ///
  /// In en, this message translates to:
  /// **'Let them join without asking'**
  String get friendsJoinWithoutAskingOn;

  /// Menu: make a friend ask before joining.
  ///
  /// In en, this message translates to:
  /// **'Ask before they join'**
  String get friendsJoinWithoutAskingOff;

  /// Menu: share nothing with this friend.
  ///
  /// In en, this message translates to:
  /// **'Hide my activity'**
  String get friendsHideActivity;

  /// Menu: share again with this friend.
  ///
  /// In en, this message translates to:
  /// **'Show my activity'**
  String get friendsShowActivity;

  /// Menu and button: end a friendship.
  ///
  /// In en, this message translates to:
  /// **'Remove friend'**
  String get friendsRemove;

  /// Confirm removing a friend.
  ///
  /// In en, this message translates to:
  /// **'Remove {name}?'**
  String friendsRemoveConfirmTitle(String name);

  /// Consequence of removing a friend.
  ///
  /// In en, this message translates to:
  /// **'You and {name} will no longer see what the other plays. The history they shared with you is deleted from this device.'**
  String friendsRemoveConfirmBody(String name);

  /// How to check a friend request.
  ///
  /// In en, this message translates to:
  /// **'Accept only if {name} sees the same symbols on their device.'**
  String friendsFingerprintHelp(String name);

  /// Button: accept a friend request.
  ///
  /// In en, this message translates to:
  /// **'Accept'**
  String get friendsAccept;

  /// A sent request not answered yet.
  ///
  /// In en, this message translates to:
  /// **'Waiting for an answer'**
  String get friendsWaitingAnswer;

  /// Relative time: just now.
  ///
  /// In en, this message translates to:
  /// **'Now'**
  String get friendsNow;

  /// Relative time in minutes.
  ///
  /// In en, this message translates to:
  /// **'{count} min ago'**
  String friendsMinutesAgo(int count);

  /// Relative time in hours.
  ///
  /// In en, this message translates to:
  /// **'{count} h ago'**
  String friendsHoursAgo(int count);

  /// Relative time: yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get friendsYesterday;

  /// Relative time in days.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day ago} other{{count} days ago}}'**
  String friendsDaysAgo(int count);

  /// Sheet title while waiting for a friend to answer.
  ///
  /// In en, this message translates to:
  /// **'Waiting for {name}'**
  String friendsAskingTitle(String name);

  /// Sheet body while waiting for a friend to answer.
  ///
  /// In en, this message translates to:
  /// **'{name} needs to open a room. You\'ll join as soon as they accept.'**
  String friendsAskingBody(String name);

  /// Title when listening with a friend failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t listen together'**
  String get friendsJoinFailedTitle;

  /// A friend declined or did not answer.
  ///
  /// In en, this message translates to:
  /// **'{name} said no, or didn\'t answer.'**
  String friendsJoinDeclined(String name);

  /// A friend cannot be reached.
  ///
  /// In en, this message translates to:
  /// **'{name} can\'t be reached right now.'**
  String friendsJoinUnreachable(String name);

  /// Generic failure listening with a friend.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect. Try again.'**
  String get friendsJoinFailed;

  /// Sheet: a friend asks to listen together.
  ///
  /// In en, this message translates to:
  /// **'{name} wants to listen with you'**
  String friendsJoinAskTitle(String name);

  /// Sheet body when no room is open yet.
  ///
  /// In en, this message translates to:
  /// **'If you open a room, {name} joins and hears what you play.'**
  String friendsJoinAskBody(String name);

  /// Sheet body when a room is already open.
  ///
  /// In en, this message translates to:
  /// **'If you accept, {name} joins your room.'**
  String friendsJoinAskBodyHosting(String name);

  /// Button: open the room for a friend.
  ///
  /// In en, this message translates to:
  /// **'Open room'**
  String get friendsJoinAskOpen;

  /// Button: let a friend into the open room.
  ///
  /// In en, this message translates to:
  /// **'Let in'**
  String get friendsJoinAskLetIn;

  /// Add friend sheet title.
  ///
  /// In en, this message translates to:
  /// **'Add a friend'**
  String get friendsAddTitle;

  /// Nobody found nearby.
  ///
  /// In en, this message translates to:
  /// **'No one found on this network yet'**
  String get friendsAddNobodyNearby;

  /// Button: send a friend request to a nearby person.
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get friendsAddAsk;

  /// Heading over the people found on the network, to add as friends
  ///
  /// In en, this message translates to:
  /// **'Near you'**
  String get friendsNearYou;

  /// Heading and name of the field that takes a friend's link or address
  ///
  /// In en, this message translates to:
  /// **'Link or address'**
  String get friendsLinkOrAddress;

  /// Button that copies this device's friend link, to send to someone
  ///
  /// In en, this message translates to:
  /// **'Copy your link'**
  String get friendsCopyMyLink;

  /// Button on a phone, under the QR code of this device's friend link: opens the system's share sheet with it.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get friendsShare;

  /// Button on a phone, where nothing near it says what is shared: opens the system's share sheet with this device's friend link.
  ///
  /// In en, this message translates to:
  /// **'Share your link'**
  String get friendsShareMyLink;

  /// What the picture is, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'QR code of your link'**
  String get friendsQr;

  /// A nearby person who is already a friend.
  ///
  /// In en, this message translates to:
  /// **'Friend'**
  String get friendsAlreadyFriend;

  /// The friend link cannot be built.
  ///
  /// In en, this message translates to:
  /// **'No network address yet'**
  String get friendsAddNoLink;

  /// Error: unparsable address.
  ///
  /// In en, this message translates to:
  /// **'Enter a friend\'s address or link.'**
  String get friendsAddInvalid;

  /// Error: no node at the address.
  ///
  /// In en, this message translates to:
  /// **'No answer from that address.'**
  String get friendsAddNoAnswer;

  /// Title after sending a request.
  ///
  /// In en, this message translates to:
  /// **'Request sent'**
  String get friendsSentTitle;

  /// Body after sending a request.
  ///
  /// In en, this message translates to:
  /// **'{name} sees your request in Friends.'**
  String friendsSentBody(String name);

  /// Fingerprint help after sending a request.
  ///
  /// In en, this message translates to:
  /// **'{name} should see these same symbols next to your request. If they\'re different, tell them not to accept it.'**
  String friendsSentFingerprintHelp(String name);

  /// Title: the address belongs to a friend.
  ///
  /// In en, this message translates to:
  /// **'Already friends with {name}'**
  String friendsAlreadyTitle(String name);

  /// Body: the address belongs to a friend.
  ///
  /// In en, this message translates to:
  /// **'{name} is already in your friends.'**
  String friendsAlreadyBody(String name);

  /// Under "Friends is off", on the page and in the sheet that adds a friend
  ///
  /// In en, this message translates to:
  /// **'If you turn it on, people on your network can see your name and device, and your friends can see what you play.'**
  String get friendsOffBody;

  /// Button: turn friends on.
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get friendsTurnOn;

  /// Switch: the friends feature is on.
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get friendsEnabled;

  /// Help under the friends switch.
  ///
  /// In en, this message translates to:
  /// **'They see what you play and have played, and can listen with you'**
  String get friendsEnabledHelp;

  /// Switch: announce on the local network.
  ///
  /// In en, this message translates to:
  /// **'Be found on this network'**
  String get friendsDiscoverable;

  /// A number of days.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 day} other{{count} days}}'**
  String friendsDays(int count);

  /// Profile of a removed friend.
  ///
  /// In en, this message translates to:
  /// **'This person is no longer among your friends'**
  String get friendsNotAFriend;

  /// Profile section title.
  ///
  /// In en, this message translates to:
  /// **'Artists of the week'**
  String get friendsWeekArtists;

  /// Profile section title.
  ///
  /// In en, this message translates to:
  /// **'Recently played'**
  String get friendsRecentListens;

  /// Eyebrow: what an offline friend was last playing.
  ///
  /// In en, this message translates to:
  /// **'Last played'**
  String get friendsLastPlaying;

  /// A friend is not connected.
  ///
  /// In en, this message translates to:
  /// **'{name} is offline.'**
  String friendsOffline(String name);

  /// Album page: a friend plays this album now.
  ///
  /// In en, this message translates to:
  /// **'{name} is listening now'**
  String friendsAlbumNow(String name);

  /// Album page: several friends play this album now.
  ///
  /// In en, this message translates to:
  /// **'{name} and {count, plural, =1{1 other} other{{count} others}} are listening now'**
  String friendsAlbumNowMany(String name, int count);

  /// Album page: a friend played this album; when is lower-case relative time.
  ///
  /// In en, this message translates to:
  /// **'{name} played it {when}'**
  String friendsAlbumPast(String name, String when);

  /// Album page: several friends played this album.
  ///
  /// In en, this message translates to:
  /// **'{name} and {count, plural, =1{1 other} other{{count} others}} played it lately'**
  String friendsAlbumPastMany(String name, int count);

  /// Album and artist pages, second line of the friends row under the most recent listener: another friend who listened too; when is lower-case relative time ('yesterday', '2 h ago').
  ///
  /// In en, this message translates to:
  /// **'Also {name}, {when}'**
  String friendsAlsoListened(String name, String when);

  /// Album and artist pages, second line of the friends row: more friends who listened too.
  ///
  /// In en, this message translates to:
  /// **'Also {name} and {count, plural, =1{1 other} other{{count} others}}'**
  String friendsAlsoListenedMany(String name, int count);

  /// Artist page: a friend listened to this artist; when is lower-case relative time.
  ///
  /// In en, this message translates to:
  /// **'{name} listened {when}'**
  String friendsArtistPast(String name, String when);

  /// Artist page: several friends listened to this artist.
  ///
  /// In en, this message translates to:
  /// **'{name} and {count, plural, =1{1 other} other{{count} others}} listened lately'**
  String friendsArtistPastMany(String name, int count);

  /// Album track row: which friend played the track and when (lower-case relative time).
  ///
  /// In en, this message translates to:
  /// **'{name}, {when}'**
  String friendsTrackMark(String name, String when);

  /// Tooltip and screen-reader label of the sort and view-mode button, with what it is currently set to (an order such as 'Name', or a view such as 'Grid').
  ///
  /// In en, this message translates to:
  /// **'Sort and view options: {current}'**
  String menuOrderViewTooltipCurrent(String current);

  /// Screen-reader label of a track row's download mark: the track is on the device.
  ///
  /// In en, this message translates to:
  /// **'Downloaded'**
  String get trackDownloaded;

  /// Screen-reader label of a track row's download mark while the download has not reported progress yet.
  ///
  /// In en, this message translates to:
  /// **'Downloading…'**
  String get trackDownloading;

  /// Screen-reader label of a track row's download mark while it downloads.
  ///
  /// In en, this message translates to:
  /// **'Downloading, {percent}%'**
  String trackDownloadingPercent(int percent);

  /// A friend, or the room, is listening together with this device: they are in the same room.
  ///
  /// In en, this message translates to:
  /// **'With you'**
  String get friendsWithYou;

  /// On a room card: the friends are guests in a room whose host is not a friend of this device, so there is no way in from here.
  ///
  /// In en, this message translates to:
  /// **'In a room hosted by {name}'**
  String friendsInRoomOf(String name);

  /// Listening with a friend failed because they are a guest in someone's room.
  ///
  /// In en, this message translates to:
  /// **'{name} is listening in a room. To join, ask the host.'**
  String friendsJoinInRoom(String name);

  /// Semantic label and tooltip of the top bar's switch between the room host's library and one's own (room mode).
  ///
  /// In en, this message translates to:
  /// **'Change library'**
  String get roomSwitchLibrary;

  /// Room mode: the choice, in the top bar's library switch, of browsing one's own library.
  ///
  /// In en, this message translates to:
  /// **'My library'**
  String get roomLibraryMine;

  /// Room mode: under the host's library in the library switch.
  ///
  /// In en, this message translates to:
  /// **'Songs you choose are added to the room'**
  String get roomLibraryHostHint;

  /// Room mode: under 'My library' in the library switch — playing one's own tracks leaves the room.
  ///
  /// In en, this message translates to:
  /// **'If you play from it, you leave the room'**
  String get roomLibraryMineHint;

  /// Room mode: the search button while browsing the room host's library.
  ///
  /// In en, this message translates to:
  /// **'Search {host}\'s music'**
  String roomSearchFrom(String host);

  /// Room mode: a muted line at the top of Home.
  ///
  /// In en, this message translates to:
  /// **'You\'re browsing {host}\'s library'**
  String roomBrowsingLibraryOf(String host);

  /// Room mode: Home's most played section, by the host's server play counts.
  ///
  /// In en, this message translates to:
  /// **'{host}\'s most played'**
  String homeMostPlayedBy(String host);

  /// Room mode: an album or playlist page's primary button — adds every track to the end of the room's queue.
  ///
  /// In en, this message translates to:
  /// **'Add to the room'**
  String get roomAddToRoom;

  /// Room mode: puts the tracks right after the one playing in the room.
  ///
  /// In en, this message translates to:
  /// **'Play next'**
  String get roomPlayNext;

  /// Room mode: plays the track now in the room (needs the control permission).
  ///
  /// In en, this message translates to:
  /// **'Play now'**
  String get roomPlayNow;

  /// Room mode: menu row adding the item to the end of the room's queue.
  ///
  /// In en, this message translates to:
  /// **'Add to the room\'s queue'**
  String get roomAddToRoomQueue;

  /// Confirmation before playing one's own music while a guest in a room.
  ///
  /// In en, this message translates to:
  /// **'Leave the room?'**
  String get roomLeaveToPlayTitle;

  /// Body of the leave-the-room confirmation, naming the track.
  ///
  /// In en, this message translates to:
  /// **'{host} can\'t play your songs. To listen to “{title}”, you need to leave {room}. Your previous queue comes back as it was.'**
  String roomLeaveToPlayBody(String host, String title, String room);

  /// Body of the leave-the-room confirmation, when no single track is named.
  ///
  /// In en, this message translates to:
  /// **'{host} can\'t play your songs. To listen to them, you need to leave {room}. Your previous queue comes back as it was.'**
  String roomLeaveToPlayBodyAny(String host, String room);

  /// Leave-the-room confirmation: stay in the room, play nothing.
  ///
  /// In en, this message translates to:
  /// **'Stay'**
  String get roomStay;

  /// Leave-the-room confirmation: leave the room and play one's own track.
  ///
  /// In en, this message translates to:
  /// **'Leave and play'**
  String get roomLeaveAndPlay;

  /// Room mode: title when the guest may not do what it tried.
  ///
  /// In en, this message translates to:
  /// **'Ask {host}'**
  String roomNotAllowedTitle(String host);

  /// Room mode: the guest tried to add without the add permission.
  ///
  /// In en, this message translates to:
  /// **'{host} hasn\'t let you add songs to the room.'**
  String roomNotAllowedAdd(String host);

  /// Room mode: the guest tried 'Play now' without the control permission.
  ///
  /// In en, this message translates to:
  /// **'{host} hasn\'t let you control playback in the room.'**
  String roomNotAllowedControl(String host);

  /// Room settings switch: guests browse this device's library (room mode).
  ///
  /// In en, this message translates to:
  /// **'Guests can browse your library'**
  String get roomShareLibrary;

  /// Help under 'Guests can browse it'.
  ///
  /// In en, this message translates to:
  /// **'They can add songs from it to the room, but can\'t change it'**
  String get roomShareLibraryHelp;

  /// Room settings switch: guests also see this device's playlists.
  ///
  /// In en, this message translates to:
  /// **'Show your playlists'**
  String get roomSharePlaylists;

  /// Room mode: snackbar after tracks went to the end of the room's queue.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Added to the room} other{{count} songs added to the room}}'**
  String roomAddedToRoom(int count);

  /// Room mode: snackbar after tracks went right after the one playing.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{Plays next in the room} other{{count} songs play next in the room}}'**
  String roomAddedNext(int count);

  /// Discord status line while in a listening room: how many people listen, this device included
  ///
  /// In en, this message translates to:
  /// **'in a room, {count, plural, =1{1 person} other{{count} people}}'**
  String discordRoomCount(int count);

  /// Discord status line: the one other person in the room
  ///
  /// In en, this message translates to:
  /// **'with {a}'**
  String discordRoomWithOne(String a);

  /// Discord status line: the two other people in the room
  ///
  /// In en, this message translates to:
  /// **'with {a} and {b}'**
  String discordRoomWithTwo(String a, String b);

  /// Discord status line: two names and how many more are in the room
  ///
  /// In en, this message translates to:
  /// **'with {a}, {b} and {count, plural, =1{one other} other{{count} others}}'**
  String discordRoomWithMany(String a, String b, int count);

  /// Switch under Discord Rich Presence
  ///
  /// In en, this message translates to:
  /// **'Show the names of who is in the room'**
  String get settingsAppearanceDiscordRoomNamesTitle;

  /// Row of the Discord settings: the account linked to this device
  ///
  /// In en, this message translates to:
  /// **'Discord account'**
  String get discordAccountTitle;

  /// The account row while none is linked, where linking is optional
  ///
  /// In en, this message translates to:
  /// **'Connect it to show what you play even when Discord is closed'**
  String get discordAccountOptional;

  /// The account row while none is linked, on iPhone and iPad
  ///
  /// In en, this message translates to:
  /// **'On this device, you need to connect it to show what you play'**
  String get discordAccountNeeded;

  /// The account row while Discord's page is open
  ///
  /// In en, this message translates to:
  /// **'Waiting for you to confirm on Discord'**
  String get discordAccountLinking;

  /// The account row once linked
  ///
  /// In en, this message translates to:
  /// **'Connected to this device'**
  String get discordAccountLinked;

  /// Button that links the Discord account
  ///
  /// In en, this message translates to:
  /// **'Connect'**
  String get discordAccountLink;

  /// Button that unlinks the Discord account
  ///
  /// In en, this message translates to:
  /// **'Disconnect'**
  String get discordAccountUnlink;

  /// Dialog when linking or unlinking failed
  ///
  /// In en, this message translates to:
  /// **'The Discord account didn\'t change'**
  String get discordAccountFailed;

  /// What to do when the Discord account was not linked or unlinked, under discordAccountFailed.
  ///
  /// In en, this message translates to:
  /// **'Try again in a moment.'**
  String get discordAccountFailedWhy;

  /// Hover text of the room badge on the Discord activity
  ///
  /// In en, this message translates to:
  /// **'In a listening room'**
  String get discordBadgeRoom;

  /// Hover text of the local-folder badge on the Discord activity
  ///
  /// In en, this message translates to:
  /// **'Local folder'**
  String get discordBadgeLocal;

  /// Button on the Discord activity, to the project's page (at most 32 characters)
  ///
  /// In en, this message translates to:
  /// **'Flumael on GitHub'**
  String get discordRepoButton;

  /// What a screen reader says of a wheel that no value was chosen on
  ///
  /// In en, this message translates to:
  /// **'Not chosen'**
  String get wheelNotChosen;

  /// Title of the sheet shown before Discord is turned on the first time
  ///
  /// In en, this message translates to:
  /// **'Turn on Discord?'**
  String get discordAboutTitle;

  /// Under discordAboutTitle, over a picture of the profile
  ///
  /// In en, this message translates to:
  /// **'Your profile will show what you are playing.'**
  String get discordAboutBody;

  /// A row of the sheet
  ///
  /// In en, this message translates to:
  /// **'What Discord receives'**
  String get discordAboutGets;

  /// Under discordAboutGets
  ///
  /// In en, this message translates to:
  /// **'The song, artist and album, the kind of library, and statistics about how its software is used.'**
  String get discordAboutGetsBody;

  /// A row of the sheet: the date is asked in the next step. It must not hint at the age that is needed.
  ///
  /// In en, this message translates to:
  /// **'First, your date of birth'**
  String get discordAboutBirth;

  /// Button that turns Discord on, where no date is asked
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get discordAboutTurnOn;

  /// Asked before Discord is turned on. It must not hint at the age that is needed.
  ///
  /// In en, this message translates to:
  /// **'When were you born?'**
  String get discordBirthTitle;

  /// Under discordBirthTitle. It must not hint at the age that is needed.
  ///
  /// In en, this message translates to:
  /// **'It is checked on this device and not kept.'**
  String get discordBirthBody;

  /// First line of the wheel for the month of birth
  ///
  /// In en, this message translates to:
  /// **'Month'**
  String get discordBirthMonth;

  /// First line of the wheel for the year of birth
  ///
  /// In en, this message translates to:
  /// **'Year'**
  String get discordBirthYear;

  /// Shown to who is too young for Discord
  ///
  /// In en, this message translates to:
  /// **'Discord cannot be turned on'**
  String get discordTooYoungTitle;

  /// Under discordTooYoungTitle
  ///
  /// In en, this message translates to:
  /// **'In Flumael, Discord is only for people aged 16 or over. Everything else works.'**
  String get discordTooYoungBody;

  /// Settings tab
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsTabNotifications;

  /// Main switch
  ///
  /// In en, this message translates to:
  /// **'System notifications'**
  String get notifyMainTitle;

  /// Main switch description
  ///
  /// In en, this message translates to:
  /// **'When Flumael is in the background'**
  String get notifyMainDesc;

  /// Row title
  ///
  /// In en, this message translates to:
  /// **'System permission'**
  String get notifyPermissionTitle;

  /// Permission state
  ///
  /// In en, this message translates to:
  /// **'Not granted'**
  String get notifyPermissionDenied;

  /// Permission state
  ///
  /// In en, this message translates to:
  /// **'Not asked yet'**
  String get notifyPermissionUnknown;

  /// Button sending a test notification
  ///
  /// In en, this message translates to:
  /// **'Test'**
  String get notifyTest;

  /// Body of the test notification
  ///
  /// In en, this message translates to:
  /// **'Notifications work.'**
  String get notifyTestBody;

  /// Group title
  ///
  /// In en, this message translates to:
  /// **'Friends'**
  String get notifyGroupFriends;

  /// Group title
  ///
  /// In en, this message translates to:
  /// **'Your room'**
  String get notifyGroupHostRoom;

  /// Group title
  ///
  /// In en, this message translates to:
  /// **'When you are a guest'**
  String get notifyGroupGuest;

  /// What the Friends notifications are.
  ///
  /// In en, this message translates to:
  /// **'Friend requests, and who wants to listen with you'**
  String get notifyGroupFriendsDesc;

  /// What the Your room notifications are.
  ///
  /// In en, this message translates to:
  /// **'Someone asks to join'**
  String get notifyGroupHostRoomDesc;

  /// What the notifications of a guest are.
  ///
  /// In en, this message translates to:
  /// **'The host\'s answer, and when the room ends or the connection is lost'**
  String get notifyGroupGuestDesc;

  /// Before the system asks for its permission.
  ///
  /// In en, this message translates to:
  /// **'Flumael\'s notifications'**
  String get notifyAskTitle;

  /// Declines to allow the notifications.
  ///
  /// In en, this message translates to:
  /// **'Not now'**
  String get notifyAskLater;

  /// Android channel name of the test notification
  ///
  /// In en, this message translates to:
  /// **'General'**
  String get notifyKindGeneral;

  /// Notification title
  ///
  /// In en, this message translates to:
  /// **'{name} wants to be your friend'**
  String notifyFriendRequestTitle(String name);

  /// Notification title: the host let you in
  ///
  /// In en, this message translates to:
  /// **'You are in {room}'**
  String notifyGuestInTitle(String room);

  /// Notification body
  ///
  /// In en, this message translates to:
  /// **'You\'re listening together'**
  String get notifyGuestInBody;

  /// Notification title: the host declined
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t rejoin {room}'**
  String notifyGuestRefusedTitle(String room);

  /// Under the name in the profile header
  ///
  /// In en, this message translates to:
  /// **'{device}, this device'**
  String profileDeviceLine(String device);

  /// Button: picks a profile picture
  ///
  /// In en, this message translates to:
  /// **'Choose picture'**
  String get profilePictureChoose;

  /// Button: picks another profile picture
  ///
  /// In en, this message translates to:
  /// **'Change picture'**
  String get profilePictureChange;

  /// Button: back to the initial and colour
  ///
  /// In en, this message translates to:
  /// **'Remove picture'**
  String get profilePictureRemove;

  /// Error: the picked file could not be read as an image
  ///
  /// In en, this message translates to:
  /// **'Flumael can\'t open this picture. Choose another.'**
  String get profilePictureNotAnImage;

  /// Error: the picked file is too large
  ///
  /// In en, this message translates to:
  /// **'This picture is too large. Choose one under 25 MB.'**
  String get profilePictureTooLarge;

  /// Title of the error when the picture chosen for the profile cannot be used.
  ///
  /// In en, this message translates to:
  /// **'The picture didn\'t change'**
  String get profilePictureUnchanged;

  /// Confirmation title
  ///
  /// In en, this message translates to:
  /// **'Remove {name} from the room?'**
  String roomRemoveConfirmTitle(String name);

  /// Body of the remove-guest confirmation.
  ///
  /// In en, this message translates to:
  /// **'{name} stops listening. To come back, they have to ask again.'**
  String roomRemoveConfirmBody(String name);

  /// Add sheet subtitle while the host's name is not known yet.
  ///
  /// In en, this message translates to:
  /// **'The host\'s library'**
  String get roomHostLibrary;

  /// Search field label while the host's name is not known yet.
  ///
  /// In en, this message translates to:
  /// **'Search the host\'s library'**
  String get roomSearchHostLibraryGeneric;

  /// Licenses page, when reading them failed.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the licences.'**
  String get settingsInfoLicensesLoadFailed;

  /// Heading of the recent searches in the suggestions that drop from the search field.
  ///
  /// In en, this message translates to:
  /// **'Recent searches'**
  String get searchRecent;

  /// Tooltip of the × on a recent search.
  ///
  /// In en, this message translates to:
  /// **'Remove “{query}” from recent searches'**
  String searchRecentRemove(String query);

  /// In the menu of an item opened from a search.
  ///
  /// In en, this message translates to:
  /// **'Remove from recent searches'**
  String get searchForgetFound;

  /// What an item is, under its name.
  ///
  /// In en, this message translates to:
  /// **'Playlist'**
  String get kindPlaylist;

  /// What an item is, under its name.
  ///
  /// In en, this message translates to:
  /// **'Song'**
  String get kindSong;

  /// What a screen reader hears for the suggestions panel under the empty search field.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get searchSuggestions;

  /// Home section: albums, playlists and artists to go back to.
  ///
  /// In en, this message translates to:
  /// **'Pick up where you left off'**
  String get homeShortcuts;

  /// Home: title over the friends listening now
  ///
  /// In en, this message translates to:
  /// **'Friends listening'**
  String get homeFriendsListening;

  /// A room a friend hosts and how many are in it
  ///
  /// In en, this message translates to:
  /// **'{room}, {count, plural, =1{1 person} other{{count} people}}'**
  String friendsRoomCount(String room, int count);

  /// Under a friend on a phone Home: hosting a room or in somebody else's
  ///
  /// In en, this message translates to:
  /// **'in a room'**
  String get friendsInRoomShort;

  /// A friend is in the room of another person
  ///
  /// In en, this message translates to:
  /// **'In a room with {name}'**
  String friendsInRoomWith(String name);

  /// Friends list: the ones listening now
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get friendsListeningGroup;

  /// Friends list: the ones not listening now
  ///
  /// In en, this message translates to:
  /// **'Others'**
  String get friendsOthersGroup;

  /// Under the name of who sent a friend request
  ///
  /// In en, this message translates to:
  /// **'Wants to be friends'**
  String get friendsAsksYou;

  /// The pause button of a listening room's guest who may not pause the room: only this device stops.
  ///
  /// In en, this message translates to:
  /// **'Pause here'**
  String get playerPauseHere;

  /// The same button once this device is paused and the room goes on: it plays along again.
  ///
  /// In en, this message translates to:
  /// **'Resume here'**
  String get playerResumeHere;

  /// On the same button, disabled, while the host has paused the room for everybody
  ///
  /// In en, this message translates to:
  /// **'The room is paused'**
  String get playerRoomPaused;

  /// Error shown when a server could not be used, for a reason that is neither the network nor the sign-in.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t connect. Check that the server is on, then its address and your password.'**
  String get settingsServersConnectFailed;

  /// Title of the error when a saved server cannot be put in use.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t use {name}'**
  String settingsServersUseFailed(String name);

  /// Title of the error when a folder of the device cannot be read.
  ///
  /// In en, this message translates to:
  /// **'The library wasn\'t updated'**
  String get settingsServersIndexFailed;

  /// Title of the error when the list of a server's libraries does not come.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the libraries'**
  String get settingsServersLibrariesFailed;

  /// Title of the error when one of a server's addresses could not be removed.
  ///
  /// In en, this message translates to:
  /// **'The address wasn\'t removed'**
  String get settingsServersAddressKept;

  /// Title of the error when the changes to a server could not be saved.
  ///
  /// In en, this message translates to:
  /// **'The changes weren\'t saved'**
  String get settingsServersUnsaved;

  /// Error shown when a local or shared folder cannot be opened.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open this folder. Check that it still exists.'**
  String get settingsServersFolderFailed;

  /// State of a folder on a Mac, an iPhone or an iPad that the system opens only once the user has chosen it again, in the place of Reachable. The button beside it is settingsAddChooseFolder.
  ///
  /// In en, this message translates to:
  /// **'Folder to choose again'**
  String get settingsServersChooseAgain;

  /// Why a folder did not open, under settingsStorageFolderFailed: another one than the saved one was chosen.
  ///
  /// In en, this message translates to:
  /// **'{name} is in {path}. To use another folder, change it on its page.'**
  String settingsServersOtherFolder(String name, String path);

  /// Heading of the first section of Appearance: theme, colours, motion.
  ///
  /// In en, this message translates to:
  /// **'Interface'**
  String get settingsAppearanceInterfaceSection;

  /// Where the track name goes in the small player and the header over the player pages, with nothing playing.
  ///
  /// In en, this message translates to:
  /// **'No song'**
  String get playerNoTrack;

  /// Beside the heading Up next in the player queue, when the playing track is the last one.
  ///
  /// In en, this message translates to:
  /// **'Nothing else'**
  String get playerNothingNext;

  /// Top of the Friends list while the feature is off, beside Turn on.
  ///
  /// In en, this message translates to:
  /// **'Friends are off.'**
  String get friendsOffLine;

  /// Under the name field when creating a playlist fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t create the playlist. Try again.'**
  String get libraryCreatePlaylistFailed;

  /// Under the name field when renaming a playlist fails.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t rename the playlist. Try again.'**
  String get libraryRenamePlaylistFailed;

  /// How many of an album's tracks are on this device.
  ///
  /// In en, this message translates to:
  /// **'{here} of {count, plural, =1{1 song} other{{count} songs}}'**
  String trackCountOf(int here, int count);

  /// On an artist's or a genre's page, when its tracks could not be read; beside it a Try again button.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the songs.'**
  String get detailTracksFailed;

  /// Title on an artist's page when neither the songs nor the albums could be read.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load the artist'**
  String get artistFailed;

  /// A saved server cannot be used until its password is typed again.
  ///
  /// In en, this message translates to:
  /// **'The session has expired. Type the password again in the server settings.'**
  String get settingsServersSignInRequired;

  /// Heading of the albums and playlists the user pinned, in the sidebar, and how many there are when a server is removed
  ///
  /// In en, this message translates to:
  /// **'Pinned'**
  String get pinned;

  /// Menu item: keeps an album or a playlist among the pinned ones
  ///
  /// In en, this message translates to:
  /// **'Pin'**
  String get pinItem;

  /// Menu item and button: takes an album or a playlist out of the pinned ones
  ///
  /// In en, this message translates to:
  /// **'Unpin'**
  String get unpinItem;

  /// Under the Pinned heading of the sidebar while nothing is pinned
  ///
  /// In en, this message translates to:
  /// **'Drag an album or a playlist here, or pin it from its menu'**
  String get pinnedEmpty;

  /// Title of the page of a pinned album the server does not have any more
  ///
  /// In en, this message translates to:
  /// **'This album is no longer in the library'**
  String get pinnedGoneAlbum;

  /// Title of the page of a pinned playlist the server does not have any more
  ///
  /// In en, this message translates to:
  /// **'This playlist is no longer in the library'**
  String get pinnedGonePlaylist;

  /// Under the title that says a pinned album or playlist is gone, over the Unpin button
  ///
  /// In en, this message translates to:
  /// **'It is still among the pinned ones.'**
  String get pinnedGoneMessage;

  /// Home's title while no server is in use
  ///
  /// In en, this message translates to:
  /// **'Where is your music?'**
  String get homeSourcesTitle;

  /// Under Home's title when no server was ever added
  ///
  /// In en, this message translates to:
  /// **'You can add more later.'**
  String get homeSourcesFirst;

  /// Under Home's title when servers are saved but none is in use
  ///
  /// In en, this message translates to:
  /// **'Use one of your sources, or add another.'**
  String get homeSourcesSaved;

  /// The Samba source, among the ones that can be added
  ///
  /// In en, this message translates to:
  /// **'Network folder'**
  String get settingsAddSambaTitle;

  /// The local folder source, among the ones that can be added
  ///
  /// In en, this message translates to:
  /// **'On this device'**
  String get settingsAddDeviceTitle;

  /// After connecting to a server with several music libraries
  ///
  /// In en, this message translates to:
  /// **'Which library do you want to listen to?'**
  String get settingsAddLibraryQuestion;

  /// Help under the user name field when adding a Plex server
  ///
  /// In en, this message translates to:
  /// **'Your Plex account'**
  String get settingsAddPlexAccount;

  /// Error under an empty user name field
  ///
  /// In en, this message translates to:
  /// **'Enter the username'**
  String get settingsServersUserRequired;

  /// Error under a server address that cannot be read
  ///
  /// In en, this message translates to:
  /// **'Enter an address such as 192.168.1.20'**
  String get settingsServersAddressInvalid;

  /// Something answered at the address, but not Jellyfin
  ///
  /// In en, this message translates to:
  /// **'No Jellyfin server at this address'**
  String get settingsServersNotJellyfin;

  /// plex.tv, where the account signs in, could not be reached
  ///
  /// In en, this message translates to:
  /// **'Plex isn\'t responding. Check your internet connection.'**
  String get settingsServersPlexTvUnreachable;

  /// A person's sound is aligned with the host's; after the device or the number of people, lower case
  ///
  /// In en, this message translates to:
  /// **'in sync'**
  String get roomSyncIn;

  /// A person's sound is being aligned; after the device or the number of people, lower case
  ///
  /// In en, this message translates to:
  /// **'syncing…'**
  String get roomSyncAligning;

  /// A person has just come into the room; after the device, lower case
  ///
  /// In en, this message translates to:
  /// **'joining'**
  String get roomSyncArriving;

  /// After the number of people: this device is paused while the room plays on
  ///
  /// In en, this message translates to:
  /// **'paused on this device'**
  String get roomHeldHere;

  /// Tooltip of a round button: unfolds the QR code of an invite or of a friend link under it.
  ///
  /// In en, this message translates to:
  /// **'Show the QR code'**
  String get inviteShowQr;

  /// Button on a phone: opens the system's share sheet with the room's invite link.
  ///
  /// In en, this message translates to:
  /// **'Share the invite'**
  String get roomShareInvite;

  /// Button beside roomShareInvite: copies the invite link.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get roomCopyLink;

  /// What the picture is, to a screen reader.
  ///
  /// In en, this message translates to:
  /// **'QR code of the invite'**
  String get roomQr;

  /// Under the QR code of a room's invite or of a friend link.
  ///
  /// In en, this message translates to:
  /// **'Point the other phone\'s camera at it'**
  String get roomQrHint;

  /// Button: copies a room's invite link
  ///
  /// In en, this message translates to:
  /// **'Copy invite link'**
  String get roomCopyInviteLink;

  /// What a person in the room may do
  ///
  /// In en, this message translates to:
  /// **'Can add songs'**
  String get roomMayAdd;

  /// What a person in the room may do
  ///
  /// In en, this message translates to:
  /// **'Can change the queue'**
  String get roomMayQueue;

  /// What a person in the room may do; also the switch that allows it
  ///
  /// In en, this message translates to:
  /// **'Can control the player'**
  String get roomMayControl;

  /// Under roomGrantAdd
  ///
  /// In en, this message translates to:
  /// **'At the end of the queue or right after the current song'**
  String get roomGrantAddHelp;

  /// Under roomGrantQueue
  ///
  /// In en, this message translates to:
  /// **'Move and remove songs'**
  String get roomGrantQueueHelp;

  /// Under roomMayControl, as a switch
  ///
  /// In en, this message translates to:
  /// **'Pause, skip and seek'**
  String get roomGrantControlHelp;

  /// What a guest may do: only listen
  ///
  /// In en, this message translates to:
  /// **'You can only listen. The queue and the player are up to {host}. Pausing stops only this device.'**
  String roomGuestListen(String host);

  /// What a guest may do: add
  ///
  /// In en, this message translates to:
  /// **'You can add songs. Skipping is up to {host}. Pausing stops only this device.'**
  String roomGuestAdd(String host);

  /// What a guest may do: edit the queue
  ///
  /// In en, this message translates to:
  /// **'You can move and remove songs. New songs and skipping are up to {host}. Pausing stops only this device.'**
  String roomGuestQueue(String host);

  /// What a guest may do: add and edit the queue
  ///
  /// In en, this message translates to:
  /// **'You can add songs and change the queue. Skipping is up to {host}. Pausing stops only this device.'**
  String roomGuestAddQueue(String host);

  /// What a guest may do: control playback
  ///
  /// In en, this message translates to:
  /// **'You can pause and skip. The queue is up to {host}.'**
  String roomGuestControl(String host);

  /// What a guest may do: add and control
  ///
  /// In en, this message translates to:
  /// **'You can add songs, pause and skip. The order of the queue is up to {host}.'**
  String roomGuestAddControl(String host);

  /// What a guest may do: edit the queue and control
  ///
  /// In en, this message translates to:
  /// **'You can change the queue, pause and skip. New songs are up to {host}.'**
  String roomGuestQueueControl(String host);

  /// What a guest may do: everything a guest can
  ///
  /// In en, this message translates to:
  /// **'You can add songs, change the queue, pause and skip. Shuffle and repeat are up to {host}.'**
  String roomGuestAll(String host);

  /// Section of a guest's room page: this device's own settings
  ///
  /// In en, this message translates to:
  /// **'This device'**
  String get roomThisDevice;

  /// After the number of people, for a room on the network that needs its code
  ///
  /// In en, this message translates to:
  /// **'needs a code'**
  String get roomAsksCode;

  /// After the number of people, for a room on the network
  ///
  /// In en, this message translates to:
  /// **'playing {track}'**
  String roomPlays(String track);

  /// The one field of the join sheet
  ///
  /// In en, this message translates to:
  /// **'Code or invite link'**
  String get roomCodeOrLink;

  /// Under roomCodeOrLink
  ///
  /// In en, this message translates to:
  /// **'You can also enter an address, such as 192.168.1.20'**
  String get roomCodeOrLinkHelp;

  /// Error under roomCodeOrLink: empty or unreadable
  ///
  /// In en, this message translates to:
  /// **'Type a six-character code or paste an invite link.'**
  String get roomCodeOrLinkInvalid;

  /// Error under roomCodeOrLink: a word tried as a device's name
  ///
  /// In en, this message translates to:
  /// **'No room found with this name. If it\'s a code, check its six characters.'**
  String get roomWordUnreachable;

  /// Section of the host's room page: who may find the room, its code and its invite link
  ///
  /// In en, this message translates to:
  /// **'Invite'**
  String get roomInvite;

  /// In an open room's settings: visible on the network, or with the code only
  ///
  /// In en, this message translates to:
  /// **'How people join'**
  String get roomVisibilityThis;

  /// Opens the whole list of an artist's tracks, from the section that shows five of them
  ///
  /// In en, this message translates to:
  /// **'All {count}'**
  String artistAllTracks(int count);

  /// Title of the page with all of an artist's tracks
  ///
  /// In en, this message translates to:
  /// **'Songs by {artist}'**
  String artistTracksTitle(String artist);

  /// The order of the albums on an artist's page
  ///
  /// In en, this message translates to:
  /// **'Newest first'**
  String get artistNewestFirst;

  /// Under the running download: how many albums and playlists come after it
  ///
  /// In en, this message translates to:
  /// **'{count} waiting'**
  String downloadsWaiting(int count);

  /// After the room the downloads take: the server they come from
  ///
  /// In en, this message translates to:
  /// **'from {server}'**
  String downloadsFromServer(String server);

  /// Stops the download running, beside its name
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get downloadsStop;

  /// Join sheet: a room picked from the network list could not be reached
  ///
  /// In en, this message translates to:
  /// **'That room isn\'t responding.'**
  String get roomNotAnswering;

  /// The button that puts the open player away.
  ///
  /// In en, this message translates to:
  /// **'Close player'**
  String get playerClose;

  /// Arrow beside Library in the sidebar, sections shown.
  ///
  /// In en, this message translates to:
  /// **'Hide sections'**
  String get sidebarCollapseLibrary;

  /// Arrow beside Library in the sidebar, sections hidden.
  ///
  /// In en, this message translates to:
  /// **'Show sections'**
  String get sidebarExpandLibrary;

  /// Tooltip of the button that does it
  ///
  /// In en, this message translates to:
  /// **'Collapse sidebar'**
  String get sidebarCollapse;

  /// Tooltip of the button that does it
  ///
  /// In en, this message translates to:
  /// **'Expand sidebar'**
  String get sidebarExpand;

  /// The small cover over the lyrics or the queue: a press gives the large one back
  ///
  /// In en, this message translates to:
  /// **'Back to the cover'**
  String get playerShowCover;

  /// Tooltip of the button that does it
  ///
  /// In en, this message translates to:
  /// **'Collapse player'**
  String get playerFold;

  /// Tooltip of the button that does it
  ///
  /// In en, this message translates to:
  /// **'Expand player'**
  String get playerUnfold;

  /// Announced for the profile at the foot of the sidebar.
  ///
  /// In en, this message translates to:
  /// **'{name}, your profile'**
  String sidebarProfile(String name);

  /// Under the name at the foot of the sidebar while the server in use does not answer.
  ///
  /// In en, this message translates to:
  /// **'Server unreachable'**
  String get sidebarServerAway;

  /// The user's own page: the narrow bar's title
  ///
  /// In en, this message translates to:
  /// **'Profile'**
  String get navProfile;

  /// Profile: the tab with the listening statistics
  ///
  /// In en, this message translates to:
  /// **'Listening'**
  String get profileTabListening;

  /// Settings, Sharing: under this device's name, about the symbols beside it.
  ///
  /// In en, this message translates to:
  /// **'Check that a friend sees the same symbols'**
  String get sharingSymbolsHint;

  /// Settings, Sharing: over the song, in the picture of what friends see.
  ///
  /// In en, this message translates to:
  /// **'Listening now'**
  String get sharingSeenListening;

  /// Settings, Sharing: over the song, in the picture of what friends see while it is paused.
  ///
  /// In en, this message translates to:
  /// **'Paused'**
  String get sharingSeenPaused;

  /// Settings, Sharing: over the song, in the picture of what Discord shows.
  ///
  /// In en, this message translates to:
  /// **'Listening to Flumael'**
  String get sharingSeenDiscord;

  /// Settings, Sharing: over the song in the Discord picture, while the song is paused.
  ///
  /// In en, this message translates to:
  /// **'Shown only while it plays'**
  String get sharingSeenDiscordPaused;

  /// Settings, Sharing: over the greyed song, in a private session.
  ///
  /// In en, this message translates to:
  /// **'Hidden, the session is private'**
  String get sharingSeenPrivate;

  /// Settings, Sharing: over the greyed song, with Friends or Discord off.
  ///
  /// In en, this message translates to:
  /// **'Off, nobody sees you'**
  String get sharingSeenOff;

  /// Settings, Sharing: over the greyed song, where Discord needs a linked account and there is none.
  ///
  /// In en, this message translates to:
  /// **'Not shown until you connect an account'**
  String get sharingSeenNoAccount;

  /// Settings: the section on what is shared with others
  ///
  /// In en, this message translates to:
  /// **'Sharing'**
  String get settingsSharingTitle;

  /// Profile: read after the name, which a tap turns into a field
  ///
  /// In en, this message translates to:
  /// **'Change name'**
  String get profileNameEdit;

  /// Profile statistics: the longest period. The others are friendsDays
  ///
  /// In en, this message translates to:
  /// **'12 months'**
  String get profilePeriodYear;

  /// A length of listening in whole hours, in words
  ///
  /// In en, this message translates to:
  /// **'{hours, plural, =1{1 hour} other{{hours} hours}}'**
  String profileHours(int hours);

  /// A length of listening under an hour, in words
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{1 minute} other{{minutes} minutes}}'**
  String profileMinutes(int minutes);

  /// profileHours and profileMinutes together: '12 hours and 40 minutes'
  ///
  /// In en, this message translates to:
  /// **'{hours} and {minutes}'**
  String profileHoursAndMinutes(String hours, String minutes);

  /// In the place of the time listened when it is none
  ///
  /// In en, this message translates to:
  /// **'Nothing played'**
  String get profileNoListens;

  /// Under the time listened, when there is nothing to compare it with
  ///
  /// In en, this message translates to:
  /// **'In the last {days} days'**
  String profileInDays(int days);

  /// As profileInDays, for the longest period
  ///
  /// In en, this message translates to:
  /// **'In the last 12 months'**
  String get profileInYear;

  /// The time listened against the same stretch before; duration in words
  ///
  /// In en, this message translates to:
  /// **'{duration} more than in the {days} days before'**
  String profileMoreThanBefore(String duration, int days);

  /// As profileMoreThanBefore
  ///
  /// In en, this message translates to:
  /// **'{duration} less than in the {days} days before'**
  String profileLessThanBefore(String duration, int days);

  /// As profileMoreThanBefore, when they are alike
  ///
  /// In en, this message translates to:
  /// **'As much as in the {days} days before'**
  String profileSameAsBefore(int days);

  /// How often a song was played, in its row
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 play} other{{count} plays}}'**
  String trackPlays(int count);

  /// The word under the number of plays
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{play} other{plays}}'**
  String profilePlaysWord(int count);

  /// The word under the number of different artists
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{artist} other{artists}}'**
  String profileArtistsWord(int count);

  /// The word under the number of different tracks
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{song} other{songs}}'**
  String profileTracksWord(int count);

  /// Title of the chart with a bar for each day
  ///
  /// In en, this message translates to:
  /// **'Day by day'**
  String get profileByDay;

  /// Title of the chart with a bar for each month
  ///
  /// In en, this message translates to:
  /// **'Month by month'**
  String get profileByMonth;

  /// Over the chart: the day or month listened to most, and how long in words
  ///
  /// In en, this message translates to:
  /// **'Highest: {when}, {duration}'**
  String profileMost(String when, String duration);

  /// In the profile, over the songs listened to last, and the title of their page.
  ///
  /// In en, this message translates to:
  /// **'Recent listens'**
  String get recentListensTitle;

  /// Over the songs listened to today.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get recentListensToday;

  /// Over the songs listened to yesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get recentListensYesterday;

  /// Section of the profile
  ///
  /// In en, this message translates to:
  /// **'Most played artists'**
  String get profileTopArtists;

  /// Section of the profile
  ///
  /// In en, this message translates to:
  /// **'Most played albums'**
  String get profileTopAlbums;

  /// Section of the profile
  ///
  /// In en, this message translates to:
  /// **'Most played songs'**
  String get profileTopTracks;

  /// Section of the profile
  ///
  /// In en, this message translates to:
  /// **'Most played genres'**
  String get profileTopGenres;

  /// The profile's statistics with an empty log
  ///
  /// In en, this message translates to:
  /// **'Nothing played yet'**
  String get profileEmptyTitle;

  /// Under profileEmptyTitle
  ///
  /// In en, this message translates to:
  /// **'Here you\'ll see how much and when you listen, and what you play most.'**
  String get profileEmptyBody;

  /// The statistics could not be read from this device
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t load your statistics'**
  String get profileStatsFailed;

  /// Over the chart, after a day or a month with no listening: Saturday, nothing played
  ///
  /// In en, this message translates to:
  /// **'nothing played'**
  String get profileNothingThen;

  /// Leaves the first run for Home, whatever is left of it.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get welcomeLater;

  /// Message on Home, once, for who left the questions of the first run unanswered
  ///
  /// In en, this message translates to:
  /// **'You can choose what you like at any time, in the Home settings'**
  String get welcomeLaterWhere;

  /// The button of that message: opens the questions
  ///
  /// In en, this message translates to:
  /// **'Choose'**
  String get welcomeLaterChoose;

  /// Goes past one step of the first run with nothing chosen.
  ///
  /// In en, this message translates to:
  /// **'Skip'**
  String get welcomeSkip;

  /// First run: a server is being signed in to.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get welcomeConnecting;

  /// First run, read aloud: the server answered, and the covers are coming.
  ///
  /// In en, this message translates to:
  /// **'Connected'**
  String get welcomeConnected;

  /// First run: over the letters of a Plex code.
  ///
  /// In en, this message translates to:
  /// **'Type this code at {address}.'**
  String welcomeCode(String address);

  /// Read aloud: the code, letter by letter.
  ///
  /// In en, this message translates to:
  /// **'Code: {letters}'**
  String welcomeCodeLetters(String letters);

  /// Opens the page where the code is typed.
  ///
  /// In en, this message translates to:
  /// **'Open {address}'**
  String welcomeCodeOpen(String address);

  /// First run: the page was opened, and nobody typed the code yet.
  ///
  /// In en, this message translates to:
  /// **'Waiting for the code'**
  String get welcomeCodeWaits;

  /// First run: signs in to Plex without the code.
  ///
  /// In en, this message translates to:
  /// **'Use address and password'**
  String get welcomeByPassword;

  /// First run: the Plex account was linked and has nothing in it.
  ///
  /// In en, this message translates to:
  /// **'This account has no server.'**
  String get welcomeNoServers;

  /// First run: the title over the servers of an account.
  ///
  /// In en, this message translates to:
  /// **'Choose the server'**
  String get welcomeServer;

  /// Under a server of the account's own.
  ///
  /// In en, this message translates to:
  /// **'Your server'**
  String get welcomeServerOwn;

  /// Under a server somebody shared with the account.
  ///
  /// In en, this message translates to:
  /// **'Shared with you'**
  String get welcomeServerShared;

  /// First run: the title over the music libraries of a server.
  ///
  /// In en, this message translates to:
  /// **'Choose the library'**
  String get welcomeLibrary;

  /// Under the address of a Jellyfin server.
  ///
  /// In en, this message translates to:
  /// **'The one you use in the browser'**
  String get welcomeAddressHelp;

  /// First run: over the form of a network folder.
  ///
  /// In en, this message translates to:
  /// **'Enter a username and password only if needed.'**
  String get welcomeOptionalSignIn;

  /// First run: the folder is being read and nothing was found yet.
  ///
  /// In en, this message translates to:
  /// **'Looking for songs…'**
  String get welcomeReading;

  /// First run: how many songs the folder has, so far.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song found} other{{count} songs found}}'**
  String welcomeFound(int count);

  /// First run: the folder was read and has no music.
  ///
  /// In en, this message translates to:
  /// **'There are no songs in this folder.'**
  String get welcomeNothingFound;

  /// First run: goes back to choose another folder.
  ///
  /// In en, this message translates to:
  /// **'Choose another'**
  String get welcomeAnotherFolder;

  /// First run: the title over the genres.
  ///
  /// In en, this message translates to:
  /// **'Choose genres'**
  String get welcomeGenres;

  /// First run: the title over the artists.
  ///
  /// In en, this message translates to:
  /// **'Choose artists'**
  String get welcomeArtists;

  /// First run: the title over the albums.
  ///
  /// In en, this message translates to:
  /// **'Choose albums'**
  String get welcomeAlbums;

  /// First run: opens a field, for an artist who is not among the ones shown.
  ///
  /// In en, this message translates to:
  /// **'Find an artist'**
  String get welcomeFindArtist;

  /// First run: the search found nobody.
  ///
  /// In en, this message translates to:
  /// **'No artist with this name.'**
  String get welcomeNoArtist;

  /// The app's language, in the settings and on the first screen.
  ///
  /// In en, this message translates to:
  /// **'Language'**
  String get languageTitle;

  /// Title of the privacy words on the About page.
  ///
  /// In en, this message translates to:
  /// **'Privacy'**
  String get privacyTitle;

  /// The privacy policy, in the app. Same content as PRIVACY.md.
  ///
  /// In en, this message translates to:
  /// **'Flumael sends nothing to its author. It has no account of its own and no advertising. Some data goes to the services you choose, as told here.\n\nIt connects to the servers you add with the sign-in details you enter, which stay in this device\'s keychain. Plex and Jellyfin also receive the app\'s version, the name or model of this device and an identifier made for this installation. What goes to an address that starts with http:// is not encrypted, sign-in included. Signing in to Plex goes through plex.tv. While you add a network folder or a Jellyfin server, the app asks the local network which ones are there. The question says nothing about you. Your listening history, your recent searches, your Library, playlists and downloads stay on this device; your server is also told what you play. A backup you make of an iPhone, an iPad or a Mac holds the history, the playlists and the settings too.\n\nFriends and rooms connect devices directly to each other, and only when you turn them on. While Friends is on, or a room you host is open, your name, at first that of this device, can be seen on the local network. The audio and the pictures of a room travel on it without encryption. Friends see what you play and what you have played, unless you turn on a private session. Whom you block is kept on this device alone, and nobody is told. Discord shows what you play only if you turn it on, through its app on this device or an account you link, whose sign-in stays in the keychain too. In a room it also learns how many people are listening, or their names if you choose so. While it is on, its software may also send Discord statistics about how it is used. The author does not receive them. Discord is only for people aged 16 or over: the date of birth you may be asked for is checked on this device and not kept.\n\nWhere the law makes every app ask for it, the app reads the age range that your Apple or Google account shares. It only serves to keep Discord off for people under 16, and is neither kept nor sent to anyone.\n\nRemoving a server deletes what the app kept for it. “Erase all data”, in the settings, deletes everything.'**
  String get privacyBody;

  /// Snackbar after tracks were added to two or more playlists at once.
  ///
  /// In en, this message translates to:
  /// **'Added to {count} playlists'**
  String commonAddedToPlaylists(int count);

  /// Beside "Up next": the album, playlist or mix the queue was started from. A link to it.
  ///
  /// In en, this message translates to:
  /// **'From {name}'**
  String playerQueueFrom(String name);

  /// Snackbar after a row was swiped to make its track a favourite.
  ///
  /// In en, this message translates to:
  /// **'Added to favourites'**
  String get menuFavoriteAdded;

  /// Snackbar after a row was swiped to take its track out of the favourites.
  ///
  /// In en, this message translates to:
  /// **'Removed from favourites'**
  String get menuFavoriteRemoved;

  /// Snackbar: something was made a favourite while the server is out of reach; it is told later.
  ///
  /// In en, this message translates to:
  /// **'Added to favourites. The server will know when it answers'**
  String get menuFavoriteAddedLater;

  /// Snackbar: something was taken out of the favourites while the server is out of reach; it is told later.
  ///
  /// In en, this message translates to:
  /// **'Removed from favourites. The server will know when it answers'**
  String get menuFavoriteRemovedLater;

  /// Mac menu bar, app menu: the standard item that opens the About panel.
  ///
  /// In en, this message translates to:
  /// **'About {app}'**
  String menuBarAbout(String app);

  /// Mac menu bar, app menu: opens the settings, with the ellipsis of the Mac.
  ///
  /// In en, this message translates to:
  /// **'Settings…'**
  String get menuBarSettings;

  /// Mac menu bar, app menu: the system's Services submenu.
  ///
  /// In en, this message translates to:
  /// **'Services'**
  String get menuBarServices;

  /// Mac menu bar, app menu: hides the app.
  ///
  /// In en, this message translates to:
  /// **'Hide {app}'**
  String menuBarHide(String app);

  /// Mac menu bar, app menu: hides the other apps, in the words of the Mac.
  ///
  /// In en, this message translates to:
  /// **'Hide Others'**
  String get menuBarHideOthers;

  /// Mac menu bar, app menu: shows every app again, in the words of the Mac.
  ///
  /// In en, this message translates to:
  /// **'Show All'**
  String get menuBarShowAll;

  /// Mac menu bar, app menu: quits the app.
  ///
  /// In en, this message translates to:
  /// **'Quit {app}'**
  String menuBarQuit(String app);

  /// Mac menu bar: the Edit menu, in the words of the Mac.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get menuBarEdit;

  /// Mac menu bar, Edit menu: does again what was undone.
  ///
  /// In en, this message translates to:
  /// **'Redo'**
  String get menuBarRedo;

  /// Mac menu bar, Playback menu.
  ///
  /// In en, this message translates to:
  /// **'Forward 10 seconds'**
  String get menuBarForward;

  /// Mac menu bar, Playback menu.
  ///
  /// In en, this message translates to:
  /// **'Back 10 seconds'**
  String get menuBarBack;

  /// Mac menu bar, Playback menu.
  ///
  /// In en, this message translates to:
  /// **'Turn the volume up'**
  String get menuBarLouder;

  /// Mac menu bar, Playback menu.
  ///
  /// In en, this message translates to:
  /// **'Turn the volume down'**
  String get menuBarQuieter;

  /// On the repeat button above the queue, when the whole queue repeats. As short as possible.
  ///
  /// In en, this message translates to:
  /// **'Repeat all'**
  String get playerRepeatAll;

  /// On the repeat button above the queue, when one song repeats. As short as possible.
  ///
  /// In en, this message translates to:
  /// **'Repeat song'**
  String get playerRepeatOne;

  /// Mac menu bar, Playback menu: the submenu of the ways the queue repeats.
  ///
  /// In en, this message translates to:
  /// **'Repeat'**
  String get menuBarRepeat;

  /// Mac menu bar, under Repeat: the queue does not repeat.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get menuBarRepeatOff;

  /// Mac menu bar, under Repeat: every song.
  ///
  /// In en, this message translates to:
  /// **'All'**
  String get menuBarRepeatAll;

  /// Mac menu bar, under Repeat: the song that is playing.
  ///
  /// In en, this message translates to:
  /// **'One'**
  String get menuBarRepeatOne;

  /// Mac menu bar: the View menu, in the words of the Mac.
  ///
  /// In en, this message translates to:
  /// **'View'**
  String get menuBarView;

  /// Mac menu bar, View menu: opens the player over the window, or closes it.
  ///
  /// In en, this message translates to:
  /// **'Full-window player'**
  String get menuBarPlayer;

  /// Mac menu bar, View menu: the window takes the whole screen, in the words of the Mac.
  ///
  /// In en, this message translates to:
  /// **'Enter Full Screen'**
  String get menuBarFullScreen;

  /// Mac menu bar: the Window menu, in the words of the Mac.
  ///
  /// In en, this message translates to:
  /// **'Window'**
  String get menuBarWindow;

  /// Mac menu bar, Window menu: the window goes to the Dock, in the words of the Mac.
  ///
  /// In en, this message translates to:
  /// **'Minimise'**
  String get menuBarMinimise;

  /// Mac menu bar, Window menu, in the words of the Mac.
  ///
  /// In en, this message translates to:
  /// **'Zoom'**
  String get menuBarZoom;

  /// Mac menu bar, Window menu, in the words of the Mac.
  ///
  /// In en, this message translates to:
  /// **'Bring All to Front'**
  String get menuBarFront;

  /// Mac menu bar: the Help menu.
  ///
  /// In en, this message translates to:
  /// **'Help'**
  String get menuBarHelp;

  /// Title of the sheet that lists the keyboard shortcuts, and the row in About that opens it.
  ///
  /// In en, this message translates to:
  /// **'Keyboard shortcuts'**
  String get shortcutsTitle;

  /// Shortcuts sheet: the group of the playback keys.
  ///
  /// In en, this message translates to:
  /// **'Playback'**
  String get shortcutsPlayback;

  /// Shortcuts sheet: the group of the keys that move about the app.
  ///
  /// In en, this message translates to:
  /// **'App'**
  String get shortcutsApp;

  /// Shortcuts sheet: what the space bar does.
  ///
  /// In en, this message translates to:
  /// **'Play or pause'**
  String get shortcutPlayPause;

  /// Shortcuts sheet: what Ctrl with the left and right arrows does.
  ///
  /// In en, this message translates to:
  /// **'Previous or next song'**
  String get shortcutTracks;

  /// Shortcuts sheet: what Shift with the left and right arrows does.
  ///
  /// In en, this message translates to:
  /// **'10 seconds back or ahead'**
  String get shortcutSeek;

  /// Shortcuts sheet: go back a page, or close what is open.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get shortcutBack;

  /// Keyboard shortcut: moves the focus from one part of the window to the next.
  ///
  /// In en, this message translates to:
  /// **'Between sidebar, page and player'**
  String get shortcutPanes;

  /// Keyboard shortcut: reads the page on screen again.
  ///
  /// In en, this message translates to:
  /// **'Refresh the page'**
  String get shortcutRefresh;

  /// Shortcuts sheet: Ctrl or Command with 1 to 4 opens Home, Library, Downloads and Friends.
  ///
  /// In en, this message translates to:
  /// **'The sections'**
  String get shortcutSections;

  /// Shortcuts sheet: Ctrl+A or Command+A picks every song of the list on screen
  ///
  /// In en, this message translates to:
  /// **'Select all the songs in the list'**
  String get shortcutSelectAll;

  /// Shortcuts sheet: opens the menu of the focused row or cover.
  ///
  /// In en, this message translates to:
  /// **'Menu of the selected item'**
  String get shortcutMenu;

  /// Shortcuts sheet: opens this very sheet.
  ///
  /// In en, this message translates to:
  /// **'These shortcuts'**
  String get shortcutThis;

  /// Shortcuts sheet: moves the focused track up or down the queue.
  ///
  /// In en, this message translates to:
  /// **'Move the selected song'**
  String get shortcutQueueMove;

  /// The space bar, as printed or called on a keyboard.
  ///
  /// In en, this message translates to:
  /// **'Space'**
  String get keySpace;

  /// The Shift key, as called on a keyboard of this language.
  ///
  /// In en, this message translates to:
  /// **'Shift'**
  String get keyShift;

  /// The Delete key, as printed on a keyboard of this language.
  ///
  /// In en, this message translates to:
  /// **'Del'**
  String get keyDelete;

  /// What a screen reader says for a key drawn as a symbol.
  ///
  /// In en, this message translates to:
  /// **'Left arrow'**
  String get keyLeft;

  /// What a screen reader says for a key drawn as a symbol.
  ///
  /// In en, this message translates to:
  /// **'Right arrow'**
  String get keyRight;

  /// What a screen reader says for a key drawn as a symbol.
  ///
  /// In en, this message translates to:
  /// **'Up arrow'**
  String get keyUp;

  /// What a screen reader says for a key drawn as a symbol.
  ///
  /// In en, this message translates to:
  /// **'Down arrow'**
  String get keyDown;

  /// What a screen reader says for a key drawn as a symbol.
  ///
  /// In en, this message translates to:
  /// **'Command'**
  String get keyCommand;

  /// What a screen reader says for a key drawn as a symbol.
  ///
  /// In en, this message translates to:
  /// **'Option'**
  String get keyOption;

  /// What a screen reader says for a key drawn as a symbol.
  ///
  /// In en, this message translates to:
  /// **'Backspace'**
  String get keyBackspace;

  /// The arrow that moves a row of covers back; shelf is the row's title.
  ///
  /// In en, this message translates to:
  /// **'Previous in {shelf}'**
  String shelfPrevious(String shelf);

  /// The arrow that moves a row of covers on; shelf is the row's title.
  ///
  /// In en, this message translates to:
  /// **'Next in {shelf}'**
  String shelfNext(String shelf);

  /// Heading above the three cards that choose how far the playing album's colour goes.
  ///
  /// In en, this message translates to:
  /// **'Album colour'**
  String get settingsAppearanceAlbumColour;

  /// Card: the app stays grey. Short, it stands under a small picture.
  ///
  /// In en, this message translates to:
  /// **'Off'**
  String get settingsAppearanceAlbumColourOff;

  /// Card: only the player takes the colour. Short, it stands under a small picture.
  ///
  /// In en, this message translates to:
  /// **'Player'**
  String get settingsAppearanceAlbumColourPlayer;

  /// Card: the whole app takes the colour. Short, it stands under a small picture.
  ///
  /// In en, this message translates to:
  /// **'Everywhere'**
  String get settingsAppearanceAlbumColourEverywhere;

  /// Line under the cards while Off is chosen.
  ///
  /// In en, this message translates to:
  /// **'The app and the player stay grey'**
  String get settingsAppearanceAlbumColourOffBody;

  /// Line under the cards while Player is chosen.
  ///
  /// In en, this message translates to:
  /// **'Only the player and page headers take the colour'**
  String get settingsAppearanceAlbumColourPlayerBody;

  /// Line under the cards while Everywhere is chosen.
  ///
  /// In en, this message translates to:
  /// **'The whole app takes on the colour of the album that is playing'**
  String get settingsAppearanceAlbumColourEverywhereBody;

  /// Menu entry of a song in the library: picks it, to act on several at once.
  ///
  /// In en, this message translates to:
  /// **'Select'**
  String get librarySelect;

  /// Menu entry of a picked song: lets it go.
  ///
  /// In en, this message translates to:
  /// **'Deselect'**
  String get libraryDeselect;

  /// Screen-reader name of the control that goes to a letter of a list in order of name; its value is the letter.
  ///
  /// In en, this message translates to:
  /// **'Letters'**
  String get libraryLetters;

  /// Title of the message when picking every song of a list could not read the rest of it from the server
  ///
  /// In en, this message translates to:
  /// **'Could not select the whole list'**
  String get librarySelectAllFailed;

  /// Tooltip of the button that unpicks the songs chosen in a list.
  ///
  /// In en, this message translates to:
  /// **'Clear selection'**
  String get librarySelectionClear;

  /// Button that erases everything the app keeps on this device
  ///
  /// In en, this message translates to:
  /// **'Erase all data'**
  String get eraseAll;

  /// Title of the card that erases everything
  ///
  /// In en, this message translates to:
  /// **'Start again'**
  String get eraseAllSection;

  /// Under the title of the card that erases everything
  ///
  /// In en, this message translates to:
  /// **'The music on your servers and in your folders stays where it is'**
  String get eraseAllHint;

  /// The word under the number of servers that erasing everything removes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{server} other{servers}}'**
  String eraseAllServersWord(int count);

  /// The word under the room, such as 5.2 GB, of what is saved on this device
  ///
  /// In en, this message translates to:
  /// **'saved'**
  String get eraseAllSavedWord;

  /// The word under the number of friends that erasing everything removes
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{friend} other{friends}}'**
  String eraseAllFriendsWord(int count);

  /// First confirmation
  ///
  /// In en, this message translates to:
  /// **'Erase all of Flumael\'s data?'**
  String get eraseAllTitle;

  /// First confirmation: what goes and what stays
  ///
  /// In en, this message translates to:
  /// **'The music on your servers and in your folders stays where it is.'**
  String get eraseAllMessage;

  /// First confirmation, with a folder or a network share among the servers: what cannot be had back
  ///
  /// In en, this message translates to:
  /// **'Playlists, favourites and play counts for local and network folders are kept only on this device, so they will be lost.'**
  String get eraseAllLocalLists;

  /// One of the things that erasing everything takes away
  ///
  /// In en, this message translates to:
  /// **'Servers and sign-ins'**
  String get eraseAllPartServers;

  /// One of the things that erasing everything takes away
  ///
  /// In en, this message translates to:
  /// **'Your library'**
  String get eraseAllPartLibrary;

  /// One of the things that erasing everything takes away
  ///
  /// In en, this message translates to:
  /// **'Downloaded songs'**
  String get eraseAllPartDownloads;

  /// One of the things that erasing everything takes away
  ///
  /// In en, this message translates to:
  /// **'History'**
  String get eraseAllPartHistory;

  /// One of the things that erasing everything takes away
  ///
  /// In en, this message translates to:
  /// **'Settings'**
  String get eraseAllPartSettings;

  /// Goes from the first confirmation to the second
  ///
  /// In en, this message translates to:
  /// **'Continue'**
  String get eraseAllContinue;

  /// Second confirmation
  ///
  /// In en, this message translates to:
  /// **'Erase everything?'**
  String get eraseAllSureTitle;

  /// Second confirmation
  ///
  /// In en, this message translates to:
  /// **'The data is erased now and cannot be recovered.'**
  String get eraseAllSureMessage;

  /// Second confirmation: the button that erases
  ///
  /// In en, this message translates to:
  /// **'Erase everything'**
  String get eraseAllConfirm;

  /// Dialog after erasing, when some files or keychain entries are left
  ///
  /// In en, this message translates to:
  /// **'Close and reopen Flumael, then try again.'**
  String get eraseAllIncomplete;

  /// Title of the error shown after Erase all data left something behind. Its message is eraseAllIncomplete.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t erase some of the data'**
  String get eraseAllIncompleteTitle;

  /// What to show: all the server has
  ///
  /// In en, this message translates to:
  /// **'Everything'**
  String get collectionEverything;

  /// Settings section and last step of the first run: whether the Library has everything or what is chosen
  ///
  /// In en, this message translates to:
  /// **'What to show'**
  String get collectionWhatToShow;

  /// What to show: only what the user adds
  ///
  /// In en, this message translates to:
  /// **'Only what I choose'**
  String get collectionOnlyChosen;

  /// Under 'Only what I choose'
  ///
  /// In en, this message translates to:
  /// **'The Library shows only what you add. You\'ll find the rest in Search.'**
  String get collectionOnlyChosenBody;

  /// Under the choice of what the Library shows
  ///
  /// In en, this message translates to:
  /// **'This only affects Flumael. Nothing changes on the server.'**
  String get collectionSettingBody;

  /// Adds an album or a song to the Library
  ///
  /// In en, this message translates to:
  /// **'Add to Library'**
  String get collectionAddTo;

  /// Adds an artist to the Library, with every album
  ///
  /// In en, this message translates to:
  /// **'Add all albums'**
  String get collectionAddArtist;

  /// Menu action that puts a piece first on the wall of the library.
  ///
  /// In en, this message translates to:
  /// **'Move to the start'**
  String get collectionMoveToStart;

  /// Short: adds to the Library
  ///
  /// In en, this message translates to:
  /// **'Add'**
  String get collectionAdd;

  /// Short: it is in the Library
  ///
  /// In en, this message translates to:
  /// **'In Library'**
  String get collectionIsInShort;

  /// Profile tab: what was added, as a wall of covers
  ///
  /// In en, this message translates to:
  /// **'My music'**
  String get collectionMine;

  /// Search: the last albums the server got
  ///
  /// In en, this message translates to:
  /// **'New arrivals'**
  String get collectionArrived;

  /// Search: suggestions from what is in the Library
  ///
  /// In en, this message translates to:
  /// **'Similar to your music'**
  String get collectionNear;

  /// Search: suggestions from what was played last
  ///
  /// In en, this message translates to:
  /// **'Similar to what you listen to'**
  String get collectionNearPlayed;

  /// Takes it out of the Library; the server keeps it
  ///
  /// In en, this message translates to:
  /// **'Remove from Library'**
  String get collectionRemove;

  /// Artist page: the albums that are not in the Library
  ///
  /// In en, this message translates to:
  /// **'Other albums'**
  String get collectionOtherAlbums;

  /// Menu of a suggestion
  ///
  /// In en, this message translates to:
  /// **'Don\'t suggest'**
  String get collectionDontSuggest;

  /// Library with nothing added
  ///
  /// In en, this message translates to:
  /// **'Your Library is empty'**
  String get collectionEmptyTitle;

  /// Under 'Your Library is empty'
  ///
  /// In en, this message translates to:
  /// **'Albums, artists and songs you add will appear here.'**
  String get collectionEmptyBody;

  /// Menu: saves what was chosen to a file
  ///
  /// In en, this message translates to:
  /// **'Export Library'**
  String get collectionExport;

  /// Message after saving the file
  ///
  /// In en, this message translates to:
  /// **'Library exported'**
  String get collectionExported;

  /// Reads what was chosen from a file
  ///
  /// In en, this message translates to:
  /// **'Import Library'**
  String get collectionImport;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Import'**
  String get collectionImportButton;

  /// Under the list of what a file has and the server has not
  ///
  /// In en, this message translates to:
  /// **'You can add them once they\'re on the server.'**
  String get collectionImportMissingBody;

  /// Import: joins the file to the Library there is
  ///
  /// In en, this message translates to:
  /// **'Add to mine'**
  String get collectionAddToMine;

  /// Import: the file takes the place of the Library there is
  ///
  /// In en, this message translates to:
  /// **'Replace'**
  String get collectionReplace;

  /// Message after an import
  ///
  /// In en, this message translates to:
  /// **'Library imported'**
  String get collectionImported;

  /// Message after choosing 'Everything'
  ///
  /// In en, this message translates to:
  /// **'The Library shows everything. Your choices are kept.'**
  String get collectionTurnedOff;

  /// Profile wall: the one tile with the songs added one by one
  ///
  /// In en, this message translates to:
  /// **'Songs'**
  String get collectionSongs;

  /// Under 'Songs' on the profile wall
  ///
  /// In en, this message translates to:
  /// **'The ones you added one by one'**
  String get collectionSongsBody;

  /// Button on the profile wall
  ///
  /// In en, this message translates to:
  /// **'Open artist'**
  String get collectionOpenArtist;

  /// Button on the profile wall
  ///
  /// In en, this message translates to:
  /// **'Open album'**
  String get collectionOpenAlbum;

  /// Button on the profile wall
  ///
  /// In en, this message translates to:
  /// **'Open playlist'**
  String get collectionOpenPlaylist;

  /// Button on the profile wall
  ///
  /// In en, this message translates to:
  /// **'Open songs'**
  String get collectionOpenSongs;

  /// First run: takes a Library exported on another device
  ///
  /// In en, this message translates to:
  /// **'From a file'**
  String get collectionFromFile;

  /// Under 'From a file'
  ///
  /// In en, this message translates to:
  /// **'A Library exported from Flumael'**
  String get collectionFromFileBody;

  /// First run, under 'Everything'
  ///
  /// In en, this message translates to:
  /// **'Everything on {server}'**
  String collectionEverythingOn(String server);

  /// Title of suggestions that start from something in the Library
  ///
  /// In en, this message translates to:
  /// **'Because you have {name}'**
  String collectionBecause(String name);

  /// Title of suggestions that start from something played
  ///
  /// In en, this message translates to:
  /// **'Because you listen to {name}'**
  String collectionBecausePlayed(String name);

  /// Under the songs of an album, over the covers of the same artist's other albums.
  ///
  /// In en, this message translates to:
  /// **'More albums by {name}'**
  String albumOthersOf(String name);

  /// Section of an artist's page, under the albums.
  ///
  /// In en, this message translates to:
  /// **'Singles and EPs'**
  String get artistSingles;

  /// Title of the page with all of them.
  ///
  /// In en, this message translates to:
  /// **'Singles and EPs by {name}'**
  String artistSinglesTitle(String name);

  /// Last shelf of an album's or an artist's page
  ///
  /// In en, this message translates to:
  /// **'Similar to {name}'**
  String collectionSimilarTo(String name);

  /// Message after adding
  ///
  /// In en, this message translates to:
  /// **'{name} is in your Library'**
  String collectionIsIn(String name);

  /// Message after adding an artist
  ///
  /// In en, this message translates to:
  /// **'{name} is in your Library, including any future albums'**
  String collectionArtistIsIn(String name);

  /// Message after removing
  ///
  /// In en, this message translates to:
  /// **'{name} is no longer in your Library'**
  String collectionIsOut(String name);

  /// Message after 'Don't suggest'
  ///
  /// In en, this message translates to:
  /// **'{name} won\'t be suggested again'**
  String collectionNotSuggested(String name);

  /// Import: looking for what the file has
  ///
  /// In en, this message translates to:
  /// **'Searching {server}…'**
  String collectionSearching(String server);

  /// Import: how many of the file's entries are on the server
  ///
  /// In en, this message translates to:
  /// **'Found {found} of {total}'**
  String collectionFound(int found, int total);

  /// Import: title of what is missing
  ///
  /// In en, this message translates to:
  /// **'Not found on {server}'**
  String collectionNotFoundOn(String server);

  /// Import: none of the entries was found
  ///
  /// In en, this message translates to:
  /// **'Nothing from this Library is on {server}'**
  String collectionNothingOn(String server);

  /// Import error
  ///
  /// In en, this message translates to:
  /// **'This file is not a Flumael Library.'**
  String get collectionFileNotOne;

  /// Import error
  ///
  /// In en, this message translates to:
  /// **'This file was made by a newer version of Flumael. Update the app and try again.'**
  String get collectionFileTooNew;

  /// Import error
  ///
  /// In en, this message translates to:
  /// **'This file is too large.'**
  String get collectionFileTooLarge;

  /// Import error
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t open the file'**
  String get collectionFileUnread;

  /// What to do when a Library file was not read, under collectionFileUnread.
  ///
  /// In en, this message translates to:
  /// **'Choose another file and try again.'**
  String get collectionFileUnreadWhy;

  /// Export error
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t save the file'**
  String get collectionFileUnsaved;

  /// What to do when the Library file was not saved, under collectionFileUnsaved.
  ///
  /// In en, this message translates to:
  /// **'Choose another folder and try again.'**
  String get collectionFileUnsavedWhy;

  /// Import: the search on the server failed
  ///
  /// In en, this message translates to:
  /// **'{server} isn\'t responding. Try again in a while.'**
  String collectionSearchFailed(String server);

  /// Card of ReplayGain, in plain words.
  ///
  /// In en, this message translates to:
  /// **'No song starts louder than the one before'**
  String get settingsReplayGainBody;

  /// Under the equalizer switch while it is off.
  ///
  /// In en, this message translates to:
  /// **'Adjust bass, mids and treble'**
  String get settingsEqBody;

  /// The low bands of the equalizer curve.
  ///
  /// In en, this message translates to:
  /// **'Bass'**
  String get settingsEqBass;

  /// The middle bands of the equalizer curve.
  ///
  /// In en, this message translates to:
  /// **'Mids'**
  String get settingsEqMids;

  /// The high bands of the equalizer curve.
  ///
  /// In en, this message translates to:
  /// **'Treble'**
  String get settingsEqTreble;

  /// The least of three strengths of an effect.
  ///
  /// In en, this message translates to:
  /// **'Light'**
  String get effectLight;

  /// The middle of three strengths of an effect.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get effectMedium;

  /// The most of three strengths of an effect.
  ///
  /// In en, this message translates to:
  /// **'Strong'**
  String get effectStrong;

  /// The quietest of three levels of the steady volume.
  ///
  /// In en, this message translates to:
  /// **'Quiet'**
  String get effectQuiet;

  /// The loudest of three levels of the steady volume.
  ///
  /// In en, this message translates to:
  /// **'Loud'**
  String get effectLoud;

  /// Opens the exact figures of an effect.
  ///
  /// In en, this message translates to:
  /// **'Adjust by hand'**
  String get settingsEffectByHand;

  /// The example song, when nothing plays.
  ///
  /// In en, this message translates to:
  /// **'Song title'**
  String get discordPreviewTitle;

  /// The example artist, when nothing plays.
  ///
  /// In en, this message translates to:
  /// **'Artist'**
  String get discordPreviewArtist;

  /// The way of evening the volume between songs is chosen by the app.
  ///
  /// In en, this message translates to:
  /// **'Auto'**
  String get effectAuto;

  /// The state of a saved server, a title.
  ///
  /// In en, this message translates to:
  /// **'Not in use'**
  String get settingsServersNotInUse;

  /// A Plex server linked with a code: it has no password here.
  ///
  /// In en, this message translates to:
  /// **'Signed in through plex.tv'**
  String get settingsServerPlexCode;

  /// Under the title of the same row.
  ///
  /// In en, this message translates to:
  /// **'This server needs no password'**
  String get settingsServerPlexCodeBody;

  /// Shows the user name and password fields.
  ///
  /// In en, this message translates to:
  /// **'Use a password'**
  String get settingsServerUsePassword;

  /// An empty list of the Library, no filter on.
  ///
  /// In en, this message translates to:
  /// **'Once there is something on the server, it will appear here.'**
  String get libraryEmptyMessage;

  /// A list of the Library that the filters leave empty.
  ///
  /// In en, this message translates to:
  /// **'Nothing matches these filters.'**
  String get libraryNoMatchMessage;

  /// Button of a Library list that its filters leave empty: turns them all off.
  ///
  /// In en, this message translates to:
  /// **'Remove the filters'**
  String get libraryRemoveFilters;

  /// The button that clears the listening history.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get settingsForYouClearHistoryConfirm;

  /// The title over collectionSearchFailed.
  ///
  /// In en, this message translates to:
  /// **'Search failed'**
  String get collectionSearchFailedTitle;

  /// A guest whose connection dropped was refused on the way back.
  ///
  /// In en, this message translates to:
  /// **'The host didn\'t let you back in. Your queue is back as it was.'**
  String get roomNoticeNotReadmitted;

  /// Joining a room failed: the signature did not match.
  ///
  /// In en, this message translates to:
  /// **'Couldn\'t verify this device\'s identity.'**
  String get roomRefusedIdentity;

  /// One symbol of a device, read aloud.
  ///
  /// In en, this message translates to:
  /// **'{color} {shape}'**
  String fingerprintSymbol(String color, String shape);

  /// Home section.
  ///
  /// In en, this message translates to:
  /// **'Artists you listen to'**
  String get homeYourArtists;

  /// Name of the Home section that suggests music, in its settings.
  ///
  /// In en, this message translates to:
  /// **'Suggestions'**
  String get homeSuggestions;

  /// Over an artist's name: why the albums beside it are suggested.
  ///
  /// In en, this message translates to:
  /// **'Because you listen to'**
  String get homeBecausePlayed;

  /// Over the name of something in the Library: why the albums beside it are suggested.
  ///
  /// In en, this message translates to:
  /// **'Because you have'**
  String get homeBecauseHave;

  /// Over the name of a mix: what kind it is.
  ///
  /// In en, this message translates to:
  /// **'Today\'s mix'**
  String get mixKindDaily;

  /// Over the name of a mix: what kind it is.
  ///
  /// In en, this message translates to:
  /// **'What you play most'**
  String get mixKindRotation;

  /// Over the name of a mix: what kind it is.
  ///
  /// In en, this message translates to:
  /// **'From a while ago'**
  String get mixKindRediscover;

  /// Over the name of a mix: what kind it is.
  ///
  /// In en, this message translates to:
  /// **'Songs you\'ve never played'**
  String get mixKindDeepCuts;

  /// Over the name of a mix: what kind it is.
  ///
  /// In en, this message translates to:
  /// **'Just added'**
  String get mixKindFresh;

  /// In the place of the mixes on Home, the first time they are made. Large title.
  ///
  /// In en, this message translates to:
  /// **'Your mixes are on their way'**
  String get mixesFirstTitle;

  /// Under mixesFirstTitle.
  ///
  /// In en, this message translates to:
  /// **'The first time takes a few moments'**
  String get mixesFirstBody;

  /// Over the name of a mix: what kind it is.
  ///
  /// In en, this message translates to:
  /// **'A genre for you'**
  String get mixKindGenre;

  /// Under the name of a mix: three of its artists, where there are others.
  ///
  /// In en, this message translates to:
  /// **'{names} and more'**
  String mixArtistsMore(String names);

  /// Opens a mix that stands closed on the stage of Home.
  ///
  /// In en, this message translates to:
  /// **'Show {name}'**
  String mixOpen(String name);

  /// Title of the error sheet for songs that did not download.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{“{name}” was not downloaded} other{{count} songs were not downloaded}}'**
  String downloadFailedTitle(int count, String name);

  /// Why a song was not downloaded: a web page came instead.
  ///
  /// In en, this message translates to:
  /// **'The network sent something else in place of the music. If this Wi-Fi asks you to sign in, do so and try again.'**
  String get downloadFailedNotMusic;

  /// Why a song was not downloaded.
  ///
  /// In en, this message translates to:
  /// **'The server did not send the music. Try again later.'**
  String get downloadFailedBusy;

  /// Why a song was not downloaded.
  ///
  /// In en, this message translates to:
  /// **'The server no longer has this music.'**
  String get downloadFailedMissing;

  /// Why a song was not downloaded.
  ///
  /// In en, this message translates to:
  /// **'The server does not let this user download.'**
  String get downloadFailedRefused;

  /// Why a song was not downloaded.
  ///
  /// In en, this message translates to:
  /// **'The download stopped with an error. Try again.'**
  String get downloadFailedOther;

  /// Title of the sheet shown when the device is full during a download.
  ///
  /// In en, this message translates to:
  /// **'No space left'**
  String get downloadNoSpaceTitle;

  /// Message under downloadNoSpaceTitle.
  ///
  /// In en, this message translates to:
  /// **'There is no space left on this device. Free some, and the downloads go on by themselves.'**
  String get downloadNoSpaceMessage;

  /// Under a download that goes on by itself when the network is back.
  ///
  /// In en, this message translates to:
  /// **'Waiting for a connection'**
  String get downloadsWaitNetwork;

  /// Under a download that does not go on over mobile data.
  ///
  /// In en, this message translates to:
  /// **'Waiting for Wi-Fi'**
  String get downloadsWaitWifi;

  /// Under a download the server does not send for now.
  ///
  /// In en, this message translates to:
  /// **'The server is not sending the music, another try soon'**
  String get downloadsWaitServer;

  /// Under a download stopped by a full device.
  ///
  /// In en, this message translates to:
  /// **'Waiting for space on the device'**
  String get downloadsWaitSpace;

  /// In the player's menu: opens the choices of when the music stops by itself.
  ///
  /// In en, this message translates to:
  /// **'Stop the music'**
  String get sleepTitle;

  /// A choice of when the music stops by itself.
  ///
  /// In en, this message translates to:
  /// **'In {minutes} minutes'**
  String sleepIn(int minutes);

  /// A choice of when the music stops by itself.
  ///
  /// In en, this message translates to:
  /// **'In an hour'**
  String get sleepInHour;

  /// A choice of when the music stops by itself.
  ///
  /// In en, this message translates to:
  /// **'At the end of the song'**
  String get sleepAtEnd;

  /// Takes back the choice of when the music stops.
  ///
  /// In en, this message translates to:
  /// **'Don\'t stop it'**
  String get sleepOff;

  /// Under the artist in the player, while the music is to stop by itself.
  ///
  /// In en, this message translates to:
  /// **'{minutes, plural, =1{Stops in a minute} other{Stops in {minutes} minutes}}'**
  String sleepStopsIn(int minutes);

  /// Under the artist in the player, while the music is to stop by itself.
  ///
  /// In en, this message translates to:
  /// **'Stops at the end of the song'**
  String get sleepStopsAtEnd;

  /// Under the artist in the player: when the music stops, and how fast it plays.
  ///
  /// In en, this message translates to:
  /// **'{stops}, speed {speed}'**
  String sleepAndSpeed(String stops, String speed);

  /// In the player's menu: opens the choices of how fast it plays.
  ///
  /// In en, this message translates to:
  /// **'Speed'**
  String get speedTitle;

  /// Under the artist in the player, while the speed is not the usual one.
  ///
  /// In en, this message translates to:
  /// **'Speed {speed}'**
  String speedNow(String speed);

  /// Why the speed cannot be chosen in a listening room.
  ///
  /// In en, this message translates to:
  /// **'In a room the speed is the usual one'**
  String get speedInRoom;

  /// In the player's menu: opens the ways of listening, on headphones, at night and so on.
  ///
  /// In en, this message translates to:
  /// **'How you are listening'**
  String get situationMenu;

  /// Under the ways of listening: opens the page of the sound.
  ///
  /// In en, this message translates to:
  /// **'All the settings'**
  String get situationAll;

  /// At the foot of the queue: a switch.
  ///
  /// In en, this message translates to:
  /// **'Go on with similar music'**
  String get similarMusic;

  /// Under the switch that goes on with similar music.
  ///
  /// In en, this message translates to:
  /// **'When the queue ends'**
  String get similarMusicWhen;

  /// Why going on with similar music has no effect now.
  ///
  /// In en, this message translates to:
  /// **'The queue repeats'**
  String get similarMusicRepeat;

  /// Why going on with similar music has no effect now.
  ///
  /// In en, this message translates to:
  /// **'The song repeats'**
  String get similarMusicRepeatOne;

  /// In the queue, over the songs the app added after the last one.
  ///
  /// In en, this message translates to:
  /// **'Similar music'**
  String get similarMusicTitle;

  /// Title of the page of the equaliser and the effects
  ///
  /// In en, this message translates to:
  /// **'How are you listening?'**
  String get situationQuestion;

  /// A way of listening: nothing is done to the sound
  ///
  /// In en, this message translates to:
  /// **'As recorded'**
  String get situationAsRecorded;

  /// Under situationAsRecorded
  ///
  /// In en, this message translates to:
  /// **'No effects'**
  String get situationAsRecordedBody;

  /// Under situationAsRecorded, once the user turned effects on in it
  ///
  /// In en, this message translates to:
  /// **'With what you added'**
  String get situationAsRecordedChanged;

  /// A way of listening
  ///
  /// In en, this message translates to:
  /// **'On headphones'**
  String get situationHeadphones;

  /// Under situationHeadphones
  ///
  /// In en, this message translates to:
  /// **'More natural, less tiring'**
  String get situationHeadphonesBody;

  /// A way of listening
  ///
  /// In en, this message translates to:
  /// **'At night'**
  String get situationNight;

  /// Under situationNight
  ///
  /// In en, this message translates to:
  /// **'You hear everything at low volume'**
  String get situationNightBody;

  /// A way of listening
  ///
  /// In en, this message translates to:
  /// **'With noise around'**
  String get situationNoise;

  /// Under situationNoise
  ///
  /// In en, this message translates to:
  /// **'In the car, on a train, in the kitchen'**
  String get situationNoiseBody;

  /// A way of listening
  ///
  /// In en, this message translates to:
  /// **'On small speakers'**
  String get situationSmallSpeakers;

  /// Under situationSmallSpeakers
  ///
  /// In en, this message translates to:
  /// **'Phone, laptop, radio'**
  String get situationSmallSpeakersBody;

  /// A way of listening
  ///
  /// In en, this message translates to:
  /// **'With one earbud'**
  String get situationOneEar;

  /// Under situationOneEar
  ///
  /// In en, this message translates to:
  /// **'You do not miss the other side'**
  String get situationOneEarBody;

  /// Section of the effects of the chosen way of listening
  ///
  /// In en, this message translates to:
  /// **'What changes'**
  String get situationChanges;

  /// Where the chosen way of listening has no effects
  ///
  /// In en, this message translates to:
  /// **'The sound stays as it is. You can add an effect.'**
  String get situationNothing;

  /// In place of the preset's name once its bands were moved
  ///
  /// In en, this message translates to:
  /// **'Adjusted by hand'**
  String get settingsEqByHand;

  /// Opens an effect's strength
  ///
  /// In en, this message translates to:
  /// **'Adjust {effect}'**
  String settingsEffectMore(String effect);

  /// Closes an effect's strength
  ///
  /// In en, this message translates to:
  /// **'Close {effect}'**
  String settingsEffectLess(String effect);

  /// Name of the playlist of the favourite songs
  ///
  /// In en, this message translates to:
  /// **'Favourite songs'**
  String get favouriteSongs;

  /// Empty page of the favourite songs
  ///
  /// In en, this message translates to:
  /// **'No favourite songs yet'**
  String get favouriteSongsEmpty;

  /// Under favouriteSongsEmpty
  ///
  /// In en, this message translates to:
  /// **'The songs you give a heart to are kept here.'**
  String get favouriteSongsEmptyBody;

  /// Section of a server's page: where its favourites are kept
  ///
  /// In en, this message translates to:
  /// **'Favourites'**
  String get favouritesPlace;

  /// The favourites are the server's
  ///
  /// In en, this message translates to:
  /// **'On the server'**
  String get favouritesOnServer;

  /// Under favouritesOnServer
  ///
  /// In en, this message translates to:
  /// **'You find them on every device'**
  String get favouritesOnServerBody;

  /// The favourites stay on this device
  ///
  /// In en, this message translates to:
  /// **'Only here'**
  String get favouritesOnDevice;

  /// Under favouritesOnDevice
  ///
  /// In en, this message translates to:
  /// **'The server is not told of them'**
  String get favouritesOnDeviceBody;

  /// Row: the favourites are kept on the server or on this device
  ///
  /// In en, this message translates to:
  /// **'Where to keep them'**
  String get favouritesWhere;

  /// Row with two buttons, once favourites on this device were chosen
  ///
  /// In en, this message translates to:
  /// **'Where to start from'**
  String get favouritesStart;

  /// Under favouritesStart
  ///
  /// In en, this message translates to:
  /// **'The server\'s are copied here, then each goes its own way.'**
  String get favouritesStartBody;

  /// Button: copy the server's favourites to this device
  ///
  /// In en, this message translates to:
  /// **'From the server\'s'**
  String get favouritesFromServer;

  /// Button: start with no favourites on this device
  ///
  /// In en, this message translates to:
  /// **'From nothing'**
  String get favouritesFromNothing;

  /// Title of an error
  ///
  /// In en, this message translates to:
  /// **'The favourites were not copied'**
  String get favouritesCopyFailed;

  /// Page of a Plex server linked with a code: row that asks for a new one.
  ///
  /// In en, this message translates to:
  /// **'Sign in again'**
  String get settingsServerSignInAgain;

  /// Under the title of the same row.
  ///
  /// In en, this message translates to:
  /// **'For when the server no longer accepts the sign-in'**
  String get settingsServerSignInAgainBody;

  /// Button of the same row: asks plex.tv for a new code.
  ///
  /// In en, this message translates to:
  /// **'New code'**
  String get settingsServerNewCode;

  /// Message after a Plex server was signed in to again.
  ///
  /// In en, this message translates to:
  /// **'Signed in'**
  String get settingsServerSignedIn;

  /// Consequence row when removing a server; its value is how many.
  ///
  /// In en, this message translates to:
  /// **'Favourites on this device'**
  String get settingsServerRemoveFavourites;

  /// Consequence row when removing a folder or a network share; its value is how many.
  ///
  /// In en, this message translates to:
  /// **'Playlists on this device'**
  String get settingsServerRemovePlaylists;

  /// Consequence row when removing a server; its value is how many albums, artists and songs.
  ///
  /// In en, this message translates to:
  /// **'Music chosen for the Library'**
  String get settingsServerRemoveChosen;

  /// First confirmation, when a server's favourites are kept on this device
  ///
  /// In en, this message translates to:
  /// **'The favourites you keep on this device will be lost too.'**
  String get eraseAllFavourites;

  /// A new code was typed with an account that does not have the server.
  ///
  /// In en, this message translates to:
  /// **'This account can\'t open {name}.'**
  String settingsServerNotInAccount(String name);

  /// Under the figures of a playlist the server fills by a rule: its songs cannot be changed by hand
  ///
  /// In en, this message translates to:
  /// **'This playlist updates by itself'**
  String get playlistSmart;

  /// Asked before deleting a playlist of a folder or a share, which no server has
  ///
  /// In en, this message translates to:
  /// **'The playlist is deleted from this device. Its songs stay in your library.'**
  String get menuDeletePlaylistMessageHere;

  /// Title of a page, a list or a search that failed while the device has no network.
  ///
  /// In en, this message translates to:
  /// **'You are offline'**
  String get offlineTitle;

  /// Body accompanying offlineTitle, where something is downloaded.
  ///
  /// In en, this message translates to:
  /// **'What you downloaded still plays.'**
  String get offlineMessage;

  /// Button of a page that failed for lack of network: opens the downloads.
  ///
  /// In en, this message translates to:
  /// **'Go to Downloads'**
  String get offlineDownloads;

  /// In the menu of a downloaded playlist, ticked when on: its download follows the songs added and taken out
  ///
  /// In en, this message translates to:
  /// **'Keep up to date'**
  String get menuKeepUpToDate;

  /// Under menuKeepUpToDate, what it does
  ///
  /// In en, this message translates to:
  /// **'Downloads new songs, removes those taken out'**
  String get menuKeepUpToDateHint;

  /// Settings, Storage.
  ///
  /// In en, this message translates to:
  /// **'used by Flumael'**
  String get settingsStorageUsed;

  /// Settings, Storage.
  ///
  /// In en, this message translates to:
  /// **'used by Flumael, {free} free'**
  String settingsStorageUsedFree(String free);

  /// Settings, Storage.
  ///
  /// In en, this message translates to:
  /// **'Saved automatically'**
  String get settingsStorageAutoSection;

  /// Settings, Storage.
  ///
  /// In en, this message translates to:
  /// **'Last songs played'**
  String get settingsStorageHeardTitle;

  /// Settings, Storage.
  ///
  /// In en, this message translates to:
  /// **'They stay here for when there is no network, {size} now'**
  String settingsStorageHeardOn(String size);

  /// Settings, Storage.
  ///
  /// In en, this message translates to:
  /// **'They are not saved'**
  String get settingsStorageHeardOff;

  /// Settings, Storage.
  ///
  /// In en, this message translates to:
  /// **'No'**
  String get settingsStorageHeardNone;

  /// Under the size of the songs the user downloaded, beside the colour they have in the storage bar.
  ///
  /// In en, this message translates to:
  /// **'downloaded'**
  String get settingsStorageFigureDownloaded;

  /// Under the size of the last songs played, saved by themselves, beside their colour in the storage bar.
  ///
  /// In en, this message translates to:
  /// **'played'**
  String get settingsStorageFigureHeard;

  /// Under the size of the covers, beside their colour in the storage bar.
  ///
  /// In en, this message translates to:
  /// **'covers'**
  String get settingsStorageFigureCovers;

  /// Settings, Storage.
  ///
  /// In en, this message translates to:
  /// **'Being counted'**
  String get settingsStorageCounting;

  /// Settings, Storage.
  ///
  /// In en, this message translates to:
  /// **'Stop saving the songs you play?'**
  String get settingsStorageShrinkTitleNone;

  /// A question or a message about a download.
  ///
  /// In en, this message translates to:
  /// **'“{name}” does not fit'**
  String downloadNoRoomTitle(String name);

  /// A question or a message about a download.
  ///
  /// In en, this message translates to:
  /// **'These songs do not fit'**
  String get downloadNoRoomTitleSongs;

  /// A question or a message about a download.
  ///
  /// In en, this message translates to:
  /// **'About {needed} are needed, and {free} can be used on this device.'**
  String downloadNoRoomMessage(String needed, String free);

  /// A question or a message about a download.
  ///
  /// In en, this message translates to:
  /// **'Some space always stays free for the device.'**
  String get downloadNoRoomNote;

  /// A question or a message about a download.
  ///
  /// In en, this message translates to:
  /// **'Go to Downloads'**
  String get downloadNoRoomOpen;

  /// A question or a message about a download.
  ///
  /// In en, this message translates to:
  /// **'Download on mobile data?'**
  String get downloadMobileTitle;

  /// A question or a message about a download.
  ///
  /// In en, this message translates to:
  /// **'It is about {size}.'**
  String downloadMobileMessage(String size);

  /// A question or a message about a download.
  ///
  /// In en, this message translates to:
  /// **'Download now'**
  String get downloadMobileNow;

  /// A question or a message about a download.
  ///
  /// In en, this message translates to:
  /// **'Wait for Wi-Fi'**
  String get downloadMobileWait;

  /// On the page of a playlist kept up to date.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song not downloaded, there is no space} other{{count} songs not downloaded, there is no space}}'**
  String playlistLeftOut(int count);

  /// Over the figures of a library that is read for the first time, on Home.
  ///
  /// In en, this message translates to:
  /// **'Your library'**
  String get homeReadingTitle;

  /// The songs found so far, large. {number} is {count}, formatted.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{{number} song} other{{number} songs}}'**
  String homeReadingSongs(int count, String number);

  /// The albums and the artists found so far, under homeReadingSongs. The numbers are formatted.
  ///
  /// In en, this message translates to:
  /// **'{albums, plural, =1{{albumsNumber} album} other{{albumsNumber} albums}}, {artists, plural, =1{{artistsNumber} artist} other{{artistsNumber} artists}}'**
  String homeReadingRest(
    int albums,
    String albumsNumber,
    int artists,
    String artistsNumber,
  );

  /// Which step of adding a source this is
  ///
  /// In en, this message translates to:
  /// **'{step} of {steps}, {name}'**
  String settingsAddAt(int step, int steps, String name);

  /// A step of adding a source
  ///
  /// In en, this message translates to:
  /// **'Server'**
  String get settingsAddPartServer;

  /// A step of adding a source
  ///
  /// In en, this message translates to:
  /// **'Folder'**
  String get settingsAddPartFolder;

  /// A step of adding a source
  ///
  /// In en, this message translates to:
  /// **'Account'**
  String get settingsAddPartAccount;

  /// A step of adding a source
  ///
  /// In en, this message translates to:
  /// **'Sign-in'**
  String get settingsAddPartAccess;

  /// A step of adding a source
  ///
  /// In en, this message translates to:
  /// **'Library'**
  String get settingsAddPartLibrary;

  /// Over the servers that make themselves known
  ///
  /// In en, this message translates to:
  /// **'Found on your network'**
  String get settingsAddFound;

  /// Over the address field, under the servers found
  ///
  /// In en, this message translates to:
  /// **'Or type the address'**
  String get settingsAddOrAddress;

  /// Over the address field, with no server found
  ///
  /// In en, this message translates to:
  /// **'Which is your server?'**
  String get settingsAddWhichServer;

  /// Under the sign-in of a network folder
  ///
  /// In en, this message translates to:
  /// **'Leave the name and password empty if the folder is open to everyone'**
  String get settingsAddOpenShares;

  /// Over the folders of a host
  ///
  /// In en, this message translates to:
  /// **'Where is the music?'**
  String get settingsAddWhere;

  /// Over the account of a server
  ///
  /// In en, this message translates to:
  /// **'Sign in to {name}'**
  String settingsAddEnter(String name);

  /// In a folder's row
  ///
  /// In en, this message translates to:
  /// **'{count, plural, =1{1 song here} other{{count} songs here}}'**
  String settingsAddSongsHere(int count);

  /// A source was added
  ///
  /// In en, this message translates to:
  /// **'{name} is connected'**
  String settingsAddConnected(String name);

  /// Under it, for a folder
  ///
  /// In en, this message translates to:
  /// **'Flumael is reading your songs'**
  String get settingsAddConnectedReading;

  /// Under it, for a server
  ///
  /// In en, this message translates to:
  /// **'Opening Home'**
  String get settingsAddConnectedHome;

  /// Over the Plex code
  ///
  /// In en, this message translates to:
  /// **'Type the code at {address}'**
  String settingsAddCode(String address);

  /// Under it
  ///
  /// In en, this message translates to:
  /// **'Any device will do, your phone too'**
  String get settingsAddCodeAnywhere;

  /// The servers of a Plex account
  ///
  /// In en, this message translates to:
  /// **'Which server do you want to listen to?'**
  String get settingsAddServerQuestion;

  /// A folder of this device
  ///
  /// In en, this message translates to:
  /// **'Which folder holds the music?'**
  String get settingsAddFolderQuestion;

  /// A folder of this device
  ///
  /// In en, this message translates to:
  /// **'No folder chosen'**
  String get settingsAddNoFolder;

  /// Name given to a folder of this computer that has none of its own, such as a whole disk.
  ///
  /// In en, this message translates to:
  /// **'Music on this computer'**
  String get settingsAddComputerMusic;

  /// The same, on a phone or a tablet.
  ///
  /// In en, this message translates to:
  /// **'Music on this device'**
  String get settingsAddDeviceMusic;

  /// Button
  ///
  /// In en, this message translates to:
  /// **'Choose folder'**
  String get settingsAddChooseFolder;

  /// Button, beside the folder chosen
  ///
  /// In en, this message translates to:
  /// **'Change'**
  String get settingsAddChangeFolder;

  /// Which picture becomes the cover
  ///
  /// In en, this message translates to:
  /// **'Used'**
  String get settingsServersCoverUsed;

  /// Which picture becomes the cover
  ///
  /// In en, this message translates to:
  /// **'If there is no other'**
  String get settingsServersCoverElse;

  /// Under the account's step, once the Plex code was typed
  ///
  /// In en, this message translates to:
  /// **'Code accepted'**
  String get settingsAddCodeTaken;

  /// On a car's screen, in the place of a list
  ///
  /// In en, this message translates to:
  /// **'You are offline. Only what you downloaded plays.'**
  String get carOffline;

  /// On a car's screen, in the place of a list
  ///
  /// In en, this message translates to:
  /// **'The server can\'t be reached right now.'**
  String get carServerAway;

  /// On a car's screen, when no source was added yet
  ///
  /// In en, this message translates to:
  /// **'No music has been added yet.'**
  String get carNoServer;

  /// On a car's screen, as a guest in a listening room
  ///
  /// In en, this message translates to:
  /// **'You are listening in a room, so no other music can be played.'**
  String get carInRoom;

  /// On a car's screen, when the server refuses the session
  ///
  /// In en, this message translates to:
  /// **'The session has expired, so the server can\'t be used.'**
  String get carSignIn;

  /// On a car's screen, after a press that started nothing
  ///
  /// In en, this message translates to:
  /// **'This can\'t be played right now.'**
  String get carNotPlayed;

  /// Menu and button: refuses a person from now on.
  ///
  /// In en, this message translates to:
  /// **'Block'**
  String get blockPerson;

  /// Button: lets a blocked person ask again.
  ///
  /// In en, this message translates to:
  /// **'Unblock'**
  String get blockUndo;

  /// Confirmation title.
  ///
  /// In en, this message translates to:
  /// **'Block {name}?'**
  String blockConfirmTitle(String name);

  /// What blocking a friend does at once.
  ///
  /// In en, this message translates to:
  /// **'You will no longer be friends, and the history they shared with you is deleted.'**
  String get blockEndsFriendship;

  /// What blocking does to somebody in this device's room.
  ///
  /// In en, this message translates to:
  /// **'{name} leaves the room.'**
  String blockEndsRoom(String name);

  /// What blocking does to a friend in this device's room.
  ///
  /// In en, this message translates to:
  /// **'{name} leaves the room. You will no longer be friends, and the history they shared with you is deleted.'**
  String blockEndsBoth(String name);

  /// What blocking the host of the room one is in does.
  ///
  /// In en, this message translates to:
  /// **'You will leave their room.'**
  String get blockLeavesRoom;

  /// What a block does from now on.
  ///
  /// In en, this message translates to:
  /// **'Their device can\'t send you requests or join your rooms. Flumael doesn\'t tell {name}, but they may notice.'**
  String blockConfirmBody(String name);

  /// Row and page title: who is blocked.
  ///
  /// In en, this message translates to:
  /// **'Blocked people'**
  String get blockedPeople;

  /// Under the blocked people.
  ///
  /// In en, this message translates to:
  /// **'A block covers one device. From another, or after erasing Flumael\'s data, the same person can come back. Unblocking someone doesn\'t make you friends again.'**
  String get blockedPeopleHelp;

  /// Title of the page of blocked people while it is empty.
  ///
  /// In en, this message translates to:
  /// **'Nobody is blocked'**
  String get blockedNobody;

  /// Under the name of who was just unblocked.
  ///
  /// In en, this message translates to:
  /// **'No longer blocked'**
  String get blockedNoLonger;

  /// Under the name of a blocked person in somebody else's room, and when asking them to be friends.
  ///
  /// In en, this message translates to:
  /// **'You blocked this person'**
  String get blockedByYou;

  /// Title of the rules of Friends and rooms.
  ///
  /// In en, this message translates to:
  /// **'Sharing rules'**
  String get rulesTitle;

  /// Under the title of the rules.
  ///
  /// In en, this message translates to:
  /// **'They apply to Friends and to rooms.'**
  String get rulesWhere;

  /// Rule, title.
  ///
  /// In en, this message translates to:
  /// **'Names and pictures'**
  String get rulesContent;

  /// Rule about names and pictures.
  ///
  /// In en, this message translates to:
  /// **'Nothing sexual, violent, hateful or illegal.'**
  String get rulesContentBody;

  /// Rule, title: no impersonation.
  ///
  /// In en, this message translates to:
  /// **'Your identity'**
  String get rulesOthers;

  /// Rule about impersonation.
  ///
  /// In en, this message translates to:
  /// **'Don\'t use someone else\'s name or picture.'**
  String get rulesOthersBody;

  /// Rule, title.
  ///
  /// In en, this message translates to:
  /// **'Respect'**
  String get rulesHarassment;

  /// Rule about harassment.
  ///
  /// In en, this message translates to:
  /// **'Don\'t harass or threaten anyone.'**
  String get rulesHarassmentBody;

  /// What one can do, title.
  ///
  /// In en, this message translates to:
  /// **'Blocking someone'**
  String get rulesBlock;

  /// Who can be blocked.
  ///
  /// In en, this message translates to:
  /// **'You can block friends, anyone who sends you a request and anyone in your room.'**
  String get rulesBlockBody;

  /// Button: accepts the rules.
  ///
  /// In en, this message translates to:
  /// **'Accept and continue'**
  String get rulesAccept;

  /// On a car's screen, after a spoken request that nothing in the library answers to
  ///
  /// In en, this message translates to:
  /// **'That isn\'t in your music.'**
  String get carNotFound;

  /// Title before the system asks for the local network
  ///
  /// In en, this message translates to:
  /// **'Your server is on your home network'**
  String get permissionNetworkTitle;

  /// Under permissionNetworkTitle
  ///
  /// In en, this message translates to:
  /// **'To reach {server}, Flumael uses the local network. {device, select, mac{Your Mac} ipad{Your iPad} other{Your iPhone}} will ask you if that is all right.'**
  String permissionNetworkLine(String server, String device);

  /// Title before the system asks for the local network, to look for servers
  ///
  /// In en, this message translates to:
  /// **'Flumael looks on your home network'**
  String get permissionNetworkSearchTitle;

  /// Under permissionNetworkSearchTitle
  ///
  /// In en, this message translates to:
  /// **'To find your servers, Flumael uses the local network. {device, select, mac{Your Mac} ipad{Your iPad} other{Your iPhone}} will ask you if that is all right.'**
  String permissionNetworkSearchLine(String device);

  /// Title while the server is being reached, once the local network may be used
  ///
  /// In en, this message translates to:
  /// **'Connecting to {server}'**
  String permissionNetworkOpen(String server);

  /// Title after the user refused the local network
  ///
  /// In en, this message translates to:
  /// **'Flumael can\'t use the local network'**
  String get permissionNetworkRefusedTitle;

  /// Under permissionNetworkRefusedTitle; the name in quotes is the system's own switch
  ///
  /// In en, this message translates to:
  /// **'Turn on “Local Network” in Settings, then come back here: Flumael connects to {server} by itself.'**
  String permissionNetworkRefusedLine(String server);

  /// Error when a server on the local network is asked for and the permission was refused
  ///
  /// In en, this message translates to:
  /// **'Flumael can\'t use the local network. Turn it on for Flumael in your device\'s settings.'**
  String get permissionNetworkError;

  /// Title where something needs the local network and the permission was refused
  ///
  /// In en, this message translates to:
  /// **'Local network not allowed'**
  String get permissionNetworkOff;

  /// Under permissionNetworkOff, in the place of a page's music
  ///
  /// In en, this message translates to:
  /// **'{server} is on your home network, and Flumael can\'t use it.'**
  String permissionNetworkOffServer(String server);

  /// Under permissionNetworkOff, in the place of the people and rooms nearby
  ///
  /// In en, this message translates to:
  /// **'Without it, Flumael can\'t find who is near you'**
  String get permissionNetworkOffPeople;

  /// Under permissionNetworkOff, in the place of the servers found
  ///
  /// In en, this message translates to:
  /// **'Without it, Flumael can\'t find your servers'**
  String get permissionNetworkOffServers;

  /// Button: reach the Plex server from outside, without the local network
  ///
  /// In en, this message translates to:
  /// **'Try over the internet'**
  String get permissionFromInternet;

  /// Button: type another address for the server
  ///
  /// In en, this message translates to:
  /// **'Change the address'**
  String get permissionOtherAddress;

  /// Button: opens the system's settings
  ///
  /// In en, this message translates to:
  /// **'Open Settings'**
  String get permissionOpenSettings;

  /// Button: has Android ask for the permission once more
  ///
  /// In en, this message translates to:
  /// **'Ask again'**
  String get permissionAskAgain;

  /// Title before Android asks for the audio files
  ///
  /// In en, this message translates to:
  /// **'The music on this device'**
  String get permissionMusicTitle;

  /// Under permissionMusicTitle
  ///
  /// In en, this message translates to:
  /// **'Android will ask you for access to music and audio. Flumael reads only those: no photos, no documents.'**
  String get permissionMusicLine;

  /// Title after the audio files were refused
  ///
  /// In en, this message translates to:
  /// **'Flumael can\'t read your music'**
  String get permissionMusicRefusedTitle;

  /// Under permissionMusicRefusedTitle, when Android can ask once more
  ///
  /// In en, this message translates to:
  /// **'Without this permission, the folder looks empty.'**
  String get permissionMusicRefusedLine;

  /// Under permissionMusicRefusedTitle, when only Android's settings can change it
  ///
  /// In en, this message translates to:
  /// **'In Settings open Permissions, then “Music and audio”, and choose “Allow”. When you come back, Flumael goes on by itself.'**
  String get permissionMusicBlockedLine;

  /// Button: another source in the place of this device's music
  ///
  /// In en, this message translates to:
  /// **'Use a server'**
  String get permissionUseServer;

  /// Settings page: what the system lets the app do
  ///
  /// In en, this message translates to:
  /// **'Permissions'**
  String get permissionsTitle;

  /// Section title of the Permissions page
  ///
  /// In en, this message translates to:
  /// **'{device, select, mac{On this Mac} ipad{On this iPad} other{On this phone}}'**
  String permissionsWhere(String device);

  /// How the Permissions page stands, in the list of settings
  ///
  /// In en, this message translates to:
  /// **'{missing, plural, =0{All given} =1{One to give} other{{missing} to give}}'**
  String permissionsNow(int missing);

  /// Row of the Permissions page
  ///
  /// In en, this message translates to:
  /// **'Local network'**
  String get permissionsNetwork;

  /// Under permissionsNetwork
  ///
  /// In en, this message translates to:
  /// **'For your servers, and friends and rooms near you'**
  String get permissionsNetworkDesc;

  /// Row of the Permissions page, Android
  ///
  /// In en, this message translates to:
  /// **'Music and audio'**
  String get permissionsMusic;

  /// Under permissionsMusic
  ///
  /// In en, this message translates to:
  /// **'To read this device\'s folders'**
  String get permissionsMusicDesc;

  /// Under the notifications' row of the Permissions page
  ///
  /// In en, this message translates to:
  /// **'For who asks to listen with you'**
  String get permissionsNotificationsDesc;

  /// Spoken for the tick of a given permission
  ///
  /// In en, this message translates to:
  /// **'Given'**
  String get permissionGiven;

  /// Button: has the system ask for the permission
  ///
  /// In en, this message translates to:
  /// **'Turn on'**
  String get permissionGive;

  /// Under notifyAskTitle, before the system asks
  ///
  /// In en, this message translates to:
  /// **'{device, select, mac{Your Mac} ipad{Your iPad} android{Android} other{Your iPhone}} will ask you if Flumael may send you notifications.'**
  String notifyAskLine(String device);

  /// What the friends' notifications are for
  ///
  /// In en, this message translates to:
  /// **'When someone wants to listen with you'**
  String get notifyAskFriends;

  /// What the room's notifications are for
  ///
  /// In en, this message translates to:
  /// **'When someone asks to come in'**
  String get notifyAskRoom;

  /// Row: notifications of the downloads
  ///
  /// In en, this message translates to:
  /// **'Downloads'**
  String get notifyAskDownloadsRow;

  /// Under notifyAskDownloadsRow
  ///
  /// In en, this message translates to:
  /// **'How far they are, with a button to stop them'**
  String get notifyAskDownloadsLine;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'it'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'it':
      return AppLocalizationsIt();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
