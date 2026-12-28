import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'synchronisation.dart';

class PageRefus extends ConsumerWidget {
  const PageRefus({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refusees =
        ref.watch(synchronisationProvider).value?.refusees ?? const [];
    final dates = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Opérations refusées')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              refusees.isEmpty ? 'Aucune opération refusée.' : 'Elles n\'ont rien changé au stock. Votre administrateur les voit aussi.',
            ),
            const SizedBox(height: 8),
            for (final operation in refusees)
              Card.outlined(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        operation.refus!,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      const SizedBox(height: 4),
                      Text(switch (operation.faiteLe.toLocal()) {
                        final heure =>
                          '${operation.nature.libelle}, ${dates.formatShortDate(heure)} à '
                              '${dates.formatTimeOfDay(TimeOfDay.fromDateTime(heure), alwaysUse24HourFormat: true)}',
                      }),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => ref
                              .read(synchronisationProvider.notifier)
                              .oublierRefus(operation.id),
                          child: const Text('Retirer de la liste'),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
