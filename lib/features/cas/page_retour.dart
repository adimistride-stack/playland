import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../reception/ecran_scan.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/stock.dart';
import '../vente/vente.dart';

/// F32 : le client rapporte un téléphone. Le vendeur le scanne.
class PageRetour extends ConsumerStatefulWidget {
  const PageRetour({super.key});

  @override
  ConsumerState<PageRetour> createState() => _PageRetourState();
}

class _PageRetourState extends ConsumerState<PageRetour> {
  String _message = 'Scannez l\'étiquette du téléphone rapporté.';
  bool _alerte = false;

  void _dire(String message, {bool alerte = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _alerte = alerte;
    });
  }

  bool _vendu(String code) =>
      ref.read(synchronisationProvider).value?.stock?.vendus.contains(code) ??
      false;

  Future<void> _lire(String saisie) async {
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
    final declare = await Navigator.of(context)
        .push<bool>(MaterialPageRoute(builder: (_) => _Formulaire(code: code)));
    _dire(
      declare == true
          ? 'Retour déclaré : $code. Votre administrateur décidera où il va.'
          : 'Retour non déclaré. Scannez un téléphone.',
    );
  }

  @override
  Widget build(BuildContext context) => EcranScan(
    titre: 'Retour client',
    message: _message,
    alerte: _alerte,
    auCode: _lire,
  );
}

class _Formulaire extends ConsumerStatefulWidget {
  const _Formulaire({required this.code});

  final String code;

  @override
  ConsumerState<_Formulaire> createState() => _FormulaireState();
}

class _FormulaireState extends ConsumerState<_Formulaire> {
  final _motif = TextEditingController();
  final _montant = TextEditingController();
  bool _rembourse = true;
  String? _erreur;

  /// La vente de ce téléphone, si elle est assez récente pour être connue ici.
  num? _paye;
  String? _nom;

  @override
  void initState() {
    super.initState();
    final etat = ref.read(synchronisationProvider).value;
    for (final vente in etat?.ventes ?? const <Vente>[]) {
      if (vente.annulee) continue;
      final ligne = vente.lignes
          .where((l) => l.code == widget.code && !l.retourne)
          .firstOrNull;
      if (ligne == null) continue;
      _paye = ligne.prix;
      _nom = ligne.nom;
      _montant.text = ligne.prix.toStringAsFixed(etat!.stock!.decimales);
      break;
    }
  }

  @override
  void dispose() {
    _motif.dispose();
    _montant.dispose();
    super.dispose();
  }

  Future<void> _declarer(Stock stock) async {
    final saisie = _montant.text.trim();
    final montant = saisie == '0' ? 0 : stock.lireMontant(saisie);
    final erreur = switch ((_motif.text.trim(), montant)) {
      ('', _) => 'Indiquez le motif du retour.',
      (_, null) =>
        'Donnez le montant remboursé en ${stock.devise}, ou 0 si rien.',
      (_, final rendu?) when _paye != null && rendu > _paye! =>
        'Le montant dépasse le prix payé, ${stock.ecrire(_paye!)}.',
      _ => null,
    };
    if (erreur != null) {
      setState(() => _erreur = erreur);
      return;
    }
    final navigation = Navigator.of(context);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(Nature.retour, {
        'code': widget.code,
        'motif': _motif.text.trim(),
        'montant': montant,
        'rembourse': _rembourse,
      });
      navigation.pop(true);
    } on Exception {
      if (!mounted) return;
      setState(
        () =>
            _erreur = 'Ce retour n\'a pas pu être enregistré sur le téléphone.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stock = ref.watch(synchronisationProvider).value?.stock;
    final theme = Theme.of(context);
    if (stock == null) return const Scaffold();
    return Scaffold(
      appBar: AppBar(title: const Text('Retour client')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: () => _declarer(stock),
          child: const Text('Déclarer le retour'),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.code, style: theme.textTheme.headlineSmall),
            if (_nom case final nom?) Text(nom),
            if (_paye case final paye?) Text('Payé : ${stock.ecrire(paye)}'),
            const SizedBox(height: 16),
            TextField(
              controller: _motif,
              autofocus: true,
              maxLength: 200,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Motif du retour',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            TextField(
              controller: _montant,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Montant remboursé en ${stock.devise}',
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              value: _rembourse,
              onChanged: (valeur) => setState(() => _rembourse = valeur),
              title: const Text('Remboursé avec l\'argent des ventes'),
              subtitle: const Text(
                'Ce montant est déduit de ce que vous devez.',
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
