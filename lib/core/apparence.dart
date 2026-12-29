import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Clair par défaut ; le sombre se choisit dans « Plus » et reste choisi.
final themeSombreProvider = NotifierProvider<ThemeSombre, bool>(
  ThemeSombre.new,
);

class ThemeSombre extends Notifier<bool> {
  static const _stockage = FlutterSecureStorage();
  static const _cle = 'theme_sombre';

  @override
  bool build() {
    _relire();
    return false;
  }

  Future<void> _relire() async {
    try {
      final garde = await _stockage.read(key: _cle);
      if (garde == '1') state = true;
    } on Exception {
      // Sans lecture possible, le clair reste.
    }
  }

  Future<void> choisir(bool sombre) async {
    state = sombre;
    try {
      await _stockage.write(key: _cle, value: sombre ? '1' : '0');
    } on Exception {
      // Le choix vaut au moins jusqu'à la fermeture.
    }
  }
}
