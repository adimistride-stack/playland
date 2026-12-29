import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import 'envoi.dart';
import 'fiche_telephone.dart';
import 'page_cloture.dart';
import 'page_scan.dart';
import 'quantite.dart';

/// L'envoi demandé, ou null s'il n'est plus à recevoir.
final envoiProvider = Provider.family<Envoi?, String>(
  (ref, id) => ref
      .watch(synchronisationProvider)
      .value
      ?.envois
      .where((envoi) => envoi.id == id)
      .firstOrNull,
);

class PageEnvoi extends ConsumerStatefulWidget {
  const PageEnvoi({required this.id, super.key});

  final String id;

  @override
  ConsumerState<PageEnvoi> createState() => _PageEnvoiState();
}

class _PageEnvoiState extends ConsumerState<PageEnvoi> {
  String _recherche = '';

  @override
  Widget build(BuildContext context) {
    final envoi = ref.watch(envoiProvider(widget.id));
    if (envoi == null) {
      return Scaffold(
        appBar: AppBar(),
        body: const Padding(
          padding: EdgeInsets.all(16),
          child: Text('Cet envoi n\'est plus à recevoir.'),
        ),
      );
    }
    final textes = Theme.of(context).textTheme;
    final cherche = _recherche.trim().toUpperCase();
    final recus = [
      for (final telephone in envoi.telephones.values)
        if (telephone.recu)
          (telephone, envoi.ligneDe(telephone.modele)?.nom ?? ''),
    ];
    final trouves = [
      for (final (telephone, nom) in recus)
        if ([
          telephone.code,
          nom.toUpperCase(),
          ...telephone.imeis,
        ].any((texte) => texte.contains(cherche)))
          (telephone, nom),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(envoi.reference)),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(48, 48),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => PageCloture(envoi: envoi.id),
                  ),
                ),
                child: const Text('Clôturer'),
              ),
            ),
            Expanded(
              child: FilledButton.icon(
                onPressed: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(builder: (_) => PageScan(envoi: envoi.id)),
                ),
                icon: const Icon(Icons.qr_code_scanner),
                label: const Text('Scanner'),
              ),
            ),
          ],
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                    sliver: SliverList.list(
                      children: [
                        Text(
                          ecrireRecus(envoi.recu, envoi.attendu),
                          style: textes.headlineSmall,
                        ),
                        const SizedBox(height: 8),
                        for (final ligne in envoi.lignes)
                          _LigneEnvoi(envoi: envoi, ligne: ligne),
                        if (envoi.signalements.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text('Produits signalés', style: textes.titleMedium),
                          for (final signale in envoi.signalements)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(signale.code),
                              subtitle: Text(signale.reponse),
                            ),
                        ],
                        if (recus.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          Text('Téléphones reçus', style: textes.titleMedium),
                          const SizedBox(height: 8),
                          TextField(
                            onChanged: (texte) =>
                                setState(() => _recherche = texte),
                            autocorrect: false,
                            decoration: const InputDecoration(
                              labelText: 'Chercher un code, un IMEI, un modèle',
                              prefixIcon: Icon(Icons.search),
                              border: OutlineInputBorder(),
                            ),
                          ),
                          if (trouves.isEmpty)
                            const Padding(
                              padding: EdgeInsets.only(top: 16),
                              child: Text('Aucun téléphone trouvé.'),
                            ),
                        ],
                      ],
                    ),
                  ),
                  SliverList.builder(
                    itemCount: trouves.length,
                    itemBuilder: (context, rang) {
                      final (telephone, nom) = trouves[rang];
                      return ListTile(
                        title: Text(telephone.code),
                        subtitle: Text(
                          [
                            nom,
                            for (final imei in telephone.imeis) 'IMEI $imei',
                          ].join('\n'),
                        ),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => FicheTelephone(
                              envoi: envoi.id,
                              code: telephone.code,
                              imeis: telephone.imeis,
                              nom: nom,
                            ),
                          ),
                        ),
                      );
                    },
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

class _LigneEnvoi extends ConsumerWidget {
  const _LigneEnvoi({required this.envoi, required this.ligne});

  final Envoi envoi;
  final Ligne ligne;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final recu = envoi.recuDe(ligne);
    return Card.outlined(
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        title: Text(ligne.nom),
        subtitle: Text(
          ecrireRecus(recu, ligne.attendue) +
              switch (recu - ligne.attendue) {
                > 0 && final surplus => ', $surplus en surplus',
                0 => ', complet',
                _ => '',
              },
        ),
        trailing: ligne.parUnite ? null : const Icon(Icons.edit_outlined),
        onTap: ligne.parUnite
            ? null
            : () => saisirQuantite(context, ref, envoi.id, ligne),
      ),
    );
  }
}
