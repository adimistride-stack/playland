import '../../core/operation.dart';
import 'stock.dart';

/// Les noms sont ceux que la base du serveur attend.
enum Paiement {
  especes('especes', 'Espèces'),
  orangeMoney('orange_money', 'Orange Money'),
  mtnMomo('mtn_momo', 'MTN MoMo'),
  wave('wave', 'Wave'),
  autre('autre', 'Autre');

  const Paiement(this.code, this.libelle);

  final String code;
  final String libelle;

  static Paiement? depuis(Object? code) =>
      values.where((p) => p.code == code).firstOrNull;
}

class LigneVendue {
  const LigneVendue({
    required this.modele,
    required this.nom,
    required this.code,
    required this.quantite,
    required this.prix,
    this.prixAffiche,
    this.decision,
    this.reponse,
    this.retourne = false,
  });

  factory LigneVendue.depuisLigne(Map<String, dynamic> ligne) => LigneVendue(
    modele: ligne['modele'] as String,
    nom: ligne['nom'] as String,
    code: ligne['code'] as String?,
    quantite: ligne['quantite'] as int,
    prix: ligne['prix'] as num,
    prixAffiche: ligne['prix_affiche'] as num?,
    decision: ligne['decision'] as String?,
    reponse: ligne['reponse'] as String?,
    retourne: ligne['retourne'] as bool? ?? false,
  );

  final String modele;
  final String nom;
  final String? code;
  final int quantite;
  final num prix;

  /// Renseigné quand le prix a été négocié.
  final num? prixAffiche;

  /// `confirme`, `conteste`, ou null tant que l'administrateur n'a pas répondu.
  final String? decision;
  final String? reponse;

  /// Le client l'a rapporté (F32).
  final bool retourne;

  LigneVendue rendue() => LigneVendue(
    modele: modele,
    nom: nom,
    code: code,
    quantite: quantite,
    prix: prix,
    prixAffiche: prixAffiche,
    decision: decision,
    reponse: reponse,
    retourne: true,
  );
}

/// Une vente du vendeur, envoyée ou non.
class Vente {
  const Vente({
    required this.id,
    required this.faiteLe,
    required this.paiement,
    required this.lignes,
    this.numero,
    this.annulee = false,
    this.enAttente = false,
  });

  factory Vente.depuisLigne(Map<String, dynamic> ligne) => Vente(
    id: ligne['id'] as String,
    faiteLe: DateTime.parse(ligne['faite_le'] as String),
    paiement: Paiement.depuis(ligne['paiement']),
    annulee: ligne['annulee'] as bool,
    numero: ligne['numero'] as int?,
    lignes: [
      for (final l in ligne['lignes'] as List)
        LigneVendue.depuisLigne(l as Map<String, dynamic>),
    ],
  );

  final String id;

  /// Donné par le serveur : null tant que la vente n'est pas partie.
  final int? numero;
  final DateTime faiteLe;
  final Paiement? paiement;
  final List<LigneVendue> lignes;
  final bool annulee;
  final bool enAttente;

  /// « V-2839 », ou null avant l'envoi.
  String? get reference => numero == null ? null : 'V-$numero';

  num get total => lignes.fold(0, (total, l) => total + l.prix * l.quantite);

  /// Le serveur reste juge : ceci ne sert qu'à montrer le bouton.
  bool annulable(int delai, DateTime maintenant) =>
      !annulee &&
      !lignes.any((l) => l.retourne) &&
      maintenant.difference(faiteLe) <= Duration(minutes: delai);

  Vente _rendre(String code) => Vente(
    id: id,
    numero: numero,
    faiteLe: faiteLe,
    paiement: paiement,
    annulee: annulee,
    enAttente: enAttente,
    lignes: [for (final l in lignes) l.code == code ? l.rendue() : l],
  );

  Vente _annuler() => Vente(
    id: id,
    numero: numero,
    faiteLe: faiteLe,
    paiement: paiement,
    lignes: lignes,
    annulee: true,
    enAttente: enAttente,
  );
}

/// Les ventes du serveur et celles qui attendent, la plus récente d'abord. `stock` : celui que le
/// serveur a donné, qui nomme encore ce que les ventes en attente ont pris.
List<Vente> ventesAvec(
  List<Vente> recues,
  Stock? stock,
  Iterable<Operation> attente,
) {
  final ventes = {for (final vente in recues) vente.id: vente};
  for (final Operation(:id, :nature, :contenu, :faiteLe) in attente) {
    if (nature == Nature.vente) {
      ventes[id] = Vente(
        id: id,
        faiteLe: faiteLe,
        paiement: Paiement.depuis(contenu['paiement']),
        enAttente: true,
        lignes: [
          for (final article in (contenu['articles'] as List).cast<Map>())
            () {
              final code = article['code'] as String?;
              final produit = code == null
                  ? stock?.produitDe(article['modele'] as String?)
                  : stock?.porteur(code);
              return LigneVendue(
                modele: produit?.modele ?? article['modele'] as String? ?? '',
                nom: produit?.nom ?? code ?? 'Article',
                code: code,
                quantite: article['quantite'] as int? ?? 1,
                prix: article['prix'] as num,
                prixAffiche: article['prix_affiche'] as num?,
              );
            }(),
        ],
      );
    } else if (nature == Nature.annulation) {
      final cible = contenu['vente'];
      if (ventes[cible] case final vente?) ventes[vente.id] = vente._annuler();
    } else if (nature == Nature.retour) {
      final code = contenu['code'] as String;
      final vendue =
          ventes.values
              .where(
                (v) =>
                    !v.annulee &&
                    v.lignes.any((l) => l.code == code && !l.retourne),
              )
              .toList()
            ..sort((a, b) => b.faiteLe.compareTo(a.faiteLe));
      if (vendue.firstOrNull case final vente?) {
        ventes[vente.id] = vente._rendre(code);
      }
    }
  }
  return ventes.values.toList()..sort((a, b) => b.faiteLe.compareTo(a.faiteLe));
}
