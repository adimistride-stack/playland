import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../../core/theme.dart';
import '../accueil/barre.dart';
import '../vente/elements.dart';
import '../vente/page_vente.dart';
import 'historique.dart';
import 'page_refus.dart';
import 'synchronisation.dart';

/// Planche 11 : ce qui attend le réseau et ce qui est déjà parti.
class PageSynchronisation extends ConsumerWidget {
  const PageSynchronisation({this.choisir, super.key});

  /// Change d'onglet ; sans lui, la barre du bas ramène à la première page.
  final ValueChanged<Onglet>? choisir;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(synchronisationProvider).value;
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final bleu = bleuPlayland(theme.brightness);
    final vendre = etat?.stock == null
        ? null
        : () => Navigator.of(context)
              .push<void>(MaterialPageRoute(builder: (_) => const PageVente()));
    String heure(DateTime moment) => MaterialLocalizations.of(context)
        .formatTimeOfDay(
          TimeOfDay.fromDateTime(moment.toLocal()),
          alwaysUse24HourFormat: true,
        );

    final attente = etat == null
        ? const <Geste>[]
        : resumer(etat.operations.where((o) => o.refus == null), etat);
    final envoyes = etat == null
        ? const <Geste>[]
        : resumer(etat.envoyees, etat);
    final derniere = switch (etat?.synchroniseLe) {
      final moment? => 'Dernière synchronisation à ${heure(moment)}.',
      null => 'Jamais synchronisé sur ce téléphone.',
    };

    Widget carte(String titre, List<Geste> gestes, {required bool parti}) =>
        Card(
          margin: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 4),
                child: Text(titre, style: theme.textTheme.titleSmall),
              ),
              for (final (rang, geste) in gestes.indexed) ...[
                if (rang > 0) const Divider(height: 1),
                ListTile(
                  leading: _Icone(geste.nature, parti: parti),
                  title: Text(geste.titre),
                  subtitle: Text('${geste.detail} · ${heure(geste.faiteLe)}'),
                  trailing: Icon(
                    parti ? Icons.done_all : Icons.schedule,
                    color: couleurs.onSurfaceVariant,
                    semanticLabel: parti ? 'Envoyée' : 'En attente',
                  ),
                ),
              ],
            ],
          ),
        );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Synchronisation'),
        actions: [
          MenuPoints({
            'Synchroniser maintenant': () =>
                ref.read(synchronisationProvider.notifier).synchroniser(),
            if (etat != null && etat.refusees.isNotEmpty)
              'Opérations refusées': () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const PageRefus()),
              ),
          }),
        ],
      ),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (vendre != null)
            Padding(
              padding: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: vendre,
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Nouvelle vente'),
              ),
            ),
          Barre(
            courant: Onglet.plus,
            vendre: vendre,
            choisir:
                choisir ??
                (_) => Navigator.of(context).popUntil((route) => route.isFirst),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (etat?.horsLigne ?? false)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: couleurs.tertiaryContainer,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 6,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Icon(Icons.wifi_off, color: couleurs.tertiary),
                      Text(
                        'Mode hors ligne',
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: couleurs.tertiary,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    derniere,
                    style: TextStyle(color: couleurs.onSurfaceVariant),
                  ),
                ],
              ),
            )
          else
            Text(derniere, style: TextStyle(color: couleurs.onSurfaceVariant)),
          const SizedBox(height: 12),
          if (attente.isNotEmpty) ...[
            carte(
              attente.length == 1
                  ? '1 opération en attente'
                  : '${attente.length} opérations en attente',
              attente,
              parti: false,
            ),
            const SizedBox(height: 12),
          ],
          Encart(
            'Vous pouvez continuer à vendre. Les opérations partiront automatiquement au retour '
            'du réseau.',
            fond: bleu.fond,
            encre: bleu.encre,
          ),
          if (envoyes.isNotEmpty) ...[
            const SizedBox(height: 12),
            carte('Déjà synchronisé', envoyes, parti: true),
          ],
        ],
      ),
    );
  }
}

class _Icone extends StatelessWidget {
  const _Icone(this.nature, {required this.parti});

  final Nature nature;
  final bool parti;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: parti ? couleurs.primaryContainer : couleurs.tertiaryContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(
        parti
            ? Icons.check_circle_outline
            : switch (nature) {
                Nature.vente => Icons.shopping_bag_outlined,
                Nature.versement => Icons.account_balance_wallet_outlined,
                Nature.retour || Nature.annulation => Icons.undo,
                Nature.inventaire => Icons.assignment_turned_in_outlined,
                _ => Icons.inventory_2_outlined,
              },
        size: 20,
        color: parti ? couleurs.primary : couleurs.tertiary,
      ),
    );
  }
}
