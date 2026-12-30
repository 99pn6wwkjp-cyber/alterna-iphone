# Alterna per iPhone

Alterna è la sveglia a settimane alterne: ogni sveglia suona solo nelle settimane del suo turno, il primo (giallo) o il secondo (verde). Le settimane vanno da lunedì a domenica.

Questa cartella contiene l'app nativa per iPhone. A differenza della versione web, può suonare anche con l'app chiusa e con il telefono bloccato.

## Come funziona la suoneria

- **iPhone con iOS 26 o successivo:** Alterna usa le sveglie di sistema (AlarmKit). Suonano anche con l'app chiusa, a telefono bloccato, con la suoneria in silenzioso e con una Full Immersion attiva. Sulla schermata della sveglia ci sono **Ferma** e **Posponi** (9 minuti, come nella versione web).
- **iPhone con iOS da 16 a 18:** Alterna usa le notifiche. **Non suonano se il telefono è in silenzioso** o con una Full Immersion attiva: tieni la suoneria accesa e il volume alto. iOS tiene in attesa al massimo 64 notifiche, quindi Alterna ne programma una serie e la rinnova ogni volta che apri l'app o cambi una sveglia. Nella schermata principale, sotto "Suoneria", vedi fino a quale data sono programmate: riapri l'app prima di quella data. Ogni sveglia viene ripetuta 3 volte a distanza di 25 secondi. Tenendo premuta la notifica trovi **Posponi** e **Ferma**.

Al primo avvio iPhone chiede il permesso per le sveglie (o per le notifiche). Se lo neghi, l'app mostra un avviso rosso con il pulsante per aprire le Impostazioni.

Il pulsante **Prova sveglia (tra 1 minuto)** fissa una prova: chiudi l'app, blocca il telefono e controlla che suoni.

## Installazione consigliata: Sideloadly (senza Xcode)

Serve un Mac con macOS 10.12 o successivo, un cavo e un Apple Account (va bene quello gratuito).

1. Scarica **Sideloadly** dal suo sito ufficiale e installalo sul Mac.
2. Scarica il file **Alterna.ipa**: nella pagina del progetto apri l'ultima esecuzione di "Compila Alterna" e, in fondo, scarica "Alterna-ipa". Estrai lo zip se il browser non lo fa già: dentro c'è Alterna.ipa.
3. Collega l'iPhone al Mac con il cavo. Se l'iPhone chiede "Autorizzare questo computer?", tocca **Autorizza** e inserisci il codice.
4. Apri Sideloadly e trascina Alterna.ipa nella finestra.
5. Scrivi l'email del tuo Apple Account nel campo Apple ID e premi **Start**. Sideloadly chiede la password dell'Apple Account: scrivila solo dentro Sideloadly. Se hai la verifica in due passaggi, inserisci il codice che ricevi.
6. Sul telefono apri **Impostazioni → Generali → VPN e gestione dispositivi**, tocca il tuo Apple Account sotto "App per sviluppatori" e scegli **Autorizza**.
7. Se iPhone lo chiede, attiva **Impostazioni → Privacy e sicurezza → Modalità sviluppatore** e riavvia.
8. Apri Alterna e consenti le sveglie quando te lo chiede. Poi usa **Prova sveglia**.

### Scadenza dopo 7 giorni (Apple Account gratuito)

Con un Apple Account gratuito l'app installata vale **7 giorni**. Dopo, iPhone non la apre più finché non la reinstalli: ricollega l'iPhone, riapri Sideloadly e premi di nuovo Start con lo stesso Apple Account. Le impostazioni di Alterna di solito restano salvate se reinstalli sopra la vecchia app senza cancellarla.

Sideloadly ha una funzione di rinnovo automatico ("auto-refresh") che può rifirmare l'app prima della scadenza, se il Mac e l'iPhone sono sulla stessa rete Wi-Fi.

Non è verificato se le sveglie già programmate continuano a suonare dopo la scadenza, quando l'app non si apre più. Per sicurezza reinstalla prima dei 7 giorni. Con l'abbonamento Apple Developer a pagamento (99 dollari l'anno) l'app vale 1 anno.

## Alternativa: Xcode

Serve un Mac che possa installare **Xcode 26 o successivo** (richiede macOS Sequoia 15.6 o successivo). Con Xcode più vecchi, per esempio Xcode 15, l'app si compila lo stesso ma senza le sveglie di sistema: usa le notifiche, che non suonano in silenzioso.

1. Installa Xcode dal Mac App Store e aprilo una volta.
2. Apri il file **Alterna.xcodeproj** nella cartella Alterna.
3. In Xcode apri **Settings → Accounts** e aggiungi il tuo Apple Account.
4. Nella barra a sinistra seleziona il progetto **Alterna**, poi il target **Alterna**, poi **Signing & Capabilities**. In **Team** scegli il tuo nome (Personal Team).
5. Nello stesso pannello cambia **Bundle Identifier** da `com.example.alterna` a un nome tuo, per esempio `com.tuonome.alterna`.
6. Collega l'iPhone con il cavo, tocca **Autorizza** sul telefono e scegli l'iPhone nel menu dei dispositivi in alto.
7. Attiva **Modalità sviluppatore** in **Impostazioni → Privacy e sicurezza** e riavvia l'iPhone.
8. Premi il tasto ▶ (Run).
9. Se iPhone blocca l'app, autorizzala in **Impostazioni → Generali → VPN e gestione dispositivi**.

Anche da Xcode, con un Apple Account gratuito l'app scade dopo 7 giorni: ricollega l'iPhone e premi di nuovo ▶.

## Impostazioni iniziali

- All'inizio c'è una sveglia alle **05:00**, nome "Sveglia", **Primo turno**, da lunedì a venerdì, attiva.
- La settimana che inizia **lunedì 4 gennaio 2027** è il primo turno (giallo). Se i tuoi turni sono invertiti, tocca **Inverti i turni** nel Calendario.
- I dati restano solo sul telefono. L'app non usa internet.
- Le impostazioni della versione web non passano automaticamente nell'app: reinserisci le sveglie.
