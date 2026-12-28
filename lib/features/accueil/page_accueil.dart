import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/echec.dart';
import '../connexion/compte.dart';
import '../connexion/depot_comptes.dart';
import 'devises_provider.dart';

class PageAccueil extends ConsumerWidget {
  const PageAccueil({required this.compte, super.key});

  final Compte compte;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textes = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Espace vendeur'),
        actions: [
          IconButton(
            onPressed: ref.read(depotComptesProvider).seDeconnecter,
            tooltip: 'Se déconnecter',
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            Text('Bonjour, ${compte.nom}', style: textes.headlineSmall),
            if (compte.pointDeVente case final nom?) Text(nom),
            const SizedBox(height: 24),
            Text('Devises disponibles', style: textes.titleMedium),
            const SizedBox(height: 8),
            ...switch (ref.watch(devisesProvider)) {
              AsyncValue(isLoading: true) => const [
                LinearProgressIndicator(semanticsLabel: 'Chargement'),
              ],
              AsyncData(value: []) => const [
                Text('Aucune devise n\'est enregistrée.'),
              ],
              AsyncData(:final value) => [
                for (final devise in value)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: SizedBox(
                      width: 48,
                      child: Text(devise.code, style: textes.titleMedium),
                    ),
                    title: Text(devise.libelle),
                  ),
              ],
              _ => [Echec(reessayer: () => ref.invalidate(devisesProvider))],
            },
          ],
        ),
      ),
    );
  }
}
