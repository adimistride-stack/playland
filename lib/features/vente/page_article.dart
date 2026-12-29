import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/base_locale.dart';
import '../reception/fiche_telephone.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/depot_synchronisation.dart';
import '../synchronisation/synchronisation.dart';
import 'panier.dart';

/// Téléchargée une seule fois, puis lue sur le téléphone. Null si elle n'est pas encore venue.
final photoProvider = FutureProvider.autoDispose.family<Uint8List?, String>((
  ref,
  nom,
) async {
  final base = await ref.watch(baseLocaleProvider.future);
  if (await base.lireFichier(nom) case final photo?) return photo;
  try {
    final photo = await ref.read(depotSynchronisationProvider).lirePhoto(nom);
    await base.garderFichier(nom, photo);
    return photo;
  } on Exception {
    return null;
  }
});

/// Le modèle, sa photo et son prix, négocié au besoin (F27). Met l'article au panier. Rend vrai
/// pour encaisser tout de suite, faux pour continuer, null si rien n'est ajouté.
class PageArticle extends ConsumerStatefulWidget {
  const PageArticle({required this.modele, required this.code, super.key});

  final String modele;
  final String? code;

  @override
  ConsumerState<PageArticle> createState() => _PageArticleState();
}

class _PageArticleState extends ConsumerState<PageArticle> {
  final _prix = TextEditingController();
  final _motif = TextEditingController();
  int _quantite = 1;
  bool _negocie = false;

  @override
  void dispose() {
    _prix.dispose();
    _motif.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final stock = ref.watch(synchronisationProvider).value?.stock;
    final produit = stock?.produitDe(widget.modele);
    final imeis = produit?.telephones[widget.code];
    // Ce qui est déjà au panier n'est plus à vendre.
    ref.watch(panierProvider);
    final panier = ref.read(panierProvider.notifier);
    final libre = (produit?.quantite ?? 0) - panier.quantiteDe(widget.modele);
    final present = widget.code == null ? libre >= _quantite : imeis != null;
    if (stock == null || produit == null || !present) {
      return Scaffold(
        appBar: AppBar(title: const Text('Vente')),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Cet article n\'est plus en stock.'),
        ),
      );
    }
    final theme = Theme.of(context);
    final textes = theme.textTheme;
    final prix = produit.prix;
    final paye = _negocie ? stock.lireMontant(_prix.text) : prix;
    final motif = _motif.text.trim();
    final complet =
        paye != null && (!_negocie || paye == prix || motif.isNotEmpty);

    void ajouter(bool encaisser) {
      panier.ajouter(
        LignePanier(
          modele: produit.modele,
          nom: produit.nom,
          code: widget.code,
          quantite: widget.code == null ? _quantite : 1,
          prixAffiche: prix!,
          prix: paye!,
          motif: motif,
        ),
      );
      Navigator.of(context).pop(encaisser);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Vente')),
      bottomNavigationBar: prix == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.viewInsetsOf(context).bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      onPressed: complet ? () => ajouter(true) : null,
                      child: Text(
                        paye == null
                            ? 'Encaisser'
                            : 'Encaisser, ${stock.ecrire(paye * _quantite)}',
                      ),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: complet ? () => ajouter(false) : null,
                      child: const Text('Ajouter au panier et continuer'),
                    ),
                  ],
                ),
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
                  _Photo(photo: produit.photo),
                  const SizedBox(height: 16),
                  Text(produit.nom, style: textes.titleMedium),
                  const SizedBox(height: 4),
                  Text(
                    prix == null ? 'Prix à fixer' : stock.ecrire(prix),
                    style: textes.headlineMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (prix == null)
                    const Text(
                      'Ce modèle n\'a pas encore de prix dans votre devise. Demandez-le à votre '
                      'administrateur.',
                    )
                  else if (!_negocie)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => setState(() => _negocie = true),
                        child: const Text('Vendre à un autre prix'),
                      ),
                    )
                  else ...[
                    const SizedBox(height: 8),
                    TextField(
                      controller: _prix,
                      autofocus: true,
                      onChanged: (_) => setState(() {}),
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      textInputAction: TextInputAction.next,
                      decoration: InputDecoration(
                        labelText: widget.code == null
                            ? 'Prix convenu pour une pièce'
                            : 'Prix convenu',
                        suffixText: stock.devise,
                        border: const OutlineInputBorder(),
                        errorText:
                            _prix.text.isNotEmpty &&
                                stock.lireMontant(_prix.text) == null
                            ? 'Ce montant n\'est pas valable.'
                            : null,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _motif,
                      onChanged: (_) => setState(() {}),
                      maxLength: 200,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Motif',
                        helperText:
                            'La vente sera marquée « Prix à confirmer ».',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (widget.code case final code?)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(code),
                      subtitle: Text(
                        imeis == null || imeis.isEmpty
                            ? 'IMEI non renseigné, facultatif'
                            : [for (final imei in imeis) 'IMEI $imei']
                                  .join('\n'),
                      ),
                      trailing: TextButton(
                        onPressed: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => FicheTelephone(
                              code: code,
                              imeis: imeis ?? const [],
                              nom: produit.nom,
                            ),
                          ),
                        ),
                        child: Text(
                          imeis == null || imeis.isEmpty
                              ? 'Ajouter'
                              : 'Corriger',
                        ),
                      ),
                    )
                  else
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Quantité'),
                      subtitle: Text('${produit.quantite} en stock'),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton.outlined(
                            onPressed: _quantite > 1
                                ? () => setState(() => _quantite--)
                                : null,
                            tooltip: 'Une pièce de moins',
                            icon: const Icon(Icons.remove),
                          ),
                          SizedBox(
                            width: 56,
                            child: Text(
                              '$_quantite',
                              textAlign: TextAlign.center,
                              style: textes.headlineSmall,
                            ),
                          ),
                          IconButton.outlined(
                            onPressed: _quantite < libre
                                ? () => setState(() => _quantite++)
                                : null,
                            tooltip: 'Une pièce de plus',
                            icon: const Icon(Icons.add),
                          ),
                        ],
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

class _Photo extends ConsumerWidget {
  const _Photo({required this.photo});

  final String? photo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final octets = switch (photo) {
      final nom? => ref.watch(photoProvider(nom)).value,
      null => null,
    };
    if (octets == null) return const SizedBox.shrink();
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: ColoredBox(
        // Les photos du catalogue sont sur fond blanc.
        color: Colors.white,
        child: Image.memory(
          octets,
          height: 220,
          fit: BoxFit.contain,
          semanticLabel: 'Photo du modèle',
        ),
      ),
    );
  }
}
