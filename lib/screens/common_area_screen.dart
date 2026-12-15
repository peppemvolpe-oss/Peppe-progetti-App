import 'package:flutter/material.dart';
import '../services/auth_service.dart';
import '../services/presence_service.dart';
import '../services/public_profile_service.dart';
import '../services/social_service.dart';
import '../widgets/invite_user.dart';
import '../widgets/online_access_card.dart';
import '../widgets/profile_avatar.dart';
import '../widgets/user_profile_sheet.dart';
import '../l10n/app_locale.dart';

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
        .showSnackBar(SnackBar(content: Text(tr(message))));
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
      _snack(tr('Messaggio non inviato: servizio non disponibile, riprova.'));
    }
  }

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final auth = AuthService.instance;
    return Scaffold(
      appBar: widget.embedded ? null : AppBar(title: Text(tr('Area comune'))),
      body: !auth.isSignedIn
          ? ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  tr('Qui vedi chi è online, inviti gli altri a giocare, '
                      'chatti e guardi video insieme nelle Stanze video, '
                      'con il player dentro l\'app.'),
                  style: TextStyle(height: 1.5),
                ),
                const SizedBox(height: 16),
                OnlineAccessCard(onChanged: () => setState(() {})),
              ],
            )
          : StreamBuilder<Map<String, PublicProfile>>(
              stream: PublicProfileService.instance.watchProfiles(),
              builder: (context, profileSnapshot) {
                final profiles =
                    profileSnapshot.data ?? const <String, PublicProfile>{};
                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                  children: [
                    _sectionTitle(tr('Stanze video')),
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.meeting_room, color: _fox),
                        title: Text(tr('Stanze video')),
                        subtitle: Text(
                          tr('Crea una stanza, condividi il codice e '
                              'guardate un video insieme, sincronizzati, '
                              'con il player dentro l\'app: non si esce mai.'),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () =>
                            Navigator.pushNamed(context, '/stanze-video'),
                      ),
                    ),
                    _sectionTitle(tr('Online ora')),
                    _onlineSection(auth, profiles),
                    _sectionTitle(tr('Chat comune')),
                    _chatSection(auth, profiles),
                  ],
                );
              },
            ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
        padding: const EdgeInsets.fromLTRB(0, 18, 0, 10),
        child: Text(tr(text),
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
      );

  Widget _unavailableCard() => Card(
        child: Padding(
          padding: EdgeInsets.all(16),
          child: Text(
            tr('Servizio non disponibile, riprova tra poco.'),
            style: TextStyle(height: 1.45),
          ),
        ),
      );

  Widget _onlineSection(AuthService auth, Map<String, PublicProfile> profiles) {
    return StreamBuilder<List<PresenceUser>>(
      stream: PresenceService.instance.watchOnline(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return _unavailableCard();
        final users = snapshot.data;
        if (users == null) {
          return Card(
            child: Padding(
              padding: EdgeInsets.all(16),
              child: Text(tr('Sto guardando chi c\'è…')),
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
                  tr('Utenti online: ${users.length}'),
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                if (users.isEmpty)
                  Text(
                    tr('Per ora non c\'è nessuno. Appena qualcuno entra, '
                        'lo vedi qui e puoi invitarlo a giocare.'),
                    style: TextStyle(height: 1.45),
                  ),
                for (final user in users)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: ProfileAvatar(profile: profiles[user.uid]),
                    title: Text(user.uid == auth.uid
                        ? tr('${user.nickname} (Tu)')
                        : user.nickname),
                    subtitle: Text([
                      tr(user.statusLabel),
                      if ((profiles[user.uid]?.status ?? '').isNotEmpty)
                        profiles[user.uid]!.status,
                    ].join(' · ')),
                    trailing: user.uid == auth.uid
                        ? null
                        : FilledButton(
                            onPressed: () => inviteUserToGame(context,
                                uid: user.uid, nickname: user.nickname),
                            child: Text(tr('Invita')),
                          ),
                    onTap: () => showUserProfileSheet(
                      context,
                      uid: user.uid,
                      nickname: user.nickname,
                      profile: profiles[user.uid],
                      presenceLabel: user.statusLabel,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _chatSection(AuthService auth, Map<String, PublicProfile> profiles) {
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
                  Text(tr('Sto caricando la chat…'))
                else if (messages.isEmpty)
                  Text(
                    tr('Ancora nessun messaggio. Scrivi tu il primo: '
                        'lo vedono tutti gli utenti loggati.'),
                    style: TextStyle(height: 1.45),
                  )
                else
                  for (final message in messages)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          GestureDetector(
                            onTap: () => showUserProfileSheet(
                              context,
                              uid: message.uid,
                              nickname: message.nickname,
                              profile: profiles[message.uid],
                            ),
                            child: ProfileAvatar(
                                profile: profiles[message.uid], radius: 16),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: RichText(
                              text: TextSpan(
                                style: DefaultTextStyle.of(context)
                                    .style
                                    .copyWith(height: 1.4),
                                children: [
                                  TextSpan(
                                    text: message.uid == auth.uid
                                        ? tr('${message.nickname} (Tu): ')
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
                              tooltip: tr('Cancella messaggio'),
                              visualDensity: VisualDensity.compact,
                              onPressed: () async {
                                final ok = await SocialService.instance
                                    .deleteChatMessage(message.id);
                                if (!ok) {
                                  _snack(tr('Messaggio non cancellato: '
                                      'servizio non disponibile, riprova.'));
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
                        decoration: InputDecoration(
                          labelText: tr('Scrivi a tutti'),
                          border: OutlineInputBorder(),
                          counterText: '',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _sendingChat ? null : _sendChat,
                      child: Text(tr('Invia')),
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
