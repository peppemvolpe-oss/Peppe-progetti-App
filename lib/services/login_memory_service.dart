import 'package:shared_preferences/shared_preferences.dart';

/// "Ricordami" al login: conserva solo la scelta e l'email per
/// precompilarla. La password non viene mai salvata: la sessione
/// resta viva tramite token Firebase, e la password la ricorda
/// il gestore password del telefono/browser (autofill).
class LoginMemoryService {
  LoginMemoryService._();
  static final LoginMemoryService instance = LoginMemoryService._();

  static const _rememberKey = 'login.rememberMe';
  static const _emailKey = 'login.rememberedEmail';

  Future<bool> rememberMe() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_rememberKey) ?? true;
  }

  Future<String> rememberedEmail() async {
    final prefs = await SharedPreferences.getInstance();
    if (!(prefs.getBool(_rememberKey) ?? true)) return '';
    return prefs.getString(_emailKey) ?? '';
  }

  /// Registra l'esito di un accesso riuscito.
  Future<void> recordLogin({
    required bool remember,
    required String email,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_rememberKey, remember);
    if (remember && email.trim().isNotEmpty) {
      await prefs.setString(_emailKey, email.trim());
    } else {
      await prefs.remove(_emailKey);
    }
  }

  /// Vero se all'avvio va chiusa una sessione rimasta da prima
  /// perché "Ricordami" era deselezionato.
  Future<bool> shouldSignOutOnStart() async => !(await rememberMe());
}
