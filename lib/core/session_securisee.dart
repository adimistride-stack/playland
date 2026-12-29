import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Garde la session dans un stockage chiffré par le Keystore Android.
class SessionSecurisee extends LocalStorage {
  const SessionSecurisee();

  static const _stockage = FlutterSecureStorage();
  static const _cle = 'session';

  /// Décoché à la connexion, « Garder ma session ouverte » : la session reste en mémoire et se
  /// referme avec l'application.
  static bool garder = true;

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() => _stockage.containsKey(key: _cle);

  @override
  Future<String?> accessToken() => _stockage.read(key: _cle);

  @override
  Future<void> persistSession(String persistSessionString) => garder
      ? _stockage.write(key: _cle, value: persistSessionString)
      : removePersistedSession();

  @override
  Future<void> removePersistedSession() => _stockage.delete(key: _cle);
}
