import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../../core/theme.dart';
import '../reception/ecran_scan.dart';
import '../reception/lecture.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/historique.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/elements.dart';
import '../vente/stock.dart';
import 'inventaire.dart';

/// F34, planche 08 : le comptage de la boutique.
class PageInventaire extends ConsumerStatefulWidget {
  const PageInventaire({super.key});

  @override
  ConsumerState<PageInventaire> createState() => _PageInventaireState();
}

class _PageInventaireState extends ConsumerState<PageInventaire> {
  bool _ecartsSeuls = false;

  @override
  void initState() {
    super.initState();
    unawaited(ref.read(inventaireProvider.notifier).numeroter());
  }

  Future<void> _saisir(Produit produit, int? compte) async {
    var saisie = compte?.toString() ?? '';
    final quantite = await showDialog<int>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(produit.nom),
        content: TextFormField(
          initialValue: saisie,
          autofocus: true,
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(5),
          ],
          decoration: const InputDecoration(labelText: 'Quantité comptée'),
          onChanged: (texte) => saisie = texte,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, int.tryParse(saisie)),
            child: const Text('Valider'),
          ),
        ],
      ),
    );
    if (quantite == null) return;
    final comptage = await ref.read(inventaireProvider.future);
    await ref
        .read(inventaireProvider.notifier)
        .garder(
          comptage.avec(
            accessoires: {...comptage.accessoires, produit.modele: quantite},
          ),
        );
  }

  Future<void> _transmettre(Comptage comptage, List<Controle> controles) async {
    final messages = ScaffoldMessenger.of(context);
    if (controles.any(
      (c) => c.produit?.parUnite == false && c.compte == null,
    )) {
      messages.showSnackBar(
        const SnackBar(
          content: Text('Comptez d\'abord chaque accessoire de la liste.'),
        ),
      );
      return;
    }
    final navigation = Navigator.of(context);
    final inventaire = ref.read(inventaireProvider.notifier);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(
        Nature.inventaire,
        {
          'numero': ?comptage.numero,
          'telephones': comptage.telephones.toList(),
          'accessoires': [
            for (final MapEntry(key: modele, value: quantite)
                in comptage.accessoires.entries)
              {'modele': modele, 'quantite': quantite},
          ],
        },
      );
      await inventaire.garder(const Comptage());
      navigation.pop();
      messages.showSnackBar(
        const SnackBar(
          content: Text('Comptage enregistré pour le responsable.'),
        ),
      );
    } on Exception {
      messages.showSnackBar(
        const SnackBar(
          content: Text('Le comptage n\'a pas pu être enregistré.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final stock = ref.watch(synchronisationProvider).value?.stock;
    final comptage = ref.watch(inventaireProvider).value;
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final bleu = bleuPlayland(theme.brightness);
    final gris = TextStyle(color: couleurs.onSurfaceVariant, fontSize: 12);
    final controles = stock == null || comptage == null
        ? const <Controle>[]
        : controler(comptage, stock);
    final modeles = controles.where((c) => c.produit != null).toList();
    final comptes = modeles.where((c) => c.compte != null).length;
    final attendu = controles.fold(0, (total, c) => total + c.attendu);
    final compte = controles.fold(0, (total, c) => total + (c.compte ?? 0));
    final avertissement = comptes == modeles.length ? avertir(controles) : null;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inventaire'),
        actions: [
          MenuPoints({
            'Recommencer à zéro': () => ref
                .read(inventaireProvider.notifier)
                .garder(Comptage(numero: comptage?.numero)),
          }),
        ],
      ),
      bottomNavigationBar: stock == null || comptage == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: () => _transmettre(comptage, controles),
                icon: const Icon(Icons.assignment_turned_in_outlined),
                label: const Text('Transmettre le comptage'),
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
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(switch (comptage?.numero) {
                        final numero? => reference('INV', numero),
                        null => 'Nouvel inventaire',
                      }, style: theme.textTheme.titleMedium),
                      Pastille('En cours', fond: bleu.fond, encre: bleu.encre),
                    ],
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
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'Modèles comptés',
                                style: theme.textTheme.titleSmall,
                              ),
                              Text(
                                '$comptes / ${modeles.length}',
                                style: theme.textTheme.titleSmall,
                              ),
                            ],
                          ),
                          LinearProgressIndicator(
                            value: modeles.isEmpty
                                ? 0
                                : comptes / modeles.length,
                            minHeight: 6,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Attendu · $attendu articles', style: gris),
                              Text('Compté · $compte articles', style: gris),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Column(
                      children: [
                        Padding(
                          padding: const EdgeInsets.fromLTRB(14, 6, 6, 0),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  'Contrôle des quantités',
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              IconButton(
                                tooltip: _ecartsSeuls
                                    ? 'Voir tous les modèles'
                                    : 'Voir les écarts seulement',
                                isSelected: _ecartsSeuls,
                                icon: const Icon(Icons.filter_alt_outlined),
                                selectedIcon: const Icon(Icons.filter_alt),
                                onPressed: () => setState(
                                  () => _ecartsSeuls = !_ecartsSeuls,
                                ),
                              ),
                            ],
                          ),
                        ),
                        for (final (:produit, :nom, :attendu, :compte)
                            in controles)
                          if (!_ecartsSeuls || compte != attendu) ...[
                            const Divider(height: 1),
                            ListTile(
                              leading: Vignette(
                                photo: produit?.photo,
                                taille: 40,
                              ),
                              title: Text(nom),
                              subtitle: Text(switch (produit) {
                                null => 'Pas attendu dans votre stock',
                                Produit(parUnite: true) =>
                                  '${compte ?? 0} codes scannés',
                                _ => '$attendu attendus',
                              }),
                              trailing: Pastille(
                                '${compte ?? 0} / $attendu',
                                fond: compte == attendu
                                    ? couleurs.primaryContainer
                                    : couleurs.tertiaryContainer,
                                encre: compte == attendu
                                    ? couleurs.onPrimaryContainer
                                    : couleurs.onTertiaryContainer,
                              ),
                              onTap: produit == null || produit.parUnite
                                  ? null
                                  : () => _saisir(produit, compte),
                            ),
                          ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: stock == null
                        ? null
                        : () => Navigator.of(context).push<void>(
                            MaterialPageRoute(
                              builder: (_) => const _PageComptage(),
                            ),
                          ),
                    icon: const Icon(Icons.qr_code_scanner),
                    label: const Text('Scanner un article'),
                  ),
                  if (avertissement != null) ...[
                    const SizedBox(height: 12),
                    Encart(
                      avertissement,
                      fond: couleurs.tertiaryContainer,
                      encre: couleurs.onTertiaryContainer,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Chaque étiquette lue compte un téléphone, chaque boîte d'accessoire une pièce.
class _PageComptage extends ConsumerStatefulWidget {
  const _PageComptage();

  @override
  ConsumerState<_PageComptage> createState() => _PageComptageState();
}

class _PageComptageState extends ConsumerState<_PageComptage> {
  String _message = 'Scannez chaque téléphone et chaque accessoire.';
  bool _alerte = false;

  void _dire(String message, {bool alerte = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _alerte = alerte;
    });
  }

  Future<void> _lire(String saisie) async {
    final stock = ref.read(synchronisationProvider).value?.stock;
    final comptage = await ref.read(inventaireProvider.future);
    final inventaire = ref.read(inventaireProvider.notifier);
    if (stock == null) return;
    var code = saisie.trim().toUpperCase();
    final accessoire = stock.produits
        .where(
          (p) => !p.parUnite && p.codes.any((boite) => memeBoite(boite, code)),
        )
        .firstOrNull;
    if (accessoire != null) {
      final quantite = (comptage.accessoires[accessoire.modele] ?? 0) + 1;
      await inventaire.garder(
        comptage.avec(
          accessoires: {...comptage.accessoires, accessoire.modele: quantite},
        ),
      );
      return _dire('${accessoire.nom} : $quantite comptés.');
    }
    String? nom;
    switch (interpreterVente(code, stock)) {
      case AVendre(:final article) when article.code != null:
        code = article.code!;
        nom = article.produit.nom;
      case TelephoneAChoisir(:final produit):
        return _dire(
          '${produit.nom} : scannez l\'étiquette de chaque téléphone, pas la boîte.',
          alerte: true,
        );
      case AVendre() || Refuse():
        if (!RegExp(r'^(PL[0-9A-HJKMNP-TV-Z]{8}|ST-[0-9]{4,8})$')
            .hasMatch(code)) {
          return _dire('Code non reconnu : $code.', alerte: true);
        }
    }
    if (comptage.telephones.contains(code)) return _dire('$code : déjà lu.');
    await inventaire.garder(
      comptage.avec(telephones: {...comptage.telephones, code}),
    );
    _dire(
      nom == null
          ? '$code n\'est pas attendu dans votre stock. Il sera signalé.'
          : 'Lu : $nom, $code.',
      alerte: nom == null,
    );
  }

  @override
  Widget build(BuildContext context) => EcranScan(
    titre: 'Scanner un article',
    message: _message,
    alerte: _alerte,
    auCode: _lire,
  );
}
