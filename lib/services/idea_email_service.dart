import 'dart:convert';

import 'package:http/http.dart' as http;

import '../mail_config.dart';

/// Copia via mail delle idee proposte in app, tramite Web3Forms.
///
/// L'idea resta salvata in Firebase e visibile in app solo
/// all'amministratore: questa è solo una copia di cortesia che
/// arriva anche nella casella di Peppe. Invio best-effort: se la
/// chiave non è ancora stata inserita o l'invio fallisce,
/// l'utente vede comunque successo, perché l'idea è già salvata.
class IdeaEmailService {
  const IdeaEmailService._();

  static const _endpoint = 'https://api.web3forms.com/submit';

  /// Campi della mail, separati per poterli provare senza rete.
  static Map<String, String> payload({
    required String accessKey,
    required String nome,
    required String email,
    required String tipo,
    required String titolo,
    required String descrizione,
  }) {
    return {
      'access_key': accessKey,
      'subject': "Nuova idea da Fox'n Games",
      'from_name': "Fox'n Games",
      'nome': nome,
      'email': email.isEmpty ? 'non indicata' : email,
      'tipo': tipo,
      'titolo': titolo,
      'descrizione': descrizione,
    };
  }

  /// Invia la copia via mail. Non lancia mai: errori ignorati.
  /// Senza chiave configurata non fa nulla.
  static Future<void> sendCopy({
    required String nome,
    required String email,
    required String tipo,
    required String titolo,
    required String descrizione,
  }) async {
    if (web3FormsAccessKey.trim().isEmpty) return;
    try {
      // package:http funziona uguale su Android e su web:
      // su web è il browser a fare la richiesta (CORS incluso).
      await http
          .post(
            Uri.parse(_endpoint),
            headers: const {
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(payload(
              accessKey: web3FormsAccessKey,
              nome: nome,
              email: email,
              tipo: tipo,
              titolo: titolo,
              descrizione: descrizione,
            )),
          )
          .timeout(const Duration(seconds: 8));
    } catch (_) {
      // Best-effort: l'idea è già salvata in Firebase.
    }
  }
}
