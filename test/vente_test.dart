import 'package:flutter/services.dart';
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

    Future<void> toucher(WidgetTester tester, Finder cible) async {
      await tester.tap(cible);
      await tester.pumpAndSettle();
    }

    Future<void> payer(WidgetTester tester, String moyen) async {
      await toucher(tester, find.text(moyen));
      await toucher(tester, find.textContaining('Valider la vente'));
    }

    testWidgets('un panier à prix négocié, puis son annulation sans réseau', (
      tester,
    ) async {
      await ouvrir(tester);
      serveur.coupure = true;
      await scanner(tester, 'PL00000002');
      await toucher(tester, find.text('Ajouter au panier et continuer'));
      await scanner(tester, 'PL00000002');
      expect(find.text('PL00000002 est déjà dans le panier.'), findsOneWidget);
      await scanner(tester, 'chargeur');
      await toucher(tester, find.text('Vendre à un autre prix'));
      await tester.enterText(find.byType(TextField).first, '6 000');
      await tester.enterText(find.byType(TextField).last, 'Appel');
      await tester.pumpAndSettle();
      await toucher(tester, find.textContaining('Encaisser'));
      expect(find.textContaining('Prix à confirmer'), findsOneWidget);
      await payer(tester, 'MTN MoMo');
      expect(
        find.textContaining('Vendu : 2 articles, 399\u00a0600'),
        findsOneWidget,
      );

      await toucher(tester, find.byType(BackButton));
      await toucher(tester, find.text('Mes ventes'));
      await toucher(tester, find.text('Annuler la vente'));
      await tester.enterText(find.byType(TextField), 'Erreur');
      await tester.pumpAndSettle();
      await toucher(tester, find.text('Annuler la vente').last);
      expect(find.text('Annulée'), findsOneWidget);
      expect(find.text('Annuler la vente'), findsNothing);

      // Le téléphone rendu se revend aussitôt.
      await toucher(tester, find.byType(BackButton));
      await toucher(tester, find.text('Vendre'));
      await scanner(tester, 'PL00000002');
      expect(find.textContaining('Encaisser'), findsOneWidget);

      serveur.coupure = false;
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      final [vente, annulation] = serveur.recues.values.toList();
      expect(vente.contenu['paiement'], 'mtn_momo');
      expect((vente.contenu['articles'] as List).last, {
        'modele': 'acc',
        'quantite': 1,
        'prix': 6000,
        'prix_affiche': 6500,
        'motif': 'Appel',
      });
      expect(annulation.contenu, {'vente': vente.id, 'motif': 'Erreur'});
    });

    testWidgets('une douchette scanne sans toucher l\'écran', (tester) async {
      await ouvrir(tester);
      for (final caractere in 'PL00000002'.split('')) {
        await tester.sendKeyDownEvent(
          LogicalKeyboardKey.keyA,
          character: caractere,
        );
        await tester.sendKeyUpEvent(LogicalKeyboardKey.keyA);
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.textContaining('Encaisser'), findsOneWidget);
    });

    testWidgets('un scan, le prix, la validation, même sans réseau', (
      tester,
    ) async {
      await ouvrir(tester);
      serveur.coupure = true;
      await scanner(tester, 'PL00000002');
      expect(find.text('393\u00a0600\u00a0XAF'), findsOneWidget);
      await toucher(tester, find.textContaining('Encaisser'));
      await payer(tester, 'Espèces');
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
        'paiement': 'especes',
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
      await toucher(tester, find.text('Encaisser, 13\u00a0000\u00a0XAF'));
      await payer(tester, 'Wave');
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
      expect(find.textContaining('Encaisser'), findsOneWidget);
    });

    testWidgets('sans prix, rien ne se vend', (tester) async {
      await ouvrir(tester, stockServeur(prix: null));
      await scanner(tester, 'PL00000002');
      expect(find.text('Prix à fixer'), findsOneWidget);
      expect(find.textContaining('Encaisser'), findsNothing);
    });

    testWidgets('un code absent du stock est revérifié auprès du serveur', (
      tester,
    ) async {
      await ouvrir(tester);
      serveur.stock = stockServeur(codes: ['PL00000001']);
      await scanner(tester, 'PL00000001');
      expect(find.textContaining('Encaisser'), findsOneWidget);
    });
  });
}
