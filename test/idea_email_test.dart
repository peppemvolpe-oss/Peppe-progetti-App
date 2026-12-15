import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/services/idea_email_service.dart';

void main() {
  test('payload mail idea con tutti i campi', () {
    final p = IdeaEmailService.payload(
      accessKey: 'chiave-prova',
      nome: 'Manuel',
      email: 'manuel@example.com',
      tipo: 'Gioco',
      titolo: 'Scacchi a tempo',
      descrizione: 'Una variante con il cronometro.',
    );
    expect(p['access_key'], 'chiave-prova');
    expect(p['subject'], "Nuova idea da Fox'n Games");
    expect(p['from_name'], "Fox'n Games");
    expect(p['nome'], 'Manuel');
    expect(p['email'], 'manuel@example.com');
    expect(p['tipo'], 'Gioco');
    expect(p['titolo'], 'Scacchi a tempo');
    expect(p['descrizione'], contains('cronometro'));
  });

  test('payload mail idea senza email la segnala', () {
    final p = IdeaEmailService.payload(
      accessKey: 'chiave-prova',
      nome: 'Anonimo',
      email: '',
      tipo: 'App',
      titolo: 'Titolo',
      descrizione: 'Descrizione',
    );
    expect(p['email'], 'non indicata');
  });
}
