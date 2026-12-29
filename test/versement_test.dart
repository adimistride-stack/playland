import 'package:flutter_test/flutter_test.dart';
import 'package:playland/core/operation.dart';
import 'package:playland/features/vente/vente.dart';
import 'package:playland/features/versement/page_declaration.dart';
import 'package:playland/features/versement/versement.dart';

void main() {
  final argent = MonArgent.depuisLigne({
    'devise': 'XAF',
    'devises': [
      {'code': 'EUR', 'decimales': 2},
      {'code': 'XAF', 'decimales': 0},
    ],
    'encaisse_mois': 1000,
    'encaisse_total': 5000,
    'verse': 2000,
    'versements': <Object>[],
  });
  final recue = Vente(
    id: 'v1',
    faiteLe: DateTime(2026, 11, 30),
    paiement: null,
    lignes: const [
      LigneVendue(modele: 'm', nom: 'n', code: null, quantite: 2, prix: 300),
    ],
  );

  test('sans Internet, ventes, annulations et versements comptent déjà', () {
    final apres = argent.avec(
      [
        Operation.nouvelle(Nature.vente, {
          'articles': [
            {'modele': 'm', 'quantite': 3, 'prix': 100},
          ],
        }),
        Operation.nouvelle(Nature.annulation, {'vente': 'v1'}),
        Operation.nouvelle(Nature.versement, {
          'montant': 10,
          'devise': 'EUR',
          'date': '2026-12-29',
          'moyen': 'virement',
        }),
      ],
      [recue],
      DateTime.now(),
    );
    expect(apres.encaisseTotal, 4700);
    // La vente annulée est d'un mois passé : le mois ne bouge que de la nouvelle.
    expect(apres.encaisseMois, 1300);
    // Un versement non confirmé ne réduit pas le dû.
    expect(apres.du, 2700);
    expect(apres.versements.single.statut, StatutVersement.attente);
  });

  test('le montant suit les décimales de sa devise', () {
    expect(lireMontant('12 500', 0), 12500);
    expect(lireMontant('12,5', 2), 12.5);
    expect(lireMontant('12,5', 0), isNull);
    expect(lireMontant('0', 2), isNull);
    expect(lireMontant('-3', 2), isNull);
  });
}
