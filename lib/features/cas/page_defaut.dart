import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../reception/ecran_scan.dart';
import '../reception/page_signalement.dart' show appareilPhotoProvider;
import '../synchronisation/synchronisation.dart';
import '../vente/page_stock.dart';
import '../vente/stock.dart';

/// F33 : un produit abîmé sort du stock vendable.
class PageDefaut extends ConsumerStatefulWidget {
  const PageDefaut({super.key});

  @override
  ConsumerState<PageDefaut> createState() => _PageDefautState();
}

class _PageDefautState extends ConsumerState<PageDefaut> {
  String _message = 'Scannez le produit défectueux.';
  bool _alerte = false;

  void _dire(String message, {bool alerte = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _alerte = alerte;
    });
  }

  Future<void> _lire(String code) async {
    final stock = ref.read(synchronisationProvider).value?.stock;
    if (stock == null) return;
    switch (interpreterVente(code, stock)) {
      case AVendre(:final article):
        await _declarer(article);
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
    if (article != null && mounted) await _declarer(article);
  }

  Future<void> _declarer(Article article) async {
    final declare = await Navigator.of(context).push<bool>(
      MaterialPageRoute(builder: (_) => _Formulaire(article: article)),
    );
    _dire(
      declare == true
          ? 'Déclaré défectueux : ${article.code ?? article.produit.nom}.'
          : 'Rien de déclaré. Scannez un produit.',
    );
  }

  @override
  Widget build(BuildContext context) => EcranScan(
    titre: 'Produit défectueux',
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

class _Formulaire extends ConsumerStatefulWidget {
  const _Formulaire({required this.article});

  final Article article;

  @override
  ConsumerState<_Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends ConsumerState<_Formulaire> {
  final _commentaire = TextEditingController();
  final _quantite = TextEditingController(text: '1');
  Uint8List? _photo;
  String? _erreur;

  @override
  void dispose() {
    _commentaire.dispose();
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

  Future<void> _declarer() async {
    final (:produit, :code) = widget.article;
    final quantite = code == null ? int.tryParse(_quantite.text.trim()) : 1;
    final erreur = quantite == null || quantite < 1
        ? 'Donnez la quantité abîmée.'
        : code == null && quantite > produit.quantite
        ? 'Il n\'y en a que ${produit.quantite} en stock.'
        : _photo == null
        ? 'Prenez d\'abord une photo du produit.'
        : _commentaire.text.trim().isEmpty
        ? 'Décrivez le défaut.'
        : null;
    if (erreur != null) {
      setState(() => _erreur = erreur);
      return;
    }
    final navigation = Navigator.of(context);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(
        Nature.defectueux,
        {
          if (code != null) 'code': code else 'modele': produit.modele,
          'quantite': quantite,
          'commentaire': _commentaire.text.trim(),
        },
        photo: _photo,
      );
      navigation.pop(true);
    } on Exception {
      if (!mounted) return;
      setState(
        () => _erreur = 'Ce geste n\'a pas pu être enregistré sur le téléphone. Vérifiez la place libre.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final (:produit, :code) = widget.article;
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Produit défectueux')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: _declarer,
          child: const Text('Sortir du stock'),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(produit.nom, style: theme.textTheme.headlineSmall),
            if (code != null) Text(code),
            const SizedBox(height: 16),
            if (code == null) ...[
              TextField(
                controller: _quantite,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: 'Quantité abîmée',
                  helperText: 'En stock : ${produit.quantite}',
                  border: const OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
            ],
            if (_photo case final photo?) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(photo, semanticLabel: 'Photo du défaut'),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: _photographier,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(
                _photo == null ? 'Prendre une photo' : 'Reprendre la photo',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _commentaire,
              minLines: 1,
              maxLines: 5,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Ce qui ne marche pas',
                border: OutlineInputBorder(),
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
    );
  }
}
