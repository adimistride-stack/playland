import 'package:flutter_test/flutter_test.dart';
import 'package:playland/core/operation.dart';
import 'package:playland/features/reception/envoi.dart';
import 'package:playland/features/vente/stock.dart';

import 'faux.dart';

void main() {
  final stock = Stock.depuisLigne(stockServeur());
  final envois = [Envoi.depuisLigne(envoiServeur())];

  test('une vente en attente déclenche l\'alerte sans Internet', () {
    expect(stock.faibles, isEmpty);
    final apres = stock.avec([
      Operation.nouvelle(Nature.vente, {
        'articles': [
          {'modele': 'acc', 'quantite': 3, 'prix': 1},
        ],
      }),
    ], envois);
    expect(apres.faibles.single.nom, 'Anker Chargeur');
    expect(apres.faibles.single.disponible, 2);
  });

  test('le stock se consulte par catégorie, nom, code ou IMEI', () {
    expect(stock.categories, ['Accessoires', 'Accessoires / Chargeurs']);
    expect(stock.consulter('', 'Accessoires').single.produit.modele, 'acc');
    expect(stock.consulter('anker').single.produit.modele, 'acc');
    expect(stock.consulter('490154').single.telephones.keys, ['PL00000002']);
    expect(stock.consulter('zzzz'), isEmpty);
  });

  test('un téléphone absent du rayon garde son statut', () {
    expect(stock.ailleurs('pl0000000v', envois), ['PL0000000V : vendu']);
    expect(stock.ailleurs('PL00000001', envois), [
      'PL00000001 : en transit, envoi ENV-1',
    ]);
    expect(stock.ailleurs('PL00000002', envois), isEmpty);
  });
}
