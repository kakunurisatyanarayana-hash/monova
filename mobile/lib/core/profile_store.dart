import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'local_store.dart';

const profileKey = 'monova.profile';
/// A second copy written on every save. Used when the main copy is damaged, so a reload never loses the profile.
const profileBackupKey = 'monova.profile.backup';

/// The person using this phone. Asked for on the first open; used as "you" in splits, groups and the home page.
class LocalProfile {
  const LocalProfile({required this.name, this.phone = '', this.email = '', this.photo = ''});

  final String name;
  final String phone;
  final String email;

  /// A small profile picture as base64 image bytes. Empty when none is set.
  final String photo;

  Map<String, dynamic> toJson() => {'name': name, 'phone': phone, 'email': email, 'photo': photo};

  factory LocalProfile.fromJson(Map<String, dynamic> j) => LocalProfile(
        name: '${j['name'] ?? ''}',
        phone: '${j['phone'] ?? ''}',
        email: '${j['email'] ?? ''}',
        photo: '${j['photo'] ?? ''}',
      );
}

/// Reads the saved profile, or null if none has been set. A damaged main copy falls back to the backup copy.
Future<LocalProfile?> loadProfile() async {
  final store = await LocalStore.open();
  for (final key in [profileKey, profileBackupKey]) {
    final rows = store.readList(key);
    if (rows.isEmpty) continue;
    final profile = LocalProfile.fromJson(rows.first);
    if (profile.name.isNotEmpty) return profile;
  }
  return null;
}

Future<void> saveProfile(LocalProfile profile) async {
  final store = await LocalStore.open();
  await store.writeList(profileKey, [profile.toJson()]);
  await store.writeList(profileBackupKey, [profile.toJson()]);
}

class ProfileState {
  const ProfileState({this.loaded = false, this.profile, this.failed = false});

  /// True when the saved profile could not be read at all. Then the app must not ask for the name again.
  final bool failed;

  /// False until the saved profile has been read, so the app does not ask for it twice.
  final bool loaded;
  final LocalProfile? profile;
}

class ProfileController extends Notifier<ProfileState> {
  @override
  ProfileState build() {
    _load();
    return const ProfileState();
  }

  Future<void> _load() async {
    try {
      final p = await loadProfile();
      state = ProfileState(loaded: true, profile: p);
    } catch (error) {
      debugPrint('Profile could not be read: $error');
      state = const ProfileState(loaded: true, failed: true);
    }
  }

  /// Refresh after a backup import without rewriting its saved profile records.
  Future<void> reload() => _load();

  Future<void> set(LocalProfile profile) async {
    await saveProfile(profile);
    state = ProfileState(loaded: true, profile: profile);
  }
}

final profileProvider = NotifierProvider<ProfileController, ProfileState>(ProfileController.new);
