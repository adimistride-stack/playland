import '../../core/operation.dart';
import 'synchronisation.dart';

/// « V-2842 », « VR-0183 », « INV-0042 ».
String reference(String prefixe, int numero) =>
    '$prefixe-${'$numero'.padLeft(4, '0')}';

/// Une ligne de la planche 11.
typedef Geste = ({
  Nature nature,
  String titre,
  String detail,
  DateTime faiteLe,
});

/// Les opérations telles que le vendeur les nomme, la plus récente d'abord. Les gestes d'une
/// réception ne font qu'une ligne par envoi.
List<Geste> resumer(Iterable<Operation> operations, EtatLocal etat) {
  final gestes = <Geste>[];
  final receptions = <String, List<Operation>>{};

  String vente(String prefixe, Object? id) => switch (etat.numeros[id]) {
    final numero? => '$prefixe ${reference('V', numero)}',
    null => prefixe,
  };
  String articles(int nombre) => nombre > 1 ? '$nombre articles' : '1 article';

  for (final operation in operations) {
    final Operation(:id, :nature, :contenu, :faiteLe) = operation;
    final (String titre, String detail) ligne;
    switch (nature) {
      case Nature.telephoneRecu ||
          Nature.receptionAnnulee ||
          Nature.accessoiresRecus ||
          Nature.produitInconnu ||
          Nature.receptionCloturee:
        (receptions[contenu['envoi'] as String] ??= []).add(operation);
        continue;
      case Nature.vente:
        final noms = [
          for (final v in etat.ventes)
            if (v.id == id)
              for (final l in v.lignes) l.nom,
        ];
        ligne = (
          vente('Vente', id),
          noms.length == 1
              ? noms.single
              : articles((contenu['articles'] as List).length),
        );
      case Nature.annulation:
        ligne = (vente('Annulation', contenu['vente']), 'Vente annulée');
      case Nature.versement:
        ligne = (
          'Versement',
          etat.argent?.ecrire(
                contenu['montant'] as num,
                contenu['devise'] as String,
              ) ??
              '${contenu['montant']} ${contenu['devise']}',
        );
      case Nature.retour:
        ligne = ('Retour client', contenu['code'] as String);
      case Nature.defectueux:
        ligne = (
          'Article défectueux',
          contenu['code'] as String? ??
              etat.stock?.produitDe(contenu['modele'] as String?)?.nom ??
              articles(contenu['quantite'] as int),
        );
      case Nature.inventaire:
        final comptes =
            (contenu['telephones'] as List).length +
            (contenu['accessoires'] as List).fold<int>(
              0,
              (total, a) => total + (a as Map)['quantite'] as int,
            );
        ligne = (
          switch (contenu['numero']) {
            final int numero => 'Inventaire ${reference('INV', numero)}',
            _ => 'Inventaire',
          },
          articles(comptes),
        );
      case Nature.imeis:
        ligne = ('IMEI', contenu['code'] as String);
    }
    gestes.add((
      nature: nature,
      titre: ligne.$1,
      detail: ligne.$2,
      faiteLe: faiteLe,
    ));
  }

  for (final MapEntry(key: envoi, value: recues) in receptions.entries) {
    final nombre = recues.fold(
      0,
      (total, o) =>
          total +
          switch (o.nature) {
            Nature.telephoneRecu => 1,
            Nature.receptionAnnulee => -1,
            Nature.accessoiresRecus => o.contenu['quantite'] as int,
            _ => 0,
          },
    );
    gestes.add((
      nature: Nature.accessoiresRecus,
      titre: ['Réception', ?etat.references[envoi]].join(' '),
      detail: nombre > 0 ? articles(nombre) : recues.last.nature.libelle,
      faiteLe: recues.last.faiteLe,
    ));
  }
  return gestes..sort((a, b) => b.faiteLe.compareTo(a.faiteLe));
}
