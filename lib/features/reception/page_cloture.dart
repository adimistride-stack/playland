import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/synchronisation.dart';
import 'envoi.dart';
import 'page_envoi.dart';

/// F19 : ce qui manque et ce qui dépasse, avant d'envoyer le rapport.
class PageCloture extends ConsumerWidget {
  const PageCloture({required this.envoi, super.key});

  final String envoi;

  Future<void> _cloturer(BuildContext context, WidgetRef ref) async {
    final navigation = Navigator.of(context);
    final messages = ScaffoldMessenger.of(context);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(
        Nature.receptionCloturee,
        {'envoi': envoi},
      );
      navigation.popUntil((page) => page.isFirst);
      messages.showSnackBar(
        const SnackBar(
          content: Text(
            'Réception clôturée. Le rapport part chez votre administrateur.',
          ),
        ),
      );
    } on Exception {
      messages.showSnackBar(
        const SnackBar(
          content: Text(
            'La clôture n\'a pas pu être enregistrée sur le téléphone. Vérifiez la place libre.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(envoiProvider(envoi));
    if (etat == null) return Scaffold(appBar: AppBar());
    final textes = Theme.of(context).textTheme;
    final ecarts = [
      for (final ligne in etat.lignes)
        if (etat.recuDe(ligne) - ligne.attendue case final ecart
            when ecart != 0)
          (ligne, ecart),
    ];
    final manquants = etat.manquants.toList();
    final enAttente = etat.signalements.where((s) => !s.traite).length;
    return Scaffold(
      appBar: AppBar(title: Text('Clôturer ${etat.reference}')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: () => _cloturer(context, ref),
          child: const Text('Clôturer et envoyer le rapport'),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              ecrireRecus(etat.recu, etat.attendu),
              style: textes.headlineSmall,
            ),
            const SizedBox(height: 8),
            Text(
              ecarts.isEmpty
                  ? 'Tout correspond à l\'envoi.'
                  : 'Recomptez avant de clôturer : ensuite, seul votre administrateur pourra rouvrir '
                        'la réception.',
            ),
            if (ecarts.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Écarts', style: textes.titleMedium),
              for (final (ligne, ecart) in ecarts)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ligne.nom),
                  subtitle: Text(
                    ecrireRecus(etat.recuDe(ligne), ligne.attendue),
                  ),
                  trailing: Text(
                    ecart < 0 ? 'Manque ${-ecart}' : '$ecart en surplus',
                    style: textes.titleMedium,
                  ),
                ),
            ],
            if (manquants.isNotEmpty) ...[
              const SizedBox(height: 16),
              Text('Téléphones manquants', style: textes.titleMedium),
              for (final telephone in manquants)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(telephone.code),
                  subtitle: Text(etat.ligneDe(telephone.modele)?.nom ?? ''),
                ),
            ],
            if (enAttente > 0) ...[
              const SizedBox(height: 16),
              Text(
                'Produits signalés, en attente de votre administrateur : $enAttente.',
              ),
            ],
          ],
        ),
      ),
    );
  }
}
