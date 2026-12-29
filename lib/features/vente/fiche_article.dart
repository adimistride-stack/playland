import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/base_locale.dart';
import '../synchronisation/depot_synchronisation.dart';
import 'elements.dart';
import 'stock.dart';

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

/// L'article lu, avant de le mettre au panier : sa photo, son prix, et selon le cas l'IMEI du
/// téléphone ou la quantité.
class FicheArticle extends StatelessWidget {
  const FicheArticle({
    required this.stock,
    required this.produit,
    required this.code,
    required this.quantite,
    required this.libre,
    required this.choisirQuantite,
    super.key,
  });

  final Stock stock;
  final Produit produit;

  /// L'étiquette du téléphone ; null pour un accessoire.
  final String? code;
  final int quantite;

  /// Les pièces qui ne sont pas déjà au panier.
  final int libre;
  final ValueChanged<int> choisirQuantite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final discret = theme.textTheme.bodySmall?.copyWith(
      color: couleurs.onSurfaceVariant,
    );
    final prix = produit.prixDe(code);
    final present = code == null
        ? libre >= quantite
        : produit.telephones.containsKey(code);
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 10,
          children: [
            Row(
              spacing: 12,
              children: [
                Vignette(photo: produit.photo, taille: 66),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(produit.nom, style: theme.textTheme.titleSmall),
                      Text(code ?? '$libre en stock', style: discret),
                    ],
                  ),
                ),
                if (present)
                  Pastille(
                    'En stock',
                    fond: couleurs.primaryContainer,
                    encre: couleurs.onPrimaryContainer,
                  )
                else
                  Pastille(
                    'Plus en stock',
                    fond: couleurs.errorContainer,
                    encre: couleurs.onErrorContainer,
                  ),
              ],
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Prix de vente', style: discret),
                Text(
                  prix == null ? 'Prix à fixer' : stock.ecrire(prix),
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            if (prix == null)
              const Text(
                'Ce modèle n\'a pas encore de prix dans votre devise. Demandez-le à votre '
                'administrateur.',
              ),
            if (code == null)
              Row(
                children: [
                  Expanded(child: Text('Quantité', style: discret)),
                  IconButton.outlined(
                    onPressed: quantite > 1
                        ? () => choisirQuantite(quantite - 1)
                        : null,
                    tooltip: 'Une pièce de moins',
                    icon: const Icon(Icons.remove),
                  ),
                  SizedBox(
                    width: 56,
                    child: Text(
                      '$quantite',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleLarge,
                    ),
                  ),
                  IconButton.outlined(
                    onPressed: quantite < libre
                        ? () => choisirQuantite(quantite + 1)
                        : null,
                    tooltip: 'Une pièce de plus',
                    icon: const Icon(Icons.add),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
