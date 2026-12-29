import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import 'page_declaration.dart';

/// F43, F45 : encaissements, versements déclarés et reste dû.
class PageVersements extends ConsumerWidget {
  const PageVersements({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final argent = ref.watch(synchronisationProvider).value?.argent;
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mon argent')),
      bottomNavigationBar: argent == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => const PageDeclaration()),
                ),
                child: const Text('Déclarer un versement'),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (argent != null) ...[
                    Text('Reste à verser', style: theme.textTheme.titleMedium),
                    Text(
                      argent.ecrire(argent.du),
                      style: theme.textTheme.headlineMedium,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Encaissé ce mois : ${argent.ecrire(argent.encaisseMois)}',
                    ),
                    Text(
                      'Encaissé au total : ${argent.ecrire(argent.encaisseTotal)}',
                    ),
                    Text(
                      'Versements confirmés : ${argent.ecrire(argent.verse)}',
                    ),
                    const SizedBox(height: 16),
                    Text('Mes versements', style: theme.textTheme.titleMedium),
                    const SizedBox(height: 8),
                    if (argent.versements.isEmpty)
                      const Text('Aucun versement déclaré.'),
                    for (final versement in argent.versements)
                      Card.outlined(
                        child: ListTile(
                          title: Text(
                            argent.ecrire(versement.montant, versement.devise),
                          ),
                          subtitle: Text(
                            '${dates.formatShortDate(versement.date)}, '
                            '${versement.moyen.libelle}\n'
                            '${[versement.statut.libelle, ?versement.motif].join(' : ')}',
                          ),
                          isThreeLine: true,
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
