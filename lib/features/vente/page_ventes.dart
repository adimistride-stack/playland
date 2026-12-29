import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import 'vente.dart';

/// Demande le motif, puis enregistre l'annulation (F26).
Future<void> annulerVente(
  BuildContext context,
  WidgetRef ref,
  String vente,
) async {
  final synchronisation = ref.read(synchronisationProvider.notifier);
  final messages = ScaffoldMessenger.of(context);
  final motif = await showDialog<String>(
    context: context,
    builder: (_) => const _Motif(),
  );
  if (motif == null) return;
  try {
    await synchronisation.ajouter(Nature.annulation, {
      'vente': vente,
      'motif': motif,
    });
  } on Exception {
    messages.showSnackBar(
      const SnackBar(
        content: Text(
          'L\'annulation n\'a pas pu être enregistrée sur le téléphone.',
        ),
      ),
    );
  }
}

/// F26, F27 : les ventes récentes, à annuler dans le délai, et la réponse aux prix négociés.
class PageVentes extends ConsumerWidget {
  const PageVentes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(synchronisationProvider).value;
    final stock = etat?.stock;
    final ventes = etat?.ventes ?? const <Vente>[];
    final dates = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mes ventes')),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (ventes.isEmpty)
                    const Text('Aucune vente ces derniers jours.')
                  else
                    Text(
                      'Une vente s\'annule pendant ${etat!.delaiAnnulation} minutes.',
                    ),
                  const SizedBox(height: 8),
                  if (stock != null)
                    for (final vente in ventes)
                      Card.outlined(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                stock.ecrire(vente.total),
                                style: theme.textTheme.titleLarge?.copyWith(
                                  decoration: vente.annulee
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              Text(switch (vente.faiteLe.toLocal()) {
                                final heure => [
                                  ?vente.reference,
                                  '${dates.formatShortDate(heure)} à '
                                      '${dates.formatTimeOfDay(TimeOfDay.fromDateTime(heure), alwaysUse24HourFormat: true)}',
                                  ?vente.paiement?.libelle,
                                  if (vente.enAttente) 'pas encore envoyée',
                                ].join(', '),
                              }),
                              if (vente.annulee)
                                Text(
                                  'Annulée',
                                  style: TextStyle(
                                    color: theme.colorScheme.error,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              for (final ligne in vente.lignes) ...[
                                const SizedBox(height: 8),
                                Text(
                                  '${ligne.nom}, ${ligne.code ?? 'quantité ${ligne.quantite}'}',
                                ),
                                if (ligne.retourne)
                                  Text(
                                    'Retourné par le client',
                                    style: TextStyle(
                                      color: theme.colorScheme.error,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                if (ligne.prixAffiche case final affiche?)
                                  Text(
                                    switch (ligne.decision) {
                                      'confirme' => 'Prix confirmé',
                                      'conteste' => [
                                        'Prix contesté',
                                        ?ligne.reponse,
                                      ].join(' : '),
                                      _ =>
                                        'Prix à confirmer, affiché '
                                            '${stock.ecrire(affiche)}',
                                    },
                                    style: TextStyle(
                                      color: ligne.decision == 'conteste'
                                          ? theme.colorScheme.error
                                          : null,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                              if (vente.annulable(
                                etat!.delaiAnnulation,
                                DateTime.now(),
                              ))
                                Align(
                                  alignment: Alignment.centerRight,
                                  child: TextButton(
                                    onPressed: () =>
                                        annulerVente(context, ref, vente.id),
                                    child: const Text('Annuler la vente'),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Motif extends StatefulWidget {
  const _Motif();

  @override
  State<_Motif> createState() => _MotifState();
}

class _MotifState extends State<_Motif> {
  final _motif = TextEditingController();

  @override
  void dispose() {
    _motif.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Annuler la vente ?'),
    content: TextField(
      controller: _motif,
      autofocus: true,
      maxLength: 200,
      textCapitalization: TextCapitalization.sentences,
      onChanged: (_) => setState(() {}),
      decoration: const InputDecoration(
        labelText: 'Motif',
        helperText: 'Les articles reviennent en stock.',
        border: OutlineInputBorder(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Garder la vente'),
      ),
      FilledButton(
        onPressed: _motif.text.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _motif.text.trim()),
        child: const Text('Annuler la vente'),
      ),
    ],
  );
}
