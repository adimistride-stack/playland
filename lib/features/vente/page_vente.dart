import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../connexion/depot_comptes.dart';
import '../reception/ecran_scan.dart';
import '../reception/fiche_telephone.dart';
import '../synchronisation/synchronisation.dart';
import 'elements.dart';
import 'fiche_article.dart';
import 'page_panier.dart';
import 'page_stock.dart';
import 'panier.dart';
import 'stock.dart';

/// F21, F23 : « Nouvelle vente ». L'article lu s'affiche, puis passe au panier.
class PageVente extends ConsumerStatefulWidget {
  const PageVente({this.article, super.key});

  /// Le téléphone déjà choisi depuis « Mon stock ».
  final Article? article;

  @override
  ConsumerState<PageVente> createState() => _PageVenteState();
}

class _PageVenteState extends ConsumerState<PageVente> {
  static const _consigne = 'Cadrez le code-barres ou le QR code.';

  String _message = _consigne;
  bool _alerte = false;

  /// L'article lu, pas encore au panier.
  ({String modele, String? code})? _lu;
  int _quantite = 1;

  @override
  void initState() {
    super.initState();
    if (widget.article case final article?) {
      Future(() {
        if (mounted) _proposer(article);
      });
    }
  }

  void _dire(String message, {bool alerte = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _alerte = alerte;
    });
  }

  Stock? get _stock => ref.read(synchronisationProvider).value?.stock;

  LectureVente? _interpreter(String code) {
    final stock = _stock;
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
        _proposer(article);
      case TelephoneAChoisir(:final produit):
        await _chercher(produit.nom);
      case Refuse(:final motif):
        // Un nom tapé à la place d'un code ouvre la recherche.
        final nom = code.trim().toUpperCase();
        if (nom.length > 2 &&
            (_stock?.produits.any(
                  (p) => p.designation.toUpperCase().contains(nom),
                ) ??
                false)) {
          await _chercher(code.trim());
        } else {
          _dire(motif, alerte: true);
        }
      case null:
        break;
    }
  }

  /// La recherche répond à chaque lettre, sans Entrée ni bouton.
  List<Widget> _propositions(String texte, VoidCallback vider) {
    final cherche = texte.trim().toUpperCase();
    final stock = _stock;
    if (stock == null || cherche.length < 2) return const [];
    return [
      for (final produit
          in stock.produits
              .where(
                (p) =>
                    p.quantite > 0 &&
                    (p.designation.toUpperCase().contains(cherche) ||
                        p.telephones.keys.any((c) => c.contains(cherche))),
              )
              .take(4))
        ListTile(
          leading: Vignette(photo: produit.photo, taille: 40),
          title: Text(produit.nom),
          subtitle: Text('${produit.quantite} en stock'),
          trailing: switch (stock.ecrirePrix(produit)) {
            final prix? => Text(prix),
            null => null,
          },
          onTap: () {
            vider();
            FocusManager.instance.primaryFocus?.unfocus();
            // Un code presque complet désigne le téléphone ; sinon il se choisit.
            final codes = produit.telephones.keys
                .where((c) => c.contains(cherche))
                .toList();
            if (!produit.parUnite) {
              _proposer((produit: produit, code: null));
            } else if (codes.length == 1) {
              _proposer((produit: produit, code: codes.single));
            } else {
              _chercher(produit.nom);
            }
          },
        ),
    ];
  }

  Future<void> _chercher([String recherche = '']) async {
    final article = await Navigator.of(context).push<Article>(
      MaterialPageRoute(builder: (_) => PageStock(recherche: recherche)),
    );
    if (article != null && mounted) _proposer(article);
  }

  void _proposer(Article article) {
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
    _lu = (modele: produit.modele, code: code);
    _quantite = 1;
    _dire(_consigne);
  }

  void _ajouter(Produit produit) {
    ref
        .read(panierProvider.notifier)
        .ajouter(
          LignePanier(
            modele: produit.modele,
            nom: produit.nom,
            code: _lu!.code,
            quantite: _lu!.code == null ? _quantite : 1,
            prixAffiche: produit.prixDe(_lu!.code)!,
            prix: produit.prixDe(_lu!.code),
          ),
        );
    setState(() => _lu = null);
    _voirPanier();
  }

  Future<void> _voirPanier() async {
    final vendu = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const PagePanier()));
    if (!mounted) return;
    final attend = ref.read(panierProvider).isNotEmpty;
    _dire(
      vendu ??
          (attend
              ? 'Le panier attend. Scannez l\'article suivant.'
              : _consigne),
    );
  }

  @override
  Widget build(BuildContext context) {
    final panier = ref.watch(panierProvider);
    final stock = ref.watch(synchronisationProvider).value?.stock;
    final boutique = ref.watch(compteProvider).value?.compte?.pointDeVente;
    final produit = stock?.produitDe(_lu?.modele);
    // Ce qui est déjà au panier n'est plus à vendre.
    final libre = produit == null
        ? 0
        : produit.quantite -
              ref.read(panierProvider.notifier).quantiteDe(produit.modele);
    final code = _lu?.code;
    final vendable =
        produit?.prixDe(code) != null &&
        (code == null
            ? libre >= _quantite
            : produit!.telephones.containsKey(code));
    return EcranScan(
      titre: 'Nouvelle vente',
      sousTitre: boutique,
      message: _message,
      alerte: _alerte,
      auCode: _lire,
      chercher: _chercher,
      propositions: _propositions,
      barre: [
        if (panier.isNotEmpty)
          IconButton(
            onPressed: _voirPanier,
            tooltip: 'Voir le panier',
            icon: Badge.count(
              count: panier.fold(0, (n, l) => n + l.quantite),
              child: const Icon(Icons.shopping_bag_outlined),
            ),
          ),
        MenuPoints({
          if (produit != null && code != null)
            'IMEI du téléphone': () => Navigator.of(context).push<void>(
              MaterialPageRoute(
                builder: (_) => FicheTelephone(
                  code: code,
                  imeis: produit.telephones[code] ?? const [],
                  nom: produit.nom,
                ),
              ),
            ),
          'Chercher dans le stock': _chercher,
          if (panier.isNotEmpty) 'Voir le panier': _voirPanier,
        }),
      ],
      actions: [
        if (stock != null && produit != null)
          FicheArticle(
            stock: stock,
            produit: produit,
            code: code,
            quantite: _quantite,
            libre: libre,
            choisirQuantite: (quantite) => setState(() => _quantite = quantite),
          ),
      ],
      bas: produit != null
          ? produit.prixDe(code) == null
                ? null
                : FilledButton.icon(
                    onPressed: vendable ? () => _ajouter(produit) : null,
                    icon: const Icon(Icons.shopping_bag_outlined),
                    label: const Text('Ajouter au panier'),
                  )
          : panier.isEmpty || stock == null
          ? null
          : FilledButton.icon(
              onPressed: _voirPanier,
              icon: const Icon(Icons.shopping_bag_outlined),
              label: Text(
                'Voir le panier, ${ecrireArticles(panier)}, '
                '${stock.ecrire(totalDe(panier))}',
              ),
            ),
    );
  }
}
