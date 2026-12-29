import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/base_locale.dart';
import '../connexion/depot_comptes.dart';
import '../reception/envoi.dart';
import '../vente/stock.dart';
import '../vente/vente.dart';
import '../versement/versement.dart';
import 'depot_synchronisation.dart';
import '../../core/operation.dart';

class EtatLocal {
  EtatLocal({
    this.operations = const [],
    List<Envoi> recus = const [],
    Stock? stockRecu,
    List<Vente> ventesRecues = const [],
    MonArgent? argentRecu,
    this.delaiAnnulation = 15,
    this.horsLigne = false,
    this.horlogeDecalee = false,
    this.dejaLu = false,
    this.references = const {},
    this.numeros = const {},
    this.descriptions = const {},
    this.envoyees = const [],
    this.synchroniseLe,
  }) : envois = [
         for (final envoi in recus)
           if (envoi.avec(_attente(operations)) case final apres
               when !apres.cloture)
             apres,
       ],
       stock = stockRecu?.avec(_attente(operations), recus, ventesRecues),
       ventes = ventesAvec(ventesRecues, stockRecu, _attente(operations)),
       argent = argentRecu?.avec(
         _attente(operations),
         ventesRecues,
         DateTime.now(),
       );

  final List<Operation> operations;

  /// La référence de chaque envoi, clôturé ou non.
  final Map<String, String> references;

  /// Le numéro de chaque vente du serveur.
  final Map<String, int> numeros;

  /// « 256 Go », par modèle du stock.
  final Map<String, String> descriptions;

  /// Les derniers gestes que le serveur a appliqués.
  final List<Operation> envoyees;
  final DateTime? synchroniseLe;

  /// Le dernier état du serveur, avec les gestes qui ne lui sont pas encore parvenus.
  final List<Envoi> envois;

  /// Null tant que ce téléphone n'a jamais reçu le stock de ce compte.
  final Stock? stock;

  /// Les ventes récentes de ce vendeur.
  final List<Vente> ventes;

  /// Null tant que le serveur ne l'a pas donné.
  final MonArgent? argent;

  /// En minutes, réglé par l'administrateur.
  final int delaiAnnulation;
  final bool horsLigne;
  final bool horlogeDecalee;

  /// Faux tant que ce téléphone n'a jamais reçu les envois de ce compte.
  final bool dejaLu;

  static Iterable<Operation> _attente(List<Operation> operations) =>
      operations.where((operation) => operation.refus == null);

  int get enAttente => _attente(operations).length;
  List<Operation> get refusees => [
    for (final operation in operations)
      if (operation.refus != null) operation,
  ];
}

/// Enregistre chaque geste sur le téléphone, puis l'envoie dès que le serveur répond (F48).
class Synchronisation extends AsyncNotifier<EtatLocal> {
  static const _lot = 50;
  static const _gardees = 20;
  static const _pause = Duration(seconds: 15);

  late BaseLocale _base;
  String? _compte;
  Future<void>? _enCours;
  bool _horsLigne = false;
  bool _horlogeDecalee = false;

  @override
  Future<EtatLocal> build() async {
    _base = await ref.watch(baseLocaleProvider.future);
    _compte = await ref.watch(sessionProvider.future);
    if (_compte == null) return EtatLocal();
    final minuterie = Timer.periodic(_pause, (_) {
      if (_horsLigne || (state.value?.enAttente ?? 0) > 0) synchroniser();
    });
    ref.onDispose(minuterie.cancel);
    // L'envoi d'un compte précédent ne retient pas celui-ci.
    _enCours = null;
    final etat = await _relire();
    unawaited(Future(synchroniser));
    return etat;
  }

  /// Rend l'identifiant de l'opération.
  Future<String> ajouter(
    Nature nature,
    Map<String, dynamic> contenu, {
    Uint8List? photo,
  }) async {
    final operation = Operation.nouvelle(nature, contenu);
    await _base.ajouter(_compte!, operation, photo: photo);
    state = AsyncData(await _relire());
    unawaited(synchroniser());
    return operation.id;
  }

  Future<void> oublierRefus(String id) async {
    await _base.oublierRefus(id);
    state = AsyncData(await _relire());
  }

  Future<void> synchroniser() =>
      _enCours ??= _envoyer().whenComplete(() => _enCours = null);

  Future<void> _envoyer() async {
    final compte = _compte;
    if (compte == null) return;
    try {
      var attente = await _lireAttente(compte);
      do {
        final depot = ref.read(depotSynchronisationProvider);
        final lot = attente.take(_lot).toList();
        for (final operation in lot) {
          final seau = switch (operation.nature) {
            Nature.produitInconnu => 'signalements',
            Nature.versement => 'recus',
            Nature.defectueux => 'defauts',
            Nature.retour => 'retours',
            _ => null,
          };
          if (seau == null) continue;
          final photo = await _base.lireFichier(operation.id);
          if (photo != null) {
            await depot.deposerPhoto(seau, operation.id, photo);
          }
        }
        final reponse = await depot.synchroniser(compte, lot);
        final envoyees = [
          ...await _lireEnvoyees(compte),
          for (final operation in lot)
            if (reponse.refus[operation.id] == null) operation,
        ];
        await _base.recevoir(compte, reponse.refus, {
          'envoyees': [
            for (final operation in envoyees.skip(
              max(0, envoyees.length - _gardees),
            ))
              {...operation.enLigne(), 'contenu': operation.contenu},
          ],
          'receptions': reponse.receptions,
          'stock': reponse.stock,
          'ventes': reponse.ventes,
          'argent': reponse.argent,
          'delai_annulation': reponse.delaiAnnulation,
        });
        _horlogeDecalee = reponse.horlogeDecalee;
        // Un geste a pu s'ajouter pendant l'envoi.
        attente = await _lireAttente(compte);
      } while (attente.isNotEmpty);
      _horsLigne = false;
      await _base.garder(
        compte,
        'synchronise_le',
        DateTime.now().toIso8601String(),
      );
    } on CompteFerme {
      _horsLigne = true;
      if (ref.mounted) ref.invalidate(compteProvider);
    } on Exception {
      _horsLigne = true;
    }
    if (ref.mounted && compte == _compte) state = AsyncData(await _relire());
  }

  Future<List<Operation>> _lireAttente(String compte) async => [
    for (final operation in await _base.lireOperations(compte))
      if (operation.refus == null) operation,
  ];

  Future<List<Operation>> _lireEnvoyees(String compte) async => [
    for (final ligne
        in await _base.lire(compte, 'envoyees') as List? ?? const [])
      Operation.depuisLigne(ligne as Map<String, dynamic>),
  ];

  Future<EtatLocal> _relire() async {
    final compte = _compte!;
    final receptions = await _base.lire(compte, 'receptions') as List?;
    final stock = await _base.lire(compte, 'stock') as Map<String, dynamic>?;
    final ventes = await _base.lire(compte, 'ventes') as List?;
    final argent = await _base.lire(compte, 'argent') as Map<String, dynamic>?;
    final synchroniseLe = await _base.lire(compte, 'synchronise_le') as String?;
    return EtatLocal(
      envoyees: await _lireEnvoyees(compte),
      synchroniseLe: synchroniseLe == null
          ? null
          : DateTime.parse(synchroniseLe),
      references: {
        for (final envoi in receptions ?? const [])
          (envoi as Map)['id'] as String: envoi['reference'] as String,
      },
      numeros: {
        for (final vente in ventes ?? const [])
          if ((vente as Map)['numero'] case final int numero)
            vente['id'] as String: numero,
      },
      descriptions: {
        for (final modele in stock?['modeles'] as List? ?? const [])
          if ((modele as Map)['description'] case final String description
              when description.isNotEmpty)
            modele['modele'] as String: description,
      },
      argentRecu: argent == null ? null : MonArgent.depuisLigne(argent),
      ventesRecues: [
        for (final vente in ventes ?? const [])
          Vente.depuisLigne(vente as Map<String, dynamic>),
      ],
      delaiAnnulation:
          await _base.lire(compte, 'delai_annulation') as int? ?? 15,
      operations: await _base.lireOperations(compte),
      recus: [
        for (final envoi in receptions ?? const [])
          Envoi.depuisLigne(envoi as Map<String, dynamic>),
      ],
      stockRecu: stock == null ? null : Stock.depuisLigne(stock),
      horsLigne: _horsLigne,
      horlogeDecalee: _horlogeDecalee,
      dejaLu: receptions != null,
    );
  }
}

final synchronisationProvider =
    AsyncNotifierProvider<Synchronisation, EtatLocal>(Synchronisation.new);
