import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../connexion/depot_comptes.dart';
import 'stock.dart';

class LignePanier {
  LignePanier({
    required this.modele,
    required this.nom,
    required this.code,
    required this.quantite,
    required this.prixAffiche,
    required this.prix,
    this.motif = '',
    Object? cle,
  }) : cle = cle ?? Object();

  /// La même ligne avant et après un changement de prix.
  final Object cle;

  final String modele;
  final String nom;

  /// L'étiquette du téléphone ; null pour un accessoire.
  final String? code;
  final int quantite;

  /// Celui du catalogue, vu par le vendeur.
  final num prixAffiche;

  /// Celui que le client paie ; null tant que la saisie ne donne pas un montant.
  final num? prix;
  final String motif;

  bool get negocie => prix != prixAffiche;

  /// Un prix négocié ne part pas sans motif.
  bool get complete => prix != null && (!negocie || motif.trim().isNotEmpty);

  LignePanier auPrix(num? prix, String motif) => LignePanier(
    modele: modele,
    nom: nom,
    code: code,
    quantite: quantite,
    prixAffiche: prixAffiche,
    prix: prix,
    motif: motif,
    cle: cle,
  );

  /// Faux quand le dernier stock connu ne l'a plus.
  bool enStock(Stock stock) => code == null
      ? (stock.produitDe(modele)?.quantite ?? 0) >= quantite
      : stock.porteur(code!) != null;

  Map<String, dynamic> enLigne() => {
    if (code == null) ...{'modele': modele, 'quantite': quantite},
    'code': ?code,
    'prix': prix,
    if (negocie) ...{'prix_affiche': prixAffiche, 'motif': motif.trim()},
  };
}

/// Ce que le client présent achète. Perdu si l'application se ferme, vidé si le compte change.
class Panier extends Notifier<List<LignePanier>> {
  @override
  List<LignePanier> build() {
    ref.watch(sessionProvider.select((session) => session.value));
    return const [];
  }

  int quantiteDe(String modele) => state
      .where((l) => l.modele == modele)
      .fold(0, (total, l) => total + l.quantite);

  bool contient(String code) => state.any((l) => l.code == code);

  void ajouter(LignePanier ligne) => state = [...state, ligne];

  void changer(LignePanier ligne) => state = [
    for (final autre in state) autre.cle == ligne.cle ? ligne : autre,
  ];

  void retirer(LignePanier ligne) => state = [
    for (final autre in state)
      if (autre.cle != ligne.cle) autre,
  ];

  void vider() => state = const [];
}

final panierProvider = NotifierProvider<Panier, List<LignePanier>>(Panier.new);

num totalDe(List<LignePanier> lignes) => lignes.fold(
  0,
  (total, l) => total + (l.prix ?? l.prixAffiche) * l.quantite,
);

String ecrireArticles(List<LignePanier> lignes) {
  final nombre = lignes.fold(0, (total, l) => total + l.quantite);
  return nombre > 1 ? '$nombre articles' : '1 article';
}
