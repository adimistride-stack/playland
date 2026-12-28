import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playland/core/application.dart';
import 'package:playland/core/espace.dart';
import 'package:playland/features/etat_serveur/devise.dart';
import 'package:playland/features/etat_serveur/devises_provider.dart';

const _euro = Devise(code: 'EUR', libelle: 'Euro', decimales: 2);

Future<void> _afficher(
  WidgetTester tester,
  Espace espace,
  Future<List<Devise>> Function() lire,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [devisesProvider.overrideWith((ref) => lire())],
      child: Application(espace: espace),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  for (final espace in Espace.values) {
    testWidgets('${espace.titre} : affiche les devises lues', (tester) async {
      await _afficher(tester, espace, () async => [_euro]);

      expect(find.text(espace.titre), findsOneWidget);
      expect(find.text('EUR'), findsOneWidget);
      expect(find.text('Euro'), findsOneWidget);
    });
  }

  testWidgets('serveur injoignable : explique puis réessaie', (tester) async {
    var essais = 0;
    await _afficher(tester, Espace.vendeur, () async {
      essais++;
      if (essais == 1) throw Exception('réseau coupé');
      return [_euro];
    });
    expect(find.textContaining('Le serveur ne répond pas'), findsOneWidget);
    expect(find.textContaining('réseau coupé'), findsNothing);

    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();

    expect(find.text('EUR'), findsOneWidget);
  });

  testWidgets('aucune devise : le dit clairement', (tester) async {
    await _afficher(tester, Espace.administrateur, () async => []);

    expect(find.textContaining('aucune devise'), findsOneWidget);
  });
}
