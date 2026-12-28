import '../../core/operation.dart';

String ecrireRecus(int recus, int attendus) =>
    '$recus ${recus > 1 ? 'reçus' : 'reçu'} sur $attendus';

class Ligne {
  const Ligne({
    required this.modele,
    required this.nom,
    required this.parUnite,
    required this.attendue,
    required this.recue,
    required this.codes,
  });

  factory Ligne.depuisLigne(Map<String, dynamic> ligne) => Ligne(
    modele: ligne['modele'] as String,
    nom: ligne['nom'] as String,
    parUnite: ligne['par_unite'] as bool,
    attendue: ligne['attendue'] as int,
    recue: ligne['recue'] as int,
    codes: (ligne['codes'] as List).cast(),
  );

  final String modele;
  final String nom;

  /// Vrai pour un téléphone, suivi un par un ; faux pour un accessoire, compté.
  final bool parUnite;
  final int attendue;
  final int recue;

  /// Codes des boîtes, en majuscules.
  final List<String> codes;

  Ligne _recevoir(int quantite) => Ligne(
    modele: modele,
    nom: nom,
    parUnite: parUnite,
    attendue: attendue,
    recue: recue + quantite,
    codes: codes,
  );
}

class Telephone {
  const Telephone({
    required this.code,
    required this.modele,
    required this.recu,
    this.libre = false,
    this.imeis = const [],
  });

  factory Telephone.depuisLigne(Map<String, dynamic> ligne) => Telephone(
    code: ligne['code'] as String,
    modele: ligne['modele'] as String,
    recu: ligne['recu'] as bool,
    libre: ligne['libre'] as bool,
    imeis: (ligne['imeis'] as List).cast(),
  );

  final String code;
  final String modele;
  final bool recu;

  /// Porte une étiquette préparée à l'avance : elle redevient sans modèle si on annule.
  final bool libre;
  final List<String> imeis;

  Telephone _avec({bool? recu, List<String>? imeis}) => Telephone(
    code: code,
    modele: modele,
    recu: recu ?? this.recu,
    libre: libre,
    imeis: imeis ?? this.imeis,
  );
}

class Envoi {
  const Envoi({
    required this.id,
    required this.reference,
    required this.date,
    required this.lignes,
    required this.telephones,
  });

  factory Envoi.depuisLigne(Map<String, dynamic> ligne) => Envoi(
    id: ligne['id'] as String,
    reference: ligne['reference'] as String,
    date: DateTime.parse(ligne['date_envoi'] as String),
    lignes: [
      for (final l in ligne['lignes'] as List)
        Ligne.depuisLigne(l as Map<String, dynamic>),
    ],
    telephones: {
      for (final t in ligne['telephones'] as List)
        (t as Map)['code'] as String: Telephone.depuisLigne(t.cast()),
    },
  );

  final String id;
  final String reference;
  final DateTime date;
  final List<Ligne> lignes;
  final Map<String, Telephone> telephones;

  int recuDe(Ligne ligne) => ligne.parUnite
      ? telephones.values
            .where((t) => t.recu && t.modele == ligne.modele)
            .length
      : ligne.recue;

  int get attendu => lignes.fold(0, (total, l) => total + l.attendue);
  int get recu => lignes.fold(0, (total, l) => total + recuDe(l));

  Ligne? ligneDe(String? modele) =>
      lignes.where((ligne) => ligne.modele == modele).firstOrNull;

  /// L'envoi tel que le serveur le rendra une fois ces opérations appliquées.
  Envoi avec(Iterable<Operation> operations) {
    final connus = {...telephones};
    var compte = lignes;
    for (final Operation(:nature, :contenu) in operations) {
      final code = contenu['code'] as String?;
      final telephone = connus[code];
      if (nature != Nature.imeis && contenu['envoi'] != id) continue;
      switch (nature) {
        case Nature.telephoneRecu:
          final modele = telephone?.modele ?? contenu['modele'] as String?;
          // Le serveur ne connaît plus ce téléphone : c'est à lui de répondre.
          if (modele == null) continue;
          connus[code!] =
              telephone?._avec(recu: true) ??
              Telephone(code: code, modele: modele, recu: true, libre: true);
        case Nature.receptionAnnulee:
          if (telephone == null) continue;
          telephone.libre
              ? connus.remove(code)
              : connus[code!] = telephone._avec(recu: false);
        case Nature.accessoiresRecus:
          compte = [
            for (final ligne in compte)
              ligne.modele == contenu['modele']
                  ? ligne._recevoir(contenu['quantite'] as int)
                  : ligne,
          ];
        case Nature.imeis:
          if (telephone == null) continue;
          connus[code!] = telephone._avec(
            imeis: (contenu['imeis'] as List).cast(),
          );
      }
    }
    return Envoi(
      id: id,
      reference: reference,
      date: date,
      lignes: compte,
      telephones: connus,
    );
  }
}
