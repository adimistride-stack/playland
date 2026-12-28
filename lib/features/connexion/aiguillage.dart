import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/echec.dart';
import '../accueil/page_accueil.dart';
import 'compte.dart';
import 'depot_comptes.dart';
import 'page_connexion.dart';
import 'page_mot_de_passe.dart';

/// Ouvre l'espace vendeur, la connexion, ou explique pourquoi l'accès est refusé.
class Aiguillage extends ConsumerStatefulWidget {
  const Aiguillage({super.key});

  @override
  ConsumerState<Aiguillage> createState() => _AiguillageState();
}

class _AiguillageState extends ConsumerState<Aiguillage> {
  late final AppLifecycleListener _retour;

  @override
  void initState() {
    super.initState();
    // Un compte désactivé pendant que l'application était ouverte est vu au retour.
    _retour = AppLifecycleListener(
      onResume: () => ref.invalidate(compteProvider),
    );
  }

  @override
  void dispose() {
    _retour.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => switch (ref.watch(compteProvider)) {
    AsyncLoading() => const _Ouverture(),
    // Avant les erreurs : une relecture sans réseau ne ferme pas l'espace déjà ouvert.
    AsyncValue(
      value: (
        compte: Compte(
              role: RoleCompte.vendeur,
              actif: true,
              motDePasseProvisoire: false,
            ) &&
            final compte,
      ),
    ) =>
      PageAccueil(compte: compte),
    AsyncError(isLoading: true) => const _Ouverture(),
    AsyncError() => _Message(
      deconnexion: true,
      child: Echec(reessayer: () => ref.invalidate(compteProvider)),
    ),
    AsyncData(value: null) => const PageConnexion(),
    AsyncData(
      value: (
        compte: Compte(role: RoleCompte.vendeur, actif: true, :final nom),
      ),
    ) =>
      PageMotDePasse(nom: nom),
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

class _Ouverture extends StatelessWidget {
  const _Ouverture();

  @override
  Widget build(BuildContext context) => const _Message(
    child: LinearProgressIndicator(semanticsLabel: 'Ouverture de la session'),
  );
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
