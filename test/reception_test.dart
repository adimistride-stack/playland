import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playland/core/application.dart';
import 'package:playland/core/operation.dart';
import 'package:playland/features/connexion/compte.dart';
import 'package:playland/features/connexion/depot_comptes.dart';
import 'package:playland/features/reception/envoi.dart';
import 'package:playland/features/reception/lecture.dart';
import 'package:playland/features/reception/page_signalement.dart';
import 'package:playland/features/reception/viseur.dart';
import 'package:playland/features/synchronisation/depot_synchronisation.dart';

import 'faux.dart';

final _photo = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNkYPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
);

final _envoi = Envoi.depuisLigne(envoiServeur());

Operation _geste(Nature nature, Map<String, dynamic> contenu) =>
    Operation.nouvelle(nature, {'envoi': 'envoi', ...contenu});

void main() {
  test('un IMEI a quinze chiffres et une clé juste', () {
    expect(imeiValide('490154203237518'), isTrue);
    for (final faux in [
      '490154203237517',
      '49015420323751',
      '',
      'PL00000001',
    ]) {
      expect(imeiValide(faux), isFalse, reason: faux);
    }
  });

  test('chaque code lu a un sens', () {
    expect(interpreter(' pl00000001 ', _envoi), isA<TelephoneAttendu>());
    expect(interpreter('PL00000002', _envoi), isA<TelephoneDejaRecu>());
    expect(interpreter('PL0000000A', _envoi), isA<EtiquetteSansModele>());
    expect(
      interpreter('PL0000000A', _envoi, modele: 'tel'),
      isA<TelephoneAttendu>().having((t) => t.modele, 'modele', 'tel'),
    );
    for (final boite in ['0194253000000', '194253000000']) {
      expect(interpreter(boite, _envoi), isA<BoiteDeTelephone>());
    }
    expect(interpreter('chargeur', _envoi), isA<Accessoire>());
    expect(interpreter('490154203237518', _envoi), isA<NumeroImei>());
    expect(interpreter('3700000000000', _envoi), isA<CodeInconnu>());
  });

  test('les gestes en attente se voient sur l\'envoi', () {
    final apres = _envoi.avec([
      _geste(Nature.telephoneRecu, {'code': 'PL00000001'}),
      _geste(Nature.telephoneRecu, {'code': 'PL0000000A', 'modele': 'tel'}),
      _geste(Nature.accessoiresRecus, {'modele': 'acc', 'quantite': 12}),
      _geste(Nature.accessoiresRecus, {'modele': 'acc', 'quantite': -2}),
      _geste(Nature.imeis, {
        'code': 'PL00000001',
        'imeis': ['490154203237518'],
      }),
      _geste(Nature.telephoneRecu, {'envoi': 'autre', 'code': 'PL0000000B'}),
    ]);
    expect(apres.recuDe(apres.lignes.first), 3);
    expect(apres.recu, 13);
    expect(apres.telephones['PL00000001']!.imeis, ['490154203237518']);

    final defait = apres.avec([
      _geste(Nature.receptionAnnulee, {'code': 'PL00000001'}),
      _geste(Nature.receptionAnnulee, {'code': 'PL0000000A'}),
    ]);
    expect(defait.telephones['PL00000001']!.recu, isFalse);
    expect(defait.telephones, isNot(contains('PL0000000A')));
  });

  group('à l\'écran', () {
    late FauxServeur serveur;

    Future<void> ouvrir(
      WidgetTester tester, [
      List<Map<String, dynamic>>? telephones,
    ]) async {
      serveur = FauxServeur([envoiServeur(telephones: telephones)]);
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
            appareilPhotoProvider.overrideWithValue(() async => _photo),
          ],
          child: const Application(),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.textContaining('ENV-1'));
      await tester.pumpAndSettle();
    }

    Future<void> scanner(WidgetTester tester, String code) async {
      await tester.enterText(find.byType(TextField), code);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
    }

    testWidgets('un scan suffit pour un téléphone étiqueté', (tester) async {
      await ouvrir(tester);
      await tester.tap(find.text('Scanner un article'));
      await tester.pumpAndSettle();
      await scanner(tester, 'pl00000001');
      expect(find.textContaining('2 reçus sur 2'), findsOneWidget);
      expect(serveur.recues.values.single.contenu, {
        'envoi': 'envoi',
        'code': 'PL00000001',
      });
      await scanner(tester, 'PL00000002');
      expect(find.text('PL00000002 est déjà reçu.'), findsOneWidget);
      expect(serveur.recues, hasLength(1));
    });

    testWidgets('sans étiquette : la boîte, puis une étiquette à l\'avance', (
      tester,
    ) async {
      await ouvrir(tester);
      await tester.tap(find.text('Scanner un article'));
      await tester.pumpAndSettle();
      await scanner(tester, '0194253000000');
      expect(find.textContaining('collez une étiquette'), findsOneWidget);
      await scanner(tester, 'PL0000000A');
      expect(serveur.recues.values.single.contenu['modele'], 'tel');
    });

    testWidgets('une étiquette à l\'avance seule demande le modèle', (
      tester,
    ) async {
      await ouvrir(tester);
      await tester.tap(find.text('Scanner un article'));
      await tester.pumpAndSettle();
      await scanner(tester, 'PL0000000A');
      await tester.tap(find.text('Apple iPhone 15'));
      await tester.pumpAndSettle();
      expect(serveur.recues.values.single.contenu['modele'], 'tel');
    });

    testWidgets('un accessoire se compte', (tester) async {
      await ouvrir(tester);
      await tester.tap(find.text('Anker Chargeur'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).last, '18');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(serveur.recues.values.single.contenu['quantite'], 18);
    });

    testWidgets('sans réseau, le travail continue et l\'attente se voit', (
      tester,
    ) async {
      await ouvrir(tester);
      serveur.coupure = true;
      await tester.tap(find.text('Scanner un article'));
      await tester.pumpAndSettle();
      await scanner(tester, 'PL00000001');
      expect(find.textContaining('1 opération en attente'), findsOneWidget);
      serveur.coupure = false;
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      expect(find.textContaining('en attente'), findsNothing);
      expect(serveur.recues, hasLength(1));
    });

    testWidgets('un IMEI s\'ajoute après coup', (tester) async {
      await ouvrir(tester);
      await tester.tap(find.text('Apple iPhone 15'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('PL00000002'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('PL00000002'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '490154203237517');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Un IMEI a 15 chiffres'), findsOneWidget);
      expect(serveur.recues, isEmpty);
      await tester.enterText(find.byType(TextField).first, '490154203237518');
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(serveur.recues.values.single.contenu['imeis'], [
        '490154203237518',
      ]);
    });

    testWidgets('l\'envoi montre ce qui manque', (tester) async {
      await ouvrir(tester);
      expect(find.text('1 / 22'), findsOneWidget);
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.text('1 article manquant'), findsOneWidget);
      expect(find.textContaining('Il manque 21 articles.'), findsOneWidget);
    });

    testWidgets('un produit inconnu se signale depuis l\'envoi', (
      tester,
    ) async {
      await ouvrir(tester);
      await tester.ensureVisible(find.text('Signaler un produit inconnu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Signaler un produit inconnu'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '3700000000002');
      await tester.tap(find.text('Continuer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prendre une photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer à l\'administrateur'));
      await tester.pumpAndSettle();
      expect(serveur.recues.values.single.contenu['code'], '3700000000002');
    });

    testWidgets('un code inconnu se signale avec une photo', (tester) async {
      await ouvrir(tester);
      await tester.tap(find.text('Scanner un article'));
      await tester.pumpAndSettle();
      await scanner(tester, '3700000000001');
      serveur.coupure = true;
      await tester.tap(find.text('Le signaler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer à l\'administrateur'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Prenez d\'abord une photo'), findsOneWidget);
      await tester.tap(find.text('Prendre une photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Envoyer à l\'administrateur'));
      await tester.pumpAndSettle();
      expect(find.textContaining('est signalé.'), findsOneWidget);
      await scanner(tester, '3700000000001');
      expect(find.textContaining('est déjà signalé'), findsOneWidget);
      expect(find.text('Le signaler'), findsNothing);

      serveur.coupure = false;
      await tester.pump(const Duration(seconds: 16));
      await tester.pumpAndSettle();
      final envoyee = serveur.recues.values.single;
      expect(envoyee.contenu['code'], '3700000000001');
      expect(serveur.photos, {envoyee.id: _photo});
    });

    testWidgets('la clôture montre les écarts puis ferme l\'envoi', (
      tester,
    ) async {
      await ouvrir(tester);
      await tester.tap(find.text('Clôturer la réception'));
      await tester.pumpAndSettle();
      expect(find.text('Manque 1'), findsOneWidget);
      expect(find.text('Manque 20'), findsOneWidget);
      expect(find.text('PL00000001'), findsOneWidget);
      serveur.coupure = true;
      await tester.tap(find.text('Clôturer et envoyer le rapport'));
      await tester.pumpAndSettle();
      expect(find.textContaining('ENV-1'), findsNothing);
      expect(find.textContaining('Réception clôturée'), findsOneWidget);
      expect(find.textContaining('1 opération en attente'), findsOneWidget);
    });

    testWidgets('la recherche trouve un téléphone par son IMEI', (
      tester,
    ) async {
      await ouvrir(tester, [
        telephoneServeur('PL00000001', recu: true),
        telephoneServeur('PL00000002', recu: true)
          ..['imeis'] = ['490154203237518'],
      ]);
      await tester.tap(find.text('Apple iPhone 15'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '3237518');
      await tester.pumpAndSettle();
      expect(find.text('PL00000001'), findsNothing);
      expect(find.text('PL00000002'), findsOneWidget);
    });
  });
}
