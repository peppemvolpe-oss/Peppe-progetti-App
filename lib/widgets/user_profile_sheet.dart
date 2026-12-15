import 'package:flutter/material.dart';

import '../services/auth_service.dart';
import '../services/public_profile_service.dart';
import 'invite_user.dart';
import 'profile_avatar.dart';
import '../l10n/app_locale.dart';

/// Scheda profilo di un utente: avatar, nickname, stato,
/// gioco preferito e pulsante per invitarlo a giocare.
/// L'email non viene mai mostrata.
Future<void> showUserProfileSheet(
  BuildContext context, {
  required String uid,
  required String nickname,
  PublicProfile? profile,
  String? presenceLabel,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) {
      final isMe = uid == AuthService.instance.uid;
      final status = profile?.status.trim() ?? '';
      final favorite = profile?.favoriteGame ?? FavoriteGame.none;
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ProfileAvatar(profile: profile, radius: 40),
              const SizedBox(height: 12),
              Text(
                isMe ? tr('$nickname (Tu)') : nickname,
                style:
                    const TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
                textAlign: TextAlign.center,
              ),
              if (presenceLabel != null && presenceLabel.isNotEmpty) ...[
                const SizedBox(height: 4),
                Text(tr(presenceLabel), textAlign: TextAlign.center),
              ],
              if (status.isNotEmpty) ...[
                const SizedBox(height: 10),
                Text(
                  status,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 16, height: 1.4),
                ),
              ],
              if (favorite != FavoriteGame.none) ...[
                const SizedBox(height: 12),
                Chip(
                  avatar: const Icon(Icons.sports_esports, size: 18),
                  label: Text(tr('Gioco preferito: ${favorite.label}')),
                ),
              ],
              if (profile == null) ...[
                const SizedBox(height: 10),
                Text(
                  tr('Questo utente non ha ancora personalizzato il profilo.'),
                  textAlign: TextAlign.center,
                ),
              ],
              if (!isMe) ...[
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    inviteUserToGame(context, uid: uid, nickname: nickname);
                  },
                  icon: const Icon(Icons.sports_esports),
                  label: Text(tr('Invita a giocare')),
                ),
              ],
            ],
          ),
        ),
      );
    },
  );
}
