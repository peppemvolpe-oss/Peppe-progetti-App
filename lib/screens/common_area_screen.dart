import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/presence_service.dart';
import '../services/social_service.dart';
import '../widgets/online_access_card.dart';
import 'classic_game_screen.dart';
import 'multiplayer_game_screen.dart';
import 'scacchio_game_screen.dart';

const _fox = Color(0xFFC2571B);

/// Area comune: chi è online ora, inviti a giocare, chat tra
/// utenti e ingresso alle Stanze video, dove il video si guarda
/// con il player dentro l'app. Solo per chi ha fatto l'accesso;
/// agli altri si vede solo il nickname.
class CommonAreaScreen extends StatefulWidget {
  const CommonAreaScreen({super.key, this.embedded = false});

  /// Vero quando è una sezione della barra in basso: niente
  /// barra del titolo doppia, quella principale resta visibile.
  final bool embedded;

  @override
  State<CommonAreaScreen> createState() => _CommonAreaScreenState();
}

class _CommonAreaScreenState extends State<CommonAreaScreen> {
  final _chatController = TextEditingController();
  bool _sendingChat = false;

  @override
  void initState() {
    super.initState();
    PresenceService.instance.start();
  }

  @override
  void dispose() {
    _chatController.dispose();
    super.dispose();
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _invite(PresenceUser user) async {
    final game = await showDialog<PresenceGame>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: Text('Invita ${user.nickname} a giocare'),
        children: [
          for (final g
              in PresenceGame.values.where((g) => g != PresenceGame.watch))
            SimpleDialogOption(
              onPressed: () => Navigator.pop(dialogContext, g),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(g.label, style: const TextStyle(fontSize: 16)),
              ),
            ),
        ],
      ),
    );
    if (game == null || !mounted) return;

    Future<void> onCreated(String code) async {
      final sent = await SocialService.instance.sendInvite(
        toUid: user.uid,
        game: game,
        roomCode: code,
      );
      _snack(sent
          ? 'Invito inviato a ${user.nickname}. '
              'Aspettalo in stanza: codice $code.'
          : 'Stanza creata (codice $code), ma l\'invito non è '
              'partito: servizio non disponibile, riprova.');
    }

    final Widget screen = switch (game) {
      PresenceGame.classic => ClassicGameScreen(
          autoCreateRoom: true,
          onRoomCreated: onCreated,
        ),
      PresenceGame.scacchio => ScacchioGameScreen(
          autoCreateRoom: true,
          onRoomCreated: onCreated,
        ),
      PresenceGame.multi => MultiplayerGameScreen(
          autoCreateRoom: true,
          onRoomCreated: onCreated,
        ),
      PresenceGame.watch => const CommonAreaScreen(),
    };
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => screen),
    );
  }

  Future<void> _sendChat() async {
    final text = _chatController.text.trim();
    if (text.isEmpty || _sendingChat) return;
    setState(() => _sendingChat = true);
    final ok = await SocialService.instance.sendChatMessage(text);
    if (!mounted) return;
    setState(() => _sendingChat = false);
    if (ok) {
      _chatController.clear();
    } else {
      _snack('Messaggio non inviato: servizio non disponibile, riprova.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = AuthService.instance;
    return Scaffold(
      appBar: widget.embedded
          ? null
          : AppBar(title: const Text('Area comune')),
      body: !auth.isSignedIn
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Qui vedi chi è online, inviti gli altri a giocare, '
                  'chatti e guardi video insieme nelle Stanze video, '
                  'con il player dentro l\'app.',
                  style: TextStyle(height: 1.5),
                ),
                const SizedBox(height: 16),
                OnlineAccessCard(onChanged: () => setState(() {})),
              ],
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
              children: [
                _sectionTitle('Stanze video'),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.meeting_room, color: _fox),
                    title: const Text('Stanze video'),
                    subtitle: const Text(
                      'Crea una stanza, condividi il codice e '
                      'guardate un video insieme, sincronizzati, '
                      'con il player dentro l\'app: non si esce mai.',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.pushNamed(context, '/stanze-video'),
                  ),
                ),
                _sectionTitle('Online ora'),
                _onlineSection(auth),
                _sectionTitle('Chat comune'),
                _chatSection(auth),
              ],
            ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 10),
        child: Text(text,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      );

  Widget _unavailableCard() => const Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            'Servizio non disponibile, riprova tra poco.',
            style: TextStyle(height: 1.45),
          ),
        ),
      );

  Widget _onlineSection(AuthService auth) {
    return StreamBuilder<List<PresenceUser>>(
      stream: PresenceService.instance.watchOnline(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _unavailableCard();
        final users = snapshot.data;
        if (users == null) {
          return const Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Sto guardando chi c\'è…'),
            ),
          );
        }
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Utenti online: ${users.length}',
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (users.isEmpty)
                  const Text(
                    'Per ora non c\'è nessuno. Appena qualcuno entra, '
                    'lo vedi qui e puoi invitarlo a giocare.',
                    style: TextStyle(height: 1.45),
                  ),
                for (final user in users)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const CircleAvatar(
                      backgroundColor: _fox,
                      child: Icon(Icons.person, color: Colors.white),
                    ),
                    title: Text(user.uid == auth.uid
                        ? '${user.nickname} (Tu)'
                        : user.nickname),
                    subtitle: Text(user.statusLabel),
                    trailing: user.uid == auth.uid
                        ? null
                        : FilledButton(
                            onPressed: () => _invite(user),
                            child: const Text('Invita'),
                          ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _chatSection(AuthService auth) {
    return StreamBuilder<List<CommonChatMessage>>(
      stream: SocialService.instance.watchChat(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _unavailableCard();
        final messages = snapshot.data;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (messages == null)
                  const Text('Sto caricando la chat…')
                else if (messages.isEmpty)
                  const Text(
                    'Ancora nessun messaggio. Scrivi tu il primo: '
                    'lo vedono tutti gli utenti loggati.',
                    style: TextStyle(height: 1.45),
                  )
                else
                  for (final message in messages)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: DefaultTextStyle.of(context)
                                    .style
                                    .copyWith(height: 1.4),
                                children: [
                                  TextSpan(
                                    text: message.uid == auth.uid
                                        ? '${message.nickname} (Tu): '
                                        : '${message.nickname}: ',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold),
                                  ),
                                  TextSpan(text: message.text),
                                ],
                              ),
                            ),
                          ),
                          if (message.uid == auth.uid || auth.isAdmin)
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 20),
                              tooltip: 'Cancella messaggio',
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                final ok = await SocialService.instance
                                    .deleteChatMessage(message.id);
                                if (!ok) {
                                  _snack('Messaggio non cancellato: '
                                      'servizio non disponibile, riprova.');
                                }
                              },
                            ),
                        ],
                      ),
                    ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _chatController,
                        maxLength: 500,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendChat(),
                        decoration: const InputDecoration(
                          labelText: 'Scrivi a tutti',
                          border: OutlineInputBorder(),
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _sendingChat ? null : _sendChat,
                      child: const Text('Invia'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
