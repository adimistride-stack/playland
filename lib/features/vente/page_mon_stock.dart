import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';

/// F30 : le stock de la boutique, lisible sans Internet.
class PageMonStock extends ConsumerStatefulWidget {
  const PageMonStock({super.key});

  @override
  ConsumerState<PageMonStock> createState() => _PageMonStockState();
}

class _PageMonStockState extends ConsumerState<PageMonStock> {
  String _recherche = '';
  String? _categorie;

  @override
  void initState() {
    super.initState();
    Future(_actualiser);
  }

  Future<void> _actualiser() async {
    if (mounted) {
      await ref.read(synchronisationProvider.notifier).synchroniser();
    }
  }

  @override
  Widget build(BuildContext context) {
    final alerte = Theme.of(context).colorScheme.error;
    final etat = ref.watch(synchronisationProvider).value;
    final stock = etat?.stock;
    final categories = stock?.categories ?? const <String>[];
    // Une catégorie peut disparaître à la relecture.
    final categorie = categories.contains(_categorie) ? _categorie : null;
    final lignes = stock?.consulter(_recherche, categorie) ?? const [];
    final ailleurs =
        stock?.ailleurs(_recherche, etat!.envois) ?? const <String>[];
    return Scaffold(
      appBar: AppBar(title: const Text('Mon stock')),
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
                    TextField(
                      onChanged: (texte) => setState(() => _recherche = texte),
                      autocorrect: false,
                      decoration: const InputDecoration(
                        labelText: 'Modèle, code ou IMEI',
                        prefixIcon: Icon(Icons.search),
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (categories.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String?>(
                        initialValue: categorie,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Catégorie',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          const DropdownMenuItem(child: Text('Toutes')),
                          for (final nom in categories)
                            DropdownMenuItem(value: nom, child: Text(nom)),
                        ],
                        onChanged: (nom) => setState(() => _categorie = nom),
                      ),
                    ],
                    const SizedBox(height: 8),
                    for (final texte in ailleurs)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(texte),
                      ),
                    if (lignes.isEmpty && ailleurs.isEmpty)
                      const Padding(
                        padding: EdgeInsets.only(top: 8),
                        child: Text('Aucun article ne correspond.'),
                      ),
                    for (final (:produit, :telephones) in lignes)
                      ExpansionTile(
                        // Une recherche par code ouvre la ligne trouvée.
                        key: ValueKey((
                          produit.modele,
                          telephones.length < produit.telephones.length,
                        )),
                        initiallyExpanded:
                            telephones.length < produit.telephones.length,
                        tilePadding: EdgeInsets.zero,
                        title: Text(produit.nom),
                        subtitle: Text.rich(
                          TextSpan(
                            text: '${produit.disponible} en stock',
                            children: [
                              if (produit.faible)
                                TextSpan(
                                  text:
                                      ', stock faible (seuil ${produit.seuil})',
                                  style: TextStyle(
                                    color: alerte,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        children: [
                          if (produit.prix case final prix?)
                            ListTile(
                              title: Text('Prix : ${stock!.ecrire(prix)}'),
                            ),
                          for (final MapEntry(key: code, value: imeis)
                              in telephones.entries)
                            ListTile(
                              title: Text(code),
                              subtitle: imeis.isEmpty
                                  ? null
                                  : Text(
                                      imeis
                                          .map((imei) => 'IMEI $imei')
                                          .join('\n'),
                                    ),
                            ),
                        ],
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
