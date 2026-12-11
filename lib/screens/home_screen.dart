import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/progress_service.dart';
import '../services/update_service.dart';

/// Home dell'app: logo volpe, i tre giochi, barra in basso.
/// Tocca un gioco e si apre direttamente dentro l'app, senza browser.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    // All'apertura controlla se c'è una versione più nuova,
    // senza bloccare l'app se il controllo fallisce.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      UpdateService.checkForUpdate(context);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: Image.asset(
                'assets/images/icon-192.png',
                width: 40,
                height: 40,
                fit: BoxFit.cover,
              ),
            ),
            const SizedBox(width: 12),
            const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Peppe Progetti',
                    style: TextStyle(fontWeight: FontWeight.bold)),
                Text('Scacchi, in un unico posto',
                    style: TextStyle(fontSize: 12)),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person),
            tooltip: 'Accedi',
            onPressed: () => Navigator.pushNamed(context, '/accedi'),
          ),
        ],
      ),
      body: _tab == 0 ? _homeBody(context) : _profileBody(context),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _tab,
        onTap: (i) => setState(() => _tab = i),
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home),
            label: 'Home',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person),
            label: 'Profilo',
          ),
        ],
      ),
    );
  }

  Widget _homeBody(BuildContext context) {
    final progress = ProgressService.instance;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Image.asset(
                    'assets/images/icon-192.png',
                    width: 72,
                    height: 72,
                    fit: BoxFit.cover,
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        // Saluto con il nickname di chi ha fatto l'accesso,
                        // neutro se non si è entrati: mai un nome fisso.
                        AuthService.instance.isSignedIn
                            ? 'Ciao ${AuthService.instance.displayName}!'
                            : 'Ciao!',
                        style: const TextStyle(
                            fontSize: 20, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Partite giocate: ${progress.gamesPlayed}  •  '
                        'Minuti di gioco: ${progress.playMinutes}',
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Tema: ${progress.boardTheme.name}',
                        style: TextStyle(color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        _gameCard(
          context,
          icon: '♞',
          title: 'Scacchi classici',
          subtitle: 'Arrocco, en passant, promozione. Locale o online.',
          route: '/classici',
        ),
        _gameCard(
          context,
          icon: '♚',
          title: 'SCACCHIO',
          subtitle: 'La variante: mossa normale o sposta metà scacchiera.',
          route: '/scacchio',
        ),
        _gameCard(
          context,
          icon: '♛',
          title: 'Scacchi Multigiocatore',
          subtitle: 'Da 3 a 6 giocatori in locale, fino a 4 online.',
          route: '/multi',
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.palette),
            title: const Text('Temi scacchiera'),
            subtitle: const Text(
                'Scegli i colori. Alcuni temi si sbloccano giocando.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, '/temi'),
          ),
        ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('Impostazioni'),
            subtitle: const Text('Tema chiaro/scuro, statistiche, cloud.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.pushNamed(context, '/impostazioni'),
          ),
        ),
      ],
    );
  }

  Widget _profileBody(BuildContext context) {
    final auth = AuthService.instance;
    final progress = ProgressService.instance;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const CircleAvatar(child: Icon(Icons.person)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        auth.isSignedIn ? auth.displayName : 'Ospite',
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (auth.isAdmin)
                      const Chip(label: Text('Amministratore')),
                  ],
                ),
                const SizedBox(height: 12),
                Text('Partite giocate: ${progress.gamesPlayed}'),
                Text('Partite vinte: ${progress.gamesWon}'),
                Text('Minuti di gioco: ${progress.playMinutes}'),
                Text('Scacchi classici: ${progress.classicGames}'),
                Text('SCACCHIO: ${progress.scacchioGames}'),
                Text('Multigiocatore: ${progress.multiGames}'),
              ],
            ),
          ),
        ),
        if (auth.isSignedIn) ...[
          const SizedBox(height: 12),
          _NicknameEditor(onSaved: () => setState(() {})),
        ],
        const SizedBox(height: 12),
        FilledButton(
          onPressed: () => Navigator.pushNamed(context, '/accedi'),
          child: Text(auth.isSignedIn ? 'Gestisci account' : 'Accedi'),
        ),
      ],
    );
  }

  Widget _gameCard(
    BuildContext context, {
    required String icon,
    required String title,
    required String subtitle,
    required String route,
  }) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => Navigator.pushNamed(context, route),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: Text(icon, style: const TextStyle(fontSize: 32)),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title,
                        style: const TextStyle(
                            fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 4),
                    Text(subtitle),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
        ),
      ),
    );
  }
}

/// Cambio del nickname dal Profilo: aggiorna l'account e il profilo cloud.
class _NicknameEditor extends StatefulWidget {
  const _NicknameEditor({required this.onSaved});

  final VoidCallback onSaved;

  @override
  State<_NicknameEditor> createState() => _NicknameEditorState();
}

class _NicknameEditorState extends State<_NicknameEditor> {
  late final TextEditingController _controller;
  String? _message;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _controller =
        TextEditingController(text: AuthService.instance.displayName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _message = null;
    });
    final error = await AuthService.instance.updateNickname(_controller.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _message = error ?? 'Nickname aggiornato.';
    });
    if (error == null) widget.onSaved();
  }

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Il tuo nickname',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _controller,
              decoration: const InputDecoration(
                labelText: 'Nickname',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: _busy ? null : _save,
              child: Text(_busy ? 'Attendi...' : 'Salva nickname'),
            ),
            if (_message != null) ...[
              const SizedBox(height: 8),
              Text(_message!),
            ],
          ],
        ),
      ),
    );
  }
}
