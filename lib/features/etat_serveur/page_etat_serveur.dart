import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/espace.dart';
import 'devise.dart';
import 'devises_provider.dart';

class PageEtatServeur extends ConsumerWidget {
  const PageEtatServeur({required this.espace, super.key});

  final Espace espace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final textes = Theme.of(context).textTheme;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const _Logo(),
                  const SizedBox(height: 32),
                  Text(espace.titre, style: textes.headlineSmall),
                  const SizedBox(height: 16),
                  switch (ref.watch(devisesProvider)) {
                    AsyncValue(isLoading: true) => const _Chargement(),
                    AsyncError() => _Echec(
                      reessayer: () => ref.invalidate(devisesProvider),
                    ),
                    AsyncData(value: []) => const Text(
                      'Le serveur répond, mais aucune devise n\'est enregistrée.',
                    ),
                    AsyncData(:final value) => _Devises(value),
                    _ => const _Chargement(),
                  },
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Logo extends StatelessWidget {
  const _Logo();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      // Le violet du logo n'est lisible que sur fond blanc, même en thème sombre.
      color: Colors.white,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Image.asset(
        'assets/marque/logo.png',
        height: 160,
        semanticLabel: 'Playland, électronique et multimédia',
      ),
    ),
  );
}

class _Chargement extends StatelessWidget {
  const _Chargement();

  @override
  Widget build(BuildContext context) =>
      const LinearProgressIndicator(semanticsLabel: 'Connexion au serveur');
}

class _Echec extends StatelessWidget {
  const _Echec({required this.reessayer});

  final VoidCallback reessayer;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(
        'Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.',
      ),
      const SizedBox(height: 16),
      FilledButton(onPressed: reessayer, child: const Text('Réessayer')),
    ],
  );
}

class _Devises extends StatelessWidget {
  const _Devises(this.devises);

  final List<Devise> devises;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Serveur connecté. Devises disponibles :'),
        const SizedBox(height: 8),
        for (final devise in devises)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: theme.colorScheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                SizedBox(
                  width: 64,
                  child: Text(devise.code, style: theme.textTheme.titleMedium),
                ),
                Expanded(child: Text(devise.libelle)),
              ],
            ),
          ),
      ],
    );
  }
}
