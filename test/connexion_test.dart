import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playland/core/application.dart';
import 'package:playland/features/accueil/devise.dart';
import 'package:playland/features/accueil/devises_provider.dart';
import 'package:playland/features/connexion/compte.dart';
import 'package:playland/features/connexion/depot_comptes.dart';
import 'package:playland/features/connexion/identifiant.dart';

const _vendeur = Compte(
  nom: 'Awa',
  role: RoleCompte.vendeur,
  actif: true,
  pointDeVente: 'Akwa',
);
const _provisoire = Compte(
  nom: 'Awa',
  role: RoleCompte.vendeur,
  actif: true,
  motDePasseProvisoire: true,
);

class _FauxDepot implements DepotComptes {
  _FauxDepot({this.compte = _vendeur, this.echec, this.connecte = false});

  Compte? compte;
  final EchecConnexion? echec;
  final bool connecte;
  bool panne = false;
  Identifiant? recu;
  EchecChangement? echecChangement;
  (String, String)? changement;
  final _sessions = StreamController<String?>();

  @override
  Stream<String?> suivreSession() async* {
    yield connecte ? 'id' : null;
    yield* _sessions.stream;
  }

  @override
  Future<EchecConnexion?> seConnecter(
    Identifiant identifiant,
    String motDePasse,
  ) async {
    recu = identifiant;
    if (echec == null) _sessions.add('id');
    return echec;
  }

  @override
  Future<EchecChangement?> changerMotDePasse(
    String actuel,
    String nouveau,
  ) async {
    changement = (actuel, nouveau);
    if (echecChangement == null) compte = _vendeur;
    return echecChangement;
  }

  @override
  Future<void> seDeconnecter() async => _sessions.add(null);

  @override
  Future<Compte?> lireCompte(String id) async =>
      panne ? throw Exception('réseau coupé') : compte;
}

Future<void> _ouvrir(WidgetTester tester, _FauxDepot depot) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        depotComptesProvider.overrideWithValue(depot),
        devisesProvider.overrideWith(
          (ref) async => const [
            Devise(code: 'EUR', libelle: 'Euro', decimales: 2),
          ],
        ),
      ],
      child: const Application(),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _changer(
  WidgetTester tester, {
  String actuel = 'provisoire',
  String nouveau = 'monsecret12',
}) async {
  await tester.enterText(find.byType(TextField).first, actuel);
  await tester.enterText(find.byType(TextField).last, nouveau);
  await tester.tap(find.text('Enregistrer'));
  await tester.pumpAndSettle();
}

Future<void> _revenir(WidgetTester tester) async {
  tester.binding
    ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
    ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  await tester.pumpAndSettle();
}

Future<void> _valider(WidgetTester tester, String identifiant) async {
  await tester.enterText(find.byType(TextField).first, identifiant);
  await tester.enterText(find.byType(TextField).last, 'motdepasse1');
  await tester.tap(find.text('Se connecter'));
  await tester.pumpAndSettle();
}

void main() {
  test('comprend un e-mail ou un numéro avec indicatif', () {
    expect(lireIdentifiant(' Awa@Playland.test ')?.email, 'awa@playland.test');
    for (final saisie in ['+237 6 00 00 00 01', '00237600000001']) {
      expect(lireIdentifiant(saisie)?.telephone, '237600000001');
    }
    expect(lireIdentifiant('+33 (0)6.00.00-00.01')?.telephone, '33600000001');
    for (final saisie in ['', '600000001', '0600000001', '+0237600000001']) {
      expect(lireIdentifiant(saisie), isNull, reason: saisie);
    }
  });

  testWidgets('un vendeur se connecte puis se déconnecte', (tester) async {
    final depot = _FauxDepot();
    await _ouvrir(tester, depot);
    await _valider(tester, '+237 6 00 00 00 01');

    expect(depot.recu?.telephone, '237600000001');
    expect(find.text('Bonjour, Awa'), findsOneWidget);
    expect(find.text('Akwa'), findsOneWidget);
    expect(find.text('EUR'), findsOneWidget);

    await tester.tap(find.byTooltip('Se déconnecter'));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets('une session gardée ouvre directement l\'espace', (tester) async {
    await _ouvrir(tester, _FauxDepot(connecte: true));

    expect(find.text('Bonjour, Awa'), findsOneWidget);
  });

  testWidgets('un numéro sans indicatif est expliqué', (tester) async {
    final depot = _FauxDepot();
    await _ouvrir(tester, depot);
    await _valider(tester, '600000001');

    expect(find.textContaining('indicatif du pays'), findsOneWidget);
    expect(depot.recu, isNull);
  });

  for (final (echec, message) in [
    (EchecConnexion.refus, 'mot de passe incorrect'),
    (EchecConnexion.desactive, 'Ce compte est désactivé'),
    (EchecConnexion.tropDeTentatives, 'Trop de tentatives'),
    (EchecConnexion.panne, 'Le serveur ne répond pas'),
  ]) {
    testWidgets('échec ${echec.name} : message clair', (tester) async {
      await _ouvrir(tester, _FauxDepot(echec: echec));
      await _valider(tester, 'awa@playland.test');

      expect(find.textContaining(message), findsOneWidget);
    });
  }

  for (final (cas, compte, message) in [
    (
      'administrateur',
      const Compte(nom: 'A', role: RoleCompte.administrateur, actif: true),
      'compte administrateur',
    ),
    (
      'compte désactivé',
      const Compte(nom: 'B', role: RoleCompte.vendeur, actif: false),
      'désactivé',
    ),
    ('compte sans profil', null, 'désactivé'),
  ]) {
    testWidgets('accès refusé : $cas', (tester) async {
      await _ouvrir(tester, _FauxDepot(compte: compte, connecte: true));

      expect(find.textContaining(message), findsOneWidget);
      expect(find.textContaining('Bonjour'), findsNothing);

      await tester.tap(find.text('Utiliser un autre compte'));
      await tester.pumpAndSettle();
      expect(find.text('Se connecter'), findsOneWidget);
    });
  }

  testWidgets('panne à la lecture du profil : on peut réessayer', (
    tester,
  ) async {
    final depot = _FauxDepot(connecte: true)..panne = true;
    await _ouvrir(tester, depot);
    expect(find.textContaining('Le serveur ne répond pas'), findsOneWidget);

    depot.panne = false;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Bonjour, Awa'), findsOneWidget);
  });

  testWidgets('un mot de passe provisoire se change avant d\'entrer', (
    tester,
  ) async {
    final depot = _FauxDepot(compte: _provisoire, connecte: true);
    await _ouvrir(tester, depot);
    expect(find.text('Bonjour, Awa'), findsNothing);

    await tester.showKeyboard(find.byType(TextField).first);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    final suivant = find.descendant(
      of: find.byType(TextField).last,
      matching: find.byType(EditableText),
    );
    expect(
      tester.widget<EditableText>(suivant).focusNode.hasFocus,
      isTrue,
      reason: 'la touche Suivant passe au champ d\'après',
    );

    await _changer(tester);
    expect(depot.changement, ('provisoire', 'monsecret12'));
    expect(find.text('Bonjour, Awa'), findsOneWidget);
  });

  testWidgets('un nouveau mot de passe trop court n\'est pas envoyé', (
    tester,
  ) async {
    final depot = _FauxDepot(compte: _provisoire, connecte: true);
    await _ouvrir(tester, depot);
    await _changer(tester, nouveau: 'court');

    expect(find.textContaining('au moins.'), findsOneWidget);
    expect(depot.changement, isNull);
  });

  for (final (echec, message) in [
    (EchecChangement.actuelIncorrect, 'provisoire est incorrect'),
    (EchecChangement.identique, 'différent du provisoire'),
    (EchecChangement.refuse, 'est refusé'),
    (EchecChangement.sessionFermee, 'Reconnectez-vous'),
    (EchecChangement.panne, 'Le serveur ne répond pas'),
  ]) {
    testWidgets('changement ${echec.name} : message clair', (tester) async {
      await _ouvrir(
        tester,
        _FauxDepot(compte: _provisoire, connecte: true)
          ..echecChangement = echec,
      );
      await _changer(tester);

      expect(find.textContaining(message), findsOneWidget);
    });
  }

  testWidgets(
    'désactivé pendant l\'utilisation : l\'accès se ferme au retour',
    (tester) async {
      final depot = _FauxDepot(connecte: true);
      await _ouvrir(tester, depot);
      depot.compte = const Compte(
        nom: 'Awa',
        role: RoleCompte.vendeur,
        actif: false,
      );
      await _revenir(tester);

      expect(find.textContaining('désactivé'), findsOneWidget);
      expect(find.text('Bonjour, Awa'), findsNothing);
    },
  );

  testWidgets('un retour sans réseau garde l\'espace ouvert', (tester) async {
    final depot = _FauxDepot(connecte: true);
    await _ouvrir(tester, depot);
    depot.panne = true;
    await _revenir(tester);

    expect(find.text('Bonjour, Awa'), findsOneWidget);
  });
}
