import 'package:flutter/material.dart';

import '../screens/classic_game_screen.dart';
import '../screens/multiplayer_game_screen.dart';
import '../screens/scacchio_game_screen.dart';
import '../services/presence_service.dart';
import '../services/social_service.dart';
import '../l10n/app_locale.dart';

/// Flusso invito a giocare condiviso: scelta gioco, creazione
/// stanza col flusso esistente e invio dell'invito all'utente.
Future<void> inviteUserToGame(
  BuildContext context, {
  required String uid,
  required String nickname,
}) async {
  final game = await showDialog<PresenceGame>(
    context: context,
    builder: (dialogContext) => SimpleDialog(
      title: Text(tr('Invita $nickname a giocare')),
      children: [
        for (final g
            in PresenceGame.values.where((g) => g != PresenceGame.watch))
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, g),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text(tr(g.label), style: const TextStyle(fontSize: 16)),
            ),
          ),
      ],
    ),
  );
  if (game == null || !context.mounted) return;

  void snack(String message) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(tr(message))));
  }

  Future<void> onCreated(String code) async {
    final sent = await SocialService.instance.sendInvite(
      toUid: uid,
      game: game,
      roomCode: code,
    );
    snack(sent
        ? tr('Invito inviato a $nickname. Aspettalo in stanza: codice $code.')
        : tr('Stanza creata (codice $code), ma l\'invito non è '
            'partito: servizio non disponibile, riprova.'));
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
    PresenceGame.watch => const SizedBox.shrink(),
  };
  await Navigator.push(
    context,
    MaterialPageRoute(builder: (_) => screen),
  );
}
