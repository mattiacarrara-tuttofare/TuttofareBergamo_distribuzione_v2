# Continuità dei dati nel rilascio Apple

## Stato e scelta del backend

Questa copia di rilascio deriva dal codice originale ricevuto il 9 dicembre 2026. L’app continua a usare il progetto Supabase `xrdarqwbhayjfjbshcal` e i relativi account, RPC e allegati. La distribuzione con App Store e Mac App Store non richiede una migrazione preventiva a Cloudflare. Non cambiare `App/Cloud.json` per collegare l’archivio nuovo e ancora incompleto.

Il progetto conserva l’identificativo `com.tuttofarebergamosrl.gestione`. L’installazione originale è configurata con il Personal Team `M3UJ4M4WNH`; la distribuzione aziendale usa il Team `H92BC87XXV`. L’identificativo completo dell’app e il prefisso effettivo devono essere verificati negli entitlement della build firmata e del profilo. La sola uguaglianza del bundle ID non dimostra continuità del Portachiavi o la possibilità di installare un aggiornamento sopra la vecchia app.

## Cosa contengono le copie

I dati già sincronizzati e gli allegati risiedono nel backend originale. La copia cifrata del cloud e l’esportazione `.tuttofarebackup` riguardano il contenuto presente sul server.

Su iPhone, `OfflineVault` conserva separatamente snapshot e invii ancora da completare. Un invio può contenere appunti oppure i byte di foto e documenti non ancora caricati. I file `TuttofareProtected/<utente>.sealed` sono cifrati con AES-GCM e associati all’identità dell’utente. La chiave a 256 bit è nel Portachiavi, non sincronizzabile e accessibile solo sul dispositivo sbloccato (`WhenUnlockedThisDeviceOnly`). La cartella è esclusa dai normali backup del sistema.

Il contenitore `.xcappdata` salvato da Xcode è utile, ma non dimostra di avere una chiave portabile per decifrare questi file dopo un cambio del prefisso dell’app. Un backup del cloud non include contenuti che il telefono non ha ancora inviato.

Su Mac il codice attuale usa i dati online e mantiene la sessione nel Portachiavi. Eventuali vecchie copie offline vengono lasciate intatte; non vengono importate, cancellate o considerate automaticamente sincronizzate.

## Protezioni introdotte nel codice

Le modifiche sono limitate alla copia di rilascio. Il progetto originale ricevuto e la sua installazione sul telefono non sono stati modificati da queste operazioni.

- `load` legge esclusivamente la chiave esistente. Non crea una chiave quando deve aprire un archivio cifrato.
- Una nuova chiave può essere creata solo per un archivio iniziale, dopo avere verificato che nella cartella non esista alcun file `.sealed`, anche di un altro utente.
- `save` verifica la chiave, il tag AES-GCM, il formato del contenuto e l’identità dell’utente prima di sostituire un file esistente. Le scritture continuano a essere atomiche.
- Un errore di accesso al file non viene interpretato come assenza del file. Anche file non regolari e collegamenti simbolici vengono rifiutati.
- `validateRemoval` legge la coda effettiva dall’archivio prima della pulizia legata all’uscita dall’account. Una coda vuota nell’interfaccia, dopo un errore di ripristino, non basta. `remove` ripete questa verifica e rifiuta la cancellazione se l’archivio non è leggibile oppure contiene invii.
- `WorkspaceStore.acceptSnapshot` prepara e salva la copia protetta prima di pubblicare il nuovo workspace o un conteggio degli invii. Un errore della copia locale non deve essere presentato come sincronizzazione completata.

Non sono previsti reset, sostituzione delle chiavi, eliminazione o spostamento automatico di archivi non leggibili. In questi casi l’operazione si interrompe con un messaggio di recupero.

## Sequenza per il telefono già in uso

La schermata fornita dal titolare il **9 dicembre 2026 alle 16:35, ora di Roma**, mostra **Invii da completare · 0 / Tutto sincronizzato**, con conservazione offline disattivata. È una verifica di quel momento: il controllo va ripetuto immediatamente prima del passaggio effettivo, perché nel frattempo possono essere preparati altri invii. La schermata e i dati personali non sono inclusi in questo pacchetto.

Questa è una procedura da completare quando la nuova build firmata è disponibile e verificata. Non disconnettere adesso un dispositivo necessario al lavoro per anticipare un’installazione ancora non pronta.

1. Nell’app originale funzionante aprire **Altro → Connessione e invii** con Internet disponibile. Verificare che siano indicati **Invii da completare · 0** e **Tutto sincronizzato**. Se ci sono elementi, usare **Sincronizza adesso** e risolvere eventuali errori. Rimuovere elementi dalla coda non equivale a sincronizzarli.
2. Controllare che gli ultimi lavori e allegati caricati siano visibili dal cloud con l’account corretto. Creare e verificare una copia aggiornata del cloud dopo la sincronizzazione. Conservare anche il contenitore locale già scaricato.
3. Prima della transizione del prefisso, l’uscita volontaria dall’account nell’app originale può pulire la copia locale del solo utente, quando la coda è vuota e la chiave originale è ancora accessibile. L’uscita interrompe anche il turno e gli avvisi del dispositivo e rimuove la sessione locale; non cancella le pratiche dal server. Questo passaggio deve avvenire con l’app originale e soltanto quando è possibile procedere con il nuovo accesso.
4. Verificare l’esito effettivo dell’uscita. Un errore di rete o Portachiavi può interrompere parte della procedura: non dedurre dall’inizio del logout che la pulizia locale sia conclusa. Nel codice di rilascio `validateRemoval` deve essere chiamato prima di revocare la sessione o modificare altre impostazioni dell’account.
5. Installare la build attraverso il canale Apple previsto e accedere con la stessa email personale, aprendo il link sullo stesso dispositivo. Verificare le pratiche, un allegato recente e la coda invii prima di dichiarare completato il passaggio.

La pulizia della copia locale a coda vuota riduce il rischio di archivi rimasti senza chiave; **non risolve da sola un eventuale rifiuto dell’aggiornamento per prefisso differente**. Tale compatibilità va verificata sulla build firmata. Se la nuova installazione incontra un archivio non leggibile, interrompere il passaggio e mantenere il file originale. Non usare disinstallazione, cancellazione del contenitore o sostituzione del file come tentativi di riparazione senza prima avere verificato il recupero dei dati.

## Collaudi da eseguire su Mac e iPhone

Questi scenari descrivono verifiche native ancora da eseguire. Nell’ambiente di preparazione non sono disponibili Swift, Xcode, CryptoKit e Portachiavi Apple: non è stata eseguita una build né una prova di installazione.

Il pacchetto contiene `Tests/OfflineVaultRegressionTests.swift` e `scripts/test_offline_vault.sh`. Il comando `bash scripts/test_offline_vault.sh /percorso/risultati-nuovi` compila il file reale `App/OfflineStore.swift` in un pacchetto temporaneo, usa il `TuttofareCore` del progetto e produce `offline-vault-tests.xml`. Non sostituisce l’implementazione con una simulazione. Ogni test usa una directory temporanea e un servizio Portachiavi distinto, con prefisso `com.tuttofarebergamosrl.tests.offline.`. La configurazione predefinita dell’app rimane invariata; il percorso e il servizio iniettati servono a isolare i collaudi.

Sono predisposti **otto test nativi di regressione**, ancora da eseguire su Mac. Il runner risolve soltanto il pacchetto temporaneo e controlla che identità, URL, revisione e versione delle dipendenze coincidano con il lockfile originale, sia prima sia dopo i test. Il lockfile del progetto deve rimanere invariato. Sono stati controllati la sintassi Bash e il rifiuto dell’esecuzione su Linux senza creare un rapporto di successo.

Per i casi che richiedono chiavi mancanti o file corrotti usare esclusivamente un ambiente di prova con dati inventati e un namespace del Portachiavi dedicato. Non rimuovere o cambiare la chiave dell’installazione aziendale per riprodurre gli errori.

| Scenario | Risultato da verificare |
| --- | --- |
| Installazione nuova, nessun archivio e nessuna chiave | Primo salvataggio e successiva lettura riusciti; chiave conservata nel Portachiavi. |
| Aggiornamento con stessa identità e archivio leggibile | Snapshot aggiornato; invii pendenti e relativi allegati invariati fino alla conferma del server. |
| File `.sealed` presente, chiave assente | Lettura, salvataggio e rimozione rifiutati; nessuna chiave nuova; hash del file invariato. |
| Archivio di un altro utente presente, chiave assente | Nessuna chiave nuova e nessun nuovo archivio creato sopra la situazione da recuperare. |
| Chiave diversa oppure archivio modificato/troncato | Verifica fallita; nessuna sovrascrittura o cancellazione; hash del file invariato. |
| Portachiavi bloccato o accesso al file negato | Errore leggibile; nessuna interpretazione come archivio vuoto e nessuna sostituzione della chiave. |
| Interfaccia con coda vuota dopo un errore, file con invii presenti | `validateRemoval` impedisce il logout prima della revoca della sessione; file conservato. |
| Uscita volontaria con archivio verificato e coda vuota | Sessione locale terminata e archivio del solo utente rimosso; dati cloud invariati. |
| Primo accesso al Mac con firma aziendale | Sessione salvata nel Portachiavi e recuperata riaprendo l’app; stesse pratiche e permessi dell’account. |
| Installazione successiva attraverso lo stesso canale Apple aziendale | Aggiornamento riuscito, accesso e dati conservati; verifica delle impostazioni di aggiornamento automatico del dispositivo. |

## Riferimenti Apple

- [Potential Loss of Keychain Access — QA1726](https://developer.apple.com/library/archive/qa/qa1726/_index.html).
- [Installation Failure Troubleshooting — TN2319](https://developer.apple.com/library/archive/technotes/tn2319/_index.html), sezione relativa all’identificativo dell’aggiornamento che non corrisponde a quello installato.
- [Managing Multiple App ID Prefixes — TN2311](https://developer.apple.com/library/archive/technotes/tn2311/_index.html).

I riferimenti documentano il rapporto fra prefisso di firma e Portachiavi; la compatibilità concreta va verificata sugli entitlement e sulla versione Apple utilizzata per il rilascio.
