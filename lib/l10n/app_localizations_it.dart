// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Italian (`it`).
class AppLocalizationsIt extends AppLocalizations {
  AppLocalizationsIt([String locale = 'it']) : super(locale);

  @override
  String get variousArtists => 'Artisti vari';

  @override
  String trackCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani',
      one: '1 brano',
    );
    return '$_temp0';
  }

  @override
  String albumCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count album',
      one: '1 album',
    );
    return '$_temp0';
  }

  @override
  String songCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani',
      one: '1 brano',
    );
    return '$_temp0';
  }

  @override
  String genreCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count generi',
      one: '1 genere',
    );
    return '$_temp0';
  }

  @override
  String get noAlbums => 'Nessun album';

  @override
  String get emptyPlaylist => 'Playlist vuota';

  @override
  String get refresh => 'Aggiorna';

  @override
  String get noConnection => 'Nessuna connessione';

  @override
  String get noConnectionMessage => 'Controlla la rete e riprova.';

  @override
  String get shuffleOn => 'Riproduzione casuale attiva';

  @override
  String get shuffleOff => 'Riproduzione casuale disattivata';

  @override
  String get previousTrack => 'Brano precedente';

  @override
  String get nextTrack => 'Brano successivo';

  @override
  String get play => 'Riproduci';

  @override
  String get pause => 'Pausa';

  @override
  String playButtonLoading(String action) {
    return '$action, caricamento';
  }

  @override
  String get repeatOff => 'Ripetizione disattivata';

  @override
  String get repeatOne => 'Ripeti il brano corrente';

  @override
  String get repeatAll => 'Ripeti tutti i brani';

  @override
  String get commonBackToTop => 'Torna su';

  @override
  String get commonBack => 'Indietro';

  @override
  String get commonCancel => 'Annulla';

  @override
  String get commonUndo => 'Annulla';

  @override
  String get commonDone => 'Fatto';

  @override
  String get commonSave => 'Salva';

  @override
  String get commonAdd => 'Aggiungi';

  @override
  String get commonClear => 'Svuota';

  @override
  String get commonConnect => 'Collega';

  @override
  String get commonCreate => 'Crea';

  @override
  String get commonRename => 'Rinomina';

  @override
  String get commonDelete => 'Elimina';

  @override
  String get commonClose => 'Chiudi';

  @override
  String get commonCopyDetails => 'Copia i dettagli';

  @override
  String get commonCopied => 'Copiato';

  @override
  String get commonStop => 'Interrompi';

  @override
  String get commonEmpty => 'Vuoto';

  @override
  String get commonShuffle => 'Casuale';

  @override
  String get commonTryAgain => 'Riprova';

  @override
  String get commonOpenAlbum => 'Apri album';

  @override
  String get commonGoToArtist => 'Vai all\'artista';

  @override
  String get commonViewMode => 'Modalità di visualizzazione';

  @override
  String get commonRenamePlaylist => 'Rinomina playlist';

  @override
  String get navHome => 'Home';

  @override
  String get navSearch => 'Cerca';

  @override
  String get navSettings => 'Impostazioni';

  @override
  String get navLibrary => 'Libreria';

  @override
  String get commonSongs => 'Brani';

  @override
  String get commonAlbums => 'Album';

  @override
  String get commonArtists => 'Artisti';

  @override
  String get commonPlaylists => 'Playlist';

  @override
  String get commonGenres => 'Generi';

  @override
  String get commonFavorites => 'Preferiti';

  @override
  String get commonForYou => 'Per te';

  @override
  String get commonServer => 'Server';

  @override
  String get homeRecentlyAdded => 'Aggiunti di recente';

  @override
  String get settingsAppearanceTitle => 'Aspetto';

  @override
  String get settingsGroupListening => 'Ascolto';

  @override
  String get settingsGroupSpace => 'Spazio e amici';

  @override
  String get settingsGroupApp => 'App';

  @override
  String get settingsQualityTitle => 'Qualità e testi';

  @override
  String settingsQualityNow(String wifi, String mobile) {
    return '$wifi su Wi-Fi, $mobile su rete mobile';
  }

  @override
  String get settingsLookTitle => 'Aspetto e lingua';

  @override
  String settingsLookNow(String theme, String language) {
    String _temp0 = intl.Intl.selectLogic(theme, {
      'light': 'Tema chiaro',
      'dark': 'Tema scuro',
      'other': 'Tema di sistema',
    });
    return '$_temp0, $language';
  }

  @override
  String settingsStorageNow(String size) {
    return '$size usati';
  }

  @override
  String settingsHomeNow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sezioni',
      one: '1 sezione',
      zero: 'Nessuna sezione',
    );
    return '$_temp0';
  }

  @override
  String settingsFriendsNow(String on) {
    String _temp0 = intl.Intl.selectLogic(on, {
      'yes': 'Amici attivi',
      'other': 'Amici spenti',
    });
    return '$_temp0';
  }

  @override
  String settingsDiscordNow(String on) {
    String _temp0 = intl.Intl.selectLogic(on, {
      'yes': 'Discord attivo',
      'other': 'Discord spento',
    });
    return '$_temp0';
  }

  @override
  String settingsNotificationsNow(String state) {
    String _temp0 = intl.Intl.selectLogic(state, {
      'on': 'Attive',
      'missing': 'Il sistema non le ha consentite',
      'other': 'Spente',
    });
    return '$_temp0';
  }

  @override
  String get settingsAboutNow => 'Versione, guida e privacy';

  @override
  String get settingsNoServerNow => 'Nessuno in uso';

  @override
  String get settingsPlaybackTitle => 'Riproduzione';

  @override
  String get settingsStorageTitle => 'Archiviazione';

  @override
  String get settingsAboutTitle => 'Informazioni';

  @override
  String get settingsEqualizerPresetsTitle => 'Preset dell\'equalizzatore';

  @override
  String get settingsAppearanceThemeSection => 'Tema';

  @override
  String get settingsAppearanceDiscordRpcSubtitle =>
      'Chi è su Discord lo vede sul tuo profilo';

  @override
  String get settingsAppearanceThemeModeSystem => 'Sistema';

  @override
  String get settingsAppearanceThemeModeLight => 'Chiaro';

  @override
  String get settingsAppearanceThemeModeDark => 'Scuro';

  @override
  String get settingsForYouHistorySection => 'Cronologia di ascolto';

  @override
  String get settingsForYouClearHistoryTitle => 'Cancella la cronologia';

  @override
  String get settingsForYouClearHistorySubtitle =>
      'Del server in uso. Da qui vengono i mix e le statistiche';

  @override
  String get historyCardTitle => 'Conservata su questo dispositivo';

  @override
  String get historyTimeWord => 'di ascolto';

  @override
  String get settingsForYouHistoryFootnote =>
      'Flumael registra i brani che ascolti, i loro artisti e quanto hai ascoltato di ogni brano, per i tuoi mix e per le statistiche del profilo. La cronologia resta su questo dispositivo. Se attivi Amici, i tuoi amici vedono cosa ascolti.';

  @override
  String get settingsForYouClearHistoryDialogTitle =>
      'Cancellare la cronologia di ascolto?';

  @override
  String get settingsForYouClearHistoryDialogBody =>
      'Cancelli la cronologia che questo dispositivo conserva per il server in uso, e non potrai recuperarla. I tuoi mix non tengono più conto di quello che hai ascoltato e le statistiche del profilo ripartono da zero.';

  @override
  String get settingsForYouHistoryClearedSnackbar =>
      'Cronologia di ascolto cancellata';

  @override
  String get tasteAgainTitle => 'Ricalibra i mix';

  @override
  String get tasteAgainHint =>
      'Scegli di nuovo generi, artisti e album che ti piacciono. La cronologia resta';

  @override
  String get tasteAgainAction => 'Ricalibra';

  @override
  String get tasteAgainDone => 'I tuoi mix seguiranno le nuove scelte';

  @override
  String get tasteNothingTitle => 'Non c\'è da scegliere';

  @override
  String get tasteNothingMessage =>
      'Questa libreria ha pochi artisti, e i tuoi mix li usano già tutti.';

  @override
  String get tasteFailedTitle => 'Non è stato possibile leggere la libreria';

  @override
  String settingsInfoVersion(String version) {
    return 'Versione $version';
  }

  @override
  String get settingsInfoOpenSourceLicenses => 'Licenze open source';

  @override
  String settingsInfoBy(String name) {
    return 'Di $name';
  }

  @override
  String get settingsInfoNews => 'Novità';

  @override
  String get settingsInfoCode => 'Codice';

  @override
  String get settingsInfoCodeHint => 'Su GitHub, chiunque può leggerlo';

  @override
  String get settingsInfoIssue => 'Segnala un problema';

  @override
  String get settingsInfoIssueHint => 'Apre una pagina su GitHub';

  @override
  String get settingsInfoGuide => 'Guida';

  @override
  String get settingsInfoGuideHint => 'Come si usa ogni parte';

  @override
  String get settingsInfoMore => 'Altro';

  @override
  String get settingsInfoPageFailed => 'Non è stato possibile aprire la pagina';

  @override
  String get privacyNothing => 'Nulla va all\'autore';

  @override
  String get privacyNothingHint => 'Nessun account Flumael, nessuna pubblicità';

  @override
  String get privacyKeys => 'Le password restano qui';

  @override
  String get privacyKeysHint => 'Nel portachiavi di questo dispositivo';

  @override
  String get privacyOthers => 'Gli altri, solo se vuoi';

  @override
  String get privacyOthersHint =>
      'Amici, stanze e Discord vanno attivati da te';

  @override
  String get privacyErase => 'Cancelli quando vuoi';

  @override
  String get privacyEraseHint => 'Un server con i suoi dati, oppure tutto';

  @override
  String get privacyFull => 'Informativa completa';

  @override
  String get privacyOnline => 'Informativa sul web';

  @override
  String get settingsInfoCopyright => 'Copyright © 2026 Alessandro Di Ronza';

  @override
  String get settingsInfoLicensesTitle => 'Licenze';

  @override
  String get settingsInfoNoLicensesFound => 'Nessuna licenza trovata';

  @override
  String get homeMostPlayed => 'Più ascoltati';

  @override
  String get homeLoadFailedTitle => 'Home non caricata';

  @override
  String get homeLoadFailedMessage =>
      'Il server non risponde. Controlla la connessione e riprova.';

  @override
  String get homeNoMusicTitle => 'Qui non c\'è ancora musica';

  @override
  String get homeNoMusicMessage => 'Quando ci sarà, la troverai qui';

  @override
  String get homeChangeLibrary => 'Cambia libreria';

  @override
  String get homeAllHiddenTitle => 'Hai nascosto tutte le sezioni';

  @override
  String get homeNothingTitle => 'Ancora niente da mostrare';

  @override
  String get homeChooseSections => 'Scegli cosa mostrare';

  @override
  String get searchFailedTitle => 'Ricerca non riuscita';

  @override
  String get searchFailedMessage => 'Il server non risponde. Riprova.';

  @override
  String searchResultsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count risultati',
      one: '1 risultato',
    );
    return '$_temp0';
  }

  @override
  String searchNoResultsMessage(String query) {
    return 'Nessun risultato per “$query”';
  }

  @override
  String get searchNoResultsHint => 'Controlla come è scritto';

  @override
  String get searchBestMatch => 'Risultato migliore';

  @override
  String searchResultsForQuery(String category, String query) {
    return '$category per “$query”';
  }

  @override
  String get forYouMixUnavailable => 'Questo mix non è più disponibile';

  @override
  String libraryArtistCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count artisti',
      one: '1 artista',
    );
    return '$_temp0';
  }

  @override
  String libraryPlaylistCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count playlist',
      one: '1 playlist',
    );
    return '$_temp0';
  }

  @override
  String get libraryNoAlbumsFound => 'Nessun album trovato';

  @override
  String get libraryNoArtistsFound => 'Nessun artista trovato';

  @override
  String get libraryNoSongsFound => 'Nessun brano trovato';

  @override
  String get libraryNoGenresFound => 'Nessun genere trovato';

  @override
  String get libraryNoDownloadsYet => 'Nessun album scaricato';

  @override
  String get libraryNoDownloadsMessage =>
      'Gli album che scarichi appariranno qui e resteranno disponibili offline.';

  @override
  String get libraryAlbumNotOffline => 'Album non scaricato';

  @override
  String get libraryAlbumNotOfflineMessage =>
      'Per ascoltarlo senza connessione, scaricalo quando il server è raggiungibile.';

  @override
  String get libraryNoTracksFound => 'Nessun brano trovato';

  @override
  String get libraryNoTracksInAlbumMessage =>
      'Questo album non contiene brani.';

  @override
  String get libraryNoAlbumsInArtistMessage => 'Questo artista non ha album.';

  @override
  String get libraryNoTracksYet => 'Ancora nessun brano';

  @override
  String get libraryNoTracksInPlaylistMessage =>
      'Aggiungi brani a questa playlist dalla libreria.';

  @override
  String get libraryCreatePlaylist => 'Crea playlist';

  @override
  String get libraryNoPlaylists => 'Nessuna playlist';

  @override
  String get libraryNoPlaylistsMessage => 'Creane una con i brani che vuoi';

  @override
  String get libraryNewPlaylist => 'Nuova playlist';

  @override
  String get libraryPlaylistNameHint => 'Nome della playlist';

  @override
  String libraryDiscNumber(int number) {
    return 'Disco $number';
  }

  @override
  String settingsQualityUse(String quality, String size) {
    return '$quality, fino a $size all\'ora';
  }

  @override
  String get settingsQualityAsIs => 'Il file com\'è, senza conversioni';

  @override
  String get settingsPlaybackDownloadQualityTitle => 'Qualità dei download';

  @override
  String get settingsPlaybackTranscodingSection => 'Transcodifica';

  @override
  String get settingsPlaybackTranscodingContainerTitle =>
      'Contenitore di transcodifica';

  @override
  String get settingsPlaybackTranscodingCodecTitle => 'Codec di transcodifica';

  @override
  String get settingsPlaybackTranscodingCodecSubtitle =>
      'Formato preferito quando il server converte un brano';

  @override
  String get settingsPlaybackTranscodingBitrateTitle =>
      'Bitrate di transcodifica';

  @override
  String get settingsPlaybackPitchSubtitle => 'In semitoni';

  @override
  String get settingsPlaybackTranscodingBitrateAuto =>
      'Segue la qualità scelta sopra';

  @override
  String settingsPlaybackTranscodingBitrateCeiling(String bitrate) {
    return 'Al massimo $bitrate, con qualsiasi qualità';
  }

  @override
  String get outputDeviceGone =>
      'Il dispositivo audio scelto non è collegato. Al suo posto si usa quello di sistema.';

  @override
  String get settingsPlaybackLyricsSection => 'Testi';

  @override
  String get settingsPlaybackLyricsTranslationTitle => 'Traduzione';

  @override
  String get settingsPlaybackLyricsTranslationSubtitle =>
      'Per i testi che contengono una traduzione';

  @override
  String get lyricsShiftTitle => 'Sposta il testo';

  @override
  String get lyricsShiftEarlier => 'Prima';

  @override
  String get lyricsShiftLater => 'Dopo';

  @override
  String lyricsShiftBy(String seconds) {
    return '$seconds s';
  }

  @override
  String get lyricsShiftNote => 'Vale per questo brano, su questo dispositivo';

  @override
  String get lyricsTranslationHidden => 'Nascosta';

  @override
  String get lyricsTranslationBelow => 'Sotto ogni riga';

  @override
  String get lyricsTranslationReplace => 'Al posto dell\'originale';

  @override
  String get settingsPlaybackReplayGainModeSubtitle =>
      'Stesso volume per tutti i brani';

  @override
  String get settingsPlaybackReplayGainPreampTitle => 'Preamplificazione';

  @override
  String get settingsPlaybackReplayGainFallbackTitle => 'Guadagno di riserva';

  @override
  String get settingsPlaybackReplayGainClipTitle => 'Consenti il clipping';

  @override
  String get settingsPlaybackSampleRateTitle => 'Frequenza di campionamento';

  @override
  String get settingsPlaybackOutputDeviceSection => 'Dispositivo di uscita';

  @override
  String get settingsPlaybackExclusiveModeTitle => 'Modalità audio esclusiva';

  @override
  String get settingsPlaybackExclusiveModeSubtitle =>
      'Manda il suono al dispositivo senza passare dal mixer di sistema, per un\'uscita bit-perfect';

  @override
  String get settingsPlaybackSpeedTitle => 'Velocità di riproduzione';

  @override
  String get settingsPlaybackCrossfeedTitle => 'Cuffie più naturali';

  @override
  String get settingsPlaybackCrossfeedSubtitle =>
      'Ogni orecchio sente un po\' dell\'altro lato, come con le casse';

  @override
  String get settingsPlaybackMonoTitle => 'Mono';

  @override
  String get settingsPlaybackMonoSubtitle =>
      'Lo stesso suono a destra e a sinistra';

  @override
  String get settingsPlaybackCompressorTitle => 'Ascolto notturno';

  @override
  String get settingsPlaybackCompressorSubtitle =>
      'Alza i suoni deboli e abbassa quelli forti';

  @override
  String get settingsPlaybackCompressorThresholdTitle => 'Soglia';

  @override
  String get settingsPlaybackCompressorRatioTitle => 'Rapporto';

  @override
  String get settingsPlaybackCompressorAttackTitle => 'Attacco';

  @override
  String get settingsPlaybackCompressorReleaseTitle => 'Rilascio';

  @override
  String get settingsPlaybackLoudnessTitle => 'Volume costante';

  @override
  String get settingsPlaybackLoudnessSubtitle =>
      'Tiene allo stesso livello le parti deboli e quelle forti di un brano';

  @override
  String get settingsPlaybackLoudnessIntegratedTitle => 'Volume integrato';

  @override
  String get settingsPlaybackLoudnessTruePeakTitle => 'Picco reale';

  @override
  String get settingsPlaybackLoudnessRangeTitle => 'Gamma di volume';

  @override
  String get settingsPlaybackStereoTitle => 'Stereo più ampio';

  @override
  String get settingsPlaybackStereoSubtitle =>
      'Separa di più i suoni di destra e di sinistra';

  @override
  String get settingsPlaybackStereoWidthTitle => 'Ampiezza';

  @override
  String get settingsPlaybackCrystalizerTitle => 'Più dettaglio';

  @override
  String get settingsPlaybackCrystalizerSubtitle =>
      'Rende più netto l\'inizio di ogni suono';

  @override
  String get settingsPlaybackCrystalizerIntensityTitle => 'Intensità';

  @override
  String get settingsPlaybackRenamePresetTooltip => 'Rinomina preset';

  @override
  String get settingsPlaybackDeletePresetTooltip => 'Elimina preset';

  @override
  String get settingsPlaybackDeletePresetTitle => 'Eliminare il preset?';

  @override
  String settingsPlaybackDeletePresetMessage(String name) {
    return '“$name” viene eliminato e non si può recuperare.';
  }

  @override
  String get settingsPlaybackNewPresetTitle => 'Nuovo preset';

  @override
  String get settingsPlaybackRenamePresetTitle => 'Rinomina preset';

  @override
  String get settingsPlaybackPresetNameHint => 'Nome del preset';

  @override
  String get playerNoTrackPlaying => 'Nessun brano in riproduzione';

  @override
  String get playerLyricsNotAvailable => 'Testo non disponibile';

  @override
  String get playerQueueEmpty => 'La coda è vuota';

  @override
  String get playerAddToFavorites => 'Aggiungi ai preferiti';

  @override
  String get playerRemoveFromFavorites => 'Rimuovi dai preferiti';

  @override
  String get playerLyrics => 'Testo';

  @override
  String get playerInfo => 'Info';

  @override
  String get playerQueue => 'Coda';

  @override
  String playerAlbumArtworkLabel(String name) {
    return 'Copertina dell\'album: $name';
  }

  @override
  String get settingsServersStopIndexingConfirmTitle =>
      'Interrompere l\'indicizzazione?';

  @override
  String get settingsServersStopIndexingConfirmMessage =>
      'I brani già indicizzati restano nella libreria.';

  @override
  String get settingsServersPreferFolderImages =>
      'Preferisci le copertine nelle cartelle';

  @override
  String get settingsServersPreferFolderImagesSubtitle =>
      'Usa cover.jpg o folder.jpg invece delle copertine contenute nei file audio';

  @override
  String get settingsServersChooseLibraryTitle => 'Scegli la libreria musicale';

  @override
  String get settingsServersNoLibrariesOnServer =>
      'Nessuna libreria su questo server';

  @override
  String get settingsServersNoLibrariesWhy =>
      'Crea una libreria musicale sul server, poi riprova.';

  @override
  String get settingsServersLibraryTypeMusic => 'Musica';

  @override
  String get settingsServersLibraryTypeMovies => 'Film';

  @override
  String get settingsServersLibraryTypeTvShows => 'Serie TV';

  @override
  String get settingsServersLibraryTypePhotos => 'Foto';

  @override
  String get settingsServersLibraryTypeBooks => 'Libri';

  @override
  String get settingsServersLibraryTypeOther => 'Altro';

  @override
  String get settingsServersChooseShareTitle => 'Scegli la condivisione';

  @override
  String get settingsServersHostRequired => 'Scrivi l\'indirizzo';

  @override
  String get settingsServersPathRequired => 'Scegli una cartella';

  @override
  String get settingsServersFolderAlreadyAdded =>
      'Questa cartella è già stata aggiunta';

  @override
  String get settingsServersAudioAccess =>
      'Flumael non può leggere la tua musica. Consenti l\'accesso ai file audio nelle impostazioni di Android.';

  @override
  String get settingsServersSmbAuthFailed => 'Nome utente o password sbagliati';

  @override
  String get settingsServersSmbTimeout =>
      'Il server non risponde. Controlla l\'indirizzo.';

  @override
  String get settingsServersSmbUnreachable =>
      'Il server non risponde. Controlla l\'indirizzo e la rete.';

  @override
  String get settingsServersUsernameField => 'Nome utente';

  @override
  String get settingsServersPasswordField => 'Password';

  @override
  String get settingsServersShowPassword => 'Mostra password';

  @override
  String get settingsServersHidePassword => 'Nascondi password';

  @override
  String get settingsServersChangeFolder => 'Cambia cartella';

  @override
  String get settingsServersChange => 'Cambia';

  @override
  String get settingsServersUpdate => 'Aggiorna';

  @override
  String get menuPlayPlaylist => 'Riproduci playlist';

  @override
  String get menuPlayArtist => 'Riproduci artista';

  @override
  String get menuPlayGenre => 'Riproduci genere';

  @override
  String get menuPlayAlbum => 'Riproduci album';

  @override
  String get menuPlayNext => 'Riproduci subito dopo';

  @override
  String get menuPlayLast => 'Aggiungi alla coda';

  @override
  String get menuViewDetails => 'Vedi dettagli';

  @override
  String get menuOpenPlaylist => 'Apri playlist';

  @override
  String get menuOpenArtist => 'Apri artista';

  @override
  String get menuOpenGenre => 'Apri genere';

  @override
  String get menuAddToPlaylist => 'Aggiungi a una playlist';

  @override
  String get menuRemoveFromPlaylist => 'Rimuovi dalla playlist';

  @override
  String get menuCancelDownload => 'Annulla download';

  @override
  String get menuRemoveDownload => 'Rimuovi download';

  @override
  String get menuDeletePlaylist => 'Elimina playlist';

  @override
  String get menuSortBy => 'Ordina per';

  @override
  String get menuOrder => 'Ordinamento';

  @override
  String get menuSortName => 'Nome';

  @override
  String get menuSortDateAdded => 'Data di aggiunta';

  @override
  String get menuSortMostPlayed => 'Più ascoltati';

  @override
  String get menuSortRecentlyPlayed => 'Ascoltati di recente';

  @override
  String get menuSortRandom => 'Casuale';

  @override
  String get menuOrderFromA => 'Dalla A alla Z';

  @override
  String get menuOrderFromZ => 'Dalla Z alla A';

  @override
  String get menuOrderNewest => 'Dal più recente';

  @override
  String get menuOrderOldest => 'Dal meno recente';

  @override
  String get menuOrderMostPlayed => 'Dal più ascoltato';

  @override
  String get menuOrderLeastPlayed => 'Dal meno ascoltato';

  @override
  String get menuOrderLastPlayed => 'Dall\'ultimo ascolto';

  @override
  String get menuOrderLongUnplayed => 'Dal più lontano';

  @override
  String menuMoreOptionsFor(String name) {
    return 'Altre opzioni per $name';
  }

  @override
  String get menuGoToAlbum => 'Vai all\'album';

  @override
  String menuQueuedNext(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani verranno riprodotti subito dopo',
      one: 'Verrà riprodotto subito dopo',
    );
    return '$_temp0';
  }

  @override
  String menuQueuedLast(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani aggiunti alla coda',
      one: 'Aggiunto alla coda',
    );
    return '$_temp0';
  }

  @override
  String menuPlayFailed(String kind) {
    String _temp0 = intl.Intl.selectLogic(kind, {
      'song': 'Il brano non è partito',
      'album': 'L\'album non è partito',
      'artist': 'I brani dell\'artista non sono partiti',
      'playlist': 'La playlist non è partita',
      'genre': 'Il genere non è partito',
      'other': 'La musica non è partita',
    });
    return '$_temp0';
  }

  @override
  String get menuQueueFailed => 'Nulla è stato aggiunto alla coda';

  @override
  String get menuStartRadio => 'Avvia radio';

  @override
  String get menuRadioFailed => 'La radio non è partita';

  @override
  String get menuRadioEmpty => 'Nessun brano trovato per questa radio.';

  @override
  String get menuFavoriteFailed => 'I preferiti non sono stati aggiornati';

  @override
  String get menuDetailsFailed => 'I dettagli non sono stati caricati';

  @override
  String menuDeletePlaylistTitle(String name) {
    return 'Eliminare “$name”?';
  }

  @override
  String get menuDeletePlaylistMessage =>
      'La playlist viene eliminata dal server. I suoi brani restano nella libreria.';

  @override
  String get menuDeletePlaylistTracks => 'Brani nella playlist';

  @override
  String get menuExportPlaylist => 'Esporta la playlist';

  @override
  String get menuExportPlaylistFailed => 'La playlist non è stata esportata';

  @override
  String get menuPlaylistExported => 'Playlist esportata';

  @override
  String get playlistFromFile => 'Questa playlist è un file della tua libreria';

  @override
  String get menuDeletePlaylistFailed => 'La playlist non è stata eliminata';

  @override
  String menuRemoveFromPlaylistFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'I brani non sono stati rimossi dalla playlist',
      one: 'Il brano non è stato rimosso dalla playlist',
    );
    return '$_temp0';
  }

  @override
  String get menuAddToPlaylistFailed => 'Nulla è stato aggiunto alla playlist';

  @override
  String menuAddToPlaylistPartly(int added, int total, String name) {
    return '$added brani su $total aggiunti a “$name”';
  }

  @override
  String commonSongsAddedToPlaylist(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani aggiunti',
      one: '1 brano aggiunto',
    );
    return '$_temp0 a “$name”';
  }

  @override
  String get menuDownloadFailed => 'Il download non è partito';

  @override
  String get menuRemoveDownloadTitle => 'Rimuovere il download?';

  @override
  String removeDownloadOf(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '“$name”: $count brani verranno tolti da questo dispositivo.',
      one: '“$name”: 1 brano verrà tolto da questo dispositivo.',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadNoneGoes(String name) {
    return '“$name” non sarà più tra i download.';
  }

  @override
  String removeDownloadKept(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani restano qui',
      one: '1 brano resta qui',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadMissing(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Spariranno anche dagli altri download',
      one: 'Sparirà anche dagli altri download',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadAlsoIn(int others, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      others,
      locale: localeName,
      other: 'Anche in “$name” e in altri $others download',
      one: 'Anche in “$name” e in un altro download',
      zero: 'Anche in “$name”',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadSong(String name) {
    return '“$name” verrà tolto da questo dispositivo.';
  }

  @override
  String removeDownloadSongs(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani verranno tolti da questo dispositivo.',
      one: '1 brano verrà tolto da questo dispositivo.',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadOnServer(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Restano sul server.',
      one: 'Resta sul server.',
    );
    return '$_temp0';
  }

  @override
  String removeDownloadOnShare(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Restano nella cartella di rete.',
      one: 'Resta nella cartella di rete.',
    );
    return '$_temp0';
  }

  @override
  String get menuMoreOptions => 'Altre opzioni';

  @override
  String get commonSearchPlaylistHint => 'Cerca una playlist';

  @override
  String get commonRemove => 'Rimuovi';

  @override
  String get commonDownload => 'Scarica';

  @override
  String get commonNoPlaylistsFound => 'Nessuna playlist trovata';

  @override
  String commonNoPlaylistsMatching(String query) {
    return 'Nessuna playlist corrisponde a “$query”';
  }

  @override
  String commonAddedToPlaylist(String name) {
    return 'Aggiunto a “$name”';
  }

  @override
  String get commonAnErrorOccurred => 'Caricamento non riuscito';

  @override
  String get commonAuto => 'Auto';

  @override
  String get commonEqualizer => 'Equalizzatore';

  @override
  String get commonPitch => 'Tonalità';

  @override
  String get commonCrossfeed => 'Cuffie più naturali';

  @override
  String get commonMonoOutput => 'Mono';

  @override
  String get commonCompressor => 'Ascolto notturno';

  @override
  String get commonLoudnessNorm => 'Volume costante';

  @override
  String get commonStereoWidening => 'Stereo più ampio';

  @override
  String get commonCrystalizer => 'Più dettaglio';

  @override
  String get commonArtist => 'Artista';

  @override
  String get commonAlbumArtist => 'Artista dell\'album';

  @override
  String get commonAlbum => 'Album';

  @override
  String get commonGenre => 'Genere';

  @override
  String get commonYear => 'Anno';

  @override
  String get commonComposer => 'Compositore';

  @override
  String get dialogAdvancedSettings => 'Impostazioni dell\'uscita';

  @override
  String get settingsStorageOfflineSongsTitle => 'Brani scaricati';

  @override
  String get settingsStorageOpenOfflineFolder => 'Apri cartella dei download';

  @override
  String get settingsStorageOfflineFolderNotFound =>
      'Non c\'è ancora nulla di scaricato su questo dispositivo.';

  @override
  String get settingsStorageFolderFailed => 'La cartella non si è aperta';

  @override
  String get settingsStorageClearImageCacheTitle =>
      'Svuotare la cache delle copertine?';

  @override
  String get settingsStorageDeleteAllTracksTitle =>
      'Rimuovere tutti i download?';

  @override
  String get settingsStorageNoOfflineMusicTitle => 'Nessun brano scaricato';

  @override
  String get settingsStorageNoOfflineMusicMessage =>
      'Scarica dei brani per ascoltarli senza connessione.';

  @override
  String get settingsStorageLossless => 'lossless';

  @override
  String get commonViewGrid => 'Griglia';

  @override
  String get commonViewList => 'Elenco';

  @override
  String get playerOpen => 'Apri player';

  @override
  String get playerPreparingNext => 'Prossimo in arrivo…';

  @override
  String get playerWaitingForNetwork => 'In attesa della rete…';

  @override
  String get playerGaveUpTitle => 'La musica si è fermata';

  @override
  String get playerGaveUpMessage =>
      'Il server non ha risposto per cinque minuti. Controlla la rete, poi riprova.';

  @override
  String get playerNotOpenedTitle => 'Impossibile riprodurre il brano';

  @override
  String get playerNotOpenedMessage =>
      'Il brano non si è aperto. Se è in una cartella di questo dispositivo, controlla in Server, nelle impostazioni, se la cartella va scelta di nuovo.';

  @override
  String get queueReplaced => 'La tua coda è stata sostituita';

  @override
  String playerNextTrack(String title) {
    return 'A seguire: $title';
  }

  @override
  String get playerPages => 'Testo, coda e info';

  @override
  String get playerUpNext => 'A seguire';

  @override
  String get playerSeekPosition => 'Posizione';

  @override
  String get queueMoveUp => 'Sposta su';

  @override
  String get queueMoveDown => 'Sposta giù';

  @override
  String get trackInfoTrackSection => 'Brano';

  @override
  String get trackInfoAboutConversions => 'Perché il suono cambia';

  @override
  String get trackInfoNothingPlaying =>
      'Riproduci un brano per vedere i dettagli dell\'audio.';

  @override
  String get trackInfoEffects => 'Effetti';

  @override
  String get trackInfoOutput => 'Uscita';

  @override
  String get trackInfoPlaybackGroup => 'Riproduzione';

  @override
  String get conversionTitle => 'Dal file all\'uscita';

  @override
  String get conversionFile => 'File';

  @override
  String conversionRefused(String value) {
    return '$value non è supportato';
  }

  @override
  String conversionRefusedWhy(String value) {
    return 'Lo hai scelto nelle impostazioni, ma questo dispositivo usa $value.';
  }

  @override
  String get conversionServerWhy =>
      'Il file supera la qualità che hai scelto, così il server ne manda una versione più leggera.';

  @override
  String get conversionOutputWhy =>
      'Flumael ha adattato il suono a quello che questa uscita riceve. Non devi fare niente.';

  @override
  String get conversionSetWhy =>
      'Lo hai chiesto tu, nelle impostazioni dell\'uscita.';

  @override
  String get trackInfoFileGroup => 'File';

  @override
  String get trackInfoFormat => 'Formato';

  @override
  String get trackInfoResolution => 'Risoluzione';

  @override
  String get trackInfoBitrate => 'Bitrate';

  @override
  String get trackInfoLocalCopy => 'Copia sul dispositivo';

  @override
  String get trackInfoNoEffects => 'Nessuno';

  @override
  String get trackInfoServer => 'Server';

  @override
  String get trackInfoVerdictBitPerfect => 'Bit-perfect';

  @override
  String get trackInfoVerdictServer => 'Convertito dal server';

  @override
  String get trackInfoVerdictOutput => 'Adattato al dispositivo';

  @override
  String get trackInfoVerdictAsSet => 'Modificato dalle impostazioni';

  @override
  String get trackInfoVerdictUnsupported => 'Impostazione non supportata';

  @override
  String trackInfoReasonNetworkLimit(String network, String quality) {
    return '$network, limite $quality';
  }

  @override
  String get trackInfoNetworkWifi => 'Wi-Fi';

  @override
  String get trackInfoNetworkMobile => 'Rete mobile';

  @override
  String get trackInfoReasonLimit => 'Il file supera il limite di qualità';

  @override
  String trackInfoChange(String from, String to) {
    return 'da $from a $to';
  }

  @override
  String trackInfoReasonUnsupported(String requested, String actual) {
    return 'Richiesto $requested, in uso $actual';
  }

  @override
  String get trackInfoEffectSpeed => 'Velocità';

  @override
  String get trackInfoDeviceDefault => 'Uscita di sistema';

  @override
  String trackInfoDeviceExclusive(String device) {
    return '$device, esclusivo';
  }

  @override
  String get trackInfoChannels => 'Canali';

  @override
  String get trackInfoSize => 'Dimensione';

  @override
  String get trackInfoWhereStreaming => 'In streaming dal server';

  @override
  String get trackInfoWhereOffline => 'Scaricato su questo dispositivo';

  @override
  String get trackInfoWhereRoom => 'Dall\'host della stanza';

  @override
  String get trackInfoReleased => 'Uscito';

  @override
  String get trackInfoPosition => 'Posizione';

  @override
  String trackInfoDiscTrack(String disc, String track) {
    return 'Disco $disc, traccia $track';
  }

  @override
  String trackInfoTrackOnly(String track) {
    return 'Traccia $track';
  }

  @override
  String trackInfoDiscOnly(String disc) {
    return 'Disco $disc';
  }

  @override
  String get trackInfoDetailsUnavailable => 'Dettagli non disponibili';

  @override
  String get commonLoading => 'Caricamento…';

  @override
  String get settingsAppearanceReduceMotion => 'Riduci animazioni';

  @override
  String get settingsAppearanceReduceMotionSubtitle =>
      'Le pagine si aprono in dissolvenza, senza muoversi';

  @override
  String get playerPlayed => 'Già ascoltati';

  @override
  String get commonAll => 'Tutti';

  @override
  String get playerAirPlay => 'Ascolta altrove con AirPlay';

  @override
  String get playerVolume => 'Volume';

  @override
  String get searchShowMore => 'Mostra altri';

  @override
  String get settingsServersInUse => 'In uso';

  @override
  String get settingsServersYourSources => 'Le tue sorgenti';

  @override
  String get settingsServersAddSource => 'Aggiungi una sorgente';

  @override
  String get settingsServersNoneInUse =>
      'Nessuna musica in uso. Scegline una qui.';

  @override
  String get settingsServersNoServersYet =>
      'Non hai ancora aggiunto musica. Aggiungi una sorgente qui sotto: Plex, Jellyfin, una cartella condivisa in rete o una cartella su questo dispositivo.';

  @override
  String get settingsServersUse => 'Usa';

  @override
  String get settingsServersUseAndUpdate => 'Usa e aggiorna';

  @override
  String get settingsServersRebuild => 'Ricostruisci da zero';

  @override
  String get settingsServersRebuildConfirmTitle =>
      'Ricostruire la libreria da zero?';

  @override
  String settingsServersRebuildConfirmMessage(String name) {
    return 'Ogni file di $name viene riletto da capo. Può volerci un po\'. Playlist, preferiti e ascolti restano.';
  }

  @override
  String get settingsServersIndexingFootnote =>
      '“Aggiorna” legge solo i file nuovi o cambiati. “Ricostruisci” li rilegge tutti.';

  @override
  String get settingsServersRecheck => 'Ricontrolla';

  @override
  String get listenFrom => 'Ascolta da';

  @override
  String get listenMeanwhile => 'Intanto ascolta da';

  @override
  String get listenAway => 'Non rispondono';

  @override
  String listenDownloaded(String songs) {
    return '$songs, sempre qui';
  }

  @override
  String listenSettingsOf(String name) {
    return 'Impostazioni di $name';
  }

  @override
  String settingsServersAway(String name) {
    return '$name non risponde';
  }

  @override
  String get settingsServersAwayBody =>
      'Forse è spento, o ha un altro indirizzo.';

  @override
  String get settingsServersAwayFolder => 'La sua cartella ora non c\'è.';

  @override
  String get settingsServersNewAddress => 'Nuovo indirizzo';

  @override
  String get settingsServersReadToday => 'Letta oggi';

  @override
  String get settingsServersReadYesterday => 'Letta ieri';

  @override
  String settingsServersReadAt(String time) {
    return 'Alle $time';
  }

  @override
  String get settingsServersReachable => 'Risponde';

  @override
  String get settingsServersUnreachable => 'Non risponde';

  @override
  String get settingsServersChecking => 'Controllo…';

  @override
  String settingsServersLibraryNamed(String name) {
    return 'Libreria “$name”';
  }

  @override
  String settingsServersIndexedToday(String time) {
    return 'Letta oggi alle $time';
  }

  @override
  String settingsServersIndexedYesterday(String time) {
    return 'Letta ieri alle $time';
  }

  @override
  String settingsServersIndexedOn(String date) {
    return 'Letta il $date';
  }

  @override
  String get settingsServersReadInPart => 'Non ancora letta tutta';

  @override
  String get settingsServersScanning => 'Ricerca dei file…';

  @override
  String get settingsServersUpdating => 'Aggiornamento';

  @override
  String settingsServersSongsRead(String read, String total) {
    return '$read di $total brani';
  }

  @override
  String settingsServersFilesFound(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trovati',
      one: '1 trovato',
    );
    return '$_temp0';
  }

  @override
  String get settingsAddPlexHint => 'Hai un account Plex';

  @override
  String get settingsAddJellyfinHint => 'Hai un server Jellyfin';

  @override
  String get settingsAddSambaHint => 'Su un NAS o un altro computer';

  @override
  String get settingsAddLocalTitle => 'Cartella';

  @override
  String get settingsAddLocalHint => 'In una cartella che scegli tu';

  @override
  String get settingsServerLibraryRow => 'Libreria musicale';

  @override
  String get settingsServerLibraryAuto => 'Prima libreria musicale';

  @override
  String settingsServersChooseLibraryMessage(String name) {
    return 'Scegli quale libreria di $name ascoltare.';
  }

  @override
  String settingsServersNotMusicLibrary(String type) {
    return '$type, non musicale';
  }

  @override
  String get settingsServerIndexingSection => 'Indicizzazione';

  @override
  String get settingsServerAccessSection => 'Accesso';

  @override
  String get settingsServerNameField => 'Nome in Flumael';

  @override
  String get settingsServerAddressField => 'Indirizzo del server';

  @override
  String get settingsServerAddresses => 'Indirizzi';

  @override
  String get settingsServerAddAddress => 'Aggiungi un indirizzo';

  @override
  String get settingsServerAddAddressBody =>
      'Per raggiungere lo stesso server da fuori casa. Si usa il primo indirizzo che risponde.';

  @override
  String settingsServerAddressOther(String name) {
    return '“$name” non risponde a questo indirizzo. Controllalo e riprova.';
  }

  @override
  String settingsServerAddressNotCompared(String name) {
    return '“$name” non risponde all\'indirizzo che ha già, quindi quello nuovo non si può controllare. Riprova quando risponde.';
  }

  @override
  String get signedOutTitle => 'La sessione è terminata';

  @override
  String get signedOutAction => 'Vai ai server';

  @override
  String get settingsServerShareField => 'Cartella condivisa';

  @override
  String get settingsServerSaved => 'Salvato';

  @override
  String get settingsServerRemoveTitle => 'Rimuovi questo server';

  @override
  String settingsServerRemoveConfirmTitle(String name) {
    return 'Rimuovere $name?';
  }

  @override
  String get settingsServerRemoveConfirmMessage =>
      'Flumael non userà più questa sorgente. Per riaverla dovrai aggiungerla di nuovo.';

  @override
  String get settingsServerRemoveDownloads => 'Brani scaricati';

  @override
  String get settingsServerRemoveCovers => 'Copertine in cache';

  @override
  String get settingsServerRemoveHistory => 'Cronologia d\'ascolto e mix';

  @override
  String get settingsServerRemoveDeleted => 'eliminati';

  @override
  String get settingsServerRemoveIndexed => 'Libreria indicizzata';

  @override
  String get settingsServerRemoveFootnote =>
      'I file sul server non vengono toccati.';

  @override
  String settingsServerRemoveNote(String downloads, String covers) {
    return '$downloads di download e $covers di copertine verranno eliminati, insieme alla cronologia d\'ascolto';
  }

  @override
  String settingsServerRemoveNoteIndexed(String downloads, String covers) {
    return '$downloads di download e $covers di copertine verranno eliminati, insieme alla libreria indicizzata, alle playlist e alla cronologia d\'ascolto';
  }

  @override
  String get settingsAddContinue => 'Continua';

  @override
  String get settingsAddLibraryFootnote =>
      'Puoi cambiarla in seguito dalla pagina del server';

  @override
  String get settingsAddShareHint =>
      'Apri una condivisione, poi la cartella che contiene la musica';

  @override
  String settingsAddSharePath(String path) {
    return 'Flumael leggerà la musica da $path';
  }

  @override
  String get settingsAddUseThisFolder => 'Usa questa cartella';

  @override
  String get settingsAddLocalPathField => 'Cartella della musica';

  @override
  String get settingsAddChoose => 'Scegli';

  @override
  String get settingsPlaybackQualitySection => 'Qualità';

  @override
  String get settingsPlaybackWifiTitle => 'Su Wi-Fi o via cavo';

  @override
  String get settingsPlaybackMobileTitle => 'Su rete mobile';

  @override
  String get qualityMax => 'Max';

  @override
  String settingsPlaybackTranscodingNote(String name) {
    return '$name riproduce i file così come sono. Queste opzioni valgono per Plex e Jellyfin.';
  }

  @override
  String get settingsPlaybackTranscodingNoServer =>
      'Nessun server in uso. Queste opzioni valgono per Plex e Jellyfin.';

  @override
  String get settingsPlaybackContainerPlexOnly =>
      'Il formato con cui Plex trasmette i brani convertiti';

  @override
  String get settingsPlaybackSoundSection => 'Suono';

  @override
  String get settingsEffectsCardTitle => 'Equalizzatore ed effetti';

  @override
  String settingsEffectsCardSummary(String situation, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count effetti attivi',
      one: '1 effetto attivo',
      zero: 'nessun effetto attivo',
    );
    return '$situation, $_temp0';
  }

  @override
  String get settingsOutputTitle => 'Uscita';

  @override
  String get settingsOutputCardSummary => 'Dispositivo e frequenza';

  @override
  String get settingsEqStateOff => 'Spento';

  @override
  String get settingsEqNewPreset => 'Nuovo';

  @override
  String get settingsEqManagePresets => 'Gestisci';

  @override
  String settingsEqReset(String preset) {
    return 'Ripristina $preset';
  }

  @override
  String get settingsEqPresetExists => 'Esiste già un preset con questo nome';

  @override
  String get settingsEqPresetEmpty => 'Dagli un nome';

  @override
  String get settingsEqManageHint =>
      'Trascina per riordinare. I tuoi preset si possono rinominare ed eliminare.';

  @override
  String get eqPresetFlat => 'Piatto';

  @override
  String get eqPresetRock => 'Rock';

  @override
  String get eqPresetPop => 'Pop';

  @override
  String get eqPresetJazz => 'Jazz';

  @override
  String get eqPresetClassical => 'Classica';

  @override
  String get eqPresetDance => 'Dance';

  @override
  String get settingsSpeedPitchTitle => 'Velocità e tonalità';

  @override
  String get settingsPedalReset => 'Ripristina';

  @override
  String get replayGainTrack => 'Brano';

  @override
  String get replayGainAlbum => 'Album';

  @override
  String get replayGainAuto => 'Automatico';

  @override
  String get settingsOutputDesktopOnly =>
      'Su telefoni e tablet l\'uscita è scelta dal sistema';

  @override
  String get settingsOutputSignalSection => 'Segnale';

  @override
  String get settingsOutputRateAuto => 'Con Auto si usa quella del brano';

  @override
  String get settingsStorageSongsSection => 'Brani scaricati';

  @override
  String get settingsStorageCoversSection => 'Copertine';

  @override
  String get settingsStorageDeleteDownloads => 'Rimuovi tutti i download';

  @override
  String get settingsStorageOpenFolder => 'Apri cartella';

  @override
  String settingsStorageShrinkTitle(String limit) {
    return 'Tenere al massimo $limit?';
  }

  @override
  String get settingsStorageShrinkMessage =>
      'I brani salvati in automatico vengono eliminati subito, a partire da quelli non ascoltati da più tempo. Quello che hai scaricato tu resta.';

  @override
  String get settingsStorageShrinkAmount => 'Da eliminare';

  @override
  String settingsStorageShrinkAbout(String size) {
    return 'circa $size';
  }

  @override
  String get settingsStorageDeleteDownloadsMessage =>
      'I brani tornano disponibili solo in streaming. Puoi riscaricarli quando vuoi.';

  @override
  String get settingsStorageClearCoversMessage =>
      'Le copertine vengono riscaricate quando servono.';

  @override
  String get settingsHomeSectionsTitle => 'Sezioni della Home';

  @override
  String settingsHomeDragHandle(String section) {
    return 'Trascina $section';
  }

  @override
  String get playerLyricsLoading => 'Caricamento del testo…';

  @override
  String get playerLyricsFailed => 'Non è stato possibile caricare il testo.';

  @override
  String get queueRemove => 'Rimuovi dalla coda';

  @override
  String queueRemoved(String title) {
    return '“$title” rimosso dalla coda';
  }

  @override
  String queueCleared(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani rimossi dalla coda',
      one: 'Un brano rimosso dalla coda',
    );
    return '$_temp0';
  }

  @override
  String get queueClearUpcoming => 'Rimuovi i prossimi';

  @override
  String get queueClearUpcomingTitle => 'Rimuovere i prossimi brani?';

  @override
  String queueClearUpcomingMessage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other:
          '$count brani verranno rimossi dalla coda. Quello in riproduzione resta.',
      one: 'Un brano verrà rimosso dalla coda. Quello in riproduzione resta.',
    );
    return '$_temp0';
  }

  @override
  String get queueSaveAsPlaylist => 'Salva come playlist';

  @override
  String queueSavedAsPlaylist(String name) {
    return 'Salvata come “$name”';
  }

  @override
  String trackInfoSampleBits(int bits) {
    return '$bits bit';
  }

  @override
  String trackInfoSampleFloat(int bits) {
    return '$bits bit float';
  }

  @override
  String get settingsTabHome => 'Pagina Home';

  @override
  String settingsEqBand(String band) {
    return 'Banda $band Hz';
  }

  @override
  String settingsStorageDownloadsPageTitle(String server) {
    return 'Scaricati da $server';
  }

  @override
  String get libraryLoadFailedMessage =>
      'Il server non ha risposto come previsto. Riprova tra poco.';

  @override
  String get libraryFilterDownloaded => 'Scaricati';

  @override
  String get libraryFilterUnplayed => 'Non ascoltati';

  @override
  String get libraryFilters => 'Filtri';

  @override
  String get libraryPopularTracks => 'Brani popolari';

  @override
  String get detailArtistsSection => 'Artisti';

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
      other: 'altri $count',
      one: 'un altro',
    );
    return '$names e $_temp0';
  }

  @override
  String get forYouBackHome => 'Torna alla Home';

  @override
  String get forYouMixUnavailableMessage =>
      'I mix si rinnovano ogni giorno in base a quello che ascolti. Questo è stato sostituito.';

  @override
  String forYouPlaylistSaved(String name) {
    return 'Playlist “$name” creata';
  }

  @override
  String get libraryAddTracks => 'Aggiungi brani';

  @override
  String get libraryAddTracksHint => 'Cerca brani';

  @override
  String get libraryAddTracksEmpty =>
      'Scrivi per trovare i brani da aggiungere.';

  @override
  String libraryAddTracksNone(String query) {
    return 'Nessun brano trovato per “$query”';
  }

  @override
  String libraryAddTrackFailed(String title) {
    return '“$title” non è stato aggiunto';
  }

  @override
  String libraryTrackAdded(String name) {
    return 'Aggiunto a “$name”';
  }

  @override
  String get downloadsStopAll => 'Ferma tutto';

  @override
  String downloadsStopBatch(String name) {
    return 'Ferma $name';
  }

  @override
  String downloadsBatchProgress(int number, int total) {
    String _temp0 = intl.Intl.pluralLogic(
      total,
      locale: localeName,
      other: '$total brani',
      one: '1 brano',
    );
    return 'In download: $number di $_temp0';
  }

  @override
  String downloadsBatchUnnamed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani',
      one: '1 brano',
    );
    return '$_temp0';
  }

  @override
  String get downloadsBrowseLibrary => 'Sfoglia la Libreria';

  @override
  String get downloadsNoSongs => 'Nessun brano scaricato';

  @override
  String get downloadsNoSongsMessage =>
      'Qui trovi i brani che scarichi, anche quelli scaricati in automatico mentre ascolti.';

  @override
  String get downloadsNoPlaylists => 'Nessuna playlist scaricata';

  @override
  String get downloadsNoPlaylistsMessage =>
      'Qui trovi le playlist e i mix Per te che scarichi.';

  @override
  String get playlistMoveFailed => 'Il brano non è stato spostato';

  @override
  String playlistRemoved(int count, String title) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani rimossi dalla playlist',
      one: '“$title” rimosso dalla playlist',
    );
    return '$_temp0';
  }

  @override
  String playlistRestoreFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'I brani non sono stati rimessi',
      one: 'Il brano non è stato rimesso',
    );
    return '$_temp0';
  }

  @override
  String get songOrderOwn => 'Ordine della playlist';

  @override
  String get songOrderLastAdded => 'Ultimi aggiunti';

  @override
  String get songOrderAddedLast => 'Aggiunti per ultimi';

  @override
  String get songOrderTitle => 'Titolo';

  @override
  String playlistFind(String name) {
    return 'Cerca in “$name”';
  }

  @override
  String get commonOk => 'OK';

  @override
  String get roomTab => 'Insieme';

  @override
  String get roomListenTogether => 'Ascolta insieme';

  @override
  String get roomOpen => 'Apri stanza';

  @override
  String get roomTabAddress => 'Indirizzo';

  @override
  String get roomOnYourNetwork => 'Sulla tua rete';

  @override
  String get roomSearching => 'Ricerca…';

  @override
  String get roomNoneNearby => 'Nessuna stanza su questa rete.';

  @override
  String get roomDiscoveryUnavailable =>
      'Questo dispositivo non può cercare sulla rete.';

  @override
  String get roomJoin => 'Entra';

  @override
  String roomPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone',
      one: '1 persona',
    );
    return '$_temp0';
  }

  @override
  String get roomCodeOnly => 'Solo con codice';

  @override
  String get roomVisibleOnNetwork => 'Visibile sulla rete';

  @override
  String roomCodeFor(String room) {
    return 'Codice per $room';
  }

  @override
  String get roomCodeHelp =>
      'Ha sei caratteri. L\'host lo trova nella pagina Insieme.';

  @override
  String get roomCodeInvalid => 'Scrivi un codice di sei caratteri.';

  @override
  String get roomCodeNoRooms =>
      'Nessuna stanza con questo codice su questa rete.';

  @override
  String get roomCreate => 'Crea';

  @override
  String get roomCreateHint => 'Gli ospiti sentono quello che ascolti';

  @override
  String get roomCreateFailed =>
      'Non è stato possibile aprire la stanza su questo dispositivo.';

  @override
  String roomDefaultName(String name) {
    return 'Stanza di $name';
  }

  @override
  String get roomRefusedCode => 'Codice sbagliato.';

  @override
  String get roomRefusedTooMany => 'Troppi tentativi. Riprova tra un minuto.';

  @override
  String get roomRefusedVersion =>
      'Quella stanza usa un\'altra versione di Flumael.';

  @override
  String get roomRefusedDeclined => 'L\'host ha detto di no.';

  @override
  String get roomUnreachable => 'Nessuna stanza trovata a quell\'indirizzo.';

  @override
  String get roomConnecting => 'Connessione…';

  @override
  String get roomConnectingBody => 'Flumael sta contattando l\'host.';

  @override
  String get roomWaitingTitle => 'In attesa dell\'host';

  @override
  String get roomWaitingBody =>
      'L\'host vede la tua richiesta. Potrebbe chiederti quali simboli vedi.';

  @override
  String get roomYourFingerprint => 'I tuoi simboli';

  @override
  String get roomYourFingerprintHelp =>
      'L\'host vede gli stessi simboli accanto al tuo nome.';

  @override
  String get roomYourRoom => 'La tua stanza';

  @override
  String get roomRename => 'Rinomina';

  @override
  String get roomNameLabel => 'Nome della stanza';

  @override
  String get roomNameRequired => 'Dai un nome alla stanza.';

  @override
  String get roomEnd => 'Chiudi stanza';

  @override
  String get roomEndConfirmTitle => 'Chiudere la stanza?';

  @override
  String roomEndConfirmBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Le $count persone che ascoltano tornano alla loro musica.',
      one: 'Chi sta ascoltando torna alla sua musica.',
      zero: 'Nella stanza non c\'è nessun altro.',
    );
    return '$_temp0';
  }

  @override
  String get roomCopyCode => 'Copia codice';

  @override
  String roomCodeSemantics(String code) {
    return 'Codice $code';
  }

  @override
  String roomPort(int port) {
    return 'porta $port';
  }

  @override
  String get roomAskBeforeJoin => 'Chiedi prima di far entrare qualcuno';

  @override
  String get roomAskBeforeJoinHelp => 'Vedi il nome e i simboli, poi decidi';

  @override
  String get roomRememberedComeIn =>
      'I dispositivi ricordati entrano senza chiedere';

  @override
  String get roomRememberedComeInHelp => 'Mantengono i permessi che avevano';

  @override
  String get roomJoinPermissions => 'Permessi dei nuovi ospiti';

  @override
  String get roomPresetListen => 'Solo ascolto';

  @override
  String get roomPresetAdd => 'Aggiungere brani';

  @override
  String get roomPresetAll => 'Tutto';

  @override
  String get roomPresetCustom => 'Permessi personalizzati';

  @override
  String roomWantsToJoin(String name) {
    return '$name vuole entrare';
  }

  @override
  String get roomDecline => 'Rifiuta';

  @override
  String get roomLetIn => 'Fai entrare';

  @override
  String get roomRequestDetails => 'Dettagli';

  @override
  String get roomFingerprint => 'Simboli del dispositivo';

  @override
  String roomFingerprintHelp(String name) {
    return '$name vede gli stessi simboli sul suo schermo. Se non coincidono, la richiesta non viene dal suo dispositivo.';
  }

  @override
  String get roomBesidesListening => 'Permessi';

  @override
  String roomRememberName(String name) {
    return 'Ricorda $name';
  }

  @override
  String get roomRememberHelp =>
      'La prossima volta entra senza chiedere, con questi permessi';

  @override
  String get roomPeopleTitle => 'Persone';

  @override
  String roomYou(String name) {
    return '$name (tu)';
  }

  @override
  String get roomHostSource => 'Condivide la musica';

  @override
  String get roomHostBadge => 'Host';

  @override
  String get roomRememberDevice => 'Entra senza chiedere';

  @override
  String get roomRememberDeviceHelp =>
      'Dalla prossima volta, con questi permessi';

  @override
  String get roomForgetDevice => 'Dimentica';

  @override
  String get roomRemove => 'Fai uscire';

  @override
  String get roomReconnecting => 'Connessione persa, riconnessione…';

  @override
  String get roomLatency => 'Ritardo dell\'audio';

  @override
  String roomLatencyValue(String value) {
    return '$value ms';
  }

  @override
  String get roomLatencyHelp =>
      'Anticipa o ritarda il suono di questo dispositivo rispetto agli altri';

  @override
  String get roomAddTracks => 'Aggiungi brani';

  @override
  String get roomCountListens => 'Conta nei miei ascolti';

  @override
  String get roomCountListensHelp => 'Anche Per te terrà conto di questi brani';

  @override
  String get roomLeave => 'Esci dalla stanza';

  @override
  String get roomLeaveHelp => 'Ritroverai la tua coda com\'era';

  @override
  String roomLibraryOf(String host) {
    return 'Libreria di $host';
  }

  @override
  String roomSearchHostLibrary(String host) {
    return 'Cerca nella libreria di $host';
  }

  @override
  String get roomSearchFailed => 'L\'host non risponde. Riprova.';

  @override
  String get roomSearchNothing => 'Nessun risultato.';

  @override
  String get roomAdded => 'Aggiunto';

  @override
  String roomAddSong(String title) {
    return 'Aggiungi $title';
  }

  @override
  String roomAddAlbum(String title) {
    return 'Aggiungi l\'album $title';
  }

  @override
  String roomAddedBy(String name) {
    return 'aggiunto da $name';
  }

  @override
  String get roomSettingsTitle => 'Impostazioni della stanza';

  @override
  String get roomDisplayName => 'Il tuo nome';

  @override
  String get roomIdentityTemporary =>
      'Flumael non può accedere al portachiavi, quindi l\'identità di questo dispositivo dura solo fino alla chiusura dell\'app. Dopo, i dispositivi che lo ricordano non lo riconosceranno più.';

  @override
  String get roomRememberedDevices => 'Dispositivi ricordati';

  @override
  String get roomNoticeEndedTitle => 'La stanza è stata chiusa';

  @override
  String roomNoticeEnded(String room) {
    return 'L\'host ha chiuso “$room”. La tua coda è tornata com\'era.';
  }

  @override
  String get roomNoticeRemovedTitle => 'Non sei più nella stanza';

  @override
  String roomNoticeRemoved(String room) {
    return 'L\'host ti ha fatto uscire da “$room”.';
  }

  @override
  String get roomNoticeDroppedTitle => 'Connessione persa';

  @override
  String get roomRejoin => 'Rientra';

  @override
  String roomNoticeDropped(String room) {
    return 'Non è stato possibile ricollegarsi a “$room”. La tua coda è tornata com\'era.';
  }

  @override
  String get roomNoticeSilentTitle => 'Nessun suono dalla stanza';

  @override
  String roomNoticeTrackRefused(String host) {
    return 'Questo brano non si apre dal dispositivo di $host. Chiedi a $host di metterne un altro.';
  }

  @override
  String roomNoticeTrackLate(String host) {
    return 'Il brano ci mette troppo ad arrivare dal dispositivo di $host. Controlla che entrambi i dispositivi abbiano un buon segnale Wi-Fi.';
  }

  @override
  String roomNoticeLeftToPlay(String room) {
    return 'Hai lasciato “$room”';
  }

  @override
  String get roomNoticeOwnTracksTitle => 'Non disponibile in una stanza';

  @override
  String roomNoticeOwnTracks(String host) {
    return 'In una stanza puoi aggiungere solo brani della libreria di $host, perché la musica viene da lì.';
  }

  @override
  String get roomShapeTriangle => 'triangolo';

  @override
  String get roomShapeCircle => 'cerchio';

  @override
  String get roomShapeWave => 'onda';

  @override
  String get roomShapeStar => 'stella';

  @override
  String get roomShapeSquare => 'quadrato';

  @override
  String get roomShapeDiamond => 'rombo';

  @override
  String get roomShapePlus => 'croce';

  @override
  String get roomShapeMoon => 'luna';

  @override
  String get roomColorYellow => 'giallo';

  @override
  String get roomColorGreen => 'verde';

  @override
  String get roomColorPurple => 'viola';

  @override
  String get roomColorPink => 'rosa';

  @override
  String get roomColorBlue => 'azzurro';

  @override
  String get navDownloads => 'Scaricati';

  @override
  String get navFriends => 'Amici';

  @override
  String get friendsPrivateSession => 'Sessione privata';

  @override
  String get friendsPrivateSessionHelp =>
      'Finché è attiva nessuno vede cosa ascolti, nemmeno dopo';

  @override
  String get friendsAdd => 'Aggiungi amico';

  @override
  String get friendsOffTitle => 'Amici è disattivato';

  @override
  String get friendsNowGroup => 'Ora';

  @override
  String friendsRoomOpen(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Stanza aperta, $count persone',
      one: 'Stanza aperta, 1 persona',
    );
    return '$_temp0';
  }

  @override
  String friendsListenWithName(String name) {
    return 'Ascolta con $name';
  }

  @override
  String get friendsEnterRoom => 'Entra';

  @override
  String get friendsOnline => 'Online';

  @override
  String get friendsOnlineIdle => 'Online, non sta ascoltando';

  @override
  String get friendsNothingShared => 'Ancora niente di condiviso';

  @override
  String friendsSeen(String when) {
    return 'Ultimo accesso: $when';
  }

  @override
  String get friendsHiddenFrom => 'Non vede la tua attività';

  @override
  String get friendsMayJoin => 'Può entrare senza chiedere';

  @override
  String get friendsJoinWithoutAskingOn => 'Fai entrare senza chiedere';

  @override
  String get friendsJoinWithoutAskingOff => 'Chiedi prima di far entrare';

  @override
  String get friendsHideActivity => 'Nascondi la mia attività';

  @override
  String get friendsShowActivity => 'Mostra la mia attività';

  @override
  String get friendsRemove => 'Rimuovi amico';

  @override
  String friendsRemoveConfirmTitle(String name) {
    return 'Rimuovere $name?';
  }

  @override
  String friendsRemoveConfirmBody(String name) {
    return 'Tu e $name non vedrete più cosa ascolta l\'altro. La cronologia che ha condiviso con te viene cancellata da questo dispositivo.';
  }

  @override
  String friendsFingerprintHelp(String name) {
    return 'Accetta solo se $name vede gli stessi simboli sul suo dispositivo.';
  }

  @override
  String get friendsAccept => 'Accetta';

  @override
  String get friendsWaitingAnswer => 'In attesa di risposta';

  @override
  String get friendsNow => 'Ora';

  @override
  String friendsMinutesAgo(int count) {
    return '$count min fa';
  }

  @override
  String friendsHoursAgo(int count) {
    return '$count h fa';
  }

  @override
  String get friendsYesterday => 'Ieri';

  @override
  String friendsDaysAgo(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count giorni fa',
      one: '1 giorno fa',
    );
    return '$_temp0';
  }

  @override
  String friendsAskingTitle(String name) {
    return 'In attesa di $name';
  }

  @override
  String friendsAskingBody(String name) {
    return '$name deve aprire una stanza. Entrerai appena accetta.';
  }

  @override
  String get friendsJoinFailedTitle =>
      'Non è stato possibile ascoltare insieme';

  @override
  String friendsJoinDeclined(String name) {
    return '$name ha detto di no, o non ha risposto.';
  }

  @override
  String friendsJoinUnreachable(String name) {
    return '$name non è raggiungibile in questo momento.';
  }

  @override
  String get friendsJoinFailed => 'Non è stato possibile collegarsi. Riprova.';

  @override
  String friendsJoinAskTitle(String name) {
    return '$name vuole ascoltare con te';
  }

  @override
  String friendsJoinAskBody(String name) {
    return 'Se apri una stanza, $name entra e sente quello che ascolti.';
  }

  @override
  String friendsJoinAskBodyHosting(String name) {
    return 'Se accetti, $name entra nella tua stanza.';
  }

  @override
  String get friendsJoinAskOpen => 'Apri stanza';

  @override
  String get friendsJoinAskLetIn => 'Fai entrare';

  @override
  String get friendsAddTitle => 'Aggiungi un amico';

  @override
  String get friendsAddNobodyNearby =>
      'Non è stato ancora trovato nessuno su questa rete';

  @override
  String get friendsAddAsk => 'Aggiungi';

  @override
  String get friendsNearYou => 'Vicini a te';

  @override
  String get friendsLinkOrAddress => 'Link o indirizzo';

  @override
  String get friendsCopyMyLink => 'Copia il tuo link';

  @override
  String get friendsShare => 'Condividi';

  @override
  String get friendsShareMyLink => 'Condividi il tuo link';

  @override
  String get friendsQr => 'Codice QR del tuo link';

  @override
  String get friendsAlreadyFriend => 'Amico';

  @override
  String get friendsAddNoLink => 'Nessun indirizzo di rete per ora';

  @override
  String get friendsAddInvalid =>
      'Inserisci l\'indirizzo o il link di un amico.';

  @override
  String get friendsAddNoAnswer => 'Nessuna risposta da quell\'indirizzo.';

  @override
  String get friendsSentTitle => 'Richiesta inviata';

  @override
  String friendsSentBody(String name) {
    return '$name vede la richiesta in Amici.';
  }

  @override
  String friendsSentFingerprintHelp(String name) {
    return '$name deve vedere questi stessi simboli accanto alla richiesta. Se sono diversi, chiedi di non accettarla.';
  }

  @override
  String friendsAlreadyTitle(String name) {
    return 'Tu e $name siete già amici';
  }

  @override
  String friendsAlreadyBody(String name) {
    return '$name è già tra i tuoi amici.';
  }

  @override
  String get friendsOffBody =>
      'Se lo attivi, chi è sulla tua rete vede il tuo nome e il tuo dispositivo, e i tuoi amici vedono cosa ascolti.';

  @override
  String get friendsTurnOn => 'Attiva';

  @override
  String get friendsEnabled => 'Amici';

  @override
  String get friendsEnabledHelp =>
      'Vedono cosa ascolti e cosa hai ascoltato, e possono ascoltare con te';

  @override
  String get friendsDiscoverable => 'Fatti trovare su questa rete';

  @override
  String friendsDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count giorni',
      one: '1 giorno',
    );
    return '$_temp0';
  }

  @override
  String get friendsNotAFriend => 'Questa persona non è più tra i tuoi amici';

  @override
  String get friendsWeekArtists => 'Artisti della settimana';

  @override
  String get friendsRecentListens => 'Ultimi ascolti';

  @override
  String get friendsLastPlaying => 'Ultimo ascolto';

  @override
  String friendsOffline(String name) {
    return '$name è offline.';
  }

  @override
  String friendsAlbumNow(String name) {
    return '$name sta ascoltando ora';
  }

  @override
  String friendsAlbumNowMany(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'altri $count',
      one: 'un altro',
    );
    return '$name e $_temp0 stanno ascoltando ora';
  }

  @override
  String friendsAlbumPast(String name, String when) {
    return '$name l\'ha ascoltato $when';
  }

  @override
  String friendsAlbumPastMany(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'altri $count',
      one: 'un altro',
    );
    return '$name e $_temp0 l\'hanno ascoltato di recente';
  }

  @override
  String friendsAlsoListened(String name, String when) {
    return 'Anche $name, $when';
  }

  @override
  String friendsAlsoListenedMany(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'altri $count',
      one: 'un altro',
    );
    return 'Anche $name e $_temp0';
  }

  @override
  String friendsArtistPast(String name, String when) {
    return '$name ha ascoltato questo artista $when';
  }

  @override
  String friendsArtistPastMany(String name, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'altri $count',
      one: 'un altro',
    );
    return '$name e $_temp0 hanno ascoltato questo artista di recente';
  }

  @override
  String friendsTrackMark(String name, String when) {
    return '$name, $when';
  }

  @override
  String menuOrderViewTooltipCurrent(String current) {
    return 'Opzioni di ordinamento e visualizzazione: $current';
  }

  @override
  String get trackDownloaded => 'Scaricato';

  @override
  String get trackDownloading => 'Download…';

  @override
  String trackDownloadingPercent(int percent) {
    return 'Download al $percent%';
  }

  @override
  String get friendsWithYou => 'Insieme a te';

  @override
  String friendsInRoomOf(String name) {
    return 'Nella stanza di $name';
  }

  @override
  String friendsJoinInRoom(String name) {
    return '$name sta ascoltando in una stanza. Per entrare, chiedi all\'host.';
  }

  @override
  String get roomSwitchLibrary => 'Cambia libreria';

  @override
  String get roomLibraryMine => 'La mia libreria';

  @override
  String get roomLibraryHostHint => 'I brani che scegli vanno nella stanza';

  @override
  String get roomLibraryMineHint => 'Se riproduci da qui, esci dalla stanza';

  @override
  String roomSearchFrom(String host) {
    return 'Cerca nella musica di $host';
  }

  @override
  String roomBrowsingLibraryOf(String host) {
    return 'Stai sfogliando la libreria di $host';
  }

  @override
  String homeMostPlayedBy(String host) {
    return 'Più ascoltati da $host';
  }

  @override
  String get roomAddToRoom => 'Aggiungi alla stanza';

  @override
  String get roomPlayNext => 'Riproduci subito dopo';

  @override
  String get roomPlayNow => 'Riproduci ora';

  @override
  String get roomAddToRoomQueue => 'Aggiungi alla coda della stanza';

  @override
  String get roomLeaveToPlayTitle => 'Uscire dalla stanza?';

  @override
  String roomLeaveToPlayBody(String host, String title, String room) {
    return '$host non può riprodurre i tuoi brani. Per ascoltare “$title” devi uscire da “$room”. Ritroverai la coda che avevi prima.';
  }

  @override
  String roomLeaveToPlayBodyAny(String host, String room) {
    return '$host non può riprodurre i tuoi brani. Per ascoltarli devi uscire da “$room”. Ritroverai la coda che avevi prima.';
  }

  @override
  String get roomStay => 'Resta';

  @override
  String get roomLeaveAndPlay => 'Esci e riproduci';

  @override
  String roomNotAllowedTitle(String host) {
    return 'Chiedi a $host';
  }

  @override
  String roomNotAllowedAdd(String host) {
    return '$host non ti ha dato il permesso di aggiungere brani alla stanza.';
  }

  @override
  String roomNotAllowedControl(String host) {
    return '$host non ti ha dato il permesso di controllare la riproduzione nella stanza.';
  }

  @override
  String get roomShareLibrary => 'Gli ospiti possono sfogliare la tua libreria';

  @override
  String get roomShareLibraryHelp =>
      'Possono aggiungerne i brani alla stanza, ma non modificarla';

  @override
  String get roomSharePlaylists => 'Mostra le tue playlist';

  @override
  String roomAddedToRoom(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani aggiunti alla stanza',
      one: 'Aggiunto alla stanza',
    );
    return '$_temp0';
  }

  @override
  String roomAddedNext(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani aggiunti come prossimi nella stanza',
      one: 'Aggiunto come prossimo brano nella stanza',
    );
    return '$_temp0';
  }

  @override
  String discordRoomCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone',
      one: '1 persona',
    );
    return 'in stanza, $_temp0';
  }

  @override
  String discordRoomWithOne(String a) {
    return 'con $a';
  }

  @override
  String discordRoomWithTwo(String a, String b) {
    return 'con $a e $b';
  }

  @override
  String discordRoomWithMany(String a, String b, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'altri $count',
      one: 'un altro',
    );
    return 'con $a, $b e $_temp0';
  }

  @override
  String get settingsAppearanceDiscordRoomNamesTitle =>
      'Mostra i nomi di chi è in stanza';

  @override
  String get discordAccountTitle => 'Account Discord';

  @override
  String get discordAccountOptional =>
      'Collegalo per mostrare cosa ascolti anche quando Discord è chiuso';

  @override
  String get discordAccountNeeded =>
      'Su questo dispositivo devi collegarlo per mostrare cosa ascolti';

  @override
  String get discordAccountLinking => 'In attesa della tua conferma su Discord';

  @override
  String get discordAccountLinked => 'Collegato a questo dispositivo';

  @override
  String get discordAccountLink => 'Collega';

  @override
  String get discordAccountUnlink => 'Scollega';

  @override
  String get discordAccountFailed => 'L\'account Discord non è cambiato';

  @override
  String get discordAccountFailedWhy => 'Riprova tra poco.';

  @override
  String get discordBadgeRoom => 'In una stanza';

  @override
  String get discordBadgeLocal => 'Cartella locale';

  @override
  String get discordRepoButton => 'Flumael su GitHub';

  @override
  String get wheelNotChosen => 'Non scelto';

  @override
  String get discordAboutTitle => 'Attivare Discord?';

  @override
  String get discordAboutBody => 'Sul tuo profilo si vedrà quello che ascolti.';

  @override
  String get discordAboutGets => 'Che cosa riceve Discord';

  @override
  String get discordAboutGetsBody =>
      'Brano, artista, album, il tipo di libreria e statistiche sull\'uso del suo software.';

  @override
  String get discordAboutBirth => 'Prima serve la data di nascita';

  @override
  String get discordAboutTurnOn => 'Attiva';

  @override
  String get discordBirthTitle => 'Qual è la tua data di nascita?';

  @override
  String get discordBirthBody =>
      'È controllata su questo dispositivo e non viene conservata.';

  @override
  String get discordBirthMonth => 'Mese';

  @override
  String get discordBirthYear => 'Anno';

  @override
  String get discordTooYoungTitle => 'Discord non si può attivare';

  @override
  String get discordTooYoungBody =>
      'In Flumael, Discord è riservato a chi ha almeno 16 anni. Tutto il resto funziona.';

  @override
  String get settingsTabNotifications => 'Notifiche';

  @override
  String get notifyMainTitle => 'Notifiche di sistema';

  @override
  String get notifyMainDesc => 'Quando Flumael è in secondo piano';

  @override
  String get notifyPermissionTitle => 'Permesso di sistema';

  @override
  String get notifyPermissionDenied => 'Non concesso';

  @override
  String get notifyPermissionUnknown => 'Non ancora chiesto';

  @override
  String get notifyTest => 'Prova';

  @override
  String get notifyTestBody => 'Le notifiche funzionano.';

  @override
  String get notifyGroupFriends => 'Amici';

  @override
  String get notifyGroupHostRoom => 'La tua stanza';

  @override
  String get notifyGroupGuest => 'Quando sei ospite';

  @override
  String get notifyGroupFriendsDesc =>
      'Le richieste di amicizia e chi vuole ascoltare con te';

  @override
  String get notifyGroupHostRoomDesc => 'Qualcuno chiede di entrare';

  @override
  String get notifyGroupGuestDesc =>
      'La risposta dell\'host, e quando la stanza chiude o si perde la connessione';

  @override
  String get notifyAskTitle => 'Le notifiche di Flumael';

  @override
  String get notifyAskLater => 'Non ora';

  @override
  String get notifyKindGeneral => 'Generali';

  @override
  String notifyFriendRequestTitle(String name) {
    return '$name ti chiede l\'amicizia';
  }

  @override
  String notifyGuestInTitle(String room) {
    return 'Sei in $room';
  }

  @override
  String get notifyGuestInBody => 'State ascoltando insieme';

  @override
  String notifyGuestRefusedTitle(String room) {
    return 'Non puoi rientrare in $room';
  }

  @override
  String profileDeviceLine(String device) {
    return '$device, questo dispositivo';
  }

  @override
  String get profilePictureChoose => 'Scegli immagine';

  @override
  String get profilePictureChange => 'Cambia immagine';

  @override
  String get profilePictureRemove => 'Rimuovi immagine';

  @override
  String get profilePictureNotAnImage =>
      'Flumael non riesce ad aprire questa immagine. Scegline un\'altra.';

  @override
  String get profilePictureTooLarge =>
      'L\'immagine è troppo grande. Scegline una sotto i 25 MB.';

  @override
  String get profilePictureUnchanged => 'La foto non è stata cambiata';

  @override
  String roomRemoveConfirmTitle(String name) {
    return 'Far uscire $name?';
  }

  @override
  String roomRemoveConfirmBody(String name) {
    return '$name smette di ascoltare. Per rientrare dovrà chiedere di nuovo.';
  }

  @override
  String get roomHostLibrary => 'Libreria dell\'host';

  @override
  String get roomSearchHostLibraryGeneric => 'Cerca nella libreria dell\'host';

  @override
  String get settingsInfoLicensesLoadFailed =>
      'Non è stato possibile caricare le licenze.';

  @override
  String get searchRecent => 'Ricerche recenti';

  @override
  String searchRecentRemove(String query) {
    return 'Rimuovi “$query” dalle ricerche recenti';
  }

  @override
  String get searchForgetFound => 'Rimuovi dalle ricerche recenti';

  @override
  String get kindPlaylist => 'Playlist';

  @override
  String get kindSong => 'Brano';

  @override
  String get searchSuggestions => 'Suggerimenti';

  @override
  String get homeShortcuts => 'Riprendi';

  @override
  String get homeFriendsListening => 'Amici in ascolto';

  @override
  String friendsRoomCount(String room, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count persone',
      one: '1 persona',
    );
    return '$room, $_temp0';
  }

  @override
  String get friendsInRoomShort => 'in una stanza';

  @override
  String friendsInRoomWith(String name) {
    return 'In una stanza con $name';
  }

  @override
  String get friendsListeningGroup => 'In ascolto';

  @override
  String get friendsOthersGroup => 'Altri';

  @override
  String get friendsAsksYou => 'Ti ha chiesto l\'amicizia';

  @override
  String get playerPauseHere => 'Pausa qui';

  @override
  String get playerResumeHere => 'Riprendi qui';

  @override
  String get playerRoomPaused => 'La stanza è in pausa';

  @override
  String get settingsServersConnectFailed =>
      'Non è stato possibile connettersi. Controlla che il server sia acceso, poi l\'indirizzo e la password.';

  @override
  String settingsServersUseFailed(String name) {
    return 'Non è stato possibile usare $name';
  }

  @override
  String get settingsServersIndexFailed => 'La libreria non è stata aggiornata';

  @override
  String get settingsServersLibrariesFailed =>
      'Non è stato possibile caricare le librerie';

  @override
  String get settingsServersAddressKept => 'L\'indirizzo non è stato tolto';

  @override
  String get settingsServersUnsaved => 'Le modifiche non sono state salvate';

  @override
  String get settingsServersFolderFailed =>
      'Non è stato possibile aprire questa cartella. Controlla che esista ancora.';

  @override
  String get settingsServersChooseAgain => 'Cartella da scegliere di nuovo';

  @override
  String settingsServersOtherFolder(String name, String path) {
    return '$name è in $path. Per usare un\'altra cartella, cambiala nella sua pagina.';
  }

  @override
  String get settingsAppearanceInterfaceSection => 'Interfaccia';

  @override
  String get playerNoTrack => 'Nessun brano';

  @override
  String get playerNothingNext => 'Nessun altro brano';

  @override
  String get friendsOffLine => 'Gli amici sono disattivati.';

  @override
  String get libraryCreatePlaylistFailed =>
      'Non è stato possibile creare la playlist. Riprova.';

  @override
  String get libraryRenamePlaylistFailed =>
      'Non è stato possibile rinominare la playlist. Riprova.';

  @override
  String trackCountOf(int here, int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani',
      one: '1 brano',
    );
    return '$here di $_temp0';
  }

  @override
  String get detailTracksFailed => 'Non è stato possibile caricare i brani.';

  @override
  String get artistFailed => 'Non è stato possibile caricare l\'artista';

  @override
  String get settingsServersSignInRequired =>
      'La sessione è scaduta. Reinserisci la password nelle impostazioni del server.';

  @override
  String get pinned => 'Fissati';

  @override
  String get pinItem => 'Fissa';

  @override
  String get unpinItem => 'Togli dai fissati';

  @override
  String get pinnedEmpty =>
      'Trascina qui un album o una playlist, o fissali dal loro menu';

  @override
  String get pinnedGoneAlbum => 'Questo album non è più nella libreria';

  @override
  String get pinnedGonePlaylist => 'Questa playlist non è più nella libreria';

  @override
  String get pinnedGoneMessage => 'È ancora tra i fissati.';

  @override
  String get homeSourcesTitle => 'Dov\'è la tua musica?';

  @override
  String get homeSourcesFirst => 'Puoi aggiungere altro in seguito.';

  @override
  String get homeSourcesSaved =>
      'Usa una delle tue sorgenti, o aggiungine un\'altra.';

  @override
  String get settingsAddSambaTitle => 'Cartella di rete';

  @override
  String get settingsAddDeviceTitle => 'Su questo dispositivo';

  @override
  String get settingsAddLibraryQuestion => 'Quale libreria vuoi ascoltare?';

  @override
  String get settingsAddPlexAccount => 'Il tuo account Plex';

  @override
  String get settingsServersUserRequired => 'Scrivi il nome utente';

  @override
  String get settingsServersAddressInvalid =>
      'Scrivi un indirizzo come 192.168.1.20';

  @override
  String get settingsServersNotJellyfin =>
      'A questo indirizzo non c\'è un server Jellyfin';

  @override
  String get settingsServersPlexTvUnreachable =>
      'Plex non risponde. Controlla la connessione a internet.';

  @override
  String get roomSyncIn => 'in sincronia';

  @override
  String get roomSyncAligning => 'sincronizzazione…';

  @override
  String get roomSyncArriving => 'sta entrando';

  @override
  String get roomHeldHere => 'in pausa su questo dispositivo';

  @override
  String get inviteShowQr => 'Mostra il codice QR';

  @override
  String get roomShareInvite => 'Condividi l\'invito';

  @override
  String get roomCopyLink => 'Copia link';

  @override
  String get roomQr => 'Codice QR dell\'invito';

  @override
  String get roomQrHint => 'Inquadralo con la fotocamera dell\'altro telefono';

  @override
  String get roomCopyInviteLink => 'Copia link d\'invito';

  @override
  String get roomMayAdd => 'Può aggiungere brani';

  @override
  String get roomMayQueue => 'Può modificare la coda';

  @override
  String get roomMayControl => 'Può controllare il player';

  @override
  String get roomGrantAddHelp =>
      'In fondo alla coda o subito dopo il brano attuale';

  @override
  String get roomGrantQueueHelp => 'Spostare e rimuovere brani';

  @override
  String get roomGrantControlHelp => 'Pausa, cambio brano, avanti e indietro';

  @override
  String roomGuestListen(String host) {
    return 'Puoi solo ascoltare. $host gestisce la coda e il player. La pausa vale solo qui.';
  }

  @override
  String roomGuestAdd(String host) {
    return 'Puoi aggiungere brani. $host decide quando saltare. La pausa vale solo qui.';
  }

  @override
  String roomGuestQueue(String host) {
    return 'Puoi spostare e rimuovere brani. $host decide quali aggiungere e quando saltare. La pausa vale solo qui.';
  }

  @override
  String roomGuestAddQueue(String host) {
    return 'Puoi aggiungere brani e modificare la coda. $host decide quando saltare. La pausa vale solo qui.';
  }

  @override
  String roomGuestControl(String host) {
    return 'Puoi mettere in pausa e saltare. $host gestisce la coda.';
  }

  @override
  String roomGuestAddControl(String host) {
    return 'Puoi aggiungere brani, mettere in pausa e saltare. $host decide l\'ordine della coda.';
  }

  @override
  String roomGuestQueueControl(String host) {
    return 'Puoi modificare la coda, mettere in pausa e saltare. $host decide quali brani aggiungere.';
  }

  @override
  String roomGuestAll(String host) {
    return 'Puoi aggiungere brani, modificare la coda, mettere in pausa e saltare. $host gestisce la riproduzione casuale e la ripetizione.';
  }

  @override
  String get roomThisDevice => 'Questo dispositivo';

  @override
  String get roomAsksCode => 'serve il codice';

  @override
  String roomPlays(String track) {
    return 'in riproduzione: $track';
  }

  @override
  String get roomCodeOrLink => 'Codice o link d\'invito';

  @override
  String get roomCodeOrLinkHelp =>
      'Puoi scrivere anche un indirizzo, come 192.168.1.20';

  @override
  String get roomCodeOrLinkInvalid =>
      'Scrivi un codice di sei caratteri o incolla un link d\'invito.';

  @override
  String get roomWordUnreachable =>
      'Nessuna stanza trovata con questo nome. Se è un codice, controlla i sei caratteri.';

  @override
  String get roomInvite => 'Invita';

  @override
  String get roomVisibilityThis => 'Come si entra';

  @override
  String artistAllTracks(int count) {
    return 'Tutti e $count';
  }

  @override
  String artistTracksTitle(String artist) {
    return 'Brani di $artist';
  }

  @override
  String get artistNewestFirst => 'Dal più recente';

  @override
  String downloadsWaiting(int count) {
    return '$count in attesa';
  }

  @override
  String downloadsFromServer(String server) {
    return 'da $server';
  }

  @override
  String get downloadsStop => 'Ferma';

  @override
  String get roomNotAnswering => 'Quella stanza non risponde.';

  @override
  String get playerClose => 'Chiudi player';

  @override
  String get sidebarCollapseLibrary => 'Nascondi sezioni';

  @override
  String get sidebarExpandLibrary => 'Mostra sezioni';

  @override
  String get sidebarCollapse => 'Riduci barra laterale';

  @override
  String get sidebarExpand => 'Espandi barra laterale';

  @override
  String get playerShowCover => 'Torna alla copertina';

  @override
  String get playerFold => 'Riduci player';

  @override
  String get playerUnfold => 'Espandi player';

  @override
  String sidebarProfile(String name) {
    return '$name, il tuo profilo';
  }

  @override
  String get sidebarServerAway => 'Server non raggiungibile';

  @override
  String get navProfile => 'Profilo';

  @override
  String get profileTabListening => 'Ascolti';

  @override
  String get sharingSymbolsHint =>
      'Controlla che un amico veda gli stessi simboli';

  @override
  String get sharingSeenListening => 'Ascolta ora';

  @override
  String get sharingSeenPaused => 'In pausa';

  @override
  String get sharingSeenDiscord => 'Ascolta Flumael';

  @override
  String get sharingSeenDiscordPaused => 'Si vede solo mentre suona';

  @override
  String get sharingSeenPrivate => 'Nascosto, la sessione è privata';

  @override
  String get sharingSeenOff => 'Spento, nessuno ti vede';

  @override
  String get sharingSeenNoAccount =>
      'Non si vede finché non colleghi un account';

  @override
  String get settingsSharingTitle => 'Condivisione';

  @override
  String get profileNameEdit => 'Cambia nome';

  @override
  String get profilePeriodYear => '12 mesi';

  @override
  String profileHours(int hours) {
    final intl.NumberFormat hoursNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String hoursString = hoursNumberFormat.format(hours);

    String _temp0 = intl.Intl.pluralLogic(
      hours,
      locale: localeName,
      other: '$hoursString ore',
      one: '1 ora',
    );
    return '$_temp0';
  }

  @override
  String profileMinutes(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: '$minutes minuti',
      one: '1 minuto',
    );
    return '$_temp0';
  }

  @override
  String profileHoursAndMinutes(String hours, String minutes) {
    return '$hours e $minutes';
  }

  @override
  String get profileNoListens => 'Nessun ascolto';

  @override
  String profileInDays(int days) {
    return 'Negli ultimi $days giorni';
  }

  @override
  String get profileInYear => 'Negli ultimi 12 mesi';

  @override
  String profileMoreThanBefore(String duration, int days) {
    return '$duration in più rispetto ai $days giorni precedenti';
  }

  @override
  String profileLessThanBefore(String duration, int days) {
    return '$duration in meno rispetto ai $days giorni precedenti';
  }

  @override
  String profileSameAsBefore(int days) {
    return 'Come nei $days giorni precedenti';
  }

  @override
  String trackPlays(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString ascolti',
      one: '1 ascolto',
    );
    return '$_temp0';
  }

  @override
  String profilePlaysWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ascolti',
      one: 'ascolto',
    );
    return '$_temp0';
  }

  @override
  String profileArtistsWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'artisti',
      one: 'artista',
    );
    return '$_temp0';
  }

  @override
  String profileTracksWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'brani',
      one: 'brano',
    );
    return '$_temp0';
  }

  @override
  String get profileByDay => 'Giorno per giorno';

  @override
  String get profileByMonth => 'Mese per mese';

  @override
  String profileMost(String when, String duration) {
    return 'Il massimo: $when, $duration';
  }

  @override
  String get recentListensTitle => 'Ultimi ascolti';

  @override
  String get recentListensToday => 'Oggi';

  @override
  String get recentListensYesterday => 'Ieri';

  @override
  String get profileTopArtists => 'Artisti più ascoltati';

  @override
  String get profileTopAlbums => 'Album più ascoltati';

  @override
  String get profileTopTracks => 'Brani più ascoltati';

  @override
  String get profileTopGenres => 'Generi più ascoltati';

  @override
  String get profileEmptyTitle => 'Ancora nessun ascolto';

  @override
  String get profileEmptyBody =>
      'Qui vedrai quanto e quando ascolti, e cosa ascolti di più.';

  @override
  String get profileStatsFailed => 'Caricamento delle statistiche non riuscito';

  @override
  String get profileNothingThen => 'nessun ascolto';

  @override
  String get welcomeLater => 'Più tardi';

  @override
  String get welcomeLaterWhere =>
      'Puoi scegliere cosa ti piace quando vuoi, nelle impostazioni della Home';

  @override
  String get welcomeLaterChoose => 'Scegli';

  @override
  String get welcomeSkip => 'Salta';

  @override
  String get welcomeConnecting => 'Connessione…';

  @override
  String get welcomeConnected => 'Collegato';

  @override
  String welcomeCode(String address) {
    return 'Scrivi questo codice su $address.';
  }

  @override
  String welcomeCodeLetters(String letters) {
    return 'Codice: $letters';
  }

  @override
  String welcomeCodeOpen(String address) {
    return 'Apri $address';
  }

  @override
  String get welcomeCodeWaits => 'In attesa del codice';

  @override
  String get welcomeByPassword => 'Usa indirizzo e password';

  @override
  String get welcomeNoServers => 'Questo account non ha server.';

  @override
  String get welcomeServer => 'Scegli il server';

  @override
  String get welcomeServerOwn => 'Il tuo server';

  @override
  String get welcomeServerShared => 'Condiviso con te';

  @override
  String get welcomeLibrary => 'Scegli la libreria';

  @override
  String get welcomeAddressHelp => 'Lo stesso che usi nel browser';

  @override
  String get welcomeOptionalSignIn =>
      'Scrivi nome utente e password solo se servono.';

  @override
  String get welcomeReading => 'Ricerca dei brani…';

  @override
  String welcomeFound(int count) {
    final intl.NumberFormat countNumberFormat =
        intl.NumberFormat.decimalPattern(localeName);
    final String countString = countNumberFormat.format(count);

    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$countString brani trovati',
      one: '1 brano trovato',
    );
    return '$_temp0';
  }

  @override
  String get welcomeNothingFound => 'In questa cartella non ci sono brani.';

  @override
  String get welcomeAnotherFolder => 'Scegline un\'altra';

  @override
  String get welcomeGenres => 'Scegli i generi';

  @override
  String get welcomeArtists => 'Scegli gli artisti';

  @override
  String get welcomeAlbums => 'Scegli gli album';

  @override
  String get welcomeFindArtist => 'Cerca un artista';

  @override
  String get welcomeNoArtist => 'Nessun artista con questo nome.';

  @override
  String get languageTitle => 'Lingua';

  @override
  String get privacyTitle => 'Privacy';

  @override
  String get privacyBody =>
      'Flumael non invia nulla al suo autore. Non ha un account proprio né pubblicità. Alcuni dati vanno ai servizi che scegli tu, come spiegato qui.\n\nSi collega ai server che aggiungi con le credenziali che inserisci, conservate nel portachiavi di questo dispositivo. Plex e Jellyfin ricevono anche la versione dell\'app, il nome o il modello di questo dispositivo e un identificativo creato per questa installazione. Ciò che va a un indirizzo che inizia con http:// non è cifrato, credenziali comprese. L\'accesso a Plex passa da plex.tv. Quando aggiungi una cartella di rete o un server Jellyfin, l\'app chiede alla rete locale quali ci sono, senza dire nulla di te. Cronologia, ricerche recenti, libreria, playlist e download restano su questo dispositivo; anche il tuo server sa cosa ascolti. Il backup che fai di un iPhone, un iPad o un Mac contiene anche cronologia, playlist e impostazioni.\n\nAmici e stanze collegano i dispositivi direttamente tra loro, e solo se li attivi. Quando Amici è attivo, o una stanza che ospiti è aperta, il tuo nome, all\'inizio quello di questo dispositivo, è visibile sulla rete locale. L\'audio e le immagini di una stanza viaggiano sulla rete senza cifratura. Gli amici vedono cosa ascolti e cosa hai ascoltato, tranne in una sessione privata. Chi blocchi resta scritto solo su questo dispositivo, e nessuno viene avvisato. Discord mostra cosa ascolti solo se lo attivi, tramite la sua app su questo dispositivo o un account che colleghi, le cui credenziali restano anch\'esse nel portachiavi. In una stanza Discord riceve anche il numero di chi ascolta, o i nomi se lo scegli. Quando è attivo, il suo software può inviare a Discord anche statistiche sul proprio uso. L\'autore non le riceve. Discord è riservato a chi ha almeno 16 anni: la data di nascita che può esserti chiesta viene controllata su questo dispositivo e non è conservata.\n\nDove la legge obbliga ogni app a chiederla, l\'app legge la fascia d\'età condivisa dal tuo account Apple o Google. Serve solo a tenere spento Discord a chi ha meno di 16 anni, e non viene conservata né inviata a nessuno.\n\nSe rimuovi un server, l\'app cancella tutti i dati che lo riguardano. “Cancella tutti i dati”, nelle impostazioni, cancella tutto.';

  @override
  String commonAddedToPlaylists(int count) {
    return 'Aggiunto a $count playlist';
  }

  @override
  String playerQueueFrom(String name) {
    return 'Da $name';
  }

  @override
  String get menuFavoriteAdded => 'Aggiunto ai preferiti';

  @override
  String get menuFavoriteRemoved => 'Rimosso dai preferiti';

  @override
  String get menuFavoriteAddedLater =>
      'Aggiunto ai preferiti. Il server lo saprà appena risponde';

  @override
  String get menuFavoriteRemovedLater =>
      'Rimosso dai preferiti. Il server lo saprà appena risponde';

  @override
  String menuBarAbout(String app) {
    return 'Informazioni su $app';
  }

  @override
  String get menuBarSettings => 'Impostazioni…';

  @override
  String get menuBarServices => 'Servizi';

  @override
  String menuBarHide(String app) {
    return 'Nascondi $app';
  }

  @override
  String get menuBarHideOthers => 'Nascondi altre';

  @override
  String get menuBarShowAll => 'Mostra tutte';

  @override
  String menuBarQuit(String app) {
    return 'Esci da $app';
  }

  @override
  String get menuBarEdit => 'Composizione';

  @override
  String get menuBarRedo => 'Ripristina';

  @override
  String get menuBarForward => 'Avanti di 10 secondi';

  @override
  String get menuBarBack => 'Indietro di 10 secondi';

  @override
  String get menuBarLouder => 'Alza il volume';

  @override
  String get menuBarQuieter => 'Abbassa il volume';

  @override
  String get playerRepeatAll => 'Ripeti tutti';

  @override
  String get playerRepeatOne => 'Ripeti il brano';

  @override
  String get menuBarRepeat => 'Ripeti';

  @override
  String get menuBarRepeatOff => 'No';

  @override
  String get menuBarRepeatAll => 'Tutti';

  @override
  String get menuBarRepeatOne => 'Uno';

  @override
  String get menuBarView => 'Vista';

  @override
  String get menuBarPlayer => 'Player a tutta finestra';

  @override
  String get menuBarFullScreen => 'Attiva modalità a tutto schermo';

  @override
  String get menuBarWindow => 'Finestra';

  @override
  String get menuBarMinimise => 'Contrai';

  @override
  String get menuBarZoom => 'Ridimensiona';

  @override
  String get menuBarFront => 'Porta tutto in primo piano';

  @override
  String get menuBarHelp => 'Aiuto';

  @override
  String get shortcutsTitle => 'Scorciatoie da tastiera';

  @override
  String get shortcutsPlayback => 'Riproduzione';

  @override
  String get shortcutsApp => 'App';

  @override
  String get shortcutPlayPause => 'Riproduci o metti in pausa';

  @override
  String get shortcutTracks => 'Brano precedente o successivo';

  @override
  String get shortcutSeek => '10 secondi indietro o avanti';

  @override
  String get shortcutBack => 'Indietro';

  @override
  String get shortcutPanes => 'Tra barra laterale, pagina e player';

  @override
  String get shortcutRefresh => 'Aggiorna la pagina';

  @override
  String get shortcutSections => 'Le sezioni';

  @override
  String get shortcutSelectAll => 'Seleziona tutti i brani della lista';

  @override
  String get shortcutMenu => 'Menu dell\'elemento selezionato';

  @override
  String get shortcutThis => 'Queste scorciatoie';

  @override
  String get shortcutQueueMove => 'Sposta il brano selezionato';

  @override
  String get keySpace => 'Spazio';

  @override
  String get keyShift => 'Maiusc';

  @override
  String get keyDelete => 'Canc';

  @override
  String get keyLeft => 'Freccia sinistra';

  @override
  String get keyRight => 'Freccia destra';

  @override
  String get keyUp => 'Freccia su';

  @override
  String get keyDown => 'Freccia giù';

  @override
  String get keyCommand => 'Comando';

  @override
  String get keyOption => 'Opzione';

  @override
  String get keyBackspace => 'Cancella';

  @override
  String shelfPrevious(String shelf) {
    return 'Precedenti in $shelf';
  }

  @override
  String shelfNext(String shelf) {
    return 'Successivi in $shelf';
  }

  @override
  String get settingsAppearanceAlbumColour => 'Colore dell\'album';

  @override
  String get settingsAppearanceAlbumColourOff => 'Spento';

  @override
  String get settingsAppearanceAlbumColourPlayer => 'Player';

  @override
  String get settingsAppearanceAlbumColourEverywhere => 'Ovunque';

  @override
  String get settingsAppearanceAlbumColourOffBody =>
      'L\'app e il player restano grigi';

  @override
  String get settingsAppearanceAlbumColourPlayerBody =>
      'Solo il player e le intestazioni delle pagine prendono il colore';

  @override
  String get settingsAppearanceAlbumColourEverywhereBody =>
      'Tutta l\'app prende il colore dell\'album in riproduzione';

  @override
  String get librarySelect => 'Seleziona';

  @override
  String get libraryDeselect => 'Deseleziona';

  @override
  String get libraryLetters => 'Lettere';

  @override
  String get librarySelectAllFailed => 'Impossibile selezionare tutta la lista';

  @override
  String get librarySelectionClear => 'Annulla selezione';

  @override
  String get eraseAll => 'Cancella tutti i dati';

  @override
  String get eraseAllSection => 'Ricomincia da capo';

  @override
  String get eraseAllHint =>
      'La musica sui server e nelle tue cartelle resta dov\'è';

  @override
  String eraseAllServersWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'server',
    );
    return '$_temp0';
  }

  @override
  String get eraseAllSavedWord => 'salvati';

  @override
  String eraseAllFriendsWord(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'amici',
      one: 'amico',
    );
    return '$_temp0';
  }

  @override
  String get eraseAllTitle => 'Cancellare tutti i dati di Flumael?';

  @override
  String get eraseAllMessage =>
      'La musica sui server e nelle tue cartelle resta dov\'è.';

  @override
  String get eraseAllLocalLists =>
      'Playlist, preferiti e conteggi degli ascolti delle cartelle locali e di rete si trovano solo su questo dispositivo e andranno persi.';

  @override
  String get eraseAllPartServers => 'Server e accessi';

  @override
  String get eraseAllPartLibrary => 'La tua libreria';

  @override
  String get eraseAllPartDownloads => 'Brani scaricati';

  @override
  String get eraseAllPartHistory => 'Cronologia';

  @override
  String get eraseAllPartSettings => 'Impostazioni';

  @override
  String get eraseAllContinue => 'Continua';

  @override
  String get eraseAllSureTitle => 'Cancellare tutto?';

  @override
  String get eraseAllSureMessage =>
      'I dati vengono cancellati subito e non si possono recuperare.';

  @override
  String get eraseAllConfirm => 'Cancella tutto';

  @override
  String get eraseAllIncomplete => 'Chiudi e riapri Flumael, poi riprova.';

  @override
  String get eraseAllIncompleteTitle => 'Alcuni dati non sono stati cancellati';

  @override
  String get collectionEverything => 'Tutto';

  @override
  String get collectionWhatToShow => 'Cosa mostrare';

  @override
  String get collectionOnlyChosen => 'Solo quello che scelgo';

  @override
  String get collectionOnlyChosenBody =>
      'La libreria mostra solo quello che aggiungi. Trovi il resto in Cerca.';

  @override
  String get collectionSettingBody =>
      'Questa scelta vale solo in Flumael. Sul server non cambia nulla.';

  @override
  String get collectionAddTo => 'Aggiungi alla libreria';

  @override
  String get collectionAddArtist => 'Aggiungi tutti gli album';

  @override
  String get collectionMoveToStart => 'Porta all\'inizio';

  @override
  String get collectionAdd => 'Aggiungi';

  @override
  String get collectionIsInShort => 'In libreria';

  @override
  String get collectionMine => 'La mia musica';

  @override
  String get collectionArrived => 'Arrivati da poco';

  @override
  String get collectionNear => 'Simili alla tua musica';

  @override
  String get collectionNearPlayed => 'Simili a quello che ascolti';

  @override
  String get collectionRemove => 'Rimuovi dalla libreria';

  @override
  String get collectionOtherAlbums => 'Altri album';

  @override
  String get collectionDontSuggest => 'Non suggerire';

  @override
  String get collectionEmptyTitle => 'La libreria è vuota';

  @override
  String get collectionEmptyBody =>
      'Qui trovi gli album, gli artisti e i brani che aggiungi.';

  @override
  String get collectionExport => 'Esporta libreria';

  @override
  String get collectionExported => 'Libreria esportata';

  @override
  String get collectionImport => 'Importa libreria';

  @override
  String get collectionImportButton => 'Importa';

  @override
  String get collectionImportMissingBody =>
      'Potrai aggiungerli quando saranno sul server.';

  @override
  String get collectionAddToMine => 'Aggiungi alla mia';

  @override
  String get collectionReplace => 'Sostituisci';

  @override
  String get collectionImported => 'Libreria importata';

  @override
  String get collectionTurnedOff =>
      'La libreria mostra tutto. Le tue scelte sono conservate.';

  @override
  String get collectionSongs => 'Brani';

  @override
  String get collectionSongsBody => 'Quelli che hai aggiunto uno per uno';

  @override
  String get collectionOpenArtist => 'Apri artista';

  @override
  String get collectionOpenAlbum => 'Apri album';

  @override
  String get collectionOpenPlaylist => 'Apri playlist';

  @override
  String get collectionOpenSongs => 'Apri brani';

  @override
  String get collectionFromFile => 'Da un file';

  @override
  String get collectionFromFileBody => 'Una libreria esportata da Flumael';

  @override
  String collectionEverythingOn(String server) {
    return 'Tutto quello che c\'è su $server';
  }

  @override
  String collectionBecause(String name) {
    return 'Perché hai $name';
  }

  @override
  String collectionBecausePlayed(String name) {
    return 'Perché ascolti $name';
  }

  @override
  String albumOthersOf(String name) {
    return 'Altri album di $name';
  }

  @override
  String get artistSingles => 'Singoli ed EP';

  @override
  String artistSinglesTitle(String name) {
    return 'Singoli ed EP di $name';
  }

  @override
  String collectionSimilarTo(String name) {
    return 'Simili a $name';
  }

  @override
  String collectionIsIn(String name) {
    return '$name è nella libreria';
  }

  @override
  String collectionArtistIsIn(String name) {
    return '$name è nella libreria, compresi gli album futuri';
  }

  @override
  String collectionIsOut(String name) {
    return '$name non è più nella libreria';
  }

  @override
  String collectionNotSuggested(String name) {
    return '$name non comparirà più tra i suggerimenti';
  }

  @override
  String collectionSearching(String server) {
    return 'Ricerca su $server…';
  }

  @override
  String collectionFound(int found, int total) {
    return 'Trovati $found su $total';
  }

  @override
  String collectionNotFoundOn(String server) {
    return 'Non trovati su $server';
  }

  @override
  String collectionNothingOn(String server) {
    return 'Su $server non c\'è niente di questa libreria';
  }

  @override
  String get collectionFileNotOne =>
      'Questo file non è una libreria di Flumael.';

  @override
  String get collectionFileTooNew =>
      'Questo file viene da una versione più recente di Flumael. Aggiorna l\'app e riprova.';

  @override
  String get collectionFileTooLarge => 'Questo file è troppo grande.';

  @override
  String get collectionFileUnread => 'Il file non si è aperto';

  @override
  String get collectionFileUnreadWhy => 'Scegli un altro file e riprova.';

  @override
  String get collectionFileUnsaved => 'Il file non è stato salvato';

  @override
  String get collectionFileUnsavedWhy => 'Scegli un\'altra cartella e riprova.';

  @override
  String collectionSearchFailed(String server) {
    return '$server non ha risposto. Riprova tra poco.';
  }

  @override
  String get settingsReplayGainBody =>
      'Nessun brano parte più forte del precedente';

  @override
  String get settingsEqBody => 'Regola bassi, medi e acuti';

  @override
  String get settingsEqBass => 'Bassi';

  @override
  String get settingsEqMids => 'Medi';

  @override
  String get settingsEqTreble => 'Acuti';

  @override
  String get effectLight => 'Leggero';

  @override
  String get effectMedium => 'Medio';

  @override
  String get effectStrong => 'Forte';

  @override
  String get effectQuiet => 'Piano';

  @override
  String get effectLoud => 'Forte';

  @override
  String get settingsEffectByHand => 'Regola a mano';

  @override
  String get discordPreviewTitle => 'Titolo del brano';

  @override
  String get discordPreviewArtist => 'Artista';

  @override
  String get effectAuto => 'Auto';

  @override
  String get settingsServersNotInUse => 'Non in uso';

  @override
  String get settingsServerPlexCode => 'Accesso tramite plex.tv';

  @override
  String get settingsServerPlexCodeBody =>
      'Per questo server non serve la password';

  @override
  String get settingsServerUsePassword => 'Usa la password';

  @override
  String get libraryEmptyMessage =>
      'Quando ci sarà qualcosa sul server, lo troverai qui.';

  @override
  String get libraryNoMatchMessage => 'Nessun risultato con questi filtri.';

  @override
  String get libraryRemoveFilters => 'Togli i filtri';

  @override
  String get settingsForYouClearHistoryConfirm => 'Cancella';

  @override
  String get collectionSearchFailedTitle => 'Ricerca non riuscita';

  @override
  String get roomNoticeNotReadmitted =>
      'L\'host non ti ha fatto rientrare. La tua coda è tornata com\'era.';

  @override
  String get roomRefusedIdentity =>
      'Non è stato possibile verificare l\'identità di questo dispositivo.';

  @override
  String fingerprintSymbol(String color, String shape) {
    return '$shape di colore $color';
  }

  @override
  String get homeYourArtists => 'Artisti che ascolti';

  @override
  String get homeSuggestions => 'Suggerimenti';

  @override
  String get homeBecausePlayed => 'Perché ascolti';

  @override
  String get homeBecauseHave => 'Perché hai';

  @override
  String get mixKindDaily => 'Il mix di oggi';

  @override
  String get mixKindRotation => 'Quello che ascolti di più';

  @override
  String get mixKindRediscover => 'Dal tuo passato';

  @override
  String get mixKindDeepCuts => 'Brani mai ascoltati';

  @override
  String get mixKindFresh => 'Appena aggiunti';

  @override
  String get mixesFirstTitle => 'I tuoi mix sono in arrivo';

  @override
  String get mixesFirstBody => 'La prima volta serve qualche istante';

  @override
  String get mixKindGenre => 'Un genere per te';

  @override
  String mixArtistsMore(String names) {
    return '$names e altri';
  }

  @override
  String mixOpen(String name) {
    return 'Mostra $name';
  }

  @override
  String downloadFailedTitle(int count, String name) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani non sono stati scaricati',
      one: '“$name” non è stato scaricato',
    );
    return '$_temp0';
  }

  @override
  String get downloadFailedNotMusic =>
      'La rete ha mandato altro al posto della musica. Se questo Wi-Fi chiede l’accesso, entra e riprova.';

  @override
  String get downloadFailedBusy =>
      'Il server non ha mandato la musica. Riprova più tardi.';

  @override
  String get downloadFailedMissing => 'Il server non ha più questa musica.';

  @override
  String get downloadFailedRefused =>
      'Il server non permette a questo utente di scaricare.';

  @override
  String get downloadFailedOther =>
      'Il download si è fermato per un errore. Riprova.';

  @override
  String get downloadNoSpaceTitle => 'Spazio esaurito';

  @override
  String get downloadNoSpaceMessage =>
      'Non c’è più spazio sul dispositivo. Liberane un po’ e i download riprendono da soli.';

  @override
  String get downloadsWaitNetwork => 'In attesa di una connessione';

  @override
  String get downloadsWaitWifi => 'In attesa del Wi-Fi';

  @override
  String get downloadsWaitServer =>
      'Il server non manda la musica, nuovo tentativo fra poco';

  @override
  String get downloadsWaitSpace => 'In attesa di spazio sul dispositivo';

  @override
  String get sleepTitle => 'Ferma la musica';

  @override
  String sleepIn(int minutes) {
    return 'Fra $minutes minuti';
  }

  @override
  String get sleepInHour => 'Fra un\'ora';

  @override
  String get sleepAtEnd => 'Alla fine del brano';

  @override
  String get sleepOff => 'Non fermarla';

  @override
  String sleepStopsIn(int minutes) {
    String _temp0 = intl.Intl.pluralLogic(
      minutes,
      locale: localeName,
      other: 'Si ferma fra $minutes minuti',
      one: 'Si ferma fra un minuto',
    );
    return '$_temp0';
  }

  @override
  String get sleepStopsAtEnd => 'Si ferma alla fine del brano';

  @override
  String sleepAndSpeed(String stops, String speed) {
    return '$stops, velocità $speed';
  }

  @override
  String get speedTitle => 'Velocità';

  @override
  String speedNow(String speed) {
    return 'Velocità $speed';
  }

  @override
  String get speedInRoom => 'In una stanza la velocità è normale';

  @override
  String get situationMenu => 'Come stai ascoltando';

  @override
  String get situationAll => 'Tutte le regolazioni';

  @override
  String get similarMusic => 'Continua con musica simile';

  @override
  String get similarMusicWhen => 'Quando la coda finisce';

  @override
  String get similarMusicRepeat => 'La coda si ripete';

  @override
  String get similarMusicRepeatOne => 'Il brano si ripete';

  @override
  String get similarMusicTitle => 'Musica simile';

  @override
  String get situationQuestion => 'Come stai ascoltando?';

  @override
  String get situationAsRecorded => 'Com\'è inciso';

  @override
  String get situationAsRecordedBody => 'Nessun effetto';

  @override
  String get situationAsRecordedChanged => 'Con quello che hai aggiunto';

  @override
  String get situationHeadphones => 'In cuffia';

  @override
  String get situationHeadphonesBody => 'Più naturale, meno stanchezza';

  @override
  String get situationNight => 'Di notte';

  @override
  String get situationNightBody => 'Si sente tutto, a volume basso';

  @override
  String get situationNoise => 'Con rumore intorno';

  @override
  String get situationNoiseBody => 'In auto, in treno, in cucina';

  @override
  String get situationSmallSpeakers => 'Da casse piccole';

  @override
  String get situationSmallSpeakersBody => 'Telefono, portatile, radio';

  @override
  String get situationOneEar => 'Con un solo auricolare';

  @override
  String get situationOneEarBody => 'Non perdi l\'altro lato';

  @override
  String get situationChanges => 'Che cosa cambia';

  @override
  String get situationNothing =>
      'Il suono resta com\'è. Puoi aggiungere un effetto.';

  @override
  String get settingsEqByHand => 'Regolato a mano';

  @override
  String settingsEffectMore(String effect) {
    return 'Regola $effect';
  }

  @override
  String settingsEffectLess(String effect) {
    return 'Chiudi $effect';
  }

  @override
  String get favouriteSongs => 'Brani preferiti';

  @override
  String get favouriteSongsEmpty => 'Ancora nessun brano preferito';

  @override
  String get favouriteSongsEmptyBody =>
      'Qui trovi i brani a cui metti il cuore.';

  @override
  String get favouritesPlace => 'Preferiti';

  @override
  String get favouritesOnServer => 'Sul server';

  @override
  String get favouritesOnServerBody => 'Li ritrovi su ogni dispositivo';

  @override
  String get favouritesOnDevice => 'Solo qui';

  @override
  String get favouritesOnDeviceBody => 'Il server non li riceve';

  @override
  String get favouritesWhere => 'Dove tenerli';

  @override
  String get favouritesStart => 'Da dove parti';

  @override
  String get favouritesStartBody =>
      'Quelli del server vengono copiati qui, poi ognuno va per conto suo.';

  @override
  String get favouritesFromServer => 'Da quelli del server';

  @override
  String get favouritesFromNothing => 'Da zero';

  @override
  String get favouritesCopyFailed => 'I preferiti non sono stati copiati';

  @override
  String get settingsServerSignInAgain => 'Accedi di nuovo';

  @override
  String get settingsServerSignInAgainBody =>
      'Quando il server non accetta più l\'accesso';

  @override
  String get settingsServerNewCode => 'Nuovo codice';

  @override
  String get settingsServerSignedIn => 'Accesso eseguito';

  @override
  String get settingsServerRemoveFavourites =>
      'Preferiti su questo dispositivo';

  @override
  String get settingsServerRemovePlaylists => 'Playlist su questo dispositivo';

  @override
  String get settingsServerRemoveChosen => 'Musica scelta per la libreria';

  @override
  String get eraseAllFavourites =>
      'Andranno persi anche i preferiti che tieni su questo dispositivo.';

  @override
  String settingsServerNotInAccount(String name) {
    return 'Questo account non può aprire $name.';
  }

  @override
  String get playlistSmart => 'Questa playlist si aggiorna da sola';

  @override
  String get menuDeletePlaylistMessageHere =>
      'La playlist viene eliminata da questo dispositivo. I suoi brani restano nella libreria.';

  @override
  String get offlineTitle => 'Sei offline';

  @override
  String get offlineMessage =>
      'I brani scaricati si possono ascoltare lo stesso.';

  @override
  String get offlineDownloads => 'Vai a Scaricati';

  @override
  String get menuKeepUpToDate => 'Tieni aggiornata';

  @override
  String get menuKeepUpToDateHint =>
      'Scarica i brani aggiunti, elimina quelli tolti';

  @override
  String get settingsStorageUsed => 'usati da Flumael';

  @override
  String settingsStorageUsedFree(String free) {
    return 'usati da Flumael, $free liberi';
  }

  @override
  String get settingsStorageAutoSection => 'Salvati in automatico';

  @override
  String get settingsStorageHeardTitle => 'Ultimi brani ascoltati';

  @override
  String settingsStorageHeardOn(String size) {
    return 'Restano qui anche senza rete, ora $size';
  }

  @override
  String get settingsStorageHeardOff => 'Non si salvano';

  @override
  String get settingsStorageHeardNone => 'No';

  @override
  String get settingsStorageFigureDownloaded => 'scaricati';

  @override
  String get settingsStorageFigureHeard => 'ascoltati';

  @override
  String get settingsStorageFigureCovers => 'copertine';

  @override
  String get settingsStorageCounting => 'Conteggio in corso';

  @override
  String get settingsStorageShrinkTitleNone =>
      'Non salvare più i brani ascoltati?';

  @override
  String downloadNoRoomTitle(String name) {
    return '“$name” non ci sta';
  }

  @override
  String get downloadNoRoomTitleSongs => 'Questi brani non ci stanno';

  @override
  String downloadNoRoomMessage(String needed, String free) {
    return 'Servono circa $needed, e sul dispositivo se ne possono usare $free.';
  }

  @override
  String get downloadNoRoomNote =>
      'Una parte dello spazio resta sempre libera per il dispositivo.';

  @override
  String get downloadNoRoomOpen => 'Vai a Scaricati';

  @override
  String get downloadMobileTitle => 'Scaricare con la rete mobile?';

  @override
  String downloadMobileMessage(String size) {
    return 'Sono circa $size.';
  }

  @override
  String get downloadMobileNow => 'Scarica ora';

  @override
  String get downloadMobileWait => 'Aspetta il Wi-Fi';

  @override
  String playlistLeftOut(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani non scaricati, manca spazio',
      one: '1 brano non scaricato, manca spazio',
    );
    return '$_temp0';
  }

  @override
  String get homeReadingTitle => 'La tua libreria';

  @override
  String homeReadingSongs(int count, String number) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$number brani',
      one: '$number brano',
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
      other: '$albumsNumber album',
      one: '$albumsNumber album',
    );
    String _temp1 = intl.Intl.pluralLogic(
      artists,
      locale: localeName,
      other: '$artistsNumber artisti',
      one: '$artistsNumber artista',
    );
    return '$_temp0, $_temp1';
  }

  @override
  String settingsAddAt(int step, int steps, String name) {
    return '$step di $steps, $name';
  }

  @override
  String get settingsAddPartServer => 'Server';

  @override
  String get settingsAddPartFolder => 'Cartella';

  @override
  String get settingsAddPartAccount => 'Account';

  @override
  String get settingsAddPartAccess => 'Accesso';

  @override
  String get settingsAddPartLibrary => 'Libreria';

  @override
  String get settingsAddFound => 'Trovati sulla tua rete';

  @override
  String get settingsAddOrAddress => 'Oppure scrivi l\'indirizzo';

  @override
  String get settingsAddWhichServer => 'Qual è il tuo server?';

  @override
  String get settingsAddOpenShares =>
      'Lascia vuoti nome e password se la cartella è aperta a tutti';

  @override
  String get settingsAddWhere => 'Dove si trova la musica?';

  @override
  String settingsAddEnter(String name) {
    return 'Accedi a $name';
  }

  @override
  String settingsAddSongsHere(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count brani qui',
      one: '1 brano qui',
    );
    return '$_temp0';
  }

  @override
  String settingsAddConnected(String name) {
    return '$name è collegato';
  }

  @override
  String get settingsAddConnectedReading => 'Flumael sta leggendo i tuoi brani';

  @override
  String get settingsAddConnectedHome => 'Si apre la Home';

  @override
  String settingsAddCode(String address) {
    return 'Scrivi il codice su $address';
  }

  @override
  String get settingsAddCodeAnywhere =>
      'Va bene qualsiasi dispositivo, anche il telefono';

  @override
  String get settingsAddServerQuestion => 'Quale server vuoi ascoltare?';

  @override
  String get settingsAddFolderQuestion => 'Quale cartella contiene la musica?';

  @override
  String get settingsAddNoFolder => 'Nessuna cartella scelta';

  @override
  String get settingsAddComputerMusic => 'Musica di questo computer';

  @override
  String get settingsAddDeviceMusic => 'Musica di questo dispositivo';

  @override
  String get settingsAddChooseFolder => 'Scegli cartella';

  @override
  String get settingsAddChangeFolder => 'Cambia';

  @override
  String get settingsServersCoverUsed => 'Si usa questa';

  @override
  String get settingsServersCoverElse => 'Se manca l\'altra';

  @override
  String get settingsAddCodeTaken => 'Codice accettato';

  @override
  String get carOffline =>
      'Sei offline. Si possono ascoltare solo i brani scaricati.';

  @override
  String get carServerAway => 'Al momento il server non è raggiungibile.';

  @override
  String get carNoServer => 'Non è ancora stata aggiunta nessuna musica.';

  @override
  String get carInRoom =>
      'Stai ascoltando in una stanza: non si può mettere altra musica.';

  @override
  String get carSignIn => 'La sessione è scaduta: il server non si può usare.';

  @override
  String get carNotPlayed => 'Ora non è possibile ascoltarlo.';

  @override
  String get blockPerson => 'Blocca';

  @override
  String get blockUndo => 'Sblocca';

  @override
  String blockConfirmTitle(String name) {
    return 'Bloccare $name?';
  }

  @override
  String get blockEndsFriendship =>
      'Non sarete più amici e la cronologia che ha condiviso con te viene cancellata.';

  @override
  String blockEndsRoom(String name) {
    return '$name esce dalla stanza.';
  }

  @override
  String blockEndsBoth(String name) {
    return '$name esce dalla stanza. Non sarete più amici e la cronologia che ha condiviso con te viene cancellata.';
  }

  @override
  String get blockLeavesRoom => 'Uscirai dalla sua stanza.';

  @override
  String blockConfirmBody(String name) {
    return 'Il suo dispositivo non potrà mandarti richieste né entrare nelle tue stanze. Flumael non avvisa $name, ma potrebbe accorgersene.';
  }

  @override
  String get blockedPeople => 'Persone bloccate';

  @override
  String get blockedPeopleHelp =>
      'Il blocco vale per un dispositivo. Da un altro, o dopo aver cancellato i dati di Flumael, la stessa persona può ripresentarsi. Sbloccare qualcuno non vi fa tornare amici.';

  @override
  String get blockedNobody => 'Nessuno è bloccato';

  @override
  String get blockedNoLonger => 'Il blocco è stato tolto';

  @override
  String get blockedByYou => 'Hai bloccato questa persona';

  @override
  String get rulesTitle => 'Regole della condivisione';

  @override
  String get rulesWhere => 'Valgono per Amici e per le stanze.';

  @override
  String get rulesContent => 'Nomi e immagini';

  @override
  String get rulesContentBody =>
      'Niente di sessuale, violento, d\'odio o illegale.';

  @override
  String get rulesOthers => 'La tua identità';

  @override
  String get rulesOthersBody =>
      'Non usare il nome o l\'immagine di un\'altra persona.';

  @override
  String get rulesHarassment => 'Rispetto';

  @override
  String get rulesHarassmentBody => 'Non molestare né minacciare nessuno.';

  @override
  String get rulesBlock => 'Bloccare qualcuno';

  @override
  String get rulesBlockBody =>
      'Puoi bloccare gli amici, chi ti manda una richiesta e chi è nella tua stanza.';

  @override
  String get rulesAccept => 'Accetta e continua';

  @override
  String get carNotFound => 'Non è nella tua musica.';

  @override
  String get permissionNetworkTitle => 'Il tuo server è sulla rete di casa';

  @override
  String permissionNetworkLine(String server, String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'mac': 'Il Mac',
      'ipad': 'iPad',
      'other': 'iPhone',
    });
    return 'Per raggiungere $server, Flumael usa la rete locale. $_temp0 ti chiederà se va bene.';
  }

  @override
  String get permissionNetworkSearchTitle => 'Flumael cerca sulla rete di casa';

  @override
  String permissionNetworkSearchLine(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'mac': 'Il Mac',
      'ipad': 'iPad',
      'other': 'iPhone',
    });
    return 'Per trovare i tuoi server, Flumael usa la rete locale. $_temp0 ti chiederà se va bene.';
  }

  @override
  String permissionNetworkOpen(String server) {
    return 'Collegamento a $server';
  }

  @override
  String get permissionNetworkRefusedTitle =>
      'Flumael non può usare la rete locale';

  @override
  String permissionNetworkRefusedLine(String server) {
    return 'In Impostazioni attiva “Rete locale”, poi torna qui: Flumael si collega da solo a $server.';
  }

  @override
  String get permissionNetworkError =>
      'Flumael non può usare la rete locale. Attivala per Flumael nelle impostazioni del dispositivo.';

  @override
  String get permissionNetworkOff => 'Rete locale non consentita';

  @override
  String permissionNetworkOffServer(String server) {
    return '$server è sulla rete di casa, e Flumael non può usarla.';
  }

  @override
  String get permissionNetworkOffPeople =>
      'Senza, Flumael non trova chi è vicino a te';

  @override
  String get permissionNetworkOffServers =>
      'Senza, Flumael non trova i tuoi server';

  @override
  String get permissionFromInternet => 'Prova da internet';

  @override
  String get permissionOtherAddress => 'Cambia indirizzo';

  @override
  String get permissionOpenSettings => 'Apri Impostazioni';

  @override
  String get permissionAskAgain => 'Chiedi di nuovo';

  @override
  String get permissionMusicTitle => 'La musica su questo dispositivo';

  @override
  String get permissionMusicLine =>
      'Android ti chiederà l\'accesso a musica e audio. Flumael legge solo quelli: niente foto né documenti.';

  @override
  String get permissionMusicRefusedTitle =>
      'Flumael non può leggere la tua musica';

  @override
  String get permissionMusicRefusedLine =>
      'Senza questo permesso, la cartella sembra vuota.';

  @override
  String get permissionMusicBlockedLine =>
      'In Impostazioni apri Autorizzazioni, poi “Musica e audio”, e scegli “Consenti”. Quando torni, Flumael continua da solo.';

  @override
  String get permissionUseServer => 'Usa un server';

  @override
  String get permissionsTitle => 'Permessi';

  @override
  String permissionsWhere(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'mac': 'Su questo Mac',
      'ipad': 'Su questo iPad',
      'other': 'Su questo telefono',
    });
    return '$_temp0';
  }

  @override
  String permissionsNow(int missing) {
    String _temp0 = intl.Intl.pluralLogic(
      missing,
      locale: localeName,
      other: '$missing da concedere',
      one: 'Uno da concedere',
      zero: 'Tutti concessi',
    );
    return '$_temp0';
  }

  @override
  String get permissionsNetwork => 'Rete locale';

  @override
  String get permissionsNetworkDesc =>
      'Per i tuoi server, gli amici e le stanze vicine';

  @override
  String get permissionsMusic => 'Musica e audio';

  @override
  String get permissionsMusicDesc => 'Per leggere le cartelle del dispositivo';

  @override
  String get permissionsNotificationsDesc => 'Per chi vuole ascoltare con te';

  @override
  String get permissionGiven => 'Concesso';

  @override
  String get permissionGive => 'Attiva';

  @override
  String notifyAskLine(String device) {
    String _temp0 = intl.Intl.selectLogic(device, {
      'mac': 'Il Mac',
      'ipad': 'iPad',
      'android': 'Android',
      'other': 'iPhone',
    });
    return '$_temp0 ti chiederà se Flumael può mandarti notifiche.';
  }

  @override
  String get notifyAskFriends => 'Quando qualcuno vuole ascoltare con te';

  @override
  String get notifyAskRoom => 'Quando qualcuno chiede di entrare';

  @override
  String get notifyAskDownloadsRow => 'Download';

  @override
  String get notifyAskDownloadsLine =>
      'A che punto sono, con un tasto per fermarli';
}
