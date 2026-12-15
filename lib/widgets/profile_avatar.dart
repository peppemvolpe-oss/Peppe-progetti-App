import 'dart:convert';

import 'package:flutter/material.dart';

import '../services/public_profile_service.dart';
import '../l10n/app_locale.dart';

/// Avatar di un utente: foto profilo se c'è, altrimenti icona
/// predefinita sul colore scelto. Senza profilo pubblico mostra
/// l'icona persona generica.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({
    super.key,
    required this.profile,
    this.radius = 20,
    this.fallbackNickname,
  });

  final PublicProfile? profile;
  final double radius;
  final String? fallbackNickname;

  @override
  Widget build(BuildContext context) {
    AppLocale.watch(context);
    final current = profile;
    if (current != null && current.hasPhoto) {
      try {
        return CircleAvatar(
          radius: radius,
          backgroundColor: current.color,
          backgroundImage: MemoryImage(base64Decode(current.avatarBase64!)),
        );
      } catch (_) {
        // Foto illeggibile: si ricade sull'icona predefinita.
      }
    }
    if (current != null) {
      return CircleAvatar(
        radius: radius,
        backgroundColor: current.color,
        child: Icon(
          avatarPresetById(current.avatarId).icon,
          color: Colors.white,
          size: radius,
        ),
      );
    }
    return CircleAvatar(
      radius: radius,
      backgroundColor: const Color(0xFFC2571B),
      child: Icon(Icons.person, color: Colors.white, size: radius),
    );
  }
}
