import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../../core/theme.dart';
import '../reception/page_signalement.dart' show appareilPhotoProvider;
import '../synchronisation/bandeau.dart';
import '../synchronisation/historique.dart';
import '../synchronisation/synchronisation.dart';
import '../vente/stock.dart';
import '../vente/elements.dart';
import 'versement.dart';

/// F43, F44, planche 10 : le solde dû et la déclaration de l'argent remis.
class PageVersements extends ConsumerStatefulWidget {
  const PageVersements({super.key});

  @override
  ConsumerState<PageVersements> createState() => _PageVersementsState();
}

class _PageVersementsState extends ConsumerState<PageVersements> {
  final _montant = TextEditingController();
  String? _devise;
  Moyen? _moyen;
  DateTime _date = DateUtils.dateOnly(DateTime.now());
  Uint8List? _recu;
  String? _erreur;

  @override
  void dispose() {
    _montant.dispose();
    super.dispose();
  }

  Future<void> _choisirDate() async {
    final aujourdhui = DateUtils.dateOnly(DateTime.now());
    final date = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: aujourdhui.subtract(const Duration(days: 365)),
      lastDate: aujourdhui,
    );
    if (date != null && mounted) setState(() => _date = date);
  }

  Future<void> _photographier() async {
    try {
      final photo = await ref.read(appareilPhotoProvider)();
      if (photo != null && mounted) setState(() => _recu = photo);
    } on PlatformException {
      if (!mounted) return;
      setState(
        () => _erreur = 'L\'appareil photo ne s\'ouvre pas. Autorisez la caméra dans les réglages du téléphone.',
      );
    }
  }

  Future<void> _voirRecu(Uint8List recu) async {
    final reprendre = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        content: Image.memory(recu, semanticLabel: 'Photo du reçu'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Reprendre la photo'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Fermer'),
          ),
        ],
      ),
    );
    if (reprendre == true && mounted) await _photographier();
  }

  Future<void> _declarer(MonArgent argent) async {
    final devise = _devise ?? argent.devise;
    final montant = lireMontant(_montant.text, argent.devises[devise] ?? 2);
    final moyen = _moyen;
    if (montant == null || moyen == null) {
      setState(
        () => _erreur = montant == null
            ? 'Donnez un montant valable en ${nomDevise(devise)}.'
            : 'Choisissez le moyen utilisé.',
      );
      return;
    }
    final navigation = Navigator.of(context);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(
        Nature.versement,
        {
          'montant': montant,
          'devise': devise,
          'date': _date.toIso8601String().substring(0, 10),
          'moyen': moyen.code,
          'recu': _recu != null,
        },
        photo: _recu,
      );
      await navigation.pushReplacement<void, void>(
        MaterialPageRoute(builder: (_) => const PageMesVersements()),
      );
    } on Exception {
      if (!mounted) return;
      setState(
        () => _erreur = 'Ce versement n\'a pas pu être enregistré sur le téléphone. Vérifiez la place libre.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final argent = ref.watch(synchronisationProvider).value?.argent;
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final bleu = bleuPlayland(theme.brightness);

    Widget ligne(String libelle, String valeur) => Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(libelle, style: TextStyle(color: couleurs.onSurfaceVariant)),
        Text(valeur, style: theme.textTheme.titleSmall),
      ],
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Versement'),
        actions: [
          MenuPoints({
            'Mes versements': () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const PageMesVersements()),
            ),
          }),
        ],
      ),
      bottomNavigationBar: argent == null
          ? null
          : SafeArea(
              minimum: const EdgeInsets.all(16),
              child: FilledButton.icon(
                onPressed: () => _declarer(argent),
                icon: const Icon(Icons.account_balance_wallet_outlined),
                label: const Text('Déclarer le versement'),
              ),
            ),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: argent == null
                  ? const Center(
                      child: Text(
                        'Le solde s\'affichera après la première synchronisation.',
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.all(16),
                      children: [
                        Card(
                          margin: EdgeInsets.zero,
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 8,
                              children: [
                                Text(
                                  'Solde à reverser',
                                  style: TextStyle(
                                    color: couleurs.onSurfaceVariant,
                                  ),
                                ),
                                Text(
                                  argent.ecrire(argent.du),
                                  style: theme.textTheme.headlineSmall,
                                ),
                                ligne(
                                  'Ventes encaissées',
                                  argent.ecrire(argent.encaisseTotal),
                                ),
                                const Divider(height: 1),
                                ligne(
                                  'Déjà confirmé',
                                  argent.ecrire(argent.verse),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 10,
                          children: [
                            Expanded(
                              child: Champ(
                                'Montant',
                                child: TextField(
                                  controller: _montant,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                        decimal: true,
                                      ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Champ(
                                'Devise',
                                child: DropdownButtonFormField<String>(
                                  initialValue: _devise ?? argent.devise,
                                  isExpanded: true,
                                  items: [
                                    for (final code in argent.devises.keys)
                                      DropdownMenuItem(
                                        value: code,
                                        // « FCFA » pour la devise de la boutique, le code pour les autres.
                                        child: Text(
                                          code == argent.devise
                                              ? nomDevise(code)
                                              : code,
                                        ),
                                      ),
                                  ],
                                  onChanged: (code) => _devise = code,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        Champ(
                          'Date',
                          child: InkWell(
                            onTap: _choisirDate,
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                suffixIcon: Icon(Icons.calendar_today_outlined),
                              ),
                              // « mardi 29 décembre 2026 » sans le jour de la semaine.
                              child: Text(
                                MaterialLocalizations.of(context)
                                    .formatFullDate(_date)
                                    .replaceFirst(RegExp(r'^\S+ '), ''),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        Champ(
                          'Moyen utilisé',
                          child: DropdownButtonFormField<Moyen>(
                            initialValue: _moyen,
                            isExpanded: true,
                            hint: const Text('Choisir'),
                            items: [
                              for (final moyen in Moyen.values)
                                DropdownMenuItem(
                                  value: moyen,
                                  child: Text(moyen.libelle),
                                ),
                            ],
                            onChanged: (moyen) => _moyen = moyen,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.tonalIcon(
                          onPressed: switch (_recu) {
                            final recu? => () => _voirRecu(recu),
                            null => _photographier,
                          },
                          icon: const Icon(Icons.image_outlined),
                          label: Text(
                            _recu == null
                                ? 'Joindre le reçu'
                                : 'Reçu joint · Voir la photo',
                          ),
                        ),
                        const SizedBox(height: 14),
                        Encart(
                          'Le solde changera dès que le responsable aura confirmé la réception '
                          'des fonds.',
                          fond: bleu.fond,
                          encre: bleu.encre,
                        ),
                        if (_erreur case final erreur?) ...[
                          const SizedBox(height: 8),
                          Semantics(
                            liveRegion: true,
                            child: Text(
                              erreur,
                              style: TextStyle(color: couleurs.error),
                            ),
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

/// F45 : les versements déclarés et ce que l'administrateur en a fait.
class PageMesVersements extends ConsumerWidget {
  const PageMesVersements({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final argent = ref.watch(synchronisationProvider).value?.argent;
    final dates = MaterialLocalizations.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Mes versements')),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (argent?.versements.isEmpty ?? true)
                    const Text('Aucun versement déclaré.'),
                  for (final versement
                      in argent?.versements ?? const <Versement>[])
                    Card(
                      child: ListTile(
                        title: Text(
                          argent!.ecrire(versement.montant, versement.devise),
                        ),
                        subtitle: Text(
                          [
                            [
                              if (versement.numero case final numero?)
                                reference('VR', numero),
                              dates.formatShortDate(versement.date),
                              versement.moyen.libelle,
                            ].join(' · '),
                            [
                              versement.statut.libelle,
                              ?versement.motif,
                            ].join(' : '),
                          ].join('\n'),
                        ),
                        isThreeLine: true,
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
