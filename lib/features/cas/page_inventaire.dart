import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../reception/ecran_scan.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/stock.dart';
import 'inventaire.dart';

/// F34 : le vendeur scanne tout ce qu'il a en boutique.
class PageInventaire extends ConsumerStatefulWidget {
  const PageInventaire({super.key});

  @override
  ConsumerState<PageInventaire> createState() => _PageInventaireState();
}

class _PageInventaireState extends ConsumerState<PageInventaire> {
  String _message = 'Scannez l\'étiquette de chaque téléphone en boutique.';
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
    if (stock == null) return;
    var code = saisie.trim().toUpperCase();
    String? nom;
    switch (interpreterVente(code, stock)) {
      case AVendre(:final article) when article.code != null:
        code = article.code!;
        nom = article.produit.nom;
      case AVendre(:final article):
        return _dire(
          '${article.produit.nom} : comptez-les et saisissez la quantité à la fin.',
        );
      case TelephoneAChoisir(:final produit):
        return _dire(
          '${produit.nom} : scannez l\'étiquette de chaque téléphone, pas la boîte.',
          alerte: true,
        );
      case Refuse():
        if (!RegExp(r'^PL[0-9A-HJKMNP-TV-Z]{8}$').hasMatch(code)) {
          return _dire('Code non reconnu : $code.', alerte: true);
        }
    }
    if (comptage.telephones.contains(code)) return _dire('$code : déjà lu.');
    await ref
        .read(inventaireProvider.notifier)
        .garder(
          Comptage(
            telephones: {...comptage.telephones, code},
            accessoires: comptage.accessoires,
          ),
        );
    _dire(
      nom == null
          ? '$code n\'est pas attendu dans votre stock. Il sera signalé.'
          : 'Lu : $nom, $code.',
      alerte: nom == null,
    );
  }

  @override
  Widget build(BuildContext context) {
    final lus = ref.watch(inventaireProvider).value?.telephones.length ?? 0;
    return EcranScan(
      titre: 'Inventaire',
      message: _message,
      alerte: _alerte,
      auCode: _lire,
      actions: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: () => Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const PageBilan()),
              ),
              child: Text('Terminer, téléphones lus : $lus'),
            ),
          ),
        ),
      ],
    );
  }
}

/// Les quantités d'accessoires, puis la liste des écarts avant l'envoi.
class PageBilan extends ConsumerWidget {
  const PageBilan({super.key});

  Future<void> _envoyer(
    BuildContext context,
    WidgetRef ref,
    Comptage comptage,
  ) async {
    final navigation = Navigator.of(context);
    final messages = ScaffoldMessenger.of(context);
    final inventaire = ref.read(inventaireProvider.notifier);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(
        Nature.inventaire,
        {
          'telephones': comptage.telephones.toList(),
          'accessoires': [
            for (final MapEntry(key: modele, value: quantite)
                in comptage.accessoires.entries)
              {'modele': modele, 'quantite': quantite},
          ],
        },
      );
      await inventaire.garder(const Comptage());
      navigation.popUntil((route) => route.isFirst);
      messages.showSnackBar(
        const SnackBar(
          content: Text('Inventaire enregistré pour votre administrateur.'),
        ),
      );
    } on Exception {
      messages.showSnackBar(
        const SnackBar(
          content: Text('L\'inventaire n\'a pas pu être enregistré.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stock = ref.watch(synchronisationProvider).value?.stock;
    final comptage = ref.watch(inventaireProvider).value;
    final theme = Theme.of(context);
    if (stock == null || comptage == null) return const Scaffold();
    final accessoires = stock.produits.where((p) => !p.parUnite).toList();
    final complet = accessoires.every(
      (p) => comptage.accessoires.containsKey(p.modele),
    );
    final ecarts = comparer(comptage, stock);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Bilan de l\'inventaire'),
        actions: [
          IconButton(
            tooltip: 'Recommencer à zéro',
            icon: const Icon(Icons.restart_alt),
            onPressed: () async {
              final navigation = Navigator.of(context);
              await ref
                  .read(inventaireProvider.notifier)
                  .garder(const Comptage());
              navigation.pop();
            },
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: complet ? () => _envoyer(context, ref, comptage) : null,
          child: Text(
            complet
                ? 'Envoyer l\'inventaire'
                : 'Saisissez toutes les quantités',
          ),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (accessoires.isNotEmpty) ...[
              Text('Accessoires comptés', style: theme.textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final produit in accessoires)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: TextFormField(
                    key: ValueKey(produit.modele),
                    initialValue: comptage.accessoires[produit.modele]
                        ?.toString(),
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(5),
                    ],
                    onChanged: (saisie) {
                      final quantite = int.tryParse(saisie);
                      ref
                          .read(inventaireProvider.notifier)
                          .garder(
                            Comptage(
                              telephones: comptage.telephones,
                              accessoires:
                                  {
                                    ...comptage.accessoires,
                                    produit.modele: ?quantite,
                                  }..removeWhere(
                                    (modele, _) =>
                                        modele == produit.modele &&
                                        quantite == null,
                                  ),
                            ),
                          );
                    },
                    decoration: InputDecoration(
                      labelText: produit.nom,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ),
              const SizedBox(height: 8),
            ],
            Text(
              ecarts.isEmpty ? 'Aucun écart.' : 'Écarts : ${ecarts.length}',
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            for (final ecart in ecarts)
              Card.outlined(
                child: ListTile(
                  title: Text(ecart.nom),
                  subtitle: Text(ecart.detail),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
