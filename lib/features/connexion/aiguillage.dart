import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/echec.dart';
import '../accueil/page_accueil.dart';
import 'compte.dart';
import 'depot_comptes.dart';
import 'page_connexion.dart';

/// Ouvre l'espace vendeur, la connexion, ou explique pourquoi l'accès est refusé.
class Aiguillage extends ConsumerWidget {
  const Aiguillage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => switch (ref.watch(
    compteProvider,
  )) {
    AsyncValue(isLoading: true) => const _Message(
      child: LinearProgressIndicator(semanticsLabel: 'Ouverture de la session'),
    ),
    AsyncError() => _Message(
      deconnexion: true,
      child: Echec(reessayer: () => ref.invalidate(compteProvider)),
    ),
    AsyncData(value: null) => const PageConnexion(),
    AsyncData(
      value: (
        compte: Compte(role: RoleCompte.vendeur, actif: true) && final compte,
      ),
    ) =>
      PageAccueil(compte: compte),
    AsyncData(
      value: (compte: Compte(role: RoleCompte.administrateur, actif: true)),
    ) =>
      const _Message(
        deconnexion: true,
        child: Text(
          'Ce compte est un compte administrateur : utilisez l\'espace administrateur dans votre navigateur.',
        ),
      ),
    _ => const _Message(
      deconnexion: true,
      child: Text('Ce compte est désactivé. Contactez votre administrateur.'),
    ),
  };
}

class _Message extends ConsumerWidget {
  const _Message({required this.child, this.deconnexion = false});

  final Widget child;
  final bool deconnexion;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    body: SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              child,
              if (deconnexion) ...[
                const SizedBox(height: 16),
                TextButton(
                  onPressed: ref.read(depotComptesProvider).seDeconnecter,
                  child: const Text('Utiliser un autre compte'),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
