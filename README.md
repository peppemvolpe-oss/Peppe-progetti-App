# Peppe Progetti

App Android di Peppe Volpe. Si installa con il file APK, senza Play Store.

Cinque sezioni, come sul sito:

- Home: presentazione, ultimi post del blog e chi sono
- Giochi: Scacchi classici, Scacchi Multigiocatore e SCACCHIO, dentro l'app
- Progetti: Me-tube, questo sito, disegni e pagine Instagram
- Blog: i post sui progetti, con filtri per categoria
- Proponi un'idea: modulo per inviare un'idea, la legge solo Peppe

Profilo, temi scacchiera e impostazioni restano raggiungibili dalle icone in alto.

## Compilazione APK

Con GitHub Actions: a ogni push su `main` il workflow
`.github/workflows/build-apk.yml` costruisce gli APK debug e release.
Gli APK stanno negli artifact dell'esecuzione, in Actions.
