import 'dart:convert';
import 'dart:io';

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
    final client = HttpClient()
      ..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client
          .postUrl(Uri.parse(_endpoint))
          .timeout(const Duration(seconds: 8));
      request.headers.contentType = ContentType.json;
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      request.write(jsonEncode(payload(
        accessKey: web3FormsAccessKey,
        nome: nome,
        email: email,
        tipo: tipo,
        titolo: titolo,
        descrizione: descrizione,
      )));
      final response =
          await request.close().timeout(const Duration(seconds: 8));
      await response.drain<void>();
    } catch (_) {
      // Best-effort: l'idea è già salvata in Firebase.
    } finally {
      client.close(force: true);
    }
  }
}
