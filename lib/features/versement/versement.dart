import '../../core/operation.dart';
import '../vente/stock.dart';
import '../vente/vente.dart';

/// Les noms sont ceux que la base du serveur attend.
enum Moyen {
  especes('especes', 'Espèces'),
  orangeMoney('orange_money', 'Orange Money'),
  mtnMomo('mtn_momo', 'MTN MoMo'),
  wave('wave', 'Wave'),
  virement('virement', 'Virement'),
  autre('autre', 'Autre');

  const Moyen(this.code, this.libelle);

  final String code;
  final String libelle;
}

enum StatutVersement {
  attente('Pas encore envoyé'),
  declare('En attente de confirmation'),
  confirme('Reçu par votre administrateur'),
  refuse('Refusé');

  const StatutVersement(this.libelle);

  final String libelle;
}

class Versement {
  const Versement({
    required this.id,
    required this.montant,
    required this.devise,
    required this.date,
    required this.moyen,
    required this.statut,
    this.motif,
    this.numero,
  });

  /// Une ligne du serveur, ou le contenu d'une opération qui attend encore.
  factory Versement.depuisLigne(
    Map<String, dynamic> ligne, {
    String? id,
    StatutVersement? statut,
  }) => Versement(
    id: id ?? ligne['id'] as String,
    montant: ligne['montant'] as num,
    devise: ligne['devise'] as String,
    date: DateTime.parse(ligne['date'] as String),
    moyen: Moyen.values.firstWhere((m) => m.code == ligne['moyen']),
    statut: statut ?? StatutVersement.values.byName(ligne['statut'] as String),
    motif: ligne['motif'] as String?,
    numero: ligne['numero'] as int?,
  );

  final String id;
  final num montant;
  final String devise;
  final DateTime date;
  final Moyen moyen;
  final StatutVersement statut;
  final String? motif;

  /// Donné par le serveur : « VR-0183 ».
  final int? numero;
}

/// Null si la saisie n'est pas un montant de cette devise.
num? lireMontant(String saisie, int decimales) {
  final texte = saisie.replaceAll(RegExp(r'\s'), '').replaceAll(',', '.');
  final forme = decimales == 0 ? r'^\d+$' : '^\\d+(\\.\\d{1,$decimales})?\$';
  if (!RegExp(forme).hasMatch(texte)) return null;
  final montant = num.parse(texte);
  return montant > 0 && montant < 1e11 ? montant : null;
}

/// F43, F45 : ce que le vendeur a encaissé et ce qu'il doit, dans la devise de sa boutique.
class MonArgent {
  const MonArgent({
    required this.devise,
    required this.devises,
    required this.encaisseMois,
    required this.encaisseTotal,
    required this.verse,
    required this.versements,
  });

  factory MonArgent.depuisLigne(Map<String, dynamic> ligne) => MonArgent(
    devise: ligne['devise'] as String,
    devises: {
      for (final d in (ligne['devises'] as List).cast<Map>())
        d['code'] as String: d['decimales'] as int,
    },
    encaisseMois: ligne['encaisse_mois'] as num,
    encaisseTotal: ligne['encaisse_total'] as num,
    verse: ligne['verse'] as num,
    versements: [
      for (final v in ligne['versements'] as List)
        Versement.depuisLigne(v as Map<String, dynamic>),
    ],
  );

  final String devise;

  /// Les devises qu'un versement peut prendre, avec leurs décimales.
  final Map<String, int> devises;
  final num encaisseMois;
  final num encaisseTotal;

  /// Les seuls versements confirmés.
  final num verse;
  final List<Versement> versements;

  num get du => encaisseTotal - verse;

  String ecrire(num montant, [String? autre]) =>
      ecrireMontant(montant, devises[autre ?? devise] ?? 2, autre ?? devise);

  /// Les ventes et les versements qui attendent comptent déjà sur ce téléphone.
  MonArgent avec(
    Iterable<Operation> attente,
    List<Vente> recues,
    DateTime maintenant,
  ) {
    var (mois, total) = (encaisseMois, encaisseTotal);
    final ventes = {
      for (final vente in ventesAvec(recues, null, attente)) vente.id: vente,
    };
    void compter(Vente vente, int sens) {
      final jour = vente.faiteLe.toLocal();
      total += sens * vente.total;
      if (jour.year == maintenant.year && jour.month == maintenant.month) {
        mois += sens * vente.total;
      }
    }

    for (final Operation(:id, :nature, :contenu, :faiteLe) in attente) {
      if (nature == Nature.retour && contenu['rembourse'] == true) {
        final rendu = contenu['montant'] as num;
        final jour = faiteLe.toLocal();
        total -= rendu;
        if (jour.year == maintenant.year && jour.month == maintenant.month) {
          mois -= rendu;
        }
      } else if (nature == Nature.vente) {
        if (ventes[id] case final vente? when !vente.annulee) {
          compter(vente, 1);
        }
      } else if (nature == Nature.annulation) {
        for (final vente in recues) {
          if (vente.id == contenu['vente'] && !vente.annulee) {
            compter(vente, -1);
          }
        }
      }
    }
    return MonArgent(
      devise: devise,
      devises: devises,
      encaisseMois: mois,
      encaisseTotal: total,
      verse: verse,
      versements: [
        for (final operation in attente)
          if (operation.nature == Nature.versement)
            Versement.depuisLigne(
              operation.contenu,
              id: operation.id,
              statut: StatutVersement.attente,
            ),
        ...versements.where((v) => !attente.any((o) => o.id == v.id)),
      ],
    );
  }
}
