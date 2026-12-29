import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../synchronisation/synchronisation.dart';
import 'stock.dart';

/// Étiquette abîmée ou absente : l'article se choisit dans le stock. Rend un `Article`.
class PageStock extends ConsumerStatefulWidget {
  const PageStock({this.recherche = '', super.key});

  final String recherche;

  @override
  ConsumerState<PageStock> createState() => _PageStockState();
}

class _PageStockState extends ConsumerState<PageStock> {
  late final _recherche = TextEditingController(text: widget.recherche);

  @override
  void dispose() {
    _recherche.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stock = ref.watch(synchronisationProvider).value?.stock;
    final cherche = _recherche.text.trim().toUpperCase();
    final articles = <Article>[
      for (final produit in stock?.produits ?? const <Produit>[])
        if (produit.parUnite)
          for (final MapEntry(key: code, value: imeis)
              in produit.telephones.entries)
            if ([
              code,
              produit.designation.toUpperCase(),
              ...imeis,
            ].any((texte) => texte.contains(cherche)))
              (produit: produit, code: code)
            else if (produit.quantite > 0 &&
                produit.designation.toUpperCase().contains(cherche))
              (produit: produit, code: null),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Chercher dans le stock')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _recherche,
                onChanged: (_) => setState(() {}),
                autocorrect: false,
                decoration: const InputDecoration(
                  labelText: 'Modèle, code ou IMEI',
                  prefixIcon: Icon(Icons.search),
                  border: OutlineInputBorder(),
                ),
              ),
            ),
            Expanded(
              child: articles.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Text('Aucun article en stock ne correspond.'),
                      ),
                    )
                  : ListView.builder(
                      itemCount: articles.length,
                      itemBuilder: (context, rang) {
                        final (:produit, :code) = articles[rang];
                        return ListTile(
                          title: Text(produit.nom),
                          subtitle: Text(
                            code == null
                                ? '${produit.quantite} en stock'
                                : [
                                    code,
                                    ?produit.fiches[code],
                                    for (final imei
                                        in produit.telephones[code]!)
                                      'IMEI $imei',
                                  ].join('\n'),
                          ),
                          trailing: Text(
                            (code == null || produit.prixDe(code) == null
                                    ? stock!.ecrirePrix(produit)
                                    : stock!.ecrire(produit.prixDe(code)!)) ??
                                'Sans prix',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          onTap: () => Navigator.pop(context, articles[rang]),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
