import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playland/core/application.dart';
import 'package:playland/core/operation.dart';
import 'package:playland/features/connexion/compte.dart';
import 'package:playland/features/connexion/depot_comptes.dart';
import 'package:playland/features/reception/envoi.dart';
import 'package:playland/features/reception/viseur.dart';
import 'package:playland/features/synchronisation/depot_synchronisation.dart';
import 'package:playland/features/vente/stock.dart';

import 'faux.dart';

final _stock = Stock.depuisLigne(stockServeur());

Matcher _refuse(String motif) =>
    isA<Refuse>().having((r) => r.motif, 'motif', contains(motif));

void main() {
  test('chaque code lu a un sens pour la vente', () {
    for (final saisie in [' pl00000002 ', '490154203237518']) {
      expect(
        interpreterVente(saisie, _stock),
        isA<AVendre>().having((a) => a.article.code, 'code', 'PL00000002'),
      );
    }
    expect(interpreterVente('chargeur', _stock), isA<AVendre>());
    expect(interpreterVente('194253000000', _stock), isA<TelephoneAChoisir>());
    expect(interpreterVente('PL0000000V', _stock), _refuse('déjà vendu'));
    expect(
      interpreterVente('PL00000001', _stock),
      _refuse('pas dans votre stock'),
    );
    final vide = Stock.depuisLigne(stockServeur(codes: [], accessoires: 0));
    expect(interpreterVente('chargeur', vide), _refuse('plus en stock'));
    expect(interpreterVente('0194253000000', vide), _refuse('plus en stock'));
  });

  test('un montant suit les décimales de sa devise', () {
    expect(_stock.ecrire(1393600), '1\u00a0393\u00a0600\u00a0XAF');
    const euros = Stock(devise: 'EUR', decimales: 2, produits: [], vendus: {});
    expect(euros.ecrire(999.9), '999,90\u00a0EUR');
  });

  test('reçu puis vendu sans Internet', () {
    Operation geste(Nature nature, Map<String, dynamic> contenu) =>
        Operation.nouvelle(nature, {'envoi': 'envoi', ...contenu});
    final envois = [Envoi.depuisLigne(envoiServeur())];
    final recu = _stock.avec([
      geste(Nature.telephoneRecu, {'code': 'PL00000001'}),
      geste(Nature.telephoneRecu, {'code': 'PL0000000A', 'modele': 'tel'}),
      geste(Nature.receptionAnnulee, {'code': 'PL0000000A'}),
      geste(Nature.accessoiresRecus, {'modele': 'acc', 'quantite': 10}),
    ], envois);
    expect(recu.produits.first.telephones.keys, ['PL00000002', 'PL00000001']);
    expect(recu.produits.last.quantite, 15);
    final vendu = recu.avec([
      geste(Nature.vente, {
        'articles': [
          {'code': 'PL00000001', 'prix': 1},
          {'modele': 'acc', 'quantite': 4, 'prix': 1},
        ],
      }),
    ], envois);
    expect(vendu.produits.first.telephones.keys, ['PL00000002']);
    expect(vendu.produits.last.quantite, 11);
    expect(interpreterVente('PL00000001', vendu), _refuse('déjà vendu'));
  });

  group('à l\'écran', () {
    late FauxServeur serveur;

    Future<void> ouvrir(
      WidgetTester tester, [
      Map<String, dynamic>? stock,
    ]) async {
      serveur = FauxServeur(const [], stock ?? stockServeur());
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            baseEssai,
            sessionProvider.overrideWith((ref) => Stream.value('awa')),
            compteProvider.overrideWith(
              (ref) => Stream.value((
                compte: const Compte(
                  nom: 'Awa',
                  role: RoleCompte.vendeur,
                  actif: true,
                ),
              )),
            ),
            depotSynchronisationProvider.overrideWithValue(serveur),
            viseurProvider.overrideWithValue((_) => const Placeholder()),
          ],
          child: const Application(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Vendre'));
      await tester.pumpAndSettle();
    }

    Future<void> scanner(WidgetTester tester, String code) async {
      await tester.enterText(find.byType(TextField), code);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    testWidgets('un scan, le prix, la validation, même sans réseau', (
      tester,
    ) async {
      await ouvrir(tester);
      serveur.coupure = true;
      await scanner(tester, 'PL00000002');
      expect(find.text('393\u00a0600\u00a0XAF'), findsOneWidget);
      await tester.tap(find.textContaining('Valider la vente'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Vendu : Apple iPhone 15'), findsOneWidget);
      await scanner(tester, 'PL00000002');
      expect(find.text('PL00000002 est déjà vendu.'), findsOneWidget);
      serveur.coupure = false;
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(serveur.recues.values.single.contenu, {
        'articles': [
          {'code': 'PL00000002', 'prix': 393600},
        ],
      });
    });

    testWidgets('un accessoire se vend par quantité, dans la limite du stock', (
      tester,
    ) async {
      await ouvrir(tester, stockServeur(accessoires: 2));
      await scanner(tester, 'chargeur');
      await tester.tap(find.byTooltip('Une pièce de plus'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Une pièce de plus'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Valider la vente, 13\u00a0000\u00a0XAF'));
      await tester.pumpAndSettle();
      expect(serveur.recues.values.single.contenu['articles'], [
        {'modele': 'acc', 'quantite': 2, 'prix': 6500},
      ]);
    });

    testWidgets('sans étiquette, le téléphone se choisit dans le stock', (
      tester,
    ) async {
      await ouvrir(tester);
      await tester.tap(find.textContaining('Sans étiquette'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'iphone');
      await tester.pumpAndSettle();
      expect(find.text('Anker Chargeur'), findsNothing);
      await tester.tap(find.text('Apple iPhone 15'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Valider la vente'), findsOneWidget);
    });

    testWidgets('sans prix, rien ne se vend', (tester) async {
      await ouvrir(tester, stockServeur(prix: null));
      await scanner(tester, 'PL00000002');
      expect(find.text('Prix à fixer'), findsOneWidget);
      expect(find.textContaining('Valider la vente'), findsNothing);
    });

    testWidgets('un code absent du stock est revérifié auprès du serveur', (
      tester,
    ) async {
      await ouvrir(tester);
      serveur.stock = stockServeur(codes: ['PL00000001']);
      await scanner(tester, 'PL00000001');
      expect(find.textContaining('Valider la vente'), findsOneWidget);
    });
  });
}
