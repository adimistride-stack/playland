import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../connexion/depot_comptes.dart';
import '../reception/viseur.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import 'elements.dart';
import 'page_ajout.dart';
import 'page_vente.dart';
import 'stock.dart';

enum _Rayon {
  tous('Tous'),
  telephones('Téléphones'),
  accessoires('Accessoires');

  const _Rayon(this.libelle);

  final String libelle;

  bool contient(Produit produit) => switch (this) {
    tous => true,
    telephones =>
      produit.parUnite &&
          (produit.categorie.isEmpty ||
              produit.categorie.startsWith('Téléphones')),
    accessoires => !produit.parUnite,
  };
}

/// Planche 02, F30 : le stock de la boutique, lisible sans Internet.
class PageMonStock extends ConsumerStatefulWidget {
  const PageMonStock({this.retour, super.key});

  final VoidCallback? retour;

  @override
  ConsumerState<PageMonStock> createState() => _PageMonStockState();
}

class _PageMonStockState extends ConsumerState<PageMonStock> {
  final _recherche = TextEditingController();
  _Rayon _rayon = _Rayon.tous;
  String? _categorie;

  @override
  void initState() {
    super.initState();
    Future(_actualiser);
  }

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  Future<void> _actualiser() async {
    if (mounted) {
      await ref.read(synchronisationProvider.notifier).synchroniser();
    }
  }

  Future<void> _scanner() async {
    final code = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const _ScanCode()));
    if (code != null && mounted) setState(() => _recherche.text = code);
  }

  Future<void> _filtrer(List<String> categories) async {
    final choix = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          for (final (libelle, valeur) in [
            ('Toutes les catégories', ''),
            for (final nom in categories) (nom, nom),
          ])
            ListTile(
              title: Text(libelle),
              selected: valeur == (_categorie ?? ''),
              onTap: () => Navigator.pop(context, valeur),
            ),
        ],
      ),
    );
    if (choix != null && mounted) {
      setState(() => _categorie = choix.isEmpty ? null : choix);
    }
  }

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final etat = ref.watch(synchronisationProvider).value;
    final stock = etat?.stock;
    final boutique = ref.watch(compteProvider).value?.compte?.pointDeVente;
    final categories = stock?.categories ?? const <String>[];
    // Une catégorie peut disparaître à la relecture.
    final categorie = categories.contains(_categorie) ? _categorie : null;
    final lignes = [
      for (final ligne
          in stock?.consulter(_recherche.text, categorie) ?? const [])
        if (_rayon.contient(ligne.produit)) ligne,
    ];
    final ailleurs =
        stock?.ailleurs(_recherche.text, etat!.envois) ?? const <String>[];
    return Scaffold(
      appBar: AppBar(
        leading: widget.retour == null
            ? null
            : BackButton(onPressed: widget.retour),
        title: const Text('Mon stock'),
        actions: [
          MenuPoints({
            'Ajouter un appareil': () => Navigator.of(
              context,
            ).push<void>(MaterialPageRoute(builder: (_) => const PageAjout())),
            'Actualiser': _actualiser,
          }),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _actualiser,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                    if (boutique != null)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          boutique,
                          style: TextStyle(color: couleurs.onSurfaceVariant),
                        ),
                      ),
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _recherche,
                            onChanged: (_) => setState(() {}),
                            autocorrect: false,
                            decoration: const InputDecoration(
                              hintText: 'Modèle, code ou IMEI',
                              prefixIcon: Icon(Icons.search),
                            ),
                          ),
                        ),
                        IconButton.outlined(
                          onPressed: _scanner,
                          style: IconButton.styleFrom(
                            minimumSize: const Size(52, 52),
                            backgroundColor: couleurs.surface,
                            side: BorderSide(color: couleurs.outline),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          tooltip: 'Scanner un code',
                          icon: const Icon(Icons.qr_code_scanner),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _Segments(
                      choisi: _rayon,
                      choisir: (rayon) => setState(() => _rayon = rayon),
                    ),
                    const SizedBox(height: 12),
                    for (final texte in ailleurs)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(texte),
                      ),
                    if (stock != null)
                      Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                              padding: const EdgeInsets.fromLTRB(14, 6, 4, 2),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      lignes.length > 1
                                          ? '${lignes.length} modèles'
                                          : '${lignes.length} modèle',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w700,
                                          ),
                                    ),
                                  ),
                                  IconButton(
                                    onPressed: () => _filtrer(categories),
                                    tooltip: 'Filtrer par catégorie',
                                    isSelected: categorie != null,
                                    icon: const Icon(Icons.tune),
                                  ),
                                ],
                              ),
                            ),
                            if (lignes.isEmpty && ailleurs.isEmpty)
                              const Padding(
                                padding: EdgeInsets.fromLTRB(14, 0, 14, 14),
                                child: Text('Aucun article ne correspond.'),
                              ),
                            for (final (:produit, :telephones) in lignes)
                              _Modele(
                                // Une recherche par code ouvre la ligne trouvée.
                                key: ValueKey((
                                  produit.modele,
                                  telephones.length < produit.telephones.length,
                                )),
                                stock: stock,
                                produit: produit,
                                telephones: telephones,
                              ),
                          ],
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

class _Segments extends StatelessWidget {
  const _Segments({required this.choisi, required this.choisir});

  final _Rayon choisi;
  final ValueChanged<_Rayon> choisir;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: couleurs.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          for (final rayon in _Rayon.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: rayon == choisi,
                child: Material(
                  color: rayon == choisi
                      ? couleurs.surface
                      : Colors.transparent,
                  elevation: rayon == choisi ? 1 : 0,
                  borderRadius: BorderRadius.circular(8),
                  child: InkWell(
                    onTap: () => choisir(rayon),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11),
                      child: Text(
                        rayon.libelle,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: rayon == choisi
                              ? couleurs.onPrimaryContainer
                              : couleurs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// La ligne d'un modèle ; au toucher, ses téléphones.
class _Modele extends StatelessWidget {
  const _Modele({
    required this.stock,
    required this.produit,
    required this.telephones,
    super.key,
  });

  final Stock stock;
  final Produit produit;
  final Map<String, List<String>> telephones;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final disponible = produit.disponible;
    final ouverte = telephones.length < produit.telephones.length;
    return ExpansionTile(
      initiallyExpanded: ouverte,
      tilePadding: const EdgeInsets.symmetric(horizontal: 14),
      shape: Border(top: BorderSide(color: couleurs.outlineVariant)),
      collapsedShape: Border(top: BorderSide(color: couleurs.outlineVariant)),
      leading: Vignette(photo: produit.photo, taille: 40),
      title: Text(produit.nom),
      subtitle: Text(stock.ecrirePrix(produit) ?? 'Prix à fixer'),
      trailing: Pastille(
        disponible > 1 ? '$disponible unités' : '$disponible unité',
        fond: produit.faible
            ? couleurs.tertiaryContainer
            : couleurs.primaryContainer,
        encre: produit.faible
            ? couleurs.onTertiaryContainer
            : couleurs.onPrimaryContainer,
      ),
      children: [
        if (produit.faible)
          ListTile(title: Text('Stock faible (seuil ${produit.seuil})')),
        if (produit.description.isNotEmpty)
          ListTile(
            dense: true,
            title: Text('${produit.marque} · ${produit.description}'),
          ),
        for (final MapEntry(key: code, value: imeis) in telephones.entries)
          ListTile(
            dense: true,
            shape: Border(top: BorderSide(color: couleurs.outlineVariant)),
            title: Text(
              code,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              produit.fiches[code] ??
                  (imeis.isEmpty ? 'État non noté' : 'IMEI ${imeis.first}'),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 4,
              children: [
                Text(switch (produit.prixDe(code)) {
                  final prix? => stock.ecrire(prix),
                  null => 'Prix à fixer',
                }, style: Theme.of(context).textTheme.titleSmall),
                const Icon(Icons.chevron_right),
              ],
            ),
            onTap: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              useSafeArea: true,
              builder: (_) =>
                  _Telephone(stock: stock, produit: produit, code: code),
            ),
          ),
      ],
    );
  }
}

/// Un téléphone et tout ce que le vendeur peut en savoir : jamais de prix d'achat.
class _Telephone extends StatelessWidget {
  const _Telephone({
    required this.stock,
    required this.produit,
    required this.code,
  });

  final Stock stock;
  final Produit produit;
  final String code;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final prix = produit.prixDe(code);
    Widget ligne(String libelle, String valeur) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 16,
        children: [
          Text(
            libelle,
            style: TextStyle(color: theme.colorScheme.onSurfaceVariant),
          ),
          Expanded(child: Text(valeur, textAlign: TextAlign.end)),
        ],
      ),
    );
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            spacing: 12,
            children: [
              Vignette(photo: produit.photo, taille: 72),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(produit.nom, style: theme.textTheme.titleMedium),
                    Text(
                      [
                        produit.marque,
                        produit.description,
                      ].where((t) => t.isNotEmpty).join(' · '),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ligne('Prix de vente', prix == null ? 'À fixer' : stock.ecrire(prix)),
          ligne('Code', code),
          ligne('Batterie et état', produit.fiches[code] ?? 'Non notés'),
          ligne(
            'IMEI',
            produit.telephones[code]!.isEmpty
                ? 'Non noté'
                : produit.telephones[code]!.join('\n'),
          ),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: prix == null
                ? null
                : () {
                    final navigation = Navigator.of(context)..pop();
                    navigation.push<void>(
                      MaterialPageRoute(
                        builder: (_) =>
                            PageVente(article: (produit: produit, code: code)),
                      ),
                    );
                  },
            icon: const Icon(Icons.shopping_bag_outlined),
            label: const Text('Vendre ce téléphone'),
          ),
        ],
      ),
    );
  }
}

/// Rend le code lu, pour le chercher.
class _ScanCode extends ConsumerStatefulWidget {
  const _ScanCode();

  @override
  ConsumerState<_ScanCode> createState() => _ScanCodeState();
}

class _ScanCodeState extends ConsumerState<_ScanCode> {
  bool _trouve = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scanner un code')),
    body: SafeArea(
      child: ref.watch(viseurProvider)((code) {
        if (_trouve) return;
        _trouve = true;
        Navigator.pop(context, code.trim().toUpperCase());
      }),
    ),
  );
}
