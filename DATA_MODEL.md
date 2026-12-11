# Modello dati — profilo utente e statistiche

I dati dell'utente vivono in due posti: in locale sul telefono
(`SharedPreferences`, sempre disponibile, anche offline) e in cloud su
Firebase Realtime Database, progetto `scacchio-f27a6`, sotto il nodo
dell'utente autenticato. Il locale è la copia di riferimento quando non
c'è rete; quando c'è internet l'app sincronizza dal locale verso il cloud
e, all'accesso, scarica dal cloud se è più recente.

## Nodo cloud

```
users/<uid>/profile
```

Campi (tutti sotto `users/<uid>/profile`):

| Campo | Tipo | Descrizione |
|---|---|---|
| `username` | string | Nome scelto in registrazione (2–16 caratteri) |
| `email` | string | Email dell'account |
| `isAdmin` | bool | `true` solo per `peppevolpe@outlook.com` |
| `role` | string | `"admin"` o `"player"` |
| `boardThemeId` | string | Tema scacchiera scelto (es. `legno`, `verde`) |
| `pieceStyle` | string | Stile pezzi: `classico`, `contorno`, `semplice` |
| `darkMode` | bool | Tema app scuro/chiaro |
| `gamesPlayed` | int | Partite finite in totale, tutti e tre i giochi insieme |
| `gamesWon` | int | Partite vinte in totale |
| `playMinutes` | int | Minuti di gioco totali, tutti e tre i giochi insieme |
| `classicGames` | int | Partite di Scacchi classici finite |
| `scacchioGames` | int | Partite di SCACCHIO finite |
| `multiGames` | int | Partite di Multigiocatore finite |
| `classicWins` | int | Vittorie a Scacchi classici |
| `scacchioWins` | int | Vittorie a SCACCHIO |
| `multiWins` | int | Vittorie a Multigiocatore |
| `unlockedThemes` | map string→bool | Temi premium sbloccati, es. `{"marmo": true}` |
| `updatedAt` | int | Millisecondi epoch dell'ultimo aggiornamento |

Le statistiche online per gioco restano dove sono già nel sito web
(`users/<uid>/mpStats` per il Multigiocatore). Il profilo qui sopra è
l'aggiunta dell'app e non le sostituisce.

## Sblocco temi premium

Lo sblocco si calcola da `gamesPlayed` e `playMinutes`, quindi è lo stesso
in locale e in cloud:

- `marmo` (Chiaro Marmo): 5 partite
- `viola` (Viola Reale): 10 partite
- `oro` (Oro Peppe): 20 partite
- `tramonto` (Tramonto): 60 minuti di gioco

Quando l'obiettivo viene raggiunto, l'app sblocca il tema, lo segna in
`unlockedThemes`, lo salva in locale e in cloud, e mostra il messaggio
di sblocco.

## Sincronizzazione

- Ogni fine partita e ogni cambio di tema/impostazioni: salva in locale
  subito, poi prova a scrivere in cloud.
- Se non c'è rete o Firebase non è configurato: resta solo il salvataggio
  locale e l'app mostra "Salvataggio cloud non attivo" in Impostazioni.
- All'accesso con account: se il profilo cloud ha `updatedAt` più recente
  del locale, l'app prende i valori cloud e li applica in locale.
- Se Firebase non è configurato, l'app funziona in Locale e avvisa che
  il salvataggio cloud non è attivo. Niente crash.

## Regole Realtime Database (da mettere in Console)

```json
{
  "rules": {
    "users": {
      "$uid": {
        ".read": "auth != null && (auth.uid == $uid || root.child('users').child(auth.uid).child('profile').child('isAdmin').val() == true)",
        ".write": "auth != null && auth.uid == $uid"
      }
    },
    "rooms": {
      ".read": "auth != null",
      ".write": "auth != null"
    },
    "mp-rooms": {
      ".read": "auth != null",
      ".write": "auth != null"
    },
    "classic-rooms": {
      ".read": "auth != null",
      ".write": "auth != null"
    }
  }
}
```

Nota: l'amministratore è Peppe (`peppevolpe@outlook.com`, UID
`S4VPd4zjv0hqDstca9mLUFq8it52`). La regola qui sopra gli permette di
leggere i profili di tutti; la scrittura resta solo del proprietario.
Le regole delle stanze online sono volutamente semplici, come nel sito
web: serve essere autenticati, poi chi crea la stanza ne è l'host.
