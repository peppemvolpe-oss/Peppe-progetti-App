import 'package:flutter/material.dart';

import '../services/account_deletion_service.dart';
import '../services/auth_service.dart';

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
        title: const Text('Elimina i miei dati e il mio account'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Cancello profilo, presenza online, idee inviate da loggato, stanze '
              'collegate al tuo account e l\'account stesso. '
              'Non si può annullare. Scrivi la tua password per confermare.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Annulla'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Elimina tutto'),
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
    final auth = AuthService.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Privacy')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Informativa privacy',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          const Text('Ultimo aggiornamento: 15 dicembre 2026'),
          const _P(
            'Sono Peppe Volpe e questa è la mia app. Qui ti spiego in '
            'modo semplice quali dati uso, perché, e come puoi '
            'cancellarli. Niente pubblicità, niente vendita di dati, '
            'niente pagamenti.',
          ),
          const _H('Se giochi da ospite'),
          const _P(
            'Senza account giochi solo in locale, sullo stesso telefono. '
            'Statistiche, tema e impostazioni restano salvati sul tuo '
            'dispositivo e non mi arrivano. Se disinstalli l\'app, '
            'questi dati locali si cancellano con lei.',
          ),
          const _H('Se crei un account'),
          const _P(
            'Per giocare online e sincronizzare i progressi uso email, '
            'nickname e password. La password è gestita dal servizio di '
            'accesso Firebase di Google: io non la vedo e non la salvo '
            'in chiaro. Nel profilo salvo nickname, email, statistiche '
            'di gioco, tema e impostazioni, così li ritrovi quando '
            'accedi.',
          ),
          const _H('Partite online'),
          const _P(
            'Quando crei o entri in una stanza online, salvo codice '
            'stanza, nickname, posto e stato della partita, comprese '
            'le mosse. Servono solo a far giocare insieme le persone '
            'nella stanza. Chi ha il codice stanza può vedere nickname '
            'e partita: condividi il codice solo con chi vuoi far entrare.',
          ),
          const _H('Area comune: presenza, chat e stanze video'),
          const _P(
            'Se hai fatto l\'accesso, nell\'area comune gli altri '
            'utenti loggati vedono che sei online e il tuo nickname, '
            'e in quale gioco ti trovi in quel momento. La tua email '
            'non viene mai mostrata agli altri: vedono solo il '
            'nickname. La presenza si cancella quando chiudi l\'app '
            'o esci dall\'account.',
          ),
          const _P(
            'Se personalizzi il profilo, gli altri utenti loggati '
            'vedono foto profilo o avatar scelto, colore, stato/bio '
            'breve e gioco preferito, oltre al nickname. Non mettere '
            'nella foto o nello stato dati personali che non vuoi '
            'mostrare. Puoi rimuovere la foto e cambiare stato in '
            'qualsiasi momento dal Profilo; se cancelli l\'account, '
            'anche il profilo pubblico viene cancellato.',
          ),
          const _P(
            'I messaggi della chat comune li vedono tutti gli utenti '
            'loggati, con il tuo nickname: non scrivere dati personali '
            'tuoi o di altre persone. Puoi cancellare i tuoi messaggi; '
            'io, come amministratore, posso cancellare messaggi per '
            'moderare la chat. Gli inviti a giocare mostrano agli '
            'invitati solo il tuo nickname e il gioco scelto.',
          ),
          const _P(
            'Nelle stanze video, chi entra con il codice stanza vede '
            'il tuo nickname tra i partecipanti, i messaggi che '
            'scrivi nella chat della stanza e il video scelto con '
            'la sua posizione di riproduzione, per guardarlo '
            'sincronizzati, compresi i video che aggiungi alla '
            'playlist della stanza con il tuo nickname. Il video si '
            'riproduce dentro l\'app '
            'tramite YouTube, che ha le sue regole privacy. La tua '
            'presenza nella stanza si cancella quando esci o chiudi '
            'l\'app; i messaggi della chat di stanza restano finché '
            'non li cancelli tu o l\'amministratore per moderare.',
          ),
          const _H('Idee che mi proponi'),
          const _P(
            'Se mi mandi un\'idea salvo nome, titolo, descrizione, tipo '
            'di idea e, solo se la lasci, la tua email per risponderti. '
            'Le idee le leggo solo io e non vengono pubblicate. '
            'Non scrivere nelle idee dati sensibili tuoi o di altre persone.',
          ),
          const _H('Dove stanno i dati'),
          const _P(
            'Account, profilo, stanze e idee stanno su Firebase, '
            'servizio di Google, con database in Europa. Google tratta '
            'questi dati come fornitore tecnico per far funzionare '
            'accesso, sincronizzazione e partite online. I dati locali '
            'restano sul tuo telefono.',
          ),
          const _H('Per quanto tempo'),
          const _P(
            'Tengo account e profilo finché li usi o finché non li '
            'cancelli. Le stanze restano finché la partita è attiva o '
            'finché non vengono rimosse. Le idee le tengo il tempo di '
            'leggerle e valutare se realizzarle, poi posso cancellarle.',
          ),
          const _H('I tuoi diritti'),
          const _P(
            'Puoi chiedermi di vedere, correggere o cancellare i tuoi '
            'dati scrivendomi su Instagram @fox_store_new oppure '
            'con il modulo Proponi un\'idea. Se hai un account, qui '
            'sotto puoi cancellare da solo dati e account. Le idee '
            'inviate senza account non sono collegate a te in '
            'automatico: per cancellarle scrivimi indicando nome e '
            'titolo dell\'idea.',
          ),
          const _H('Contatto'),
          const _P(
            'Per qualsiasi domanda sulla privacy scrivimi su '
            'Instagram @fox_store_new oppure usa il modulo '
            'Proponi un\'idea.',
          ),
          const SizedBox(height: 20),
          if (auth.isSignedIn) ...[
            FilledButton.icon(
              onPressed: _busy ? null : _deleteFlow,
              icon: const Icon(Icons.delete_outline),
              label: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('Elimina i miei dati e il mio account'),
              ),
            ),
          ] else
            const Card(
              child: Padding(
                padding: EdgeInsets.all(12),
                child: Text(
                  'Sei ospite: non c\'è un account da cancellare. '
                  'I dati locali si rimuovono disinstallando l\'app.',
                ),
              ),
            ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            Text(_message!, style: const TextStyle(height: 1.45)),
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
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 6),
      child: Text(
        text,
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
    return Text(text, style: const TextStyle(fontSize: 15, height: 1.55));
  }
}
