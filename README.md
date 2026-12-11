# Peppe Progetti

App Android di Peppe Volpe, gratis e solo per lui. Si installa con il file APK,
senza Play Store e senza pagare niente.

Contiene in un'unica app:
- Scacchi classici (locale 2 giocatori + Bot, online 2 giocatori)
- SCACCHIO (locale + Bot, online con stanza a codice 6 caratteri)
- Scacchi Multigiocatore (locale 3–6 giocatori, online massimo 4 giocatori)

I tre giochi restano anche sul sito web su GitHub: questa app li ricrea da zero
in Flutter, con interfaccia nativa, senza WebView e senza browser esterno.
Tocca un gioco nella Home e si apre direttamente dentro l'app.

## Temi scacchiera

4 temi liberi subito (Legno Classico, Verde Club, Blu Oceano, Scuro Notte)
e temi premium sbloccabili giocando, senza pagare niente:
Chiaro Marmo dopo 5 partite, Viola Reale dopo 10 partite,
Oro Peppe dopo 20 partite, Tramonto dopo 60 minuti di gioco totale.
Il progresso vale per tutti e tre i giochi insieme e resta salvato sul telefono.

## Compilazione APK (gratis)

Con GitHub Actions: fai il push del codice su GitHub e il workflow
`.github/workflows/build-apk.yml` costruisce l'APK con Flutter stable.
L'APK sta negli artifact del workflow. Vedi anche `FIREBASE_SETUP.md`.

## Firebase

Senza credenziali Firebase l'app funziona in Locale. L'Online mostra un
messaggio chiaro e non va in crash. Per attivare l'Online segui
`FIREBASE_SETUP.md` e compila `lib/firebase_options.dart`.
