import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/base_locale.dart';
import '../connexion/depot_comptes.dart';
import '../reception/envoi.dart';
import 'depot_synchronisation.dart';
import '../../core/operation.dart';

class EtatLocal {
  EtatLocal({
    this.operations = const [],
    List<Envoi> recus = const [],
    this.horsLigne = false,
    this.horlogeDecalee = false,
    this.dejaLu = false,
  }) : envois = [for (final envoi in recus) envoi.avec(_attente(operations))];

  final List<Operation> operations;

  /// Le dernier état du serveur, avec les gestes qui ne lui sont pas encore parvenus.
  final List<Envoi> envois;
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

  Future<void> ajouter(Nature nature, Map<String, dynamic> contenu) async {
    await _base.ajouter(_compte!, Operation.nouvelle(nature, contenu));
    state = AsyncData(await _relire());
    unawaited(synchroniser());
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
        final reponse = await ref
            .read(depotSynchronisationProvider)
            .synchroniser(compte, attente.take(_lot).toList());
        await _base.recevoir(compte, reponse.refus, reponse.receptions);
        _horlogeDecalee = reponse.horlogeDecalee;
        // Un geste a pu s'ajouter pendant l'envoi.
        attente = await _lireAttente(compte);
      } while (attente.isNotEmpty);
      _horsLigne = false;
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

  Future<EtatLocal> _relire() async {
    final compte = _compte!;
    final receptions = await _base.lire(compte, 'receptions') as List?;
    return EtatLocal(
      operations: await _base.lireOperations(compte),
      recus: [
        for (final envoi in receptions ?? const [])
          Envoi.depuisLigne(envoi as Map<String, dynamic>),
      ],
      horsLigne: _horsLigne,
      horlogeDecalee: _horlogeDecalee,
      dejaLu: receptions != null,
    );
  }
}

final synchronisationProvider =
    AsyncNotifierProvider<Synchronisation, EtatLocal>(Synchronisation.new);
