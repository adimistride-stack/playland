import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import 'elements.dart';
import 'page_confirmation.dart';
import 'panier.dart';
import 'stock.dart';
import 'vente.dart';

/// F23, F24, F27 : le panier, les prix convenus et le paiement. Une fois la vente validée, la page
/// cède la place à la confirmation et rend une phrase qui la résume.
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
      final vente = await ref.read(synchronisationProvider.notifier).ajouter(
        Nature.vente,
        {
          'articles': [for (final ligne in lignes) ligne.enLigne()],
          'paiement': _paiement!.code,
        },
      );
      panier.vider();
      final resume = lignes.length == 1 && lignes.single.quantite == 1
          ? 'Vendu : ${lignes.single.nom}, $total.'
          : 'Vendu : ${ecrireArticles(lignes)}, $total.';
      await navigation.pushReplacement<void, String>(
        MaterialPageRoute(builder: (_) => PageConfirmation(vente: vente)),
        result: resume,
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
    final couleurs = theme.colorScheme;
    final complet =
        stock != null &&
        lignes.every(
          (ligne) => ligne.complete && (_enCours || ligne.enStock(stock)),
        );
    final total = stock?.ecrire(totalDe(lignes)) ?? '';
    return Scaffold(
      appBar: AppBar(
        title: Text(
          lignes.isEmpty ? 'Panier' : 'Panier · ${ecrireArticles(lignes)}',
        ),
        actions: [
          if (lignes.isNotEmpty && !_enCours)
            MenuPoints({
              'Vider le panier': ref.read(panierProvider.notifier).vider,
            }),
        ],
      ),
      bottomNavigationBar: lignes.isEmpty
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: _enCours || !complet || _paiement == null
                    ? null
                    : () => _valider(lignes, total),
                icon: const Icon(Icons.check),
                label: const Text('Valider la vente'),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    if (lignes.isEmpty) const Text('Le panier est vide.'),
                    if (stock != null)
                      for (final ligne in lignes)
                        _Ligne(
                          key: ObjectKey(ligne.cle),
                          ligne: ligne,
                          stock: stock,
                          fige: _enCours,
                        ),
                    TextButton.icon(
                      onPressed: _enCours
                          ? null
                          : () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.add),
                      label: const Text('Ajouter un article'),
                    ),
                    if (lignes.isNotEmpty) ...[
                      Text(
                        'Mode de paiement',
                        style: theme.textTheme.titleSmall,
                      ),
                      DropdownButtonFormField<Paiement>(
                        icon: const Icon(Icons.keyboard_arrow_down),
                        initialValue: _paiement,
                        isExpanded: true,
                        hint: const Text('Choisir'),
                        items: [
                          for (final paiement in Paiement.values)
                            DropdownMenuItem(
                              value: paiement,
                              child: Text(paiement.libelle),
                            ),
                        ],
                        onChanged: _enCours
                            ? null
                            : (choix) => setState(() => _paiement = choix),
                      ),
                      if (lignes.any((l) => l.negocie && l.prix != null))
                        Encart(
                          'La vente sera enregistrée. Le responsable devra confirmer le prix '
                          'négocié.',
                          fond: couleurs.tertiaryContainer,
                          encre: couleurs.onTertiaryContainer,
                        ),
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          alignment: WrapAlignment.spaceBetween,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Total à encaisser',
                              style: theme.textTheme.titleSmall,
                            ),
                            Text(total, style: theme.textTheme.headlineSmall),
                          ],
                        ),
                      ),
                    ],
                    if (_erreur case final erreur?)
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          erreur,
                          style: TextStyle(color: couleurs.error),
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

/// Un téléphone montre son prix affiché et le prix convenu. Un accessoire tient sur une ligne, qui
/// s'ouvre au toucher pour changer son prix.
class _Ligne extends ConsumerStatefulWidget {
  const _Ligne({
    required this.ligne,
    required this.stock,
    required this.fige,
    super.key,
  });

  final LignePanier ligne;
  final Stock stock;
  final bool fige;

  @override
  ConsumerState<_Ligne> createState() => _LigneState();
}

class _LigneState extends ConsumerState<_Ligne> {
  late final _prix = TextEditingController(
    text: switch (widget.ligne.prix) {
      final prix? => ecrireMontant(prix, widget.stock.decimales, '').trim(),
      null => '',
    },
  );
  late final _motif = TextEditingController(text: widget.ligne.motif);
  bool _ouverte = false;

  @override
  void dispose() {
    _prix.dispose();
    _motif.dispose();
    super.dispose();
  }

  void _changer() => ref
      .read(panierProvider.notifier)
      .changer(
        widget.ligne.auPrix(widget.stock.lireMontant(_prix.text), _motif.text),
      );

  @override
  Widget build(BuildContext context) {
    final ligne = widget.ligne;
    final stock = widget.stock;
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final discret = theme.textTheme.bodySmall?.copyWith(
      color: couleurs.onSurfaceVariant,
    );
    final produit = stock.produitDe(ligne.modele);
    final ouverte = ligne.code != null || _ouverte || ligne.negocie;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: ouverte || widget.fige
            ? null
            : () => setState(() => _ouverte = true),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Row(
                spacing: 12,
                children: [
                  Vignette(photo: produit?.photo, taille: 40),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ligne.nom, style: theme.textTheme.titleSmall),
                        Text(
                          ligne.code == null
                              ? '${ligne.quantite} × ${stock.ecrire(ligne.prix ?? ligne.prixAffiche)}'
                              : [
                                  ligne.code!,
                                  if (produit?.description case final texte?
                                      when texte.isNotEmpty)
                                    texte.split(' · ').first,
                                  ?produit?.fiches[ligne.code],
                                ].join(' · '),
                          style: discret,
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: widget.fige
                        ? null
                        : () =>
                              ref.read(panierProvider.notifier).retirer(ligne),
                    tooltip: 'Retirer du panier',
                    icon: const Icon(Icons.delete_outline),
                  ),
                ],
              ),
              if (ouverte) ...[
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Prix affiché', style: discret),
                    Text(
                      stock.ecrire(ligne.prixAffiche),
                      style: theme.textTheme.titleSmall,
                    ),
                  ],
                ),
                Champ(
                  ligne.code == null
                      ? 'Prix convenu pour une pièce (${nomDevise(stock.devise)})'
                      : 'Prix convenu (${nomDevise(stock.devise)})',
                  child: TextField(
                    controller: _prix,
                    enabled: !widget.fige,
                    onChanged: (_) => _changer(),
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    textInputAction: TextInputAction.next,
                    style: TextStyle(
                      color: couleurs.primary,
                      fontWeight: FontWeight.w700,
                    ),
                    decoration: InputDecoration(
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10),
                        borderSide: BorderSide(color: couleurs.primary),
                      ),
                      suffixIcon: const Icon(Icons.edit_outlined),
                      errorText: ligne.prix == null
                          ? 'Ce montant n\'est pas valable.'
                          : null,
                    ),
                  ),
                ),
                if (ligne.negocie)
                  Champ(
                    'Motif',
                    child: TextField(
                      controller: _motif,
                      enabled: !widget.fige,
                      onChanged: (_) => _changer(),
                      maxLength: 200,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(counterText: ''),
                    ),
                  ),
              ],
              if (!widget.fige && !ligne.enStock(stock))
                Text(
                  'Plus en stock : retirez cet article.',
                  style: TextStyle(color: couleurs.error),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
