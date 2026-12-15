import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/services/login_memory_service.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('default: Ricordami attivo, nessuna email', () async {
    SharedPreferences.setMockInitialValues({});
    final s = LoginMemoryService.instance;
    expect(await s.rememberMe(), isTrue);
    expect(await s.rememberedEmail(), '');
    expect(await s.shouldSignOutOnStart(), isFalse);
  });

  test('Ricordami attivo ricorda email, mai la password', () async {
    SharedPreferences.setMockInitialValues({});
    final s = LoginMemoryService.instance;
    await s.recordLogin(remember: true, email: 'peppe@esempio.it');
    expect(await s.rememberedEmail(), 'peppe@esempio.it');
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getKeys().any((k) => k.contains('password')), isFalse);
  });

  test('Ricordami spento dimentica email e chiude sessione al riavvio',
      () async {
    SharedPreferences.setMockInitialValues({});
    final s = LoginMemoryService.instance;
    await s.recordLogin(remember: true, email: 'peppe@esempio.it');
    await s.recordLogin(remember: false, email: 'peppe@esempio.it');
    expect(await s.rememberMe(), isFalse);
    expect(await s.rememberedEmail(), '');
    expect(await s.shouldSignOutOnStart(), isTrue);
  });
}
