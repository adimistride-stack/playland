import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import 'elements.dart';
import 'page_confirmation.dart';
import 'stock.dart';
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

/// F26, F27 : les ventes récentes, une ligne chacune ; le détail, avec l'annulation, au toucher.
class PageVentes extends ConsumerWidget {
  const PageVentes({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(synchronisationProvider).value;
    final stock = etat?.stock;
    final ventes = etat?.ventes ?? const <Vente>[];
    return Scaffold(
      appBar: AppBar(titleSpacing: 16, title: const Text('Mes ventes')),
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
                  else if (stock != null)
                    Card(
                      margin: EdgeInsets.zero,
                      clipBehavior: Clip.antiAlias,
                      child: Column(
                        children: ListTile.divideTiles(
                          context: context,
                          tiles: [
                            for (final vente in ventes)
                              _Rangee(vente: vente, stock: stock),
                          ],
                        ).toList(),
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

class _Rangee extends StatelessWidget {
  const _Rangee({required this.vente, required this.stock});

  final Vente vente;
  final Stock stock;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final dates = MaterialLocalizations.of(context);
    final faite = vente.faiteLe.toLocal();
    final premiere = vente.lignes.firstOrNull;
    final autres = vente.lignes.length - 1;
    // Un seul mot, le plus urgent ; le détail de la vente dit le reste.
    final etat = vente.annulee
        ? 'Annulée'
        : vente.lignes.any((l) => l.retourne)
        ? 'Retour'
        : vente.lignes.any((l) => l.decision == 'conteste')
        ? 'Prix contesté'
        : vente.lignes.any((l) => l.prixAffiche != null && l.decision == null)
        ? 'Prix à confirmer'
        : vente.enAttente
        ? 'En attente'
        : null;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 12),
      horizontalTitleGap: 10,
      leading: Vignette(
        photo: stock.produitDe(premiere?.modele)?.photo,
        taille: 40,
      ),
      title: Text(
        '${premiere?.nom ?? 'Vente'}${autres > 0 ? ' + $autres' : ''}',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: Text(
        [
          ?vente.reference,
          if (!DateUtils.isSameDay(faite, DateTime.now()))
            dates.formatShortDate(faite),
          dates.formatTimeOfDay(
            TimeOfDay.fromDateTime(faite),
            alwaysUse24HourFormat: true,
          ),
        ].join(' · '),
      ),
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text(
            stock.ecrire(vente.total),
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: couleurs.onSurface,
              decoration: vente.annulee ? TextDecoration.lineThrough : null,
            ),
          ),
          if (etat != null)
            Text(
              etat,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: couleurs.error,
              ),
            ),
        ],
      ),
      onTap: () => Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => PageConfirmation(vente: vente.id, neuve: false),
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
