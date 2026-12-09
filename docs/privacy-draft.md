# Informazioni privacy dell’app Tuttofare — bozza tecnica

Verifica del codice: 9 dicembre 2026. App originale: `com.tuttofarebergamosrl.gestione`.

## Stato e uso di questo documento

Questo documento raccoglie i comportamenti verificabili nel codice per preparare l’informativa dedicata all’app. Non è una policy pubblicata e non completa da solo i requisiti di App Store Connect. Non contiene decisioni inventate su basi giuridiche, conservazione, localizzazione dei server o trasferimenti internazionali.

La schermata **Dati e riservatezza** fornisce già una spiegazione delle funzioni, è disponibile da Altro su iPhone e Mac e dalla schermata di accesso anche prima del login. La schermata mostra un collegamento all’informativa pubblicata solo se `TuttofarePrivacyPolicyURL` nell’Info.plist contiene un URL HTTPS valido. Questa chiave non è stata valorizzata con un indirizzo provvisorio.

Il sito aziendale collega una policy Iubenda per il sito pubblico. La verifica del contenuto non conferma che quella policy copra il gestionale nativo e Supabase: non è stata adottata come informativa dell’app.

## Contatto verificato

- Azienda: Tuttofare Bergamo SRL.
- Assistenza e richieste sui dati: `info@tuttofarebergamosrl.com`.
- Il pulsante presente nell’app apre il programma email; non invia automaticamente messaggi.

## Flussi verificati nel codice

| Dati o funzione | Uso osservato | Riferimenti |
|---|---|---|
| Email e identificativo dell’account | Link personale di accesso, sessione autenticata, autorizzazioni e attribuzione delle operazioni | `Sources/TuttofareCloud/CloudPilot.swift`, `App/CloudSignInView.swift` |
| Nomi e recapiti dei clienti | Anagrafiche, pratiche e organizzazione degli interventi | `Sources/TuttofareCore/Models.swift`, funzioni `book` e `saveCustomer` in `CloudPilot.swift` |
| Foto e PDF | Allegati scelti o acquisiti dalla persona e caricati dopo conferma | `App/FileViews.swift`, `CloudPilot.uploadFile` |
| Messaggi fra utenti | Messaggi associati al lavoro e trasmessi alla RPC `tf_message` | `CloudPilot.reply` e modelli dei messaggi |
| Note e altri contenuti di lavoro | Compiti, calendari, promemoria, rapporti, materiali, extra e firme grafiche | Modelli e operazioni del gestionale |
| Posizione su iPhone/iPad | Condivisione durante il turno, previa autorizzazione; possibilità di interruzione nell’app | `App/WorkLocationService.swift`, `App/WorkdayAutomation.swift` |
| Posizione sul Mac | Il client Mac non raccoglie la posizione del Mac | Ramo macOS di `WorkLocationService.swift` |
| Notifiche locali | Avvisi facoltativi programmati dai dati già sincronizzati; testo generico e apertura del dettaglio nell’app | `App/NotificationService.swift` |
| Accesso salvato | Sessione persistente nel Portachiavi; uscita dall’account disponibile nell’app | `CloudPilot.swift`, `MacAuthStorage.swift` |
| Copia offline iOS | Archivio locale cifrato facoltativo e coda di invii; al riavvio offline, il ripristino richiede una copia sincronizzata da meno di 24 ore | `App/OfflineStore.swift`, `WorkspaceStore.restorePreviousSession` |
| Dati sul Mac | Flusso online; sessione nel Portachiavi. Gli export scelti dalla persona restano nella destinazione selezionata | `WorkspaceStore.usesOnlineOnlyStorage`, viste di esportazione |
| Copie di sicurezza | È presente una funzione di verifica/esportazione del backup; esiste una copia cifrata privata separata verificata nel lavoro di ripristino | `App/BackupView.swift`, `CloudPilot.backupStatus` e `backup` |

Il client originale si collega al progetto Supabase configurato in `App/Cloud.json`. Non è stato sostituito con il nuovo backend Cloudflare e non è stata eseguita una migrazione di dati. Non includere chiavi, token o copie dei dati aziendali nell’informativa pubblica.

## Manifest dell’app

`App/PrivacyInfo.xcprivacy` ora include esplicitamente **foto/video** e **messaggi**, oltre alle categorie già presenti: nome, email, telefono, indirizzo fisico, identificativo utente, altri contenuti e posizione precisa. Le nuove voci sono collegate all’utente, usate per le funzionalità dell’app e non per il tracking, coerentemente con le altre voci esistenti.

Il manifest dichiara l’uso di UserDefaults con motivo `CA92.1`. La dichiarazione finale di App Store Connect deve riflettere anche i servizi realmente attivi e gli SDK inclusi nella build firmata, controllando il report privacy generato da Xcode.

## Da completare prima dell’invio stabile ad Apple

1. Verificare e approvare l’informativa dedicata all’app: soggetti responsabili, finalità e basi giuridiche effettive, destinatari e fornitori, tempi di conservazione, procedure per richieste e rimozione dei dati, servizi e paesi realmente coinvolti.
2. Pubblicare l’informativa su un URL HTTPS accessibile senza login. Aggiungere lo stesso indirizzo a `TuttofarePrivacyPolicyURL` e al campo Privacy Policy URL di App Store Connect. Verificare che il link si apra da un dispositivo non autenticato.
3. Completare le risposte App Privacy usando i flussi effettivi della versione inviata. Non confondere gli esempi locali della dimostrazione con l’archivio aziendale autenticato.
4. Verificare il ciclo di vita degli account. Il client richiede un link con `shouldCreateUser: true`; non basta il testo dell’interfaccia per concludere che nessun account nuovo possa essere creato. Confermare il comportamento del server e l’eventuale procedura applicabile alle richieste di cancellazione.
5. Se vengono abilitate le push remote, aggiornare questa descrizione con la registrazione del dispositivo, il servizio di invio effettivo e la revoca al logout. Nella configurazione attuale `PUSH_ENABLED` resta disattivato.

## Fonti Apple

- [App privacy details](https://developer.apple.com/app-store/app-privacy-details/): foto, messaggi non-SMS, dati collegati all’utente e URL pubblico.
- [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/): sezione 5.1.1, policy accessibile nell’app e nei metadati; ciclo di vita dell’account quando applicabile.
- [Privacy manifest files](https://developer.apple.com/documentation/bundleresources/privacy-manifest-files): dichiarazioni da includere nella build.
