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
}
