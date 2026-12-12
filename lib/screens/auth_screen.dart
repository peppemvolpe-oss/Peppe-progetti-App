import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/progress_service.dart';

/// Accedi o crea account con email/password, come sul sito web.
/// Senza account si gioca da ospite, solo in locale.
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
  bool _busy = false;
  String? _message;

  @override
  void initState() {
    super.initState();
    _isSignup = widget.startSignup;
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
        _message =
            'Accesso online momentaneamente non disponibile. '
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
            _username.text.trim(), _email.text.trim(), _password.text)
        : await auth.signIn(_email.text.trim(), _password.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error == null) {
      if (widget.fromWelcome) {
        await ProgressService.instance.setWelcomeSeen();
        if (!mounted) return;
        Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
      } else {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Ciao, ${auth.displayName}!')),
        );
      }
    } else {
      setState(() => _message = error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;
    return Scaffold(
      appBar: AppBar(title: const Text('Accedi')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (auth.onlineState == OnlineState.unavailable)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text(
                  'Accesso online momentaneamente non disponibile. '
                  'Puoi giocare in locale da ospite e riprovare tra poco.',
                ),
              ),
            ),
          if (auth.isSignedIn) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Sei ${auth.displayName}',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    if (auth.isAdmin) const Chip(label: Text('Amministratore')),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: () async {
                        await auth.signOut();
                        if (mounted) setState(() {});
                      },
                      child: const Text('Esci'),
                    ),
                  ],
                ),
              ),
            ),
          ] else ...[
            if (_isSignup)
              TextField(
                controller: _username,
                decoration: const InputDecoration(
                  labelText: 'Nome giocatore',
                  border: OutlineInputBorder(),
                ),
              ),
            if (_isSignup) const SizedBox(height: 12),
            TextField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                labelText: 'Email',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_busy
                  ? 'Attendi...'
                  : _isSignup
                      ? 'Crea account'
                      : 'Accedi'),
            ),
            TextButton(
              onPressed: () => setState(() => _isSignup = !_isSignup),
              child: Text(_isSignup
                  ? 'Hai già un account? Accedi'
                  : 'Non hai un account? Crealo'),
            ),
            TextButton(
              onPressed: () async {
                if (_email.text.trim().isEmpty) {
                  setState(() => _message = 'Scrivi prima la tua email.');
                  return;
                }
                final error =
                    await auth.resetPassword(_email.text.trim());
                if (mounted) {
                  setState(() => _message =
                      error ?? 'Email di recupero inviata. Controlla la posta.');
                }
              },
              child: const Text('Ho dimenticato la password'),
            ),
            if (_message != null)
              Text(_message!, style: const TextStyle(color: Colors.red)),
          ],
          const SizedBox(height: 16),
          const Text(
            'Da ospite puoi giocare in locale con gli amici sullo stesso '
            'telefono. Per l\'online serve un account.',
            style: TextStyle(color: Colors.grey),
          ),
          TextButton(
            onPressed: () => Navigator.pushNamed(context, '/privacy'),
            child: const Text('Informativa privacy'),
          ),
        ],
      ),
    );
  }
}
