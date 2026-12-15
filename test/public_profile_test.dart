import 'package:flutter_test/flutter_test.dart';
import 'package:peppe_progetti/services/public_profile_service.dart';

void main() {
  group('profilo pubblico', () {
    test('parsing completo con foto, stato e gioco preferito', () {
      final profile = PublicProfileService.parseProfile('u1', {
        'nickname': 'Peppe',
        'avatarId': 'rocket',
        'colorId': 'viola',
        'status': 'Cerco sfidanti',
        'favoriteGame': 'scacchio',
        'avatarBase64': 'aGVsbG8=',
        'updatedAt': 123,
      });
      expect(profile, isNotNull);
      expect(profile!.nickname, 'Peppe');
      expect(profile.avatarId, 'rocket');
      expect(profile.colorId, 'viola');
      expect(profile.status, 'Cerco sfidanti');
      expect(profile.favoriteGame, FavoriteGame.scacchio);
      expect(profile.hasPhoto, isTrue);
    });

    test('valori strani ricadono su quelli sicuri', () {
      final profile = PublicProfileService.parseProfile('u2', {
        'nickname': 'X' * 50,
        'avatarId': 'sconosciuto',
        'colorId': 'arcobaleno',
        'status': 'y' * 200,
        'favoriteGame': 'poker',
        'avatarBase64': 'z' * (ProfileLimits.maxAvatarBase64Length + 1),
      });
      expect(profile, isNotNull);
      expect(profile!.nickname.length, ProfileLimits.maxNicknameLength);
      expect(profile.avatarId, 'fox');
      expect(profile.colorId, 'arancio');
      expect(profile.status.length, ProfileLimits.maxStatusLength);
      expect(profile.favoriteGame, FavoriteGame.none);
      expect(profile.hasPhoto, isFalse);
    });

    test('senza nickname o dati rotti niente profilo', () {
      expect(
          PublicProfileService.parseProfile('u3', {'status': 'ciao'}), isNull);
      expect(PublicProfileService.parseProfile('u3', 'testo'), isNull);
      expect(PublicProfileService.parseProfile('', {'nickname': 'A'}), isNull);
    });

    test('parseProfiles salta le voci rotte', () {
      final profiles = PublicProfileService.parseProfiles({
        'a': {'nickname': 'Anna'},
        'b': {'status': 'senza nome'},
        'c': 42,
      });
      expect(profiles.keys, ['a']);
    });

    test('limite dimensione foto', () {
      expect(ProfileLimits.avatarFits(''), isFalse);
      expect(ProfileLimits.avatarFits('abc'), isTrue);
      expect(
        ProfileLimits.avatarFits('a' * ProfileLimits.maxAvatarBase64Length),
        isTrue,
      );
      expect(
        ProfileLimits.avatarFits(
            'a' * (ProfileLimits.maxAvatarBase64Length + 1)),
        isFalse,
      );
    });
  });
}
