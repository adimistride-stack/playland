import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import 'panier.dart';
import 'vente.dart';

/// F23, F24 : le panier, le moyen de paiement, puis la validation. Rend une phrase qui résume la
/// vente.
class PagePanier extends ConsumerStatefulWidget {
  const PagePanier({super.key});

  @override
  ConsumerState<PagePanier> createState() => _PagePanierState();
}

class _PagePanierState extends ConsumerState<PagePanier> {
  Paiement? _paiement;
  bool _enCours = false;
  String? _erreur;

  Future<void> _valider(List<LignePanier> lignes, String total) async {
    final navigation = Navigator.of(context);
    final panier = ref.read(panierProvider.notifier);
    setState(() => _enCours = true);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(Nature.vente, {
        'articles': [for (final ligne in lignes) ligne.enLigne()],
        'paiement': _paiement!.code,
      });
      panier.vider();
      navigation.pop(
        lignes.length == 1 && lignes.single.quantite == 1
            ? 'Vendu : ${lignes.single.nom}, $total.'
            : 'Vendu : ${ecrireArticles(lignes)}, $total.',
      );
    } on Exception {
      if (!mounted) return;
      setState(() {
        _enCours = false;
        _erreur = 'La vente n\'a pas pu être enregistrée sur le téléphone. Vérifiez la place libre.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lignes = ref.watch(panierProvider);
    final stock = ref.watch(synchronisationProvider).value?.stock;
    final theme = Theme.of(context);
    final complet =
        stock != null &&
        (_enCours || lignes.every((ligne) => ligne.enStock(stock)));
    final total = stock?.ecrire(totalDe(lignes)) ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('Encaisser')),
      bottomNavigationBar: lignes.isEmpty
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: _enCours || !complet || _paiement == null
                    ? null
                    : () => _valider(lignes, total),
                child: Text('Valider la vente, $total'),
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
                  if (lignes.isEmpty) const Text('Le panier est vide.'),
                  for (final ligne in lignes)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(ligne.nom),
                      subtitle: Text(
                        [
                          ligne.code ?? 'Quantité : ${ligne.quantite}',
                          if (stock != null)
                            stock.ecrire(ligne.prix * ligne.quantite),
                          if (ligne.negocie) 'Prix à confirmer',
                          if (stock != null &&
                              !_enCours &&
                              !ligne.enStock(stock))
                            'Plus en stock : retirez cet article.',
                        ].join('\n'),
                      ),
                      trailing: IconButton(
                        onPressed: _enCours
                            ? null
                            : () => ref
                                  .read(panierProvider.notifier)
                                  .retirer(ligne),
                        tooltip: 'Retirer du panier',
                        icon: const Icon(Icons.close),
                      ),
                    ),
                  if (lignes.isNotEmpty) ...[
                    const Divider(),
                    Text('Total', style: theme.textTheme.titleMedium),
                    Text(
                      total,
                      style: theme.textTheme.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      'Moyen de paiement',
                      style: theme.textTheme.titleMedium,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final paiement in Paiement.values)
                          ChoiceChip(
                            label: Text(paiement.libelle),
                            selected: _paiement == paiement,
                            onSelected: (_) =>
                                setState(() => _paiement = paiement),
                          ),
                      ],
                    ),
                  ],
                  if (_erreur case final erreur?)
                    Semantics(
                      liveRegion: true,
                      child: Text(
                        erreur,
                        style: TextStyle(color: theme.colorScheme.error),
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
