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
  FauxServeur([this.receptions = const []]);

  List<Object?> receptions;
  bool coupure = false;
  bool reponsePerdue = false;
  bool horlogeDecalee = false;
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
      horlogeDecalee: horlogeDecalee,
    );
  }
}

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
};

Map<String, dynamic> telephoneServeur(String code, {bool recu = false}) => {
  'code': code,
  'modele': 'tel',
  'recu': recu,
  'libre': false,
  'imeis': <String>[],
};
