import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'page_refus.dart';
import 'page_synchronisation.dart';
import 'synchronisation.dart';

/// Ce qui n'est pas encore sur le serveur, ou ce qu'il a refusé. Invisible quand tout est à jour.
class Bandeau extends ConsumerWidget {
  const Bandeau({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final etat = ref.watch(synchronisationProvider).value;
    if (etat == null) return const SizedBox.shrink();
    final refusees = etat.refusees.length;
    final attente = switch (etat.enAttente) {
      0 => null,
      1 => '1 opération en attente d\'envoi.',
      final nombre => '$nombre opérations en attente d\'envoi.',
    };
    return Column(
      children: [
        if (etat.horsLigne || attente != null)
          _Avis(
            icone: etat.horsLigne ? Icons.cloud_off : Icons.cloud_upload,
            texte: [
              if (etat.horsLigne) 'Pas de connexion au serveur.',
              ?attente,
              if (etat.horsLigne) 'Vous pouvez continuer.',
            ].join(' '),
            ouvrir: () => Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const PageSynchronisation()),
            ),
          ),
        if (refusees > 0)
          _Avis(
            icone: Icons.error_outline,
            texte: refusees == 1
                ? '1 opération refusée. Voir le motif.'
                : '$refusees opérations refusées. Voir les motifs.',
            alerte: true,
            ouvrir: () => Navigator.of(
              context,
            ).push<void>(MaterialPageRoute(builder: (_) => const PageRefus())),
          ),
        if (etat.horlogeDecalee)
          const _Avis(
            icone: Icons.schedule,
            texte: 'L\'heure de ce téléphone est fausse. Activez l\'heure automatique dans ses réglages.',
            alerte: true,
          ),
      ],
    );
  }
}

class _Avis extends StatelessWidget {
  const _Avis({
    required this.icone,
    required this.texte,
    this.alerte = false,
    this.ouvrir,
  });

  final IconData icone;
  final String texte;
  final bool alerte;
  final VoidCallback? ouvrir;

  @override
  Widget build(BuildContext context) {
    final couleurs = Theme.of(context).colorScheme;
    final encre = alerte ? couleurs.onErrorContainer : couleurs.onSurface;
    return Material(
      color: alerte ? couleurs.errorContainer : couleurs.surfaceContainer,
      child: Semantics(
        liveRegion: true,
        child: ListTile(
          leading: Icon(icone, color: encre),
          title: Text(texte, style: TextStyle(color: encre)),
          trailing: ouvrir == null
              ? null
              : Icon(Icons.chevron_right, color: encre),
          onTap: ouvrir,
        ),
      ),
    );
  }
}
