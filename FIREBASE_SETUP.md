# Firebase — attivare l'Online

L'app funziona in Locale anche senza Firebase. Per l'Online serve il progetto
Firebase esistente di Peppe, `scacchio-f27a6` (Realtime Database europe-west1).

## 1. Prendi le credenziali web

1. Apri Firebase Console > progetto `scacchio-f27a6` > Impostazioni progetto.
2. Nella sezione "Le tue app", scegli l'app web esistente (o creane una).
3. Copia i valori di configurazione: `apiKey`, `appId`,
   `messagingSenderId`, `projectId`.

Valori già noti (non segreti, sono quelli pubblici del sito web):
- `projectId`: `scacchio-f27a6`
- `databaseURL`: `https://scacchio-f27a6-default-rtdb.europe-west1.firebasedatabase.app`
- `authDomain`: `scacchio-f27a6.firebaseapp.com`
- `storageBucket`: `scacchio-f27a6.firebasestorage.app`
- `messagingSenderId`: `405875307919`
- `appId` (web): `1:405875307919:web:df2dcb77fabc16a9e9c7fa`

## 2. Compila `lib/firebase_options.dart`

Sostituisci i segnaposto `INSERISCI_...` con i valori veri, in particolare
`apiKey` e `appId`. Per Android serve l'`appId` Android (quello che inizia
con `1:405875307919:android:`), che si ottiene registrando l'app Android
con package `com.peppemvolpe.progetti` in Firebase Console.
Senza `google-services.json` l'app Android compila comunque: le opzioni
vengono passate direttamente da `firebase_options.dart`.

## 3. Regole Realtime Database

Usa le stesse regole del sito web: lettura/scrittura solo per utenti
autenticati, amministratore riconosciuto dall'identificativo tecnico
Firebase dell'account di Peppe.

## 4. Nodi usati dall'app

- `rooms/<CODICE>` — stanze SCACCHIO (come il sito web, codice 6 caratteri)
- `mp-rooms/<CODICE>` — stanze Scacchi Multigiocatore (come il sito web)
- `classic-rooms/<CODICE>` — stanze Scacchi classici (nuovo nodo, stesso
  formato: `hostUid`, `seats`, `status`, `rev`, `ply`, `ts`, `data`)
- `users/<uid>` — profilo utente, con `isAdmin` e `role`

## 5. Prova

1. Accedi con email e password (stesso account del sito web).
2. Crea una stanza online in un gioco e copia il codice.
3. Entra con lo stesso codice da un altro telefono o dal sito web
   (per SCACCHIO e Multigiocatore il formato stanze è compatibile).
