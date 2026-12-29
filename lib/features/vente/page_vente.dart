import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../reception/ecran_scan.dart';
import '../synchronisation/synchronisation.dart';
import 'page_article.dart';
import 'page_panier.dart';
import 'page_stock.dart';
import 'panier.dart';
import 'stock.dart';

/// F21, F23 : un scan par article, puis l'encaissement et le client suivant.
class PageVente extends ConsumerStatefulWidget {
  const PageVente({super.key});

  @override
  ConsumerState<PageVente> createState() => _PageVenteState();
}

class _PageVenteState extends ConsumerState<PageVente> {
  String _message =
      'Scannez l\'étiquette du téléphone ou la boîte de l\'accessoire.';
  bool _alerte = false;

  void _dire(String message, {bool alerte = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _alerte = alerte;
    });
  }

  LectureVente? _interpreter(String code) {
    final stock = ref.read(synchronisationProvider).value?.stock;
    return stock == null ? null : interpreterVente(code, stock);
  }

  Future<void> _lire(String code) async {
    var lecture = _interpreter(code);
    final horsLigne = ref.read(synchronisationProvider).value?.horsLigne;
    if (lecture is Refuse && horsLigne == false) {
      // Un collègue vient peut-être de le recevoir : le stock du serveur tranche.
      _dire('Vérification du stock en cours.');
      await ref.read(synchronisationProvider.notifier).synchroniser();
      if (!mounted) return;
      lecture = _interpreter(code);
    }
    switch (lecture) {
      case AVendre(:final article):
        await _vendre(article);
      case TelephoneAChoisir(:final produit):
        await _chercher(produit.nom);
      case Refuse(:final motif):
        _dire(motif, alerte: true);
      case null:
        break;
    }
  }

  Future<void> _chercher([String recherche = '']) async {
    final article = await Navigator.of(context).push<Article>(
      MaterialPageRoute(builder: (_) => PageStock(recherche: recherche)),
    );
    if (article != null && mounted) await _vendre(article);
  }

  Future<void> _vendre(Article article) async {
    final (:produit, :code) = article;
    final panier = ref.read(panierProvider.notifier);
    if (code != null && panier.contient(code)) {
      return _dire('$code est déjà dans le panier.', alerte: true);
    }
    if (code == null && panier.quantiteDe(produit.modele) >= produit.quantite) {
      return _dire(
        'Tout le stock de ${produit.nom} est déjà dans le panier.',
        alerte: true,
      );
    }
    final encaisser = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PageArticle(modele: produit.modele, code: code),
      ),
    );
    if (!mounted) return;
    switch (encaisser) {
      case true:
        await _encaisser();
      case false:
        _dire('Ajouté : ${produit.nom}. Scannez l\'article suivant.');
      case null:
        _dire('Article non ajouté. Scannez un autre article.');
    }
  }

  Future<void> _encaisser() async {
    final vendu = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const PagePanier()));
    _dire(vendu ?? 'Le panier attend. Scannez un autre article ou encaissez.');
  }

  @override
  Widget build(BuildContext context) {
    final panier = ref.watch(panierProvider);
    final stock = ref.watch(synchronisationProvider).value?.stock;
    return EcranScan(
      titre: 'Vendre',
      message: _message,
      alerte: _alerte,
      auCode: _lire,
      actions: [
        if (panier.isNotEmpty && stock != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _encaisser,
                icon: const Icon(Icons.shopping_cart),
                label: Text(
                  'Encaisser, ${ecrireArticles(panier)}, '
                  '${stock.ecrire(totalDe(panier))}',
                ),
              ),
            ),
          ),
        ListTile(
          leading: const Icon(Icons.search),
          title: const Text('Sans étiquette : chercher dans le stock'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _chercher,
        ),
      ],
    );
  }
}
