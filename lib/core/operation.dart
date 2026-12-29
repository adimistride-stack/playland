import 'package:uuid/uuid.dart';

/// Les noms sont ceux que la base du serveur attend.
enum Nature {
  telephoneRecu('telephone_recu', 'Téléphone reçu'),
  receptionAnnulee('reception_annulee', 'Réception annulée'),
  accessoiresRecus('accessoires_recus', 'Accessoires reçus'),
  produitInconnu('produit_inconnu', 'Produit signalé'),
  receptionCloturee('reception_cloturee', 'Réception clôturée'),
  imeis('imeis', 'IMEI'),
  vente('vente', 'Vente'),
  annulation('annulation', 'Annulation'),
  versement('versement', 'Versement'),
  retour('retour', 'Retour client'),
  defectueux('defectueux', 'Produit défectueux'),
  inventaire('inventaire', 'Inventaire');

  const Nature(this.code, this.libelle);

  final String code;
  final String libelle;
}

/// Un geste du vendeur, gardé sur le téléphone jusqu'à la réponse du serveur.
class Operation {
  const Operation({
    required this.id,
    required this.nature,
    required this.contenu,
    required this.faiteLe,
    this.refus,
  });

  /// L'identifiant naît ici : renvoyée après une coupure, l'opération ne compte qu'une fois.
  Operation.nouvelle(this.nature, this.contenu)
    : id = const Uuid().v4(),
      faiteLe = DateTime.now().toUtc(),
      refus = null;

  factory Operation.depuisLigne(Map<String, dynamic> ligne) => Operation(
    id: ligne['id'] as String,
    nature: Nature.values.firstWhere((n) => n.code == ligne['nature']),
    contenu: ligne['contenu'] as Map<String, dynamic>,
    faiteLe: DateTime.parse(ligne['faite_le'] as String),
    refus: ligne['refus'] as String?,
  );

  final String id;
  final Nature nature;
  final Map<String, dynamic> contenu;
  final DateTime faiteLe;

  /// Motif du serveur ; null tant que l'opération attend.
  final String? refus;

  Map<String, dynamic> enLigne() => {
    'id': id,
    'nature': nature.code,
    'contenu': contenu,
    'faite_le': faiteLe.toIso8601String(),
  };
}
