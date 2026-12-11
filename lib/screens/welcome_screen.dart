import 'package:flutter/material.dart';

import '../services/progress_service.dart';
import 'auth_screen.dart';

/// Schermata di presentazione alla prima apertura dell'app:
/// che cos'è Peppe Progetti, poi Registrati, Accedi o Continua da ospite.
/// Si mostra solo la prima volta, poi si va direttamente alla Home.
class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  Future<void> _continueAsGuest(BuildContext context) async {
    await ProgressService.instance.setWelcomeSeen();
    if (!context.mounted) return;
    Navigator.pushNamedAndRemoveUntil(context, '/', (_) => false);
  }

  void _openAuth(BuildContext context, {required bool startSignup}) {
    Navigator.push(
      context,
      MaterialPageRoute<void>(
        builder: (_) =>
            AuthScreen(startSignup: startSignup, fromWelcome: true),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const SizedBox(height: 24),
            Center(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(24),
                child: Image.asset(
                  'assets/images/icon-192.png',
                  width: 120,
                  height: 120,
                  fit: BoxFit.cover,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Peppe Progetti',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'I giochi, i progetti e i disegni di Peppe, in un\'unica app.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16),
            ),
            const SizedBox(height: 16),
            const Text(
              'Gioca a Scacchi classici, a SCACCHIO e a Scacchi '
              'Multigiocatore, da solo, con gli amici sullo stesso '
              'telefono o online. Scopri i progetti e i disegni, e '
              'personalizza l\'app come piace a te.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
            const SizedBox(height: 32),
            FilledButton(
              onPressed: () => _openAuth(context, startSignup: true),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('Registrati', style: TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton.tonal(
              onPressed: () => _openAuth(context, startSignup: false),
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 10),
                child: Text('Accedi', style: TextStyle(fontSize: 16)),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _continueAsGuest(context),
              child: const Text('Continua da ospite'),
            ),
            const SizedBox(height: 8),
            const Text(
              'Da ospite puoi giocare in locale. Per l\'online serve un account.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
