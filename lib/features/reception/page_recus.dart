import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'envoi.dart';
import 'fiche_telephone.dart';
import 'page_envoi.dart';

/// Les téléphones arrivés, à retrouver par code, IMEI ou modèle pour noter l'IMEI ou annuler.
class PageRecus extends ConsumerStatefulWidget {
  const PageRecus({required this.envoi, super.key});

  final String envoi;

  @override
  ConsumerState<PageRecus> createState() => _PageRecusState();
}

class _PageRecusState extends ConsumerState<PageRecus> {
  String _recherche = '';

  @override
  Widget build(BuildContext context) {
    final envoi = ref.watch(envoiProvider(widget.envoi));
    final cherche = _recherche.trim().toUpperCase();
    final trouves = [
      for (final telephone in envoi?.telephones.values ?? const <Telephone>[])
        if (telephone.recu)
          if ((envoi!.ligneDe(telephone.modele)?.nom ?? '') case final nom
              when [
                telephone.code,
                nom.toUpperCase(),
                ...telephone.imeis,
              ].any((texte) => texte.contains(cherche)))
            (telephone, nom),
    ];
    return Scaffold(
      appBar: AppBar(title: const Text('Téléphones reçus')),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                onChanged: (texte) => setState(() => _recherche = texte),
                autocorrect: false,
                decoration: const InputDecoration(
                  hintText: 'Chercher un code, un IMEI, un modèle',
                  prefixIcon: Icon(Icons.search),
                ),
              ),
            ),
            Expanded(
              child: trouves.isEmpty
                  ? const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Align(
                        alignment: Alignment.topLeft,
                        child: Text('Aucun téléphone trouvé.'),
                      ),
                    )
                  : ListView.builder(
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
                                envoi: widget.envoi,
                                code: telephone.code,
                                imeis: telephone.imeis,
                                nom: nom,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
