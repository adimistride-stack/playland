import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'compte.dart';
import 'identifiant.dart';

enum EchecConnexion { refus, tropDeTentatives, panne }

class DepotComptes {
  const DepotComptes(this._serveur);

  final SupabaseClient _serveur;

  /// Identifiant du compte connecté, ou null.
  Stream<String?> suivreSession() => _serveur.auth.onAuthStateChange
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
      return erreur.statusCode == '429'
          ? EchecConnexion.tropDeTentatives
          : EchecConnexion.refus;
    } on Exception {
      return EchecConnexion.panne;
    }
  }

  Future<void> seDeconnecter() =>
      _serveur.auth.signOut(scope: SignOutScope.local);

  Future<Compte?> lireCompte(String id) async {
    final ligne = await _serveur
        .from('profil')
        .select('nom, role, actif')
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
final compteProvider = FutureProvider<({Compte? compte})?>((ref) async {
  final id = await ref.watch(sessionProvider.future);
  if (id == null) return null;
  return (compte: await ref.watch(depotComptesProvider).lireCompte(id));
}, retry: (_, _) => null);
