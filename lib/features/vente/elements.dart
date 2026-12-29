import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'fiche_article.dart';

/// Les petits morceaux communs aux écrans de la vente (planche 06).

/// La photo du modèle dans un carré, ou un pictogramme tant qu'elle n'est pas là.
class Vignette extends ConsumerWidget {
  const Vignette({required this.photo, required this.taille, super.key});

  final String? photo;
  final double taille;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final octets = switch (photo) {
      final nom? => ref.watch(photoProvider(nom)).value,
      null => null,
    };
    final couleurs = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: Container(
        width: taille,
        height: taille,
        // Les photos du catalogue sont sur fond blanc.
        color: octets == null ? couleurs.surfaceContainer : Colors.white,
        child: octets == null
            ? Icon(
                Icons.smartphone,
                size: taille / 2,
                color: couleurs.onSurfaceVariant,
              )
            : Image.memory(
                octets,
                fit: BoxFit.contain,
                semanticLabel: 'Photo du modèle',
              ),
      ),
    );
  }
}

class Pastille extends StatelessWidget {
  const Pastille(
    this.texte, {
    required this.fond,
    required this.encre,
    super.key,
  });

  final String texte;
  final Color fond;
  final Color encre;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
    decoration: BoxDecoration(
      color: fond,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      texte,
      style: TextStyle(color: encre, fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );
}

/// Une explication sur fond de couleur.
class Encart extends StatelessWidget {
  const Encart(
    this.texte, {
    required this.fond,
    required this.encre,
    super.key,
  });

  final String texte;
  final Color fond;
  final Color encre;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: fond,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Icon(Icons.info_outline, size: 18, color: encre),
        Expanded(
          child: Text(texte, style: TextStyle(color: encre, fontSize: 13)),
        ),
      ],
    ),
  );
}

/// Un champ sous son libellé.
class Champ extends StatelessWidget {
  const Champ(this.libelle, {required this.child, super.key});

  final String libelle;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      Text(libelle, style: Theme.of(context).textTheme.titleSmall),
      child,
    ],
  );
}

/// Les trois points en haut à droite.
class MenuPoints extends StatelessWidget {
  const MenuPoints(this.entrees, {super.key});

  final Map<String, VoidCallback> entrees;

  @override
  Widget build(BuildContext context) => PopupMenuButton<VoidCallback>(
    tooltip: 'Autres actions',
    onSelected: (action) => action(),
    itemBuilder: (_) => [
      for (final MapEntry(key: libelle, value: action) in entrees.entries)
        PopupMenuItem(value: action, child: Text(libelle)),
    ],
  );
}

/// Les mots de catégorie dont l'accord est sûr ; « article » pour les autres.
String motPiece(String famille, int nombre) {
  final mot = switch (famille) {
    'chargeurs' => 'chargeur',
    'câbles' => 'câble',
    _ => 'article',
  };
  return nombre > 1 ? '${mot}s' : mot;
}
