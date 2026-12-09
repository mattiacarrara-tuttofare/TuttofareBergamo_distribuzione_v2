# Tuttofare Bergamo — preparazione della distribuzione Apple

## Stato e identità

Questa cartella contiene una preparazione del progetto originale. La verifica statica non sostituisce una compilazione Xcode. Al momento della preparazione non risultano build caricate per il prodotto originale e nessuna distribuzione automatica è stata collaudata.

| Configurazione | Bundle | Team | Versione / build | Uso |
| --- | --- | --- | --- | --- |
| Debug, Release | `com.tuttofarebergamosrl.gestione` | `M3UJ4M4WNH` | `0.19.0 (32)` | Configurazioni originali conservate |
| AppStore | `com.tuttofarebergamosrl.gestione` | `H92BC87XXV` | `1.0 (33)` | Candidato locale per archiviazione |

Lo scheme originale `Tuttofare` conserva le proprie azioni. Il nuovo scheme condiviso `Tuttofare-Distribuzione` usa `AppStore` per Archive e Profile; Run rimane Debug. La configurazione AppStore prevede iPhone/iPad e Mac universale `arm64 x86_64`.

L'App ID originale è stato registrato nel team aziendale. Il record App Store Connect `6843137416` è stato allineato al bundle originale e contiene iOS 1.0 e macOS 1.0. Questa correzione non dimostra che un'installazione firmata con il Personal Team possa essere sostituita mantenendo l'accesso al portachiavi: la transizione va collaudata con la coda offline sincronizzata e le copie di sicurezza disponibili.

## Verifica e archivi sul Mac

Aprire `scripts/Avvia-verifica-e-archivi.command`, oppure eseguire da Terminale:

```bash
./scripts/prepare-archives.sh
```

Lo script cerca Xcode completo, anche se rinominato o spostato, e seleziona il relativo `DEVELOPER_DIR` solo nel processo corrente. Non esegue `sudo` e non cambia `xcode-select`.

Esegue in ordine:

1. Verifica statica di identità, schema Archive, risorse, icone, lockfile, configurazione cloud pubblica e principali formati di credenziali private.
2. `swift test` su macOS con versioni dei pacchetti bloccate; controlla un report XCTest reale, incluso il gruppo Keychain `MacAuthStorageTests`. Esegue anche il regression harness dell'archivio offline sul codice effettivo `App/OfflineStore.swift` e verifica il report `OfflineVaultRegressionTests`.
3. Archive iOS e macOS con firma del team aziendale, output e DerivedData separati.
4. Verifica bundle, versione/build, Team Identifier, firma e architetture dei due archivi.

Le dipendenze pubbliche possono essere scaricate. I test Keychain usano servizi di prova con identificatori casuali, separati dalle credenziali dell'app. Ogni esecuzione crea una cartella nuova in `output-rilascio`; risultati precedenti non vengono cancellati. Le prove non installano l'app, non cancellano contenitori e non inviano build ad Apple. Un errore interrompe il processo e conserva i log.

Per impostazione predefinita il comando non chiede a Xcode di creare o aggiornare risorse di provisioning. Se Xcode segnala profili/certificati mancanti, configurare il team aziendale in Xcode. Solo quando quel passaggio è richiesto e autorizzato si può usare:

```bash
./scripts/prepare-archives.sh --allow-provisioning-updates
```

L'opzione consente a Xcode di aggiornare profili e certificati per la firma automatica; non abilita l'upload. La validazione/esportazione App Store resta un passaggio successivo. Non ripubblicare due contenuti differenti come build locale 33.

### Correzione del report XCTest dopo la prima prova sul Mac

La prima esecuzione reale sul Mac ha completato **87 test XCTest senza errori**. Il passaggio successivo si è interrotto perché `package-tests.xml` non era stato creato, nonostante l'uscita riuscita di `swift test`. Il successivo messaggio Swift Testing con zero test riguarda l'altro framework e non annulla i risultati XCTest.

Questo comportamento corrisponde al problema documentato da SwiftPM: nel runner XCTest seriale `--xunit-output` può non creare il file richiesto. Entrambi i comandi dei test usano quindi **`--parallel --num-workers 1`**: viene selezionato il runner che produce l'XML, con un solo worker per eseguire un test XCTest alla volta. L'opzione `--xunit-output` mantiene il percorso come argomento separato. Swift Testing rimane abilitato; il suo eventuale report distinto non sostituisce quello XCTest.

Restano obbligatori esito del comando riuscito, report XCTest presente, gruppi attesi e assenza di errori o test saltati. Non si accettano report vuoti né un semplice messaggio di successo come sostituto dell'XML. La correzione deve ancora essere confermata sul Mac; il primo tentativo non aveva raggiunto il regression harness OfflineVault né gli Archive.

Fonti primarie: [SwiftPM #9961, riproduzione del problema con XCTest e Swift Testing](https://github.com/swiftlang/swift-package-manager/issues/9961) e [SwiftPM #4752, runner parallelo con un solo worker](https://github.com/swiftlang/swift-package-manager/issues/4752).

## Xcode Cloud

La prima configurazione deve essere avviata in Xcode. Serve il progetto completo in un repository Git privato su un provider supportato: GitHub, GitLab o Bitbucket. Il pacchetto contiene un repository Git locale sul ramo `main`, senza remoti o credenziali. Il collegamento a un provider privato deve ancora essere effettuato; non è stato caricato codice su un provider Git esterno.

Selezionare il prodotto originale, il team `H92BC87XXV` e lo scheme `Tuttofare-Distribuzione`. Preparare due azioni Archive, una iOS e una macOS. Usare un ambiente Xcode/macOS compatibile con le dipendenze bloccate.

`ci_scripts/ci_post_clone.sh` esegue il preflight e i veri test Swift prima dell'azione Xcode. Il `TestAction` del progetto non contiene test Xcode: non aggiungerlo al workflow pensando che verifichi il pacchetto. Il comando `swift test` esegue entrambi i target di test, compresi quelli del portachiavi Mac; subito dopo esegue i test dell'archivio offline in un pacchetto temporaneo isolato. Se i test, i report o i controlli falliscono, il job si interrompe; non sono previsti salti dei test o sostituzioni con un esito statico.

### Numerazione

Xcode Cloud gestisce il proprio contatore e applica il suo numero alle build distribuite. Gli script non riscrivono il progetto e non aggiungono offset.

La build **33** è riservata al candidato locale. In App Store Connect → Xcode Cloud → Settings → Build Number impostare **Next Build Number almeno 34**, o un numero superiore a qualsiasi build nel frattempo caricata. Il preflight verifica `CI_BUILD_NUMBER >= 34` e identità, team e scheme.

Il primo workflow di avvio potrebbe partire dal valore Apple predefinito 1 e fermarsi appositamente a questo controllo. Non è un primo build riuscito: impostare Next Build Number e avviare un nuovo build. Dopo l'attivazione, il contatore Xcode Cloud è l'unica fonte dei numeri delle build automatiche. Un upload manuale futuro richiede di riallineare prima il contatore; il controllo locale non può conoscere upload esterni ad App Store Connect.

Le azioni di distribuzione TestFlight e l'invio alla review non sono state attivate dagli script. Unlisted/App Store è la destinazione stabile; TestFlight resta una fase di verifica. Anche con compilazione e upload automatici, Apple deve approvare le versioni destinate allo Store. La pubblicazione dopo approvazione può essere automatica; il primo rilascio unlisted va coordinato con l'approvazione della relativa richiesta.

Questa preparazione riguarda la versione 1.0. Per una versione Store successiva aggiornare il numero di versione della configurazione AppStore e le corrispondenti aspettative del preflight; il contatore build Xcode Cloud continua a crescere.

## Notifiche e dati

`PUSH_ENABLED` resta disattivato. Non è sufficiente aggiungere un entitlement per dichiarare operative le notifiche: vanno qualificati il mittente del backend originale, il topic Apple, la registrazione e l'uscita su entrambi i sistemi, quindi provata la consegna con l'app chiusa. Nessuna chiave APNs o credenziale di firma è inclusa.

La configurazione del backend originale rimane in `App/Cloud.json` con la sola chiave client pubblica. Il preflight rifiuta chiavi Supabase privilegiate o un cambio di host. Questi controlli rilevano i principali formati di segreti, non costituiscono una scansione esaustiva di ogni possibile credenziale.

## Verifiche ancora necessarie

- Esecuzione reale dei test e di entrambi gli Archive su Mac/Xcode Cloud.
- Firma/provisioning e validazione degli archivi da parte di Apple.
- Prova della transizione dalla firma personale a quella aziendale con conservazione dei dati e degli invii offline.
- Accessi separati di Mattia, Fabiana e Alessandro e notifiche remote qualificate.
- Metadati, informativa privacy, dichiarazioni di raccolta dati e crittografia, screenshot e accesso per App Review.
- Prima installazione stabile sui dispositivi e verifica delle impostazioni aggiornamenti automatici.

## Riferimenti ufficiali

- [Requisiti Xcode Cloud e provider Git](https://developer.apple.com/documentation/xcode/setting-up-your-project-to-use-xcode-cloud)
- [Configurazione del primo workflow](https://developer.apple.com/documentation/xcode/configuring-your-first-xcode-cloud-workflow)
- [Script personalizzati](https://developer.apple.com/documentation/xcode/writing-custom-build-scripts)
- [Variabili di ambiente, incluso CI_BUILD_NUMBER](https://developer.apple.com/documentation/xcode/environment-variable-reference)
- [Impostazione del prossimo numero build](https://developer.apple.com/documentation/xcode/setting-the-next-build-number-for-xcode-cloud-builds)
- [Comando swift test e dipendenze bloccate](https://docs.swift.org/main/documentation/packagemanagerdocs/swifttest/)
- [Opzioni di rilascio dopo la revisione](https://developer.apple.com/help/app-store-connect/manage-your-apps-availability/select-an-app-store-version-release-option)
- [Distribuzione unlisted](https://developer.apple.com/support/unlisted-app-distribution/)
