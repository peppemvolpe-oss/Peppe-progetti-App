import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:flutter/material.dart';

import '../firebase_options.dart';
import 'auth_service.dart';

/// Giochi preferiti selezionabili nel profilo.
enum FavoriteGame {
  classic('classic', 'Scacchi classici'),
  scacchio('scacchio', 'SCACCHIO'),
  multi('multi', 'Scacchi Multigiocatore'),
  video('video', 'Stanze video'),
  none('none', 'Nessuno');

  const FavoriteGame(this.id, this.label);
  final String id;
  final String label;

  static FavoriteGame fromId(Object? value) {
    for (final game in values) {
      if (game.id == value) return game;
    }
    return FavoriteGame.none;
  }
}

/// Avatar predefiniti: icone scelte in app, senza foto.
class ProfileAvatarPreset {
  const ProfileAvatarPreset(this.id, this.label, this.icon);
  final String id;
  final String label;
  final IconData icon;
}

const List<ProfileAvatarPreset> profileAvatarPresets = [
  ProfileAvatarPreset('fox', 'Volpe', Icons.pets),
  ProfileAvatarPreset('gamepad', 'Videogioco', Icons.sports_esports),
  ProfileAvatarPreset('trophy', 'Trofeo', Icons.emoji_events),
  ProfileAvatarPreset('rocket', 'Razzo', Icons.rocket_launch),
  ProfileAvatarPreset('music', 'Musica', Icons.music_note),
  ProfileAvatarPreset('bolt', 'Fulmine', Icons.bolt),
  ProfileAvatarPreset('star', 'Stella', Icons.star),
  ProfileAvatarPreset('heart', 'Cuore', Icons.favorite),
];

ProfileAvatarPreset avatarPresetById(String id) {
  for (final preset in profileAvatarPresets) {
    if (preset.id == id) return preset;
  }
  return profileAvatarPresets.first;
}

/// Colori profilo selezionabili.
class ProfileColorOption {
  const ProfileColorOption(this.id, this.label, this.color);
  final String id;
  final String label;
  final Color color;
}

const List<ProfileColorOption> profileColors = [
  ProfileColorOption('arancio', 'Arancio', Color(0xFFC2571B)),
  ProfileColorOption('viola', 'Viola', Color(0xFF6C4AB6)),
  ProfileColorOption('blu', 'Blu', Color(0xFF2563EB)),
  ProfileColorOption('verde', 'Verde', Color(0xFF2E7D32)),
  ProfileColorOption('rosa', 'Rosa', Color(0xFFC2187A)),
  ProfileColorOption('rosso', 'Rosso', Color(0xFFC62828)),
  ProfileColorOption('turchese', 'Turchese', Color(0xFF00838F)),
  ProfileColorOption('oro', 'Oro', Color(0xFFB8860B)),
];

ProfileColorOption profileColorById(String id) {
  for (final option in profileColors) {
    if (option.id == id) return option;
  }
  return profileColors.first;
}

/// Profilo pubblico minimo, visibile agli utenti loggati:
/// nickname, avatar, colore, stato e gioco preferito.
/// Mai email.
class PublicProfile {
  const PublicProfile({
    required this.uid,
    required this.nickname,
    this.avatarId = 'fox',
    this.colorId = 'arancio',
    this.status = '',
    this.favoriteGame = FavoriteGame.none,
    this.avatarBase64,
  });

  final String uid;
  final String nickname;
  final String avatarId;
  final String colorId;
  final String status;
  final FavoriteGame favoriteGame;

  /// Foto profilo piccola in base64 (JPEG ~256px), oppure null.
  final String? avatarBase64;

  bool get hasPhoto => avatarBase64 != null && avatarBase64!.isNotEmpty;
  Color get color => profileColorById(colorId).color;

  PublicProfile copyWith({
    String? nickname,
    String? avatarId,
    String? colorId,
    String? status,
    FavoriteGame? favoriteGame,
    String? avatarBase64,
    bool clearPhoto = false,
  }) {
    return PublicProfile(
      uid: uid,
      nickname: nickname ?? this.nickname,
      avatarId: avatarId ?? this.avatarId,
      colorId: colorId ?? this.colorId,
      status: status ?? this.status,
      favoriteGame: favoriteGame ?? this.favoriteGame,
      avatarBase64: clearPhoto ? null : (avatarBase64 ?? this.avatarBase64),
    );
  }

  Map<String, Object?> toMap() => {
        'nickname': nickname,
        'avatarId': avatarId,
        'colorId': colorId,
        'status': status,
        'favoriteGame': favoriteGame.id,
        if (hasPhoto) 'avatarBase64': avatarBase64,
        'updatedAt': ServerValue.timestamp,
      };
}

/// Limiti condivisi tra app e regole del database.
class ProfileLimits {
  static const int maxStatusLength = 120;
  static const int maxNicknameLength = 30;

  /// Massimo caratteri base64 per la foto (~90KB di JPEG).
  static const int maxAvatarBase64Length = 120 * 1024;

  static bool avatarFits(String base64) =>
      base64.isNotEmpty && base64.length <= maxAvatarBase64Length;

  static String cleanStatus(String value) {
    final clean = value.trim();
    return clean.length > maxStatusLength
        ? clean.substring(0, maxStatusLength)
        : clean;
  }
}

/// Profili pubblici su Firebase Realtime Database,
/// nodo public-profiles/<uid>: lettura per gli utenti loggati,
/// scrittura solo del proprio profilo. La foto sta anche in
/// users/<uid>/profile/avatarBase64. Se le regole nuove non
/// sono ancora pubblicate, le scritture ritornano false e la
/// UI mostra un messaggio semplice, senza crash.
class PublicProfileService {
  PublicProfileService._();
  static final PublicProfileService instance = PublicProfileService._();

  bool get available {
    if (!AppFirebaseOptions.configured) return false;
    try {
      return Firebase.apps.isNotEmpty &&
          FirebaseAuth.instance.currentUser != null;
    } catch (_) {
      return false;
    }
  }

  String get _uid => AuthService.instance.uid;

  DatabaseReference get _db => FirebaseDatabase.instance.ref();

  /// Converte un profilo grezzo, con limiti e valori sicuri.
  /// Funzione pura, testabile.
  static PublicProfile? parseProfile(String uid, Object? raw) {
    if (uid.isEmpty || raw is! Map) return null;
    final nickname = (raw['nickname'] as String? ?? '').trim();
    if (nickname.isEmpty) return null;
    final avatar = raw['avatarBase64'] as String?;
    return PublicProfile(
      uid: uid,
      nickname: nickname.length > ProfileLimits.maxNicknameLength
          ? nickname.substring(0, ProfileLimits.maxNicknameLength)
          : nickname,
      avatarId: avatarPresetById(raw['avatarId'] as String? ?? 'fox').id,
      colorId: profileColorById(raw['colorId'] as String? ?? 'arancio').id,
      status: ProfileLimits.cleanStatus(raw['status'] as String? ?? ''),
      favoriteGame: FavoriteGame.fromId(raw['favoriteGame']),
      avatarBase64:
          avatar != null && ProfileLimits.avatarFits(avatar) ? avatar : null,
    );
  }

  /// Converte tutto il nodo public-profiles. Funzione pura.
  static Map<String, PublicProfile> parseProfiles(Object? raw) {
    if (raw is! Map) return const {};
    final profiles = <String, PublicProfile>{};
    for (final entry in raw.entries) {
      final profile = parseProfile(entry.key.toString(), entry.value);
      if (profile != null) profiles[profile.uid] = profile;
    }
    return profiles;
  }

  /// Tutti i profili pubblici, in diretta (per liste e chat).
  Stream<Map<String, PublicProfile>> watchProfiles() {
    if (!available) {
      return Stream.error(StateError('profiles-unavailable'));
    }
    return _db
        .child('public-profiles')
        .onValue
        .map((event) => parseProfiles(event.snapshot.value));
  }

  /// Il proprio profilo pubblico; se manca, prova a leggerlo
  /// dal profilo privato e altrimenti parte dai valori base.
  Future<PublicProfile> loadMine() async {
    final uid = _uid;
    final fallback = PublicProfile(
      uid: uid,
      nickname: AuthService.instance.displayName,
    );
    if (!available || uid.isEmpty) return fallback;
    try {
      final snap = await _db.child('public-profiles/$uid').get();
      final parsed = parseProfile(uid, snap.value);
      if (parsed != null) return parsed;
    } catch (_) {}
    try {
      final snap = await _db.child('users/$uid/profile').get();
      if (snap.value is Map) {
        final map = Map<String, dynamic>.from(snap.value as Map);
        map['nickname'] = map['username'] ?? AuthService.instance.displayName;
        final parsed = parseProfile(uid, map);
        if (parsed != null) return parsed;
      }
    } catch (_) {}
    return fallback;
  }

  /// Salva il proprio profilo: nodo pubblico + copia foto e
  /// campi nel profilo privato. Ritorna false se le regole
  /// non sono ancora pubblicate o manca la rete.
  Future<bool> saveMine(PublicProfile profile) async {
    final uid = _uid;
    if (!available || uid.isEmpty || profile.uid != uid) return false;
    final clean = profile.copyWith(
      nickname: profile.nickname.trim(),
      status: ProfileLimits.cleanStatus(profile.status),
    );
    if (clean.nickname.isEmpty) return false;
    if (clean.hasPhoto && !ProfileLimits.avatarFits(clean.avatarBase64!)) {
      return false;
    }
    try {
      await _db.child('public-profiles/$uid').set(clean.toMap());
    } catch (_) {
      return false;
    }
    try {
      await _db.child('users/$uid/profile').update({
        'avatarBase64': clean.avatarBase64,
        'avatarId': clean.avatarId,
        'colorId': clean.colorId,
        'status': clean.status,
        'favoriteGame': clean.favoriteGame.id,
      });
    } catch (_) {
      // Il profilo pubblico è salvato: la copia privata è
      // secondaria e non deve far fallire il salvataggio.
    }
    return true;
  }

  /// Riallinea il nickname nel profilo pubblico dopo un cambio
  /// nickname, se un profilo pubblico esiste già.
  Future<void> syncNickname() async {
    final uid = _uid;
    if (!available || uid.isEmpty) return;
    try {
      final snap = await _db.child('public-profiles/$uid').get();
      if (!snap.exists) return;
      await _db.child('public-profiles/$uid').update({
        'nickname': AuthService.instance.displayName,
        'updatedAt': ServerValue.timestamp,
      });
    } catch (_) {}
  }
}
