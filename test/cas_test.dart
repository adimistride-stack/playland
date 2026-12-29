import 'package:flutter_test/flutter_test.dart';
import 'package:playland/core/operation.dart';
import 'package:playland/features/cas/inventaire.dart';
import 'package:playland/features/vente/stock.dart';
import 'package:playland/features/vente/vente.dart';
import 'package:playland/features/versement/versement.dart';

import 'faux.dart';

void main() {
  final stock = Stock.depuisLigne(
    stockServeur(codes: ['PL00000002', 'PL00000003']),
  );
  final vente = Vente(
    id: 'v1',
    faiteLe: DateTime.now(),
    paiement: null,
    lignes: const [
      LigneVendue(
        modele: 'tel',
        nom: 'n',
        code: 'PL0000000V',
        quantite: 1,
        prix: 500,
      ),
    ],
  );
  final retour = Operation.nouvelle(Nature.retour, {
    'code': 'PL0000000V',
    'motif': 'Panne',
    'montant': 200,
    'rembourse': true,
  });

  test('sans Internet, un retour se voit dans les ventes et l\'argent', () {
    final apres = ventesAvec([vente], stock, [retour]).single;
    expect(apres.lignes.single.retourne, isTrue);
    expect(apres.annulable(30, DateTime.now()), isFalse);
    expect(stock.avec([retour], const []).vendus, isEmpty);
    final argent = MonArgent.depuisLigne({
      'devise': 'XAF',
      'devises': <Object>[],
      'encaisse_mois': 500,
      'encaisse_total': 500,
      'verse': 0,
      'versements': <Object>[],
    }).avec([retour], [vente], DateTime.now());
    expect(argent.du, 300);
  });

  test('un produit défectueux sort du stock avant la réponse du serveur', () {
    final apres = stock.avec([
      Operation.nouvelle(Nature.defectueux, {
        'code': 'PL00000002',
        'quantite': 1,
      }),
      Operation.nouvelle(Nature.defectueux, {'modele': 'acc', 'quantite': 2}),
    ], const []);
    expect(apres.porteur('PL00000002'), isNull);
    expect(apres.produitDe('acc')!.quantite, 3);
  });

  test('le contrôle compare chaque modèle et signale les codes en trop', () {
    final controles = controler(
      const Comptage(
        telephones: {'PL00000002', 'PL00000009'},
        accessoires: {'acc': 4},
      ),
      stock,
    );
    expect(
      [for (final c in controles) (c.nom, c.attendu, c.compte)],
      [
        ('Apple iPhone 15', 2, 1),
        ('Anker Chargeur', 5, 4),
        ('PL00000009', 0, 1),
      ],
    );
    expect(avertir(controles), startsWith('3 modèles ne correspondent pas'));
  });

  test('une seule pièce absente est nommée', () {
    final controles = controler(
      const Comptage(
        telephones: {'PL00000002', 'PL00000003'},
        accessoires: {'acc': 4},
      ),
      stock,
    );
    expect(avertir(controles), startsWith('Un chargeur manque.'));
    expect(avertir(controles.take(1).toList()), isNull);
  });
}
