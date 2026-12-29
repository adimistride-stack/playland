import 'dart:typed_data';

import 'package:playland/core/base_locale.dart';
import 'package:playland/core/operation.dart';
import 'package:playland/features/synchronisation/depot_synchronisation.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

Future<BaseLocale> ouvrirBase([String chemin = inMemoryDatabasePath]) =>
    BaseLocale.ouvrir(databaseFactoryFfiNoIsolate, chemin);

/// Fermée avec l'écran : le moteur partage la base en mémoire tant qu'elle est ouverte.
final baseEssai = baseLocaleProvider.overrideWith((ref) async {
  final base = await ouvrirBase();
  ref.onDispose(base.fermer);
  return base;
});

/// Compte chaque opération une seule fois, comme la base. `coupure` : rien n'arrive ;
/// `reponsePerdue` : tout arrive, mais le téléphone ne le sait pas.
class FauxServeur implements DepotSynchronisation {
  FauxServeur([this.receptions = const [], this.stock]);

  List<Object?> receptions;
  Map<String, dynamic>? stock;
  final photos = <String, Uint8List>{};
  bool coupure = false;
  bool reponsePerdue = false;
  bool horlogeDecalee = false;
  List<Object?> ventes = const [];
  Map<String, dynamic>? argent;
  final refus = <String, String>{};
  final recues = <String, Operation>{};
  int appels = 0;

  @override
  Future<Reponse> synchroniser(
    String compte,
    List<Operation> operations,
  ) async {
    appels++;
    if (coupure) throw Exception('réseau coupé');
    for (final operation in operations) {
      recues.putIfAbsent(operation.id, () => operation);
    }
    if (reponsePerdue) throw Exception('réponse perdue');
    return (
      refus: {
        for (final operation in operations)
          operation.id: refus[operation.contenu['code']],
      },
      receptions: receptions,
      stock: stock,
      ventes: ventes,
      argent: argent,
      delaiAnnulation: 30,
      horlogeDecalee: horlogeDecalee,
    );
  }

  final ajouts = <Map<String, dynamic>>[];

  @override
  Future<String?> ajouterAppareil(Map<String, dynamic> appareil) async {
    if (coupure) return 'Pas de connexion au serveur.';
    ajouts.add(appareil);
    return null;
  }

  @override
  Future<void> deposerPhoto(
    String seau,
    String operation,
    Uint8List photo,
  ) async {
    if (coupure) throw Exception('réseau coupé');
    photos[operation] = photo;
  }

  @override
  Future<Uint8List> lirePhoto(String photo) async =>
      throw Exception('sans photo');
}

Map<String, dynamic> stockServeur({
  List<String> codes = const ['PL00000002'],
  num? prix = 393600,
  int accessoires = 5,
}) => {
  'devise': 'XAF',
  'decimales': 0,
  'modeles': [
    {
      'modele': 'tel',
      'nom': 'Apple iPhone 15',
      'par_unite': true,
      'photo': null,
      'prix': prix,
      'codes': ['0194253000000'],
      'quantite': 0,
      'telephones': [
        for (final code in codes)
          {
            'code': code,
            'imeis': code == 'PL00000002' ? ['490154203237518'] : <String>[],
          },
      ],
    },
    {
      'modele': 'acc',
      'nom': 'Anker Chargeur',
      'par_unite': false,
      'photo': null,
      'prix': 6500,
      'codes': ['CHARGEUR'],
      'quantite': accessoires,
      'categorie': 'Accessoires / Chargeurs',
      'seuil': 3,
      'telephones': <Object>[],
    },
  ],
  'vendus': ['PL0000000V'],
};

Map<String, dynamic> envoiServeur({
  List<Map<String, dynamic>>? telephones,
  int accessoires = 0,
}) => {
  'id': 'envoi',
  'reference': 'ENV-1',
  'date_envoi': '2026-12-28',
  'lignes': [
    {
      'modele': 'tel',
      'nom': 'Apple iPhone 15',
      'par_unite': true,
      'attendue': 2,
      'recue': 0,
      'codes': ['0194253000000'],
    },
    {
      'modele': 'acc',
      'nom': 'Anker Chargeur',
      'par_unite': false,
      'attendue': 20,
      'recue': accessoires,
      'codes': ['CHARGEUR'],
    },
  ],
  'telephones':
      telephones ??
      [
        telephoneServeur('PL00000001'),
        telephoneServeur('PL00000002', recu: true),
      ],
  'signalements': <Object>[],
};

Map<String, dynamic> telephoneServeur(
  String code, {
  bool recu = false,
  bool suivi = true,
}) => {
  'code': code,
  'modele': 'tel',
  'recu': recu,
  'suivi': suivi,
  'libre': false,
  'imeis': <String>[],
};
