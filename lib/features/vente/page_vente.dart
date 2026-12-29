import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../reception/ecran_scan.dart';
import '../synchronisation/synchronisation.dart';
import 'page_article.dart';
import 'page_stock.dart';
import 'stock.dart';

/// F21 : un scan, le prix, la validation, puis le client suivant.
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
    final vendu = await Navigator.of(context).push<String>(
      MaterialPageRoute(
        builder: (_) =>
            PageArticle(modele: article.produit.modele, code: article.code),
      ),
    );
    _dire(
      vendu ?? 'Vente abandonnée. Scannez un autre article.',
      alerte: false,
    );
  }

  @override
  Widget build(BuildContext context) => EcranScan(
    titre: 'Vendre',
    message: _message,
    alerte: _alerte,
    auCode: _lire,
    actions: [
      ListTile(
        leading: const Icon(Icons.search),
        title: const Text('Sans étiquette : chercher dans le stock'),
        trailing: const Icon(Icons.chevron_right),
        onTap: _chercher,
      ),
    ],
  );
}
