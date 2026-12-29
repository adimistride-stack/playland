import '../../core/operation.dart';
import '../reception/envoi.dart';
import '../reception/lecture.dart';
import 'vente.dart';

class Produit {
  const Produit({
    required this.modele,
    required this.nom,
    required this.parUnite,
    required this.photo,
    required this.prix,
    required this.codes,
    required this.quantite,
    required this.telephones,
    this.marque = '',
    this.description = '',
    this.categorie = '',
    this.seuil,
    this.fiches = const {},
    this.prixTelephones = const {},
  });

  factory Produit.depuisLigne(Map<String, dynamic> ligne) => Produit(
    modele: ligne['modele'] as String,
    nom: ligne['nom'] as String,
    parUnite: ligne['par_unite'] as bool,
    photo: ligne['photo'] as String?,
    prix: ligne['prix'] as num?,
    codes: (ligne['codes'] as List).cast(),
    quantite: ligne['quantite'] as int,
    marque: ligne['marque'] as String? ?? '',
    description: ligne['description'] as String? ?? '',
    categorie: ligne['categorie'] as String? ?? '',
    seuil: ligne['seuil'] as int?,
    fiches: (ligne['fiches'] as Map? ?? const {}).cast(),
    prixTelephones: (ligne['prix_telephones'] as Map? ?? const {}).cast(),
    telephones: {
      for (final t in ligne['telephones'] as List)
        (t as Map)['code'] as String: (t['imeis'] as List).cast(),
    },
  );

  final String modele;

  /// Sans la marque, comme dans les listes.
  final String nom;
  final String marque;

  /// « 128 Go · Titane bleu ».
  final String description;
  final bool parUnite;
  final String? photo;

  /// Dans la devise de la boutique. Null si le prix ou un taux de change manque.
  final num? prix;
  final List<String> codes;
  final int quantite;

  /// Les IMEI de chaque téléphone en stock, par code d'étiquette.
  final Map<String, List<String>> telephones;

  /// « Batterie 76 %, BG », par code d'étiquette, pour les téléphones décrits.
  final Map<String, String> fiches;

  /// Le prix propre à un téléphone, par code d'étiquette ; il dépend de son état.
  final Map<String, num> prixTelephones;

  /// Le prix de ce téléphone, sinon celui du modèle.
  num? prixDe(String? code) => prixTelephones[code] ?? prix;

  /// « Téléphones / Smartphones ».
  final String categorie;

  /// Réglé par l'administrateur (F31) ; null sans alerte.
  final int? seuil;

  /// Ce que la recherche compare : la marque se tape aussi.
  String get designation => '$marque $nom'.trim();

  /// « chargeurs » pour « Accessoires / Chargeurs » ; vide sans catégorie.
  String get famille => categorie.split(' / ').last.toLowerCase();

  int get disponible => parUnite ? telephones.length : quantite;

  bool get faible => seuil != null && disponible < seuil!;

  Produit _avec({int? quantite, Map<String, List<String>>? telephones}) =>
      Produit(
        modele: modele,
        nom: nom,
        marque: marque,
        description: description,
        parUnite: parUnite,
        photo: photo,
        prix: prix,
        codes: codes,
        categorie: categorie,
        seuil: seuil,
        fiches: fiches,
        prixTelephones: prixTelephones,
        quantite: quantite ?? this.quantite,
        telephones: telephones ?? this.telephones,
      );
}

/// Un article à vendre ; `code` désigne le téléphone.
typedef Article = ({Produit produit, String? code});

class Stock {
  const Stock({
    required this.devise,
    required this.decimales,
    required this.produits,
    required this.vendus,
  });

  factory Stock.depuisLigne(Map<String, dynamic> ligne) => Stock(
    devise: ligne['devise'] as String,
    decimales: ligne['decimales'] as int,
    produits: [
      for (final p in ligne['modeles'] as List)
        Produit.depuisLigne(p as Map<String, dynamic>),
    ],
    vendus: {...(ligne['vendus'] as List).cast()},
  );

  final String devise;
  final int decimales;
  final List<Produit> produits;

  /// Téléphones vendus récemment dans cette boutique.
  final Set<String> vendus;

  Produit? produitDe(String? modele) =>
      produits.where((p) => p.modele == modele).firstOrNull;

  Produit? porteur(String code) =>
      produits.where((p) => p.telephones.containsKey(code)).firstOrNull;

  Iterable<Produit> get faibles => produits.where((p) => p.faible);

  /// Les catégories présentes, chaque principale comprise.
  List<String> get categories => {
    for (final Produit(:categorie) in produits)
      if (categorie.isNotEmpty) ...[categorie.split(' / ').first, categorie],
  }.toList()..sort();

  /// F30 : le stock d'une catégorie, filtré par le nom d'un modèle, un code ou un IMEI. Seuls les
  /// téléphones qui répondent à la recherche restent listés.
  List<({Produit produit, Map<String, List<String>> telephones})> consulter(
    String recherche, [
    String? categorie,
  ]) {
    final cherche = recherche.trim().toUpperCase();
    return [
      for (final produit in produits)
        if (categorie == null ||
            produit.categorie == categorie ||
            produit.categorie.startsWith('$categorie / '))
          if (produit.designation.toUpperCase().contains(cherche) ||
              produit.codes.any((boite) => memeBoite(boite, cherche)))
            (produit: produit, telephones: produit.telephones)
          else if ({
                for (final MapEntry(key: code, value: imeis)
                    in produit.telephones.entries)
                  if ([code, ...imeis].any((texte) => texte.contains(cherche)))
                    code: imeis,
              }
              case final trouves when trouves.isNotEmpty)
            (produit: produit, telephones: trouves),
    ];
  }

  /// Ce qu'il est advenu d'un téléphone cherché qui n'est pas en rayon (F29).
  List<String> ailleurs(String recherche, List<Envoi> envois) {
    final cherche = recherche.trim().toUpperCase();
    if (cherche.length < 4) return const [];
    return [
      for (final code in vendus)
        if (code.contains(cherche)) '$code : vendu',
      for (final envoi in envois)
        for (final telephone in envoi.telephones.values)
          if (!telephone.recu &&
              porteur(telephone.code) == null &&
              !vendus.contains(telephone.code) &&
              [
                telephone.code,
                ...telephone.imeis,
              ].any((texte) => texte.contains(cherche)))
            '${telephone.code} : en transit, envoi ${envoi.reference}',
    ];
  }

  /// Le stock tel que le serveur le rendra une fois ces opérations appliquées. `ventes` : celles
  /// qu'il a déjà, pour remettre en rayon ce qu'une annulation en attente rend.
  Stock avec(
    Iterable<Operation> operations,
    List<Envoi> envois, [
    List<Vente> ventes = const [],
  ]) {
    final apres = {for (final produit in produits) produit.modele: produit};
    final partis = {...vendus};

    void compter(String? modele, int quantite) {
      if (apres[modele] case final produit?) {
        apres[produit.modele] = produit._avec(
          quantite: produit.quantite + quantite,
        );
      }
    }

    void sortir(String? code) {
      for (final produit in apres.values.toList()) {
        if (!produit.telephones.containsKey(code)) continue;
        apres[produit.modele] = produit._avec(
          telephones: {...produit.telephones}..remove(code),
        );
      }
    }

    final attendues = {
      for (final operation in operations)
        if (operation.nature == Nature.vente) operation.id,
    };
    final annulees = {
      for (final operation in operations)
        if (operation.nature == Nature.annulation)
          operation.contenu['vente'] as String,
    };

    for (final Operation(:id, :nature, :contenu) in operations) {
      // Faite puis annulée avant tout envoi : le stock n'a pas bougé.
      if (nature == Nature.vente && annulees.contains(id)) continue;
      final code = contenu['code'] as String?;
      switch (nature) {
        case Nature.telephoneRecu:
          final envoi = envois
              .where((e) => e.id == contenu['envoi'])
              .firstOrNull;
          final modele =
              envoi?.telephones[code]?.modele ?? contenu['modele'] as String?;
          if (apres[modele] case final produit?) {
            apres[produit.modele] = produit._avec(
              telephones: {...produit.telephones, code!: const []},
            );
          }
        case Nature.receptionAnnulee:
          sortir(code);
        case Nature.accessoiresRecus:
          compter(contenu['modele'] as String?, contenu['quantite'] as int);
        case Nature.imeis:
          for (final produit in apres.values.toList()) {
            if (!produit.telephones.containsKey(code)) continue;
            apres[produit.modele] = produit._avec(
              telephones: {
                ...produit.telephones,
                code!: (contenu['imeis'] as List).cast(),
              },
            );
          }
        case Nature.vente:
          for (final article in contenu['articles'] as List) {
            final vendu = (article as Map)['code'] as String?;
            if (vendu == null) {
              compter(
                article['modele'] as String?,
                -(article['quantite'] as int),
              );
            } else {
              sortir(vendu);
              partis.add(vendu);
            }
          }
        case Nature.annulation:
          if (attendues.contains(contenu['vente'])) break;
          final vente = ventes
              .where((v) => v.id == contenu['vente'] && !v.annulee)
              .firstOrNull;
          for (final ligne in vente?.lignes ?? const <LigneVendue>[]) {
            if (ligne.code case final rendu?) {
              partis.remove(rendu);
              if (apres[ligne.modele] case final produit?) {
                apres[produit.modele] = produit._avec(
                  telephones: {...produit.telephones, rendu: const []},
                );
              }
            } else {
              compter(ligne.modele, ligne.quantite);
            }
          }
        case Nature.retour:
          partis.remove(code);
        case Nature.defectueux:
          if (code == null) {
            compter(
              contenu['modele'] as String?,
              -(contenu['quantite'] as int),
            );
          } else {
            sortir(code);
          }
        // Un inventaire ne change rien tant que l'administrateur n'a pas décidé.
        case Nature.produitInconnu ||
            Nature.receptionCloturee ||
            Nature.versement ||
            Nature.inventaire:
          break;
      }
    }
    return Stock(
      devise: devise,
      decimales: decimales,
      produits: apres.values.toList(),
      vendus: partis,
    );
  }

  /// Lit un prix saisi, avec une virgule ou des espaces. Null s'il ne convient pas à la devise.
  num? lireMontant(String saisie) {
    final texte = saisie.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
    final motif = decimales == 0
        ? r'^\d{1,11}$'
        : '^\\d{1,11}(\\.\\d{1,$decimales})?\$';
    if (!RegExp(motif).hasMatch(texte)) return null;
    final montant = num.parse(texte);
    return montant > 0 ? montant : null;
  }

  String ecrire(num montant) => ecrireMontant(montant, decimales, devise);

  /// Le prix d'un modèle dans les listes : « 90 000 FCFA », ou « dès 60 000 FCFA » quand ses
  /// téléphones n'ont pas tous le même. Null sans aucun prix.
  String? ecrirePrix(Produit produit) {
    final prix = {
      if (produit.telephones.isEmpty) ?produit.prix,
      for (final code in produit.telephones.keys) ?produit.prixDe(code),
    }.toList()..sort();
    if (prix.isEmpty) return null;
    return prix.length == 1 ? ecrire(prix.first) : 'dès ${ecrire(prix.first)}';
  }
}

/// Le franc CFA s'écrit « FCFA », que sa devise soit XAF ou XOF.
String nomDevise(String devise) =>
    devise == 'XAF' || devise == 'XOF' ? 'FCFA' : devise;

/// « 393 600 FCFA », avec des espaces qui ne se coupent pas en fin de ligne.
String ecrireMontant(num montant, int decimales, String devise) {
  final [entiers, ...fraction] = montant.toStringAsFixed(decimales).split('.');
  final groupes = entiers.replaceAllMapped(
    RegExp(r'\d(?=(\d{3})+$)'),
    (chiffre) => '${chiffre[0]}\u00a0',
  );
  return '${[groupes, ...fraction].join(',')}\u00a0${nomDevise(devise)}';
}

/// Ce que désigne un code lu pour vendre (F21, F22).
sealed class LectureVente {
  const LectureVente();
}

class AVendre extends LectureVente {
  const AVendre(this.article);
  final Article article;
}

/// La boîte d'un téléphone : reste à dire lequel.
class TelephoneAChoisir extends LectureVente {
  const TelephoneAChoisir(this.produit);
  final Produit produit;
}

class Refuse extends LectureVente {
  const Refuse(this.motif);
  final String motif;
}

LectureVente interpreterVente(String saisie, Stock stock) {
  final code = saisie.trim().toUpperCase();
  if (stock.porteur(code) case final produit?) {
    return AVendre((produit: produit, code: code));
  }
  if (stock.vendus.contains(code)) return Refuse('$code est déjà vendu.');
  for (final produit in stock.produits) {
    for (final MapEntry(key: etiquette, value: imeis)
        in produit.telephones.entries) {
      if (imeis.contains(code)) {
        return AVendre((produit: produit, code: etiquette));
      }
    }
    if (!produit.codes.any((boite) => memeBoite(boite, code))) continue;
    if (produit.disponible <= 0) {
      return Refuse('${produit.nom} n\'est plus en stock.');
    }
    return produit.parUnite
        ? TelephoneAChoisir(produit)
        : AVendre((produit: produit, code: null));
  }
  return Refuse(
    '$code n\'est pas dans votre stock : inconnu, pas encore reçu, ou d\'un autre point de vente.',
  );
}
