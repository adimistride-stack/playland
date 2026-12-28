import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/operation.dart';

/// `refus` donne une réponse par opération envoyée : null si elle est appliquée.
typedef Reponse = ({
  Map<String, String?> refus,
  Object? receptions,
  bool horlogeDecalee,
});

class CompteFerme implements Exception {}

class DepotSynchronisation {
  const DepotSynchronisation(this._serveur);

  final SupabaseClient _serveur;

  Future<Reponse> synchroniser(
    String compte,
    List<Operation> operations,
  ) async {
    // Les gestes d'un vendeur ne partent jamais sous le nom d'un autre.
    if (_serveur.auth.currentUser?.id != compte) throw CompteFerme();
    try {
      final reponse = await _serveur
          .rpc<Map<String, dynamic>>(
            'synchroniser',
            params: {
              'operations': [for (final o in operations) o.enLigne()],
              'horloge': DateTime.now().toUtc().toIso8601String(),
            },
          )
          .timeout(const Duration(seconds: 30));
      return (
        refus: {
          for (final resultat in reponse['resultats'] as List)
            (resultat as Map)['id'] as String: resultat['refus'] as String?,
        },
        receptions: reponse['receptions'],
        horlogeDecalee: reponse['horloge_decalee'] as bool,
      );
    } on PostgrestException catch (erreur) {
      if (erreur.code == '42501') throw CompteFerme();
      rethrow;
    }
  }
}

final depotSynchronisationProvider = Provider(
  (ref) => DepotSynchronisation(Supabase.instance.client),
);
