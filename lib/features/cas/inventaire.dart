import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/base_locale.dart';
import '../connexion/depot_comptes.dart';
import '../vente/elements.dart';
import '../vente/stock.dart';

/// Ce que le vendeur a compté jusqu'ici, gardé sur le téléphone tant qu'il n'est pas envoyé.
class Comptage {
  const Comptage({
    this.telephones = const {},
    this.accessoires = const {},
    this.numero,
  });

  factory Comptage.depuisLigne(Map<String, dynamic> ligne) => Comptage(
    telephones: {...(ligne['telephones'] as List).cast()},
    accessoires: (ligne['accessoires'] as Map).cast(),
    numero: ligne['numero'] as int?,
  );

  /// Les codes d'étiquette lus.
  final Set<String> telephones;

  /// La quantité comptée, par modèle.
  final Map<String, int> accessoires;

  /// Réservé sur le serveur : « INV-0042 ». Null tant qu'il n'a pas répondu.
  final int? numero;

  Comptage avec({
    Set<String>? telephones,
    Map<String, int>? accessoires,
    int? numero,
  }) => Comptage(
    telephones: telephones ?? this.telephones,
    accessoires: accessoires ?? this.accessoires,
    numero: numero ?? this.numero,
  );

  Map<String, dynamic> enLigne() => {
    'telephones': telephones.toList(),
    'accessoires': accessoires,
    'numero': ?numero,
  };
}

/// Une ligne du contrôle des quantités. `produit` est null pour un code non attendu.
typedef Controle = ({Produit? produit, String nom, int attendu, int? compte});

/// Les modèles en stock, puis les codes lus qui n'y sont pas (F34).
List<Controle> controler(Comptage comptage, Stock stock) {
  final attendus = {
    for (final produit in stock.produits) ...produit.telephones.keys,
  };
  return [
    for (final produit in stock.produits)
      if (produit.disponible > 0 ||
          comptage.accessoires.containsKey(produit.modele))
        (
          produit: produit,
          nom: produit.nom,
          attendu: produit.disponible,
          compte: produit.parUnite
              ? switch (produit.telephones.keys
                    .where(comptage.telephones.contains)
                    .length) {
                  0 => null,
                  final lus => lus,
                }
              : comptage.accessoires[produit.modele],
        ),
    for (final code in comptage.telephones)
      if (!attendus.contains(code))
        (produit: null, nom: code, attendu: 0, compte: 1),
  ];
}

/// L'avertissement de la planche 08, ou null s'il n'y a rien à signaler.
String? avertir(List<Controle> controles) {
  final ecarts = controles
      .where((c) => c.compte != null && c.compte != c.attendu)
      .toList();
  if (ecarts.isEmpty) return null;
  var constat = ecarts.length == 1
      ? '1 modèle ne correspond pas au stock.'
      : '${ecarts.length} modèles ne correspondent pas au stock.';
  if (ecarts case [final seul] when seul.attendu - seul.compte! == 1) {
    final produit = seul.produit!;
    final mot = produit.parUnite
        ? 'téléphone'
        : motPiece(produit.categorie.split(' / ').last.toLowerCase(), 1);
    constat = 'Un $mot manque.';
  }
  return '$constat Vous pouvez recompter ou transmettre l\'écart au responsable.';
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

  /// Demande le numéro de ce comptage, s'il n'en a pas et que le serveur répond.
  Future<void> numeroter() async {
    if ((await future).numero != null || _compte == null) return;
    final numero = await ref.read(reserverNumeroProvider)();
    if (numero != null) await garder(state.requireValue.avec(numero: numero));
  }
}

final inventaireProvider = AsyncNotifierProvider<Inventaire, Comptage>(
  Inventaire.new,
);

/// Remplacé dans les tests, qui n'ont pas de serveur.
final reserverNumeroProvider = Provider<Future<int?> Function()>(
  (ref) => () async {
    try {
      return await Supabase.instance.client
          .rpc<int>('reserver_numero_inventaire')
          .timeout(const Duration(seconds: 10));
    } on Exception {
      // Hors ligne : le serveur numérotera à l'arrivée.
      return null;
    }
  },
);
