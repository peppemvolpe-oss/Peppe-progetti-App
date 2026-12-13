import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../services/auth_service.dart';
import '../services/cloud_profile_service.dart';
import '../services/progress_service.dart';
import '../services/update_service.dart';
import '../theme/app_colors.dart';

/// Impostazioni dell'app: aspetto, salvataggio cloud, statistiche
/// e informazioni sull'app.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _syncing = false;
  bool _checkingUpdate = false;
  PackageInfo? _info;

  ProgressService get _progress => ProgressService.instance;
  AuthService get _auth => AuthService.instance;

  @override
  void initState() {
    super.initState();
    PackageInfo.fromPlatform().then((info) {
      if (mounted) setState(() => _info = info);
    }).catchError((_) {});
  }

  Future<void> _syncNow() async {
    if (!_auth.isSignedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Accedi per sincronizzare il salvataggio cloud.'),
        ),
      );
      return;
    }
    setState(() => _syncing = true);
    final ok = await CloudProfileService.instance.syncToCloud();
    if (!mounted) return;
    setState(() => _syncing = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Sincronizzazione riuscita.'
              : 'Sincronizzazione non riuscita. Controlla la connessione.',
        ),
      ),
    );
  }

  Future<void> _checkForUpdate() async {
    setState(() => _checkingUpdate = true);
    await UpdateService.checkForUpdate(context, manual: true);
    if (mounted) setState(() => _checkingUpdate = false);
  }

  @override
  Widget build(BuildContext context) {
    final progress = _progress;
    final signedIn = _auth.isSignedIn;
    final onlineState = _auth.onlineState;
    final cloudActive = onlineState == OnlineState.ready;
    final cloudSubtitle = switch (onlineState) {
      OnlineState.unavailable =>
        'Momentaneamente non disponibile, riprova tra poco',
      OnlineState.signedOut => 'Accedi con il tuo account per attivarlo',
      OnlineState.ready => 'Attivo — i progressi sono salvati in cloud',
    };
    final onlineSubtitle = switch (onlineState) {
      OnlineState.unavailable => 'Non disponibile in questo momento',
      OnlineState.signedOut => 'Accedi per giocare online',
      OnlineState.ready => 'Pronto: puoi creare o entrare in una stanza',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('Impostazioni')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const _SectionTitle('Aspetto'),
          SwitchListTile(
            title: const Text('Tema scuro'),
            subtitle: const Text('Scuro o chiaro per tutta l\'app'),
            value: progress.darkMode,
            onChanged: (value) async {
              await progress.setDarkMode(value);
              setState(() {});
              if (signedIn) {
                CloudProfileService.instance.syncToCloud();
              }
            },
          ),
          const SizedBox(height: 16),
          const Text(
            'Colore dell\'app',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 12,
            children: [
              for (final choice in appColorChoices)
                GestureDetector(
                  onTap: () async {
                    await progress.setAppColor(choice.id);
                    setState(() {});
                    if (signedIn) {
                      CloudProfileService.instance.syncToCloud();
                    }
                  },
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: choice.color,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: progress.appColorId == choice.id
                                ? Theme.of(context).colorScheme.onSurface
                                : Colors.transparent,
                            width: 3,
                          ),
                        ),
                        child: progress.appColorId == choice.id
                            ? const Icon(Icons.check, color: Colors.white)
                            : null,
                      ),
                      const SizedBox(height: 4),
                      Text(choice.name, style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          const _SectionTitle('Account e salvataggio'),
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Account'),
            subtitle: Text(
              signedIn
                  ? '${_auth.displayName} — ${_auth.email}'
                      '${_auth.isAdmin ? ' (Amministratore)' : ''}'
                  : 'Non hai effettuato l\'accesso: sei ospite, '
                      'solo partite in locale',
            ),
          ),
          ListTile(
            leading: Icon(
              onlineState == OnlineState.ready ? Icons.wifi : Icons.wifi_off,
              color:
                  onlineState == OnlineState.ready ? Colors.green : Colors.grey,
            ),
            title: const Text('Gioco online'),
            subtitle: Text(onlineSubtitle),
          ),
          ListTile(
            leading: const Icon(Icons.info_outline),
            title: const Text('Diagnostica online'),
            subtitle: Text('Codice errore: ${_auth.diagnosticCode}'),
          ),
          ListTile(
            leading: Icon(
              cloudActive ? Icons.cloud_done : Icons.cloud_off,
              color: cloudActive ? Colors.green : Colors.grey,
            ),
            title: const Text('Salvataggio cloud'),
            subtitle: Text(cloudSubtitle),
          ),
          const SizedBox(height: 8),
          FilledButton.icon(
            onPressed: _syncing ? null : _syncNow,
            icon: const Icon(Icons.sync),
            label: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(
                _syncing ? 'Sincronizzazione…' : 'Sincronizza ora',
                style: const TextStyle(fontSize: 16),
              ),
            ),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('Privacy'),
          ListTile(
            leading: const Icon(Icons.privacy_tip_outlined),
            title: const Text('Informativa privacy'),
            subtitle: const Text(
              'Quali dati uso e come cancellare account e dati',
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, '/privacy')
                .then((_) => setState(() {})),
          ),
          const SizedBox(height: 16),
          const _SectionTitle('Statistiche'),
          _StatRow(label: 'Partite giocate', value: '${progress.gamesPlayed}'),
          _StatRow(label: 'Partite vinte', value: '${progress.gamesWon}'),
          _StatRow(label: 'Minuti di gioco', value: '${progress.playMinutes}'),
          const Divider(),
          _StatRow(
            label: 'Scacchi classici',
            value: '${progress.classicGames} partite',
          ),
          _StatRow(
            label: 'SCACCHIO',
            value: '${progress.scacchioGames} partite',
          ),
          _StatRow(
            label: 'Multigiocatore',
            value: '${progress.multiGames} partite',
          ),
          const SizedBox(height: 16),
          const _SectionTitle('Info app'),
          ListTile(
            leading: const Icon(Icons.apps),
            title: const Text('Peppe Progetti'),
            subtitle: Text(
              _info == null
                  ? 'Versione in caricamento'
                  : 'Versione ${_info!.version} (${_info!.buildNumber})',
            ),
          ),
          ListTile(
            leading: const Icon(Icons.system_update_alt),
            title: const Text('Controlla aggiornamenti'),
            subtitle: const Text(
              'Automatici all\'apertura e alla riapertura dell\'app',
            ),
            trailing: _checkingUpdate
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.chevron_right),
            onTap: _checkingUpdate ? null : _checkForUpdate,
          ),
          const ListTile(
            leading: Icon(Icons.favorite),
            title: Text('Gratis'),
            subtitle: Text('Niente pagamenti, niente pubblicità'),
          ),
          const SizedBox(height: 8),
          const Card(
            child: Padding(
              padding: EdgeInsets.all(12),
              child: Text(
                'I giochi restano anche sul sito web: puoi giocare sia dall\'app sia dal sito, con lo stesso account.',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Text(
        text,
        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
      ),
    );
  }
}

class _StatRow extends StatelessWidget {
  const _StatRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 16),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}
