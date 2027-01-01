# Informativa sulla privacy

Ultimo aggiornamento: 1 gennaio 2027. [In English](PRIVACY.md)

Flumael è fatto da Alessandro Di Ronza, in Italia, che non riceve dati dall'app. Flumael non ha account né server propri, non invia segnalazioni di errori, non ha pubblicità né statistiche proprie. Alcuni dati vanno ai servizi che scegli di usare con l'app: sono elencati qui sotto.

## Che cosa resta sul tuo dispositivo

- I server che aggiungi. Password e token stanno nell'archivio protetto del sistema (il portachiavi, o il suo equivalente), mai in un file in chiaro.
- La cronologia di ascolto, le ricerche recenti, la musica che dici di apprezzare, ciò che scegli per la Libreria, gli album e le playlist che fissi, i preferiti salvati su questo dispositivo, le playlist delle cartelle locali, i download, le copertine e le impostazioni.
- Un registro degli errori, con gli indirizzi ripuliti da password e token. Non lascia mai il dispositivo da solo.

Se rimuovi un server, l'app cancella ciò che conservava per quel server. "Cancella tutti i dati", nelle impostazioni, cancella tutto. Una Libreria che esporti è un file che salvi dove vuoi: contiene nomi, anni e gli identificativi assegnati dal tuo server, mai un indirizzo o credenziali. Su Android i dati dell'app sono esclusi dai backup nel cloud. Su iPhone, iPad e Mac sono esclusi download e copertine, mentre cronologia, playlist e impostazioni fanno parte del backup che fai del dispositivo, su iCloud o su un computer.

## A che cosa si collega l'app

- **I server che aggiungi** (Plex, Jellyfin, cartelle di rete), con le credenziali che inserisci. Plex e Jellyfin sanno che cosa ascolti, come con le loro app. Ricevono anche la versione dell'app, il nome o il modello del dispositivo e un identificativo creato per questa installazione. Per loro valgono le rispettive informative sulla privacy. Quando aggiungi una cartella di rete o un server Jellyfin, l'app chiede alla rete locale quali ci sono, senza dire nulla di te. Se l'indirizzo di un server inizia con http://, ciò che gli arriva non è cifrato, credenziali comprese: fuori casa usa https://.
- **plex.tv**, quando accedi a un server Plex. Puoi scrivere un codice sulla pagina di Plex, e in quel caso l'app non vede mai la password, oppure dare all'app nome utente e password, che arrivano a Plex su una connessione cifrata. In entrambi i casi Plex risponde con il token richiesto dal tuo server.
- **Amici e stanze di ascolto**, disattivati finché non li attivi. I dispositivi si collegano direttamente tra loro e si trovano sulla rete locale: quando Amici è attivo, o una stanza che ospiti è aperta, gli altri dispositivi di quella rete possono vedere il tuo nome, che all'inizio è quello del dispositivo. La connessione tra loro è cifrata, tranne l'audio e le immagini di una stanza, che passano da un dispositivo all'altro in semplice HTTP. Gli amici ricevono il tuo nome, la tua immagine, che cosa ascolti e che cosa hai ascoltato, tranne in una sessione privata. Se blocchi qualcuno, il suo nome, il tipo di dispositivo e la data restano sul tuo dispositivo, e nessuno viene avvisato.
- **Discord**, disattivato finché non lo attivi. L'app comunica a Discord che cosa ascolti, tramite il software di Discord (Discord Social SDK): passa dall'app Discord sul dispositivo, oppure dal tuo account Discord se lo colleghi. In una stanza comunica anche quante persone ascoltano, o i loro nomi se lo scegli. Quando è attivo, il suo software può inviare a Discord anche statistiche sul proprio uso. Lo sviluppatore non le riceve. Le credenziali di un account collegato restano nel portachiavi del dispositivo e vengono rimosse quando scolleghi l'account. In questa app Discord è riservato a chi ha almeno 16 anni. Prima di attivarlo, l'app può chiederti mese e anno di nascita. Li controlla sul dispositivo e conserva solo se hai l'età giusta, o quando è risultato che non l'hai, mai la data.
- **La tua fascia d'età**, su iPhone, iPad e dispositivi Android, solo dove la legge obbliga ogni app a chiederla. All'apertura l'app chiede ad Apple o a Google Play la fascia condivisa dal tuo account, per esempio da 13 a 15 anni. Il dispositivo può chiederti prima il consenso. L'app la usa solo per tenere spento Discord a chi ha meno di 16 anni. Non la conserva e non la invia a nessuno.

L'app non contatta nient'altro.

## Permessi

- **Musica e audio** (Android): per leggere le cartelle che scegli sul dispositivo.
- **Notifiche**: le richieste di amici e stanze, e i comandi del player.
- **Rete locale** (sistemi Apple): per raggiungere i tuoi server e gli amici.

## Minori

L'app non ha contenuti propri e il suo autore non riceve nulla da nessuno, minori compresi. Chi ha meno di 16 anni non può attivare Discord.

## Per quanto tempo restano i dati, e i tuoi diritti

Ciò che è sul dispositivo resta finché non lo cancelli. L'autore non ne ha una copia, quindi non ha nulla da mostrarti, correggere o cancellare. Per ciò che conservano Plex, Discord o un server, rivolgiti a loro.

Se scrivi all'autore, il messaggio e l'indirizzo servono solo a risponderti. Puoi chiedere di vederli, correggerli o cancellarli, e puoi presentare un reclamo all'autorità per la protezione dei dati: in Italia, il Garante per la protezione dei dati personali.

## Contatti

Per la privacy scrivi a ales.drnz@gmail.com. Per tutto il resto apri una segnalazione su <https://github.com/ales-drnz/flumael/issues>, che è pubblica.
