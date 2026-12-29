import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../reception/ecran_scan.dart';
import '../reception/page_signalement.dart' show appareilPhotoProvider;
import '../synchronisation/historique.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/elements.dart';
import '../vente/page_stock.dart';
import '../vente/stock.dart';
import '../vente/vente.dart';

enum _Issue { declare, autreOnglet }

const _motifs = [
  'Écran défectueux',
  'Batterie défectueuse',
  'Ne s\'allume pas',
  'Erreur de modèle',
  'Le client a changé d\'avis',
  'Autre',
];

/// F32, F33, planche 09 : un téléphone rapporté par un client, ou un article abîmé en boutique.
class PageRetour extends ConsumerStatefulWidget {
  const PageRetour({this.defectueux = false, super.key});

  /// L'onglet ouvert à l'arrivée.
  final bool defectueux;

  @override
  ConsumerState<PageRetour> createState() => _PageRetourState();
}

class _PageRetourState extends ConsumerState<PageRetour> {
  late bool _defectueux = widget.defectueux;
  String? _message;
  bool _alerte = false;

  void _dire(String message, {bool alerte = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _alerte = alerte;
    });
  }

  void _choisirOnglet(bool defectueux) => setState(() {
    _defectueux = defectueux;
    _message = null;
    _alerte = false;
  });

  bool _vendu(String code) =>
      ref.read(synchronisationProvider).value?.stock?.vendus.contains(code) ??
      false;

  Future<void> _lire(String saisie) async {
    if (_defectueux) return _lireDefaut(saisie);
    final code = saisie.trim().toUpperCase();
    if (!_vendu(code) &&
        ref.read(synchronisationProvider).value?.horsLigne == false) {
      _dire('Vérification en cours.');
      await ref.read(synchronisationProvider.notifier).synchroniser();
      if (!mounted) return;
    }
    if (!_vendu(code)) {
      return _dire(
        '$code ne fait pas partie des téléphones vendus par votre boutique.',
        alerte: true,
      );
    }
    await _ouvrir(code: code);
  }

  Future<void> _lireDefaut(String saisie) async {
    final stock = ref.read(synchronisationProvider).value?.stock;
    if (stock == null) return;
    switch (interpreterVente(saisie, stock)) {
      case AVendre(:final article):
        await _ouvrir(article: article);
      case TelephoneAChoisir(:final produit):
        await _chercher(produit.nom);
      case Refuse(:final motif):
        _dire(motif, alerte: true);
    }
  }

  Future<void> _chercher([String recherche = '']) async {
    final article = await Navigator.of(context).push<Article>(
      MaterialPageRoute(builder: (_) => PageStock(recherche: recherche)),
    );
    if (article != null && mounted) await _ouvrir(article: article);
  }

  Future<void> _ouvrir({String? code, Article? article}) async {
    final issue = await Navigator.of(context).push<_Issue>(
      MaterialPageRoute(
        builder: (_) => _Formulaire(code: code, article: article),
      ),
    );
    final nom = code ?? article?.code ?? article!.produit.nom;
    switch (issue) {
      case _Issue.autreOnglet:
        _choisirOnglet(!_defectueux);
      case _Issue.declare:
        _dire(
          _defectueux
              ? 'Déclaré défectueux : $nom.'
              : 'Retour déclaré : $nom. Le responsable décidera où il va.',
        );
      case null:
        _dire('Rien de déclaré. Scannez un article.');
    }
  }

  @override
  Widget build(BuildContext context) => EcranScan(
    titre: 'Retour client',
    message:
        _message ??
        (_defectueux
            ? 'Scannez l\'article défectueux.'
            : 'Scannez l\'étiquette du téléphone rapporté.'),
    alerte: _alerte,
    auCode: _lire,
    actions: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: _Onglets(defectueux: _defectueux, choisir: _choisirOnglet),
      ),
      if (_defectueux)
        ListTile(
          leading: const Icon(Icons.search),
          title: const Text('Sans étiquette : chercher dans le stock'),
          trailing: const Icon(Icons.chevron_right),
          onTap: _chercher,
        ),
    ],
  );
}

class _Onglets extends StatelessWidget {
  const _Onglets({required this.defectueux, required this.choisir});

  final bool defectueux;
  final ValueChanged<bool> choisir;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;

    Widget onglet(String libelle, bool valeur) {
      final choisi = valeur == defectueux;
      return Expanded(
        child: Semantics(
          button: true,
          selected: choisi,
          child: Material(
            color: choisi ? couleurs.surface : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: choisi ? null : () => choisir(valeur),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  libelle,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.labelLarge?.copyWith(
                    color: choisi
                        ? couleurs.primary
                        : couleurs.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: couleurs.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          onglet('Retour client', false),
          onglet('Article défectueux', true),
        ],
      ),
    );
  }
}

/// `code` pour un retour, `article` pour un défaut.
class _Formulaire extends ConsumerStatefulWidget {
  const _Formulaire({this.code, this.article});

  final String? code;
  final Article? article;

  @override
  ConsumerState<_Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends ConsumerState<_Formulaire> {
  final _commentaire = TextEditingController();
  final _montant = TextEditingController();
  final _quantite = TextEditingController(text: '1');
  String? _motif;
  bool _parVendeur = true;
  Uint8List? _photo;
  String? _erreur;

  /// La vente de ce téléphone, si elle est assez récente pour être connue ici.
  Vente? _vente;
  LigneVendue? _ligne;

  bool get _defectueux => widget.article != null;

  @override
  void initState() {
    super.initState();
    final etat = ref.read(synchronisationProvider).value;
    for (final vente in etat?.ventes ?? const <Vente>[]) {
      if (_defectueux || vente.annulee) continue;
      final ligne = vente.lignes
          .where((l) => l.code == widget.code && !l.retourne)
          .firstOrNull;
      if (ligne == null) continue;
      _vente = vente;
      _ligne = ligne;
      _montant.text = ecrireMontant(
        ligne.prix,
        etat!.stock!.decimales,
        '',
      ).trim();
      break;
    }
  }

  @override
  void dispose() {
    _commentaire.dispose();
    _montant.dispose();
    _quantite.dispose();
    super.dispose();
  }

  Future<void> _photographier() async {
    try {
      final photo = await ref.read(appareilPhotoProvider)();
      if (photo != null && mounted) setState(() => _photo = photo);
    } on PlatformException {
      if (!mounted) return;
      setState(
        () => _erreur = 'L\'appareil photo ne s\'ouvre pas. Autorisez la caméra dans les réglages du téléphone.',
      );
    }
  }

  Future<void> _declarer(Stock stock) async {
    final commentaire = _commentaire.text.trim();
    final String? erreur;
    final Map<String, dynamic> contenu;
    if (widget.article case (:final produit, :final code)) {
      final quantite = code == null ? int.tryParse(_quantite.text.trim()) : 1;
      erreur = quantite == null || quantite < 1
          ? 'Donnez la quantité abîmée.'
          : code == null && quantite > produit.quantite
          ? 'Il n\'y en a que ${produit.quantite} en stock.'
          : _photo == null
          ? 'Joignez d\'abord une photo de l\'article.'
          : commentaire.isEmpty
          ? 'Décrivez le défaut.'
          : null;
      contenu = {
        if (code != null) 'code': code else 'modele': produit.modele,
        'quantite': quantite,
        'commentaire': commentaire,
      };
    } else {
      final saisie = _montant.text.trim();
      final montant = saisie == '0' ? 0 : stock.lireMontant(saisie);
      final paye = _ligne?.prix;
      erreur = _motif == null
          ? 'Choisissez le motif du retour.'
          : montant == null
          ? 'Donnez le montant remboursé en ${stock.devise}, ou 0 si rien.'
          : paye != null && montant > paye
          ? 'Le montant dépasse le prix payé, ${stock.ecrire(paye)}.'
          : null;
      contenu = {
        'code': widget.code,
        'motif': _motif,
        'montant': montant,
        'rembourse': _parVendeur,
        'commentaire': commentaire,
        'photo': _photo != null,
      };
    }
    if (erreur != null) {
      setState(() => _erreur = erreur);
      return;
    }
    final navigation = Navigator.of(context);
    try {
      await ref
          .read(synchronisationProvider.notifier)
          .ajouter(
            _defectueux ? Nature.defectueux : Nature.retour,
            contenu,
            photo: _photo,
          );
      navigation.pop(_Issue.declare);
    } on Exception {
      if (!mounted) return;
      setState(
        () => _erreur = 'La déclaration n\'a pas pu être enregistrée sur le téléphone. Vérifiez la place libre.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final etat = ref.watch(synchronisationProvider).value;
    final stock = etat?.stock;
    final theme = Theme.of(context);
    final gris = TextStyle(color: theme.colorScheme.onSurfaceVariant);
    if (etat == null || stock == null) return const Scaffold();
    final article = widget.article;
    final produit = article?.produit ?? stock.produitDe(_ligne?.modele);
    final code = article?.code ?? widget.code;
    final numero = etat.numeros[_vente?.id];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Retour client'),
        actions: [
          MenuPoints({
            'Scanner un autre article': () => Navigator.of(context).pop(),
          }),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton.icon(
          onPressed: () => _declarer(stock),
          icon: const Icon(Icons.undo),
          label: Text(
            _defectueux
                ? 'Déclarer l\'article défectueux'
                : 'Déclarer le retour',
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _Onglets(
              defectueux: _defectueux,
              choisir: (_) => Navigator.of(context).pop(_Issue.autreOnglet),
            ),
            const SizedBox(height: 12),
            Card(
              margin: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  spacing: 10,
                  children: [
                    Row(
                      spacing: 12,
                      children: [
                        Vignette(photo: produit?.photo, taille: 64),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                produit?.nom ?? _ligne?.nom ?? 'Téléphone',
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                [
                                  ?code,
                                  ?etat.descriptions[produit?.modele],
                                ].join(' · '),
                                style: gris,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_ligne case final ligne?)
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            numero == null
                                ? 'Vente'
                                : 'Vente ${reference('V', numero)}',
                            style: gris,
                          ),
                          Text(
                            stock.ecrire(ligne.prix),
                            style: theme.textTheme.titleSmall,
                          ),
                        ],
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (_defectueux) ...[
              if (article!.code == null) ...[
                Champ(
                  'Quantité abîmée',
                  child: TextField(
                    controller: _quantite,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    decoration: InputDecoration(
                      helperText: 'En stock : ${article.produit.quantite}',
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
            ] else ...[
              Champ(
                'Motif du retour',
                child: DropdownButtonFormField<String>(
                  initialValue: _motif,
                  isExpanded: true,
                  hint: const Text('Choisir'),
                  items: [
                    for (final motif in _motifs)
                      DropdownMenuItem(value: motif, child: Text(motif)),
                  ],
                  onChanged: (motif) => _motif = motif,
                ),
              ),
              const SizedBox(height: 14),
              Champ(
                // Le libellé de la devise, tel que les montants l'écrivent.
                'Montant remboursé (${stock.ecrire(0).split('\u00a0').last})',
                child: TextField(
                  controller: _montant,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Champ(
                'Remboursé par',
                child: DropdownButtonFormField<bool>(
                  initialValue: _parVendeur,
                  isExpanded: true,
                  items: const [
                    DropdownMenuItem(
                      value: true,
                      child: Text('Vendeur · caisse de la boutique'),
                    ),
                    DropdownMenuItem(value: false, child: Text('Responsable')),
                  ],
                  onChanged: (valeur) => _parVendeur = valeur ?? _parVendeur,
                ),
              ),
              const SizedBox(height: 14),
            ],
            Champ(
              'Commentaire',
              child: TextField(
                controller: _commentaire,
                minLines: 1,
                maxLines: 5,
                inputFormatters: [LengthLimitingTextInputFormatter(500)],
                textCapitalization: TextCapitalization.sentences,
              ),
            ),
            const SizedBox(height: 14),
            if (_photo case final photo?) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.memory(photo, semanticLabel: 'Photo jointe'),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton.icon(
              onPressed: _photographier,
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: Text(
                _photo == null ? 'Joindre une photo' : 'Reprendre la photo',
              ),
            ),
            if (_erreur case final erreur?) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  erreur,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
