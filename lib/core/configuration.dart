/// Valeurs fournies à la compilation par `--dart-define-from-file`.
abstract final class Configuration {
  static const urlServeur = String.fromEnvironment('URL_SERVEUR');
  static const clePublique = String.fromEnvironment('CLE_PUBLIQUE');

  static void verifier() {
    if (urlServeur.isEmpty || clePublique.isEmpty) {
      throw StateError(
        'URL_SERVEUR et CLE_PUBLIQUE sont requis : voir README.md, section Lancer.',
      );
    }
  }
}
