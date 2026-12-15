import 'package:flutter/material.dart';

import '../services/account_deletion_service.dart';
import '../services/auth_service.dart';
import '../l10n/app_locale.dart';

/// Informativa privacy in italiano semplice e cancellazione
/// account/dati. Testo in prima persona, come il sito.
class PrivacyScreen extends StatefulWidget {
  const PrivacyScreen({super.key});

  @override
  State<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends State<PrivacyScreen> {
  bool _busy = false;
  String? _message;

  Future<void> _deleteFlow() async {
    final passwordController = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(tr('Elimina i miei dati e il mio account')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('Cancello profilo, presenza online, idee inviate da loggato, stanze '
                  'collegate al tuo account e l\'account stesso. '
                  'Non si può annullare. Scrivi la tua password per confermare.'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: tr('Password'),
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(tr('Annulla')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Elimina tutto')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    setState(() {
      _busy = true;
      _message = 'Cancellazione in corso…';
    });
    final error = await AccountDeletionService.instance
        .deleteAccountAndData(passwordController.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = error ??
          'Fatto: account e dati cancellati. Puoi continuare da ospite, '
              'solo in locale.';
    });
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final auth = AuthService.instance;
    return Scaffold(
      appBar: AppBar(title: Text(tr('Privacy'))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            tr('Informativa privacy'),
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Text(tr('Ultimo aggiornamento: 15 dicembre 2026')),
          _P(
            tr('Sono Peppe Volpe e questa è la mia app. Qui ti spiego in '
                'modo semplice quali dati uso, perché, e come puoi '
                'cancellarli. Niente pubblicità, niente vendita di dati, '
                'niente pagamenti.'),
          ),
          _H(tr('Se giochi da ospite')),
          _P(
            tr('Senza account giochi solo in locale, sullo stesso telefono. '
                'Statistiche, tema e impostazioni restano salvati sul tuo '
                'dispositivo e non mi arrivano. Se disinstalli l\'app, '
                'questi dati locali si cancellano con lei.'),
          ),
          _H(tr('Se crei un account')),
          _P(
            tr('Per giocare online e sincronizzare i progressi uso email, '
                'nickname e password. La password è gestita dal servizio di '
                'accesso Firebase di Google: io non la vedo e non la salvo '
                'in chiaro. Nel profilo salvo nickname, email, statistiche '
                'di gioco, tema e impostazioni, così li ritrovi quando '
                'accedi.'),
          ),
          _H(tr('Partite online')),
          _P(
            tr('Quando crei o entri in una stanza online, salvo codice '
                'stanza, nickname, posto e stato della partita, comprese '
                'le mosse. Servono solo a far giocare insieme le persone '
                'nella stanza. Chi ha il codice stanza può vedere nickname '
                'e partita: condividi il codice solo con chi vuoi far entrare.'),
          ),
          _H(tr('Area comune: presenza, chat e stanze video')),
          _P(
            tr('Se hai fatto l\'accesso, nell\'area comune gli altri '
                'utenti loggati vedono che sei online e il tuo nickname, '
                'e in quale gioco ti trovi in quel momento. La tua email '
                'non viene mai mostrata agli altri: vedono solo il '
                'nickname. La presenza si cancella quando chiudi l\'app '
                'o esci dall\'account.'),
          ),
          _P(
            tr('Se personalizzi il profilo, gli altri utenti loggati '
                'vedono foto profilo o avatar scelto, colore, stato/bio '
                'breve e gioco preferito, oltre al nickname. Non mettere '
                'nella foto o nello stato dati personali che non vuoi '
                'mostrare. Puoi rimuovere la foto e cambiare stato in '
                'qualsiasi momento dal Profilo; se cancelli l\'account, '
                'anche il profilo pubblico viene cancellato.'),
          ),
          _P(
            tr('I messaggi della chat comune li vedono tutti gli utenti '
                'loggati, con il tuo nickname: non scrivere dati personali '
                'tuoi o di altre persone. Puoi cancellare i tuoi messaggi; '
                'io, come amministratore, posso cancellare messaggi per '
                'moderare la chat. Gli inviti a giocare mostrano agli '
                'invitati solo il tuo nickname e il gioco scelto.'),
          ),
          _P(
            tr('Nelle stanze video, chi entra con il codice stanza vede '
                'il tuo nickname tra i partecipanti, i messaggi che '
                'scrivi nella chat della stanza e il video scelto con '
                'la sua posizione di riproduzione, per guardarlo '
                'sincronizzati, compresi i video che aggiungi alla '
                'playlist della stanza con il tuo nickname. Il video si '
                'riproduce dentro l\'app '
                'tramite YouTube, che ha le sue regole privacy. La tua '
                'presenza nella stanza si cancella quando esci o chiudi '
                'l\'app; i messaggi della chat di stanza restano finché '
                'non li cancelli tu o l\'amministratore per moderare.'),
          ),
          _H(tr('Idee che mi proponi')),
          _P(
            tr('Se mi mandi un\'idea salvo nome, titolo, descrizione, tipo '
                'di idea e, solo se la lasci, la tua email per risponderti. '
                'Le idee le leggo solo io e non vengono pubblicate. '
                'Non scrivere nelle idee dati sensibili tuoi o di altre persone.'),
          ),
          _H(tr('Dove stanno i dati')),
          _P(
            tr('Account, profilo, stanze e idee stanno su Firebase, '
                'servizio di Google, con database in Europa. Google tratta '
                'questi dati come fornitore tecnico per far funzionare '
                'accesso, sincronizzazione e partite online. I dati locali '
                'restano sul tuo telefono.'),
          ),
          _H(tr('Per quanto tempo')),
          _P(
            tr('Tengo account e profilo finché li usi o finché non li '
                'cancelli. Le stanze restano finché la partita è attiva o '
                'finché non vengono rimosse. Le idee le tengo il tempo di '
                'leggerle e valutare se realizzarle, poi posso cancellarle.'),
          ),
          _H(tr('I tuoi diritti')),
          _P(
            tr('Puoi chiedermi di vedere, correggere o cancellare i tuoi '
                'dati scrivendomi su Instagram @fox_store_new oppure '
                'con il modulo Proponi un\'idea. Se hai un account, qui '
                'sotto puoi cancellare da solo dati e account. Le idee '
                'inviate senza account non sono collegate a te in '
                'automatico: per cancellarle scrivimi indicando nome e '
                'titolo dell\'idea.'),
          ),
          _H(tr('Contatto')),
          _P(
            tr('Per qualsiasi domanda sulla privacy scrivimi su '
                'Instagram @fox_store_new oppure usa il modulo '
                'Proponi un\'idea.'),
          ),
          const SizedBox(height: 20),
          if (auth.isSignedIn) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _deleteFlow,
              icon: const Icon(Icons.delete_outline),
              label: Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text(tr('Elimina i miei dati e il mio account')),
              ),
            ),
          ] else
            Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  tr('Sei ospite: non c\'è un account da cancellare. '
                      'I dati locali si rimuovono disinstallando l\'app.'),
                ),
              ),
            ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(tr(_message!), style: const TextStyle(height: 1.45)),
          ],
        ],
      ),
    );
  }
}

class _H extends StatelessWidget {
  const _H(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 6),
      child: Text(
        tr(text),
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _P extends StatelessWidget {
  const _P(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Text(tr(text), style: const TextStyle(fontSize: 15, height: 1.55));
  }
}
