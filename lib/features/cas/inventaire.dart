import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/base_locale.dart';
import '../connexion/depot_comptes.dart';
import '../vente/stock.dart';

/// Ce que le vendeur a compté jusqu'ici, gardé sur le téléphone tant qu'il n'est pas envoyé.
class Comptage {
  const Comptage({this.telephones = const {}, this.accessoires = const {}});

  factory Comptage.depuisLigne(Map<String, dynamic> ligne) => Comptage(
    telephones: {...(ligne['telephones'] as List).cast()},
    accessoires: (ligne['accessoires'] as Map).cast(),
  );

  /// Les codes d'étiquette lus.
  final Set<String> telephones;

  /// La quantité comptée, par modèle.
  final Map<String, int> accessoires;

  Map<String, dynamic> enLigne() => {
    'telephones': telephones.toList(),
    'accessoires': accessoires,
  };
}

/// Une quantité ou un téléphone qui ne correspond pas au stock attendu (F34).
typedef Ecart = ({String nom, String detail});

List<Ecart> comparer(Comptage comptage, Stock stock) {
  final attendus = {
    for (final produit in stock.produits)
      for (final code in produit.telephones.keys) code: produit.nom,
  };
  return [
    for (final MapEntry(key: code, value: nom) in attendus.entries)
      if (!comptage.telephones.contains(code))
        (nom: nom, detail: '$code : manquant'),
    for (final code in comptage.telephones)
      if (!attendus.containsKey(code))
        (nom: code, detail: 'Pas attendu dans votre stock'),
    for (final produit in stock.produits)
      if (!produit.parUnite)
        if (comptage.accessoires[produit.modele] case final compte?
            when compte != produit.quantite)
          (
            nom: produit.nom,
            detail: 'Attendu ${produit.quantite}, compté $compte',
          ),
  ];
}

class Inventaire extends AsyncNotifier<Comptage> {
  late BaseLocale _base;
  String? _compte;

  @override
  Future<Comptage> build() async {
    _base = await ref.watch(baseLocaleProvider.future);
    _compte = await ref.watch(sessionProvider.future);
    final ligne = _compte == null
        ? null
        : await _base.lire(_compte!, 'inventaire') as Map<String, dynamic>?;
    return ligne == null ? const Comptage() : Comptage.depuisLigne(ligne);
  }

  Future<void> garder(Comptage comptage) async {
    state = AsyncData(comptage);
    await _base.garder(_compte!, 'inventaire', comptage.enLigne());
  }
}

final inventaireProvider = AsyncNotifierProvider<Inventaire, Comptage>(
  Inventaire.new,
);
