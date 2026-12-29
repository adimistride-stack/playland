import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/operation.dart';

/// `refus` donne une réponse par opération envoyée : null si elle est appliquée.
typedef Reponse = ({
  Map<String, String?> refus,
  Object? receptions,
  Object? stock,
  Object? ventes,
  Object? argent,
  int? delaiAnnulation,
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
        stock: reponse['stock'],
        ventes: reponse['ventes'],
        argent: reponse['compte'],
        delaiAnnulation: reponse['delai_annulation'] as int?,
        horlogeDecalee: reponse['horloge_decalee'] as bool,
      );
    } on PostgrestException catch (erreur) {
      if (erreur.code == '42501') throw CompteFerme();
      rethrow;
    }
  }

  /// F55 : un appareil qu'on a en main entre dans le stock de la boutique. Rend le refus du
  /// serveur, ou null. Demande la connexion.
  Future<String?> ajouterAppareil(Map<String, dynamic> appareil) async {
    try {
      await _serveur
          .rpc<int>(
            'ajouter_appareils',
            params: {
              'point': null,
              'appareils': [appareil],
            },
          )
          .timeout(const Duration(seconds: 30));
      return null;
    } on PostgrestException catch (erreur) {
      return erreur.code == 'P0001' ? erreur.message : 'L\'ajout a échoué.';
    } catch (_) {
      return 'Pas de connexion au serveur. Réessayez quand le réseau revient.';
    }
  }

  /// Une photo déjà déposée, ou refusée pour de bon, n'arrête pas les gestes qui suivent.
  Future<void> deposerPhoto(
    String seau,
    String operation,
    Uint8List photo,
  ) async {
    try {
      await _serveur.storage
          .from(seau)
          .uploadBinary(
            operation,
            photo,
            fileOptions: const FileOptions(contentType: 'image/jpeg'),
          )
          .timeout(const Duration(seconds: 60));
    } on StorageException catch (erreur) {
      final statut = int.tryParse(erreur.statusCode ?? '') ?? 500;
      if (statut >= 500) rethrow;
    }
  }

  Future<Uint8List> lirePhoto(String photo) => _serveur.storage
      .from('modeles')
      .download(photo)
      .timeout(const Duration(seconds: 30));
}

final depotSynchronisationProvider = Provider(
  (ref) => DepotSynchronisation(Supabase.instance.client),
);
