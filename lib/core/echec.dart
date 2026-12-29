import 'package:material_ui/material_ui.dart';

const messagePanne =
    'Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.';

/// Le serveur est injoignable : dire quoi faire, et proposer de recommencer.
class Echec extends StatelessWidget {
  const Echec({required this.reessayer, super.key});

  final VoidCallback reessayer;

  @override
  Widget build(BuildContext context) => _CadreErreur(
    icone: Icons.cloud_off_outlined,
    titre: 'Connexion impossible',
    texte: messagePanne,
    action: FilledButton.icon(
      onPressed: reessayer,
      icon: const Icon(Icons.refresh),
      label: const Text('Réessayer'),
    ),
  );
}

/// Remplace l'écran rouge ou gris de Flutter quand un affichage échoue.
class EcranCasse extends StatelessWidget {
  const EcranCasse({super.key});

  @override
  Widget build(BuildContext context) => const Material(
    child: Center(
      child: SingleChildScrollView(
        padding: EdgeInsets.all(24),
        child: _CadreErreur(
          icone: Icons.error_outline,
          titre: 'Cet écran n\'a pas pu s\'afficher',
          texte:
              'Vos ventes enregistrées sont conservées. Revenez en arrière, '
              'ou fermez puis rouvrez l\'application.',
        ),
      ),
    ),
  );
}

class _CadreErreur extends StatelessWidget {
  const _CadreErreur({
    required this.icone,
    required this.titre,
    required this.texte,
    this.action,
  });

  final IconData icone;
  final String titre;
  final String texte;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Center(
          child: CircleAvatar(
            radius: 34,
            backgroundColor: couleurs.primaryContainer,
            child: Icon(icone, size: 34, color: couleurs.primary),
          ),
        ),
        Text(
          titre,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium,
        ),
        Text(
          texte,
          textAlign: TextAlign.center,
          style: TextStyle(color: couleurs.onSurfaceVariant),
        ),
        ?action,
      ],
    );
  }
}
