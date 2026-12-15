import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/services/update_service.dart';

void main() {
  group('confronto versioni aggiornamento', () {
    test('riconosce una versione successiva', () {
      expect(UpdateService.isNewerVersion('1.0.12', '1.0.11'), isTrue);
      expect(UpdateService.isNewerVersion('1.1.0', '1.0.99'), isTrue);
      expect(UpdateService.isNewerVersion('2.0.0', '1.9.9'), isTrue);
    });

    test('non annuncia la stessa versione o una precedente', () {
      expect(UpdateService.isNewerVersion('1.0.12', '1.0.12'), isFalse);
      expect(UpdateService.isNewerVersion('1.0.11', '1.0.12'), isFalse);
    });
  });

  group('controllo senza cache', () {
    test('version.json ha il cache-buster col timestamp', () {
      final when = DateTime.fromMillisecondsSinceEpoch(1765800000000);
      final uri = UpdateService.versionUri(when);
      expect(uri.scheme, 'https');
      expect(uri.host, 'raw.githubusercontent.com');
      expect(
        uri.path,
        '/peppemvolpe-oss/Peppe-progetti-App/main/version.json',
      );
      expect(uri.queryParameters['t'], '1765800000000');
    });

    test('controlli diversi producono indirizzi diversi', () {
      final a = UpdateService.versionUri(
        DateTime.fromMillisecondsSinceEpoch(1000),
      );
      final b = UpdateService.versionUri(
        DateTime.fromMillisecondsSinceEpoch(2000),
      );
      expect(a, isNot(b));
    });

    test('header no-cache presenti', () {
      expect(UpdateService.noCacheHeaders['Cache-Control'], 'no-cache');
      expect(UpdateService.noCacheHeaders['Pragma'], 'no-cache');
    });
  });
}
