import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:playland/core/application.dart';
import 'package:playland/features/connexion/compte.dart';
import 'package:playland/features/connexion/depot_comptes.dart';
import 'package:playland/features/connexion/identifiant.dart';
import 'package:playland/features/synchronisation/depot_synchronisation.dart';

import 'faux.dart';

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
  String? recu;
  EchecChangement? echecChangement;
  (String, String)? changement;
  final _sessions = StreamController<String?>();

  @override
  Stream<String?> suivreSession() async* {
    yield connecte ? 'id' : null;
    yield* _sessions.stream;
  }

  bool? garde;

  @override
  Future<EchecConnexion?> seConnecter(
    String email,
    String motDePasse, {
    bool garder = true,
  }) async {
    garde = garder;
    recu = email;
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
  // La taille d'un téléphone : le bouton tient à l'écran.
  tester.view.physicalSize = const Size(420, 1000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        depotComptesProvider.overrideWithValue(depot),
        baseEssai,
        depotSynchronisationProvider.overrideWithValue(FauxServeur()),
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
  test('comprend un e-mail et refuse le reste', () {
    expect(lireEmail(' Awa@Playland.test '), 'awa@playland.test');
    for (final saisie in ['', 'awa', '+237600000001']) {
      expect(lireEmail(saisie), isNull, reason: saisie);
    }
  });

  testWidgets('un vendeur se connecte puis se déconnecte', (tester) async {
    final depot = _FauxDepot();
    await _ouvrir(tester, depot);
    await _valider(tester, 'awa@playland.test');

    expect(depot.recu, 'awa@playland.test');
    expect(find.text('Bonjour, Awa'), findsOneWidget);
    expect(find.text('Akwa'), findsOneWidget);
    expect(find.textContaining('Aucun envoi en attente'), findsOneWidget);

    await tester.tap(find.text('Plus'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Se déconnecter'));
    await tester.pumpAndSettle();
    expect(find.text('Se connecter'), findsOneWidget);
  });

  testWidgets('la session ne se garde pas si on le décoche', (tester) async {
    final depot = _FauxDepot();
    await _ouvrir(tester, depot);
    await tester.ensureVisible(find.text('Garder ma session ouverte'));
    await tester.tap(find.text('Garder ma session ouverte'));
    await _valider(tester, 'awa@playland.test');
    expect(depot.garde, isFalse);
  });

  testWidgets('un mot de passe oublié renvoie à l\'administrateur', (
    tester,
  ) async {
    await _ouvrir(tester, _FauxDepot());
    await tester.ensureVisible(find.text('Mot de passe oublié ?'));
    await tester.tap(find.text('Mot de passe oublié ?'));
    await tester.pumpAndSettle();
    expect(find.textContaining('réinitialiser'), findsWidgets);
  });

  testWidgets('une session gardée ouvre directement l\'espace', (tester) async {
    await _ouvrir(tester, _FauxDepot(connecte: true));

    expect(find.text('Bonjour, Awa'), findsOneWidget);
  });

  testWidgets('une saisie sans e-mail est expliquée', (tester) async {
    final depot = _FauxDepot();
    await _ouvrir(tester, depot);
    await _valider(tester, 'awa');

    expect(find.text('Entrez votre e-mail.'), findsOneWidget);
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
