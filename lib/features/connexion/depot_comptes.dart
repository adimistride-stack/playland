import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/base_locale.dart';
import 'compte.dart';
import 'identifiant.dart';

enum EchecConnexion { refus, desactive, tropDeTentatives, panne }

enum EchecChangement {
  actuelIncorrect,
  identique,
  refuse,
  sessionFermee,
  panne,
}

class DepotComptes {
  const DepotComptes(this._serveur);

  final SupabaseClient _serveur;

  /// Identifiant du compte connecté, ou null. Un renouvellement manqué faute de réseau arrive ici
  /// comme une erreur : la session reste ouverte.
  Stream<String?> suivreSession() => _serveur.auth.onAuthStateChange
      .handleError((_) {})
      .map((etat) => etat.session?.user.id)
      .distinct();

  /// Rend null si la connexion a réussi.
  Future<EchecConnexion?> seConnecter(
    Identifiant identifiant,
    String motDePasse,
  ) async {
    try {
      await _serveur.auth
          .signInWithPassword(
            email: identifiant.email,
            phone: identifiant.telephone,
            password: motDePasse,
          )
          .timeout(const Duration(seconds: 15));
      return null;
    } on AuthRetryableFetchException {
      return EchecConnexion.panne;
    } on AuthException catch (erreur) {
      if (erreur.statusCode == '429') return EchecConnexion.tropDeTentatives;
      return erreur.code == 'user_banned'
          ? EchecConnexion.desactive
          : EchecConnexion.refus;
    } on Exception {
      return EchecConnexion.panne;
    }
  }

  /// Rend null si le mot de passe a changé.
  Future<EchecChangement?> changerMotDePasse(
    String actuel,
    String nouveau,
  ) async {
    try {
      await _serveur.auth
          .updateUser(
            UserAttributes(password: nouveau, currentPassword: actuel),
          )
          .timeout(const Duration(seconds: 15));
      return null;
    } on AuthRetryableFetchException {
      return EchecChangement.panne;
    } on AuthException catch (erreur) {
      if (erreur.code == 'session_not_found') {
        // Réinitialisé par l'administrateur depuis la connexion : il faut se reconnecter.
        await seDeconnecter();
        return EchecChangement.sessionFermee;
      }
      return switch (erreur.code) {
        'current_password_invalid' => EchecChangement.actuelIncorrect,
        'same_password' => EchecChangement.identique,
        _ => EchecChangement.refuse,
      };
    } on Exception {
      return EchecChangement.panne;
    }
  }

  Future<void> seDeconnecter() =>
      _serveur.auth.signOut(scope: SignOutScope.local);

  Future<Compte?> lireCompte(String id) async {
    final ligne = await _serveur
        .from('profil')
        .select(
          'nom, role, actif, mot_de_passe_provisoire, point_de_vente(nom)',
        )
        .eq('id', id)
        .maybeSingle()
        .timeout(const Duration(seconds: 10));
    return ligne == null ? null : Compte.depuisLigne(ligne);
  }
}

final depotComptesProvider = Provider(
  (ref) => DepotComptes(Supabase.instance.client),
);

final sessionProvider = StreamProvider(
  (ref) => ref.watch(depotComptesProvider).suivreSession(),
);

/// Compte connecté ; l'enregistrement est vide sans session, son compte est null sans profil.
/// Le dernier compte connu ouvre l'espace tout de suite, avec ou sans Internet.
final compteProvider = StreamProvider<({Compte? compte})?>((ref) async* {
  final id = await ref.watch(sessionProvider.future);
  if (id == null) {
    yield null;
    return;
  }
  final base = await ref.watch(baseLocaleProvider.future);
  final garde = await base.lire(id, 'compte') as Map<String, dynamic>?;
  if (garde != null) yield (compte: Compte.depuisLigne(garde));
  try {
    final compte = await ref.watch(depotComptesProvider).lireCompte(id);
    await base.garder(id, 'compte', compte?.enLigne());
    yield (compte: compte);
  } on Exception {
    if (garde == null) rethrow;
  }
}, retry: (_, _) => null);
