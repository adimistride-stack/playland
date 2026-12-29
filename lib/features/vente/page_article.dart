import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/base_locale.dart';
import '../../core/operation.dart';
import '../reception/fiche_telephone.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/depot_synchronisation.dart';
import '../synchronisation/synchronisation.dart';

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

/// Le modèle, sa photo et son prix. Rend une phrase qui résume la vente, ou null si elle est
/// abandonnée.
class PageArticle extends ConsumerStatefulWidget {
  const PageArticle({required this.modele, required this.code, super.key});

  final String modele;
  final String? code;

  @override
  ConsumerState<PageArticle> createState() => _PageArticleState();
}

class _PageArticleState extends ConsumerState<PageArticle> {
  int _quantite = 1;
  bool _enCours = false;
  String? _erreur;

  Future<void> _valider(num prix, String resume) async {
    final navigation = Navigator.of(context);
    setState(() => _enCours = true);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(Nature.vente, {
        'articles': [
          widget.code == null
              ? {'modele': widget.modele, 'quantite': _quantite, 'prix': prix}
              : {'code': widget.code, 'prix': prix},
        ],
      });
      navigation.pop(resume);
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
    final stock = ref.watch(synchronisationProvider).value?.stock;
    final produit = stock?.produitDe(widget.modele);
    final imeis = produit?.telephones[widget.code];
    final present = widget.code == null
        ? (produit?.quantite ?? 0) >= _quantite
        : imeis != null;
    if (stock == null || produit == null || (!present && !_enCours)) {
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
    final total = prix == null ? null : stock.ecrire(prix * _quantite);
    return Scaffold(
      appBar: AppBar(title: const Text('Vente')),
      bottomNavigationBar: total == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton(
                onPressed: _enCours
                    ? null
                    : () => _valider(
                        prix!,
                        'Vendu : ${_quantite > 1 ? '$_quantite ' : ''}${produit.nom}, $total.',
                      ),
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
                    ),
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
                            onPressed: _quantite < produit.quantite
                                ? () => setState(() => _quantite++)
                                : null,
                            tooltip: 'Une pièce de plus',
                            icon: const Icon(Icons.add),
                          ),
                        ],
                      ),
                    ),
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
