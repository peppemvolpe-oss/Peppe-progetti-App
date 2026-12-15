import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/presence_service.dart';
import '../l10n/app_locale.dart';

/// Riquadro "Online ora" per la Home: quanti sono online adesso
/// e con che nickname. Da ospite invita ad accedere; se il
/// servizio non è ancora attivo lo dice in modo semplice.
class OnlineNowCard extends StatelessWidget {
  const OnlineNowCard({
    super.key,
    required this.onOpenCommonArea,
    this.onOpenProfile,
  });

  final VoidCallback onOpenCommonArea;
  final VoidCallback? onOpenProfile;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final auth = AuthService.instance;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFC2571B).withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.people_outline,
                      color: Color(0xFFC2571B)),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    tr('Area comune'),
                    style: TextStyle(fontSize: 19, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (!auth.isSignedIn) ...[
              Text(
                tr('Accedi con il tuo account per vedere chi è online, '
                    'invitare gli altri a giocare, chattare e guardare '
                    'un video insieme. È lo stesso account dei giochi.'),
                style: TextStyle(height: 1.45),
              ),
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () async {
                  await Navigator.pushNamed(context, '/accedi');
                  if (context.mounted) onOpenCommonArea();
                },
                icon: const Icon(Icons.login),
                label: Text(tr('Accedi')),
              ),
            ] else ...[
              StreamBuilder<List<PresenceUser>>(
                stream: PresenceService.instance.watchOnline(),
                builder: (context, snapshot) {
                  if (snapshot.hasError) {
                    return Text(
                      tr('Servizio non disponibile, riprova tra poco.'),
                      style: TextStyle(height: 1.45),
                    );
                  }
                  final users = snapshot.data;
                  if (users == null) {
                    return Text(tr('Sto guardando chi c\'è…'),
                        style: TextStyle(height: 1.45));
                  }
                  final myUid = auth.uid;
                  final names = users
                      .map((u) => u.uid == myUid
                          ? tr('${u.nickname} (Tu)')
                          : u.nickname)
                      .join(', ');
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('Online ora: ${users.length}'),
                        style: const TextStyle(
                            fontSize: 17, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        users.isEmpty
                            ? tr('Per ora non c\'è nessuno: appena qualcuno '
                                'entra, lo vedi qui.')
                            : names,
                        style: const TextStyle(height: 1.45),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 8),
              Text(
                tr('Sei online come ${auth.displayName}: gli altri utenti '
                    'loggati vedono solo questo nickname.'),
                style: const TextStyle(height: 1.45),
              ),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                FilledButton(
                  onPressed: onOpenCommonArea,
                  child: Text(tr('Entra nell\'area comune')),
                ),
                if (onOpenProfile != null)
                  OutlinedButton.icon(
                    onPressed: onOpenProfile,
                    icon: const Icon(Icons.person_outline),
                    label: Text(tr('Il mio profilo')),
                  ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

/// Piccola riga "In gioco ora: N" per le schede dei giochi.
class InGameNowLine extends StatelessWidget {
  const InGameNowLine({super.key, required this.game});

  final PresenceGame game;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    if (!AuthService.instance.isSignedIn) {
      return Text(
        tr('Accedi per vedere chi sta giocando ora.'),
        style: TextStyle(height: 1.4),
      );
    }
    return StreamBuilder<List<PresenceUser>>(
      stream: PresenceService.instance.watchOnline(),
      builder: (context, snapshot) {
        final users = snapshot.data;
        if (snapshot.hasError || users == null) {
          return Text(
            tr('Chi sta giocando ora: servizio non disponibile, riprova.'),
            style: TextStyle(height: 1.4),
          );
        }
        final count = PresenceService.countInGame(users, game);
        return Text(
          count == 0
              ? tr('In questo gioco ora: nessuno')
              : tr('In questo gioco ora: $count '
                  '${count == 1 ? 'persona' : 'persone'}'),
          style: const TextStyle(height: 1.4, fontWeight: FontWeight.w600),
        );
      },
    );
  }
}
