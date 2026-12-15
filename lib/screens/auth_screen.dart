import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/account_deletion_service.dart';
import '../services/auth_service.dart';
import '../services/login_memory_service.dart';
import '../services/progress_service.dart';
import '../l10n/app_locale.dart';
import '../widgets/language_selector.dart';

/// Accedi o crea account con email/password, come sul sito web.
/// Senza account si gioca da ospite, solo in locale.
/// Da loggato mostra solo l'account: niente form e niente testo ospite.
class AuthScreen extends StatefulWidget {
  const AuthScreen({
    super.key,
    this.startSignup = false,
    this.fromWelcome = false,
  });

  /// Se vero, la schermata si apre in modalità registrazione.
  final bool startSignup;

  /// Se vero, la schermata è stata aperta dalla presentazione iniziale:
  /// dopo l'accesso si va alla Home e la presentazione non si mostra più.
  final bool fromWelcome;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _username = TextEditingController();
  bool _isSignup = false;
  bool _remember = true;
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _isSignup = widget.startSignup;
    LoginMemoryService.instance.rememberMe().then((v) {
      if (mounted) setState(() => _remember = v);
    });
    LoginMemoryService.instance.rememberedEmail().then((email) {
      if (mounted && email.isNotEmpty && _email.text.isEmpty) {
        _email.text = email;
      }
    });
  }

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    _username.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final auth = AuthService.instance;
    if (auth.onlineState == OnlineState.unavailable) {
      setState(() {
        _message = 'Accesso online momentaneamente non disponibile. '
            'Puoi giocare in locale da ospite e riprovare tra poco.';
      });
      return;
    }
    setState(() {
      _busy = true;
      _message = null;
    });
    final error = _isSignup
        ? await auth.signUp(
            _username.text.trim(), _email.text.trim(), _password.text,
            remember: _remember)
        : await auth.signIn(_email.text.trim(), _password.text,
            remember: _remember);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      TextInput.finishAutofillContext();
      if (widget.fromWelcome) {
        await ProgressService.instance.setWelcomeSeen();
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
      } else {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('Ciao, ${auth.displayName}!'))),
        );
      }
    } else {
      setState(() => _message = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final auth = AuthService.instance;
    // Stato reale dell'account Firebase: accesso, uscita e cambio
    // nickname aggiornano la schermata senza riaprirla.
    return StreamBuilder<User?>(
      stream: auth.userChanges,
      builder: (context, _) {
        final signedIn = auth.isSignedIn;
        return Scaffold(
          appBar: AppBar(
            title: Text(signedIn ? tr('Il tuo account') : tr('Accedi')),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Center(child: LanguageSelector()),
              const SizedBox(height: 16),
              if (signedIn) ...[
                AccountStatusCard(
                  displayName: auth.displayName,
                  email: auth.email,
                  isAdmin: auth.isAdmin,
                  onSaveNickname: auth.updateNickname,
                  onChangePassword: auth.changePassword,
                  onResetPassword: () => auth.resetPassword(auth.email),
                  onDeleteAccount: (password) async {
                    final error = await AccountDeletionService.instance
                        .deleteAccountAndData(password);
                    if (error == null && mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content:
                              Text(tr('Fatto: account e dati cancellati.')),
                        ),
                      );
                    }
                    return error;
                  },
                  onSignOut: () async {
                    await auth.signOut();
                    if (mounted) setState(() {});
                  },
                  onPrivacy: () => Navigator.pushNamed(context, '/privacy'),
                ),
              ] else ...[
                if (auth.onlineState == OnlineState.unavailable) ...[
                  Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        tr('Accesso online momentaneamente non disponibile. '
                            'Puoi giocare in locale da ospite e riprovare tra poco.'),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                if (_isSignup)
                  TextField(
                    controller: _username,
                    decoration: InputDecoration(
                      labelText: tr('Nome giocatore'),
                      border: OutlineInputBorder(),
                    ),
                  ),
                if (_isSignup) const SizedBox(height: 12),
                TextField(
                  controller: _email,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: InputDecoration(
                    labelText: tr('Email'),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _password,
                  obscureText: true,
                  autofillHints: [
                    _isSignup
                        ? AutofillHints.newPassword
                        : AutofillHints.password
                  ],
                  decoration: InputDecoration(
                    labelText: tr('Password'),
                    border: OutlineInputBorder(),
                  ),
                ),
                CheckboxListTile(
                  value: _remember,
                  onChanged: (v) => setState(() => _remember = v ?? true),
                  title: Text(tr('Ricordami')),
                  subtitle: Text(tr('Resta connesso e ricorda la tua email. '
                      'La password la ricorda il telefono.')),
                  controlAffinity: ListTileControlAffinity.leading,
                  contentPadding: EdgeInsets.zero,
                ),
                const SizedBox(height: 8),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: Text(_busy
                      ? tr('Attendi...')
                      : _isSignup
                          ? tr('Crea account')
                          : tr('Accedi')),
                ),
                TextButton(
                  onPressed: () => setState(() => _isSignup = !_isSignup),
                  child: Text(_isSignup
                      ? tr('Hai già un account? Accedi')
                      : tr('Non hai un account? Crealo')),
                ),
                TextButton(
                  onPressed: () async {
                    if (_email.text.trim().isEmpty) {
                      setState(() => _message = 'Scrivi prima la tua email.');
                      return;
                    }
                    final error = await auth.resetPassword(_email.text.trim());
                    if (mounted) {
                      setState(() => _message = error ??
                          'Email di recupero inviata. Controlla la posta.');
                    }
                  },
                  child: Text(tr('Ho dimenticato la password')),
                ),
                if (_message != null)
                  Text(tr(_message!),
                      style: const TextStyle(color: Colors.red)),
                const SizedBox(height: 16),
                const GuestAccessNote(),
                TextButton(
                  onPressed: () => Navigator.pushNamed(context, '/privacy'),
                  child: Text(tr('Informativa privacy')),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// Gestione completa dell'account collegato: nickname, email propria,
/// badge amministratore solo per l'account di Peppe, cambio password,
/// reset via email, eliminazione account e uscita.
class AccountStatusCard extends StatefulWidget {
  const AccountStatusCard({
    super.key,
    required this.displayName,
    required this.email,
    required this.isAdmin,
    required this.onSaveNickname,
    required this.onChangePassword,
    required this.onResetPassword,
    required this.onDeleteAccount,
    required this.onSignOut,
    required this.onPrivacy,
  });

  final String displayName;
  final String email;
  final bool isAdmin;
  final Future<String?> Function(String nickname) onSaveNickname;
  final Future<String?> Function(String current, String next) onChangePassword;
  final Future<String?> Function() onResetPassword;
  final Future<String?> Function(String password) onDeleteAccount;
  final VoidCallback onSignOut;
  final VoidCallback onPrivacy;

  @override
  State<AccountStatusCard> createState() => _AccountStatusCardState();
}

class _AccountStatusCardState extends State<AccountStatusCard> {
  late final TextEditingController _nickname;
  final _currentPassword = TextEditingController();
  final _newPassword = TextEditingController();
  final _confirmPassword = TextEditingController();
  bool _busy = false;
  String? _message;
  bool _messageIsError = false;

  @override
  void initState() {
    super.initState();
    _nickname = TextEditingController(text: widget.displayName);
  }

  @override
  void dispose() {
    _nickname.dispose();
    _currentPassword.dispose();
    _newPassword.dispose();
    _confirmPassword.dispose();
    super.dispose();
  }

  void _show(String message, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _messageIsError = error;
    });
  }

  Future<void> _run(Future<String?> Function() action, String ok) async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final error = await action();
    if (!mounted) return;
    setState(() => _busy = false);
    _show(error ?? ok, error: error != null);
  }

  Future<void> _changePassword() async {
    final current = _currentPassword.text;
    final next = _newPassword.text;
    if (current.isEmpty) {
      _show('Scrivi la password attuale.', error: true);
      return;
    }
    if (next.length < 6) {
      _show('La nuova password deve avere almeno 6 caratteri.', error: true);
      return;
    }
    if (next != _confirmPassword.text) {
      _show('Le due nuove password non coincidono.', error: true);
      return;
    }
    if (next == current) {
      _show('La nuova password deve essere diversa da quella attuale.',
          error: true);
      return;
    }
    await _run(
      () => widget.onChangePassword(current, next),
      'Password cambiata. Dalla prossima volta usa la nuova.',
    );
    if (mounted && !_messageIsError) {
      _currentPassword.clear();
      _newPassword.clear();
      _confirmPassword.clear();
    }
  }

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
              tr('Cancello profilo, idee inviate da loggato, stanze '
                  'collegate al tuo account e l\'account stesso. '
                  'Non si può annullare. Scrivi la tua password per confermare.'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: passwordController,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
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
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(tr('Elimina tutto')),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (passwordController.text.isEmpty) {
      _show('Scrivi la password per confermare l\'eliminazione.', error: true);
      return;
    }
    await _run(
      () => widget.onDeleteAccount(passwordController.text),
      tr('Fatto: account e dati cancellati.'),
    );
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final danger = Theme.of(context).colorScheme.error;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              tr('Sei connesso come'),
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  widget.displayName,
                  style: const TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold),
                ),
                if (widget.isAdmin) Chip(label: Text(tr('Amministratore'))),
              ],
            ),
            if (widget.email.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(widget.email),
            ],
            const SizedBox(height: 10),
            Text(
              tr('Puoi giocare online e i progressi si sincronizzano '
                  'con questo account.'),
              style: TextStyle(height: 1.45),
            ),
            const Divider(height: 32),
            Text(tr('Cambia nickname'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(
              controller: _nickname,
              maxLength: 30,
              decoration: InputDecoration(
                labelText: tr('Nickname'),
                border: OutlineInputBorder(),
              ),
            ),
            FilledButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                        () => widget.onSaveNickname(_nickname.text.trim()),
                        'Nickname aggiornato.',
                      ),
              child: Text(tr('Salva nickname')),
            ),
            const Divider(height: 32),
            Text(tr('Cambia password'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 10),
            TextField(
              controller: _currentPassword,
              obscureText: true,
              autofillHints: const [AutofillHints.password],
              decoration: InputDecoration(
                labelText: tr('Password attuale'),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _newPassword,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: tr('Nuova password (almeno 6 caratteri)'),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _confirmPassword,
              obscureText: true,
              autofillHints: const [AutofillHints.newPassword],
              decoration: InputDecoration(
                labelText: tr('Ripeti la nuova password'),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _changePassword,
              child: Text(_busy ? tr('Attendi...') : tr('Cambia password')),
            ),
            TextButton(
              onPressed: _busy
                  ? null
                  : () => _run(
                        widget.onResetPassword,
                        'Email di recupero inviata. Controlla la posta.',
                      ),
              child: Text(
                  tr('Oppure inviami un\'email per reimpostare la password')),
            ),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(
                tr(_message!),
                style: TextStyle(
                  color: _messageIsError ? danger : null,
                  height: 1.4,
                ),
              ),
            ],
            const Divider(height: 32),
            TextButton(
              onPressed: widget.onPrivacy,
              child: Text(tr('Informativa privacy')),
            ),
            const SizedBox(height: 8),
            Text(tr('Elimina account'),
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 6),
            Text(
              tr('Elimina definitivamente i tuoi dati e il tuo account. '
                  'Ti chiederò la password per confermare.'),
              style: TextStyle(height: 1.45),
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: danger),
              onPressed: _busy ? null : _deleteFlow,
              icon: const Icon(Icons.delete_outline),
              label: Text(tr('Elimina i miei dati e il mio account')),
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: _busy ? null : widget.onSignOut,
              child: Text(tr('Esci')),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nota mostrata solo a chi non ha effettuato l'accesso.
class GuestAccessNote extends StatelessWidget {
  const GuestAccessNote({super.key});

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    return Text(
      tr('Da ospite puoi giocare in locale con gli amici sullo stesso '
          'telefono. Per l\'online serve un account.'),
      style: TextStyle(color: Colors.grey),
    );
  }
}
