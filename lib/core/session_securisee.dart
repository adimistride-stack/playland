import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Garde la session dans un stockage chiffré par le Keystore Android.
class SessionSecurisee extends LocalStorage {
  const SessionSecurisee();

  static const _stockage = FlutterSecureStorage();
  static const _cle = 'session';

  @override
  Future<void> initialize() async {}

  @override
  Future<bool> hasAccessToken() => _stockage.containsKey(key: _cle);

  @override
  Future<String?> accessToken() => _stockage.read(key: _cle);

  @override
  Future<void> persistSession(String persistSessionString) =>
      _stockage.write(key: _cle, value: persistSessionString);

  @override
  Future<void> removePersistedSession() => _stockage.delete(key: _cle);
}
