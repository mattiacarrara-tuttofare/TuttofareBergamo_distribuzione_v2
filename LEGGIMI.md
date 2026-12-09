# Tuttofare Bergamo — progetto per la distribuzione iPhone e Mac

Preparazione del 9 dicembre 2026, basata sull’archivio originale fornito da Mattia.

**Pacchetto 2:** corretto il comando che produce i resoconti XCTest. Il primo avvio sul Mac ha mostrato 87 test superati e zero fallimenti, poi si è fermato perché il resoconto XML non era stato generato. La nuova esecuzione deve ancora verificare il resoconto, completare i test della copia locale e creare gli archivi firmati.

## Stato attuale

L’app originale sull’iPhone si apre. La schermata inviata da Mattia il 9 dicembre alle 16:35 mostra **Invii da completare · 0** e **Tutto sincronizzato**, con conservazione offline disattivata. Il dato vale al momento della schermata: va ricontrollato subito prima del passaggio alla nuova firma, se nel frattempo si continua a lavorare.

Questo pacchetto contiene **il progetto e il codice**, da aprire sul Mac con Xcode. Non è un’app già compilata e non va installato come ZIP sull’iPhone.

## Cosa è stato preparato

- Registrato nell’account Apple aziendale l’identificativo dell’app originale, `com.tuttofarebergamosrl.gestione`.
- Collegato a quell’identificativo il prodotto App Store Connect Tuttofare Bergamo, con schede iOS 1.0 e macOS 1.0.
- Salvati sottotitolo, categoria Business e descrizioni delle due piattaforme. Nessuna versione è stata inviata alla revisione o pubblicata.
- Conservate le configurazioni Xcode originali; aggiunti la configurazione `AppStore` e lo scheme `Tuttofare-Distribuzione` per preparare i due archivi con il team aziendale.
- Mantenuto lo stesso backend Supabase dell’app e delle copie di sicurezza verificate. Nessun dato aziendale è stato migrato, importato o cancellato.
- Aggiunti controlli affinché una copia locale non leggibile non venga sovrascritta o interpretata come una coda vuota; preparate prove native per queste condizioni.
- Aggiornati i testi che indicavano erroneamente un archivio di prova, mantenendo distinta la dimostrazione con dati fittizi.
- Aggiornato il manifest per foto e messaggi interni e aggiunta una schermata sui dati dell’app.
- Preparati controlli, test e script di archiviazione per il Mac e per Xcode Cloud.

## Primo passaggio sul Mac

Aprire `Tuttofare.xcodeproj` dalla cartella estratta. Lo scheme per l’archiviazione è **Tuttofare-Distribuzione**. Il comando Run conserva la configurazione Debug originale; Archive usa quella aziendale.

Per eseguire il controllo automatico e preparare gli archivi, aprire **AVVIA-VERIFICA.command**, nella cartella principale. Il comando esegue i test e prova a creare due archivi firmati, senza installare l’app sull’iPhone e senza pubblicarla. I risultati vengono conservati in una nuova cartella `output-rilascio`.

Se il comando si ferma, conservare la cartella e condividere soltanto il log del passaggio non riuscito. Non sostituire i dati dell’app per risolvere un errore di firma o compilazione.

## Cosa manca per gli aggiornamenti automatici

1. Completare il collaudo nativo e la compilazione firmata su Mac o Xcode Cloud. Il primo avvio sul Mac ha superato 87 XCTest del pacchetto, ma si è interrotto sul resoconto mancante prima dei test della copia locale e degli archivi. La versione 2 corregge il comando; il collaudo completo resta da eseguire.
2. Collegare il progetto a un repository privato su un provider supportato e avviare il primo workflow Xcode Cloud dal Mac. Gli script sono pronti, ma il collegamento e il workflow non sono ancora attivi.
3. Completare informativa privacy pubblica specifica dell’app, screenshot, dichiarazioni e accesso per la revisione Apple.
4. Collaudare accesso e continuità dei dati con la firma aziendale e gli account del team, poi ottenere l’approvazione per la distribuzione stabile.
5. Installare una prima volta la versione approvata sui dispositivi e verificare che gli aggiornamenti automatici dello Store siano abilitati.

La distribuzione stabile prevista è App Store / Mac App Store, con valutazione del canale non elencato per l’uso aziendale. TestFlight può servire per il collaudo; non è il risultato finale richiesto.

## Notifiche

I promemoria locali restano disponibili. Le notifiche remote dal cloud **non sono ancora abilitate** nella versione originale: il servizio va collegato al backend effettivamente usato e collaudato. Gli aggiornamenti automatici dell’app e le notifiche dei nuovi incarichi sono funzioni distinte.

## Documentazione tecnica

- `docs/release-technical.md`: compilazione, firma e workflow automatico.
- `docs/data-transition.md`: protezione della coda e passaggio di firma.
- `docs/privacy-draft.md`: dati effettivi e informativa ancora da completare.
- `docs/push-handoff.md`: attività necessarie per le notifiche remote.

Fonti Apple: [primo workflow Xcode Cloud](https://developer.apple.com/documentation/xcode/configuring-your-first-xcode-cloud-workflow), [requisiti e repository supportati](https://developer.apple.com/documentation/xcode/setting-up-your-project-to-use-xcode-cloud), [continuità del Portachiavi](https://developer.apple.com/library/archive/qa/qa1726/_index.html).
