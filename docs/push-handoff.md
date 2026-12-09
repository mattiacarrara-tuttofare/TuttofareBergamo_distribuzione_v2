# Notifiche remote — stato e passaggi per l’app originale

Verifica: 9 dicembre 2026. Bundle originale: `com.tuttofarebergamosrl.gestione`.

## Stato della copia di rilascio

Le notifiche locali sono implementate. Il flag `PUSH_ENABLED` resta disattivato: questa preparazione non attiva APNs e non modifica il backend.

Gli avvisi locali riguardano dati già sincronizzati. Le nuove assegnazioni vengono caricate quando l’app aggiorna il proprio archivio. Il comando **Prova un avviso tra 10 secondi** prova un avviso locale, non una consegna APNs.

Gli aggiornamenti automatici delle versioni tramite il canale Apple e le push remote sono funzioni distinte. La configurazione della distribuzione può procedere mantenendo gli avvisi locali.

## Configurazione da completare prima dell’attivazione

- Verificare Push Notifications per l’App ID originale nel team aziendale e nei profili effettivamente usati per firmare le build iOS e macOS.
- Aggiungere l’entitlement iOS `aps-environment` e quello macOS `com.apple.developer.aps-environment` nelle sole configurazioni previste. Controllare i valori nell’app firmata e non dedurli soltanto dal nome Debug/Release.
- Usare un’autorizzazione APNs per il topic originale. La chiave già preparata per il topic del prototipo `it.tuttofarebergamo.lavori` non dimostra l’autorizzazione per `com.tuttofarebergamosrl.gestione`.
- Collegare il provider agli eventi, ai destinatari e ai token del backend originale. Il client chiama Supabase con `tf_register_device(p_token, p_environment, p_enabled)`; il codice server di questa RPC e il sender non sono inclusi nello ZIP sorgente ricevuto.
- Conservare credenziali APNs solo nel servizio server destinato all’invio. Non inserirle nel progetto Xcode, nell’app, nel repository o nei documenti di consegna.

## Correzioni client necessarie prima di accendere il flag

### Registrazione in entrambe le piattaforme

Nel codice ricevuto, il ramo Mac di `WorkspaceStore.acceptSnapshot` ritorna dopo l’aggiornamento degli avvisi locali senza chiamare `registerRemote()`. Il ramo iOS invece la chiama. Portare il rinnovo della registrazione in un percorso autenticato comune, dopo che la sessione e l’utente sono disponibili.

Implementare e rendere osservabile anche il fallimento della registrazione: il delegate iOS ora lo ignora, mentre il delegate Mac non lo gestisce. Evitare di considerare un token salvato in UserDefaults come prova che sia ancora quello corrente; richiedere quello attuale al sistema.

### Fallback locale e conferma del servizio

`WorkspaceStore.registerRemoteDevice` imposta `remoteEnabled=true` dopo il solo successo della RPC. `NotificationService.update` cancella quindi gli avvisi locali `tf-*`. Il successo della scrittura del token nel database non conferma che il provider sia operativo.

Prima dell’attivazione serve una condizione esplicita, verificata dal backend, per passare alla gestione remota. Conservare il fallback locale finché tale condizione manca e definire una strategia per evitare duplicazioni. Su errore o cambio account non lasciare uno stato remoto attivo riferito a un utente precedente.

### Logout e cambio account

Nel codice ricevuto `signOut()` chiama `disableRemoteDevice()` solo nel ramo che non usa l’archivio online-only: sul Mac questa disattivazione viene saltata. Revocare il token anche su macOS prima di completare il logout; provare revoca dell’accesso e cambio utente con il servizio server reale.

### Ambiente APNs

`pushEnvironment` distingue sandbox/production tramite `#if DEBUG`. Verificare che l’ambiente inviato alla RPC corrisponda al provisioning della build firmata. Una configurazione Release installata con un profilo di sviluppo non equivale automaticamente a production. TestFlight e App Store devono essere provati con il loro ambiente effettivo.

## Collaudo richiesto per dichiarare operative le push

1. Registrare un iPhone e un Mac con gli account autorizzati, controllando risposta server e token corrente senza esporre token nei log condivisi.
2. Inviare una push remota reale dal provider verso ogni piattaforma e verificare la ricezione con app chiusa, poi l’apertura del dettaglio corretto.
3. Creare un nuovo incarico attraverso il flusso autorizzato del gestionale e verificare destinatario, contenuto generico sullo schermo bloccato e assenza di doppioni.
4. Provare rete assente, errore del provider, permesso notifiche negato e ripristino della connessione senza perdere gli avvisi locali previsti.
5. Provare logout, revoca e cambio account: nessun avviso riservato deve continuare ad arrivare all’account precedente.

Registrare gli esiti prima di modificare nell’app la dicitura che indica le notifiche remote come non abilitate.

## Fonti Apple

- [Registering your app with APNs](https://developer.apple.com/documentation/usernotifications/registering-your-app-with-apns): capability, registrazione a ogni avvio e gestione dei fallimenti.
- [APS Environment — iOS](https://developer.apple.com/documentation/bundleresources/entitlements/aps-environment): ambiente legato al provisioning.
- [APS Environment — macOS](https://developer.apple.com/documentation/bundleresources/entitlements/com.apple.developer.aps-environment): entitlement specifico macOS.
- [Token-based connection to APNs](https://developer.apple.com/documentation/usernotifications/establishing-a-token-based-connection-to-apns): team, topic e chiavi.
