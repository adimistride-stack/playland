import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/synchronisation.dart';
import 'ecran_scan.dart';
import 'envoi.dart';
import 'lecture.dart';
import 'page_envoi.dart';
import 'page_signalement.dart';
import 'quantite.dart';

/// Un scan après l'autre, sans quitter la caméra (F16).
class PageScan extends ConsumerStatefulWidget {
  const PageScan({required this.envoi, this.saisie = false, super.key});

  final String envoi;
  final bool saisie;

  @override
  ConsumerState<PageScan> createState() => _PageScanState();
}

class _PageScanState extends ConsumerState<PageScan> {
  String _message = 'Scannez l\'étiquette d\'un téléphone ou une boîte.';
  bool _alerte = false;

  /// Le modèle donné aux étiquettes préparées à l'avance.
  String? _modele;

  /// Le dernier code lu, s'il ne correspond à rien.
  String? _inconnu;

  void _dire(String message, {bool alerte = false, String? inconnu}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _alerte = alerte;
      _inconnu = inconnu;
    });
  }

  Future<void> _lire(String code) async {
    try {
      await _traiter(code);
    } on Exception {
      _dire(
        'Ce geste n\'a pas pu être enregistré sur le téléphone. Vérifiez la place libre, puis recommencez.',
        alerte: true,
      );
    }
  }

  Future<void> _traiter(String code) async {
    final envoi = ref.read(envoiProvider(widget.envoi));
    if (envoi == null) return;
    switch (interpreter(code, envoi, modele: _modele)) {
      case final TelephoneAttendu telephone:
        await _recevoir(telephone);
      case TelephoneDejaRecu(:final code):
        _dire('$code est déjà reçu.', alerte: true);
      case EtiquetteSansModele(:final code):
        await _choisirModele(envoi);
        if (envoi.ligneDe(_modele) case final ligne?) {
          await _recevoir(TelephoneAttendu(code, ligne, modele: _modele));
        }
      case BoiteDeTelephone(:final ligne):
        setState(() => _modele = ligne.modele);
        _dire(
          '${ligne.nom} : collez une étiquette Playland sur le téléphone, puis scannez-la.',
        );
      case Accessoire(:final ligne):
        final total = await saisirQuantite(context, ref, envoi.id, ligne);
        if (total != null) {
          _dire('${ligne.nom} : ${ecrireRecus(total, ligne.attendue)}.');
        }
      case NumeroImei():
        _dire(
          'Ce code est un IMEI. Scannez l\'étiquette Playland ; l\'IMEI s\'ajoute ensuite depuis la '
          'liste des téléphones reçus.',
          alerte: true,
        );
      case CodeInconnu(:final code):
        final signale = envoi.signalementDe(code);
        _dire(
          signale == null
              ? '$code ne correspond à rien dans cet envoi.'
              : '$code est déjà signalé. ${signale.reponse}',
          alerte: true,
          inconnu: signale == null && code.length <= 200 ? code : null,
        );
    }
  }

  Future<void> _recevoir(TelephoneAttendu telephone) async {
    final TelephoneAttendu(:code, :ligne, :modele) = telephone;
    await ref.read(synchronisationProvider.notifier).ajouter(
      Nature.telephoneRecu,
      {'envoi': widget.envoi, 'code': code, 'modele': ?modele},
    );
    final recus = ref.read(envoiProvider(widget.envoi))?.recuDe(ligne) ?? 0;
    _dire('${ligne.nom} : ${ecrireRecus(recus, ligne.attendue)}. ($code)');
  }

  Future<void> _choisirModele(Envoi envoi) async {
    final choix = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => ListView(
        shrinkWrap: true,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              'Quel téléphone porte cette étiquette ?',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final ligne in envoi.lignes)
            if (ligne.parUnite)
              ListTile(
                title: Text(ligne.nom),
                subtitle: Text(
                  ecrireRecus(envoi.recuDe(ligne), ligne.attendue),
                ),
                onTap: () => Navigator.pop(context, ligne.modele),
              ),
          const SizedBox(height: 16),
        ],
      ),
    );
    if (choix != null && mounted) setState(() => _modele = choix);
  }

  Future<void> _signaler() async {
    final code = _inconnu!;
    final signale = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => PageSignalement(envoi: widget.envoi, code: code),
      ),
    );
    if (signale == true) {
      _dire('$code est signalé. Mettez ce produit de côté et continuez.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final envoi = ref.watch(envoiProvider(widget.envoi));
    final modele = envoi?.ligneDe(_modele);
    return EcranScan(
      titre: 'Scanner ${envoi?.reference ?? ''}',
      message: _message,
      alerte: _alerte,
      auCode: _lire,
      saisie: widget.saisie,
      actions: [
        if (_inconnu != null)
          ListTile(
            title: const Text('Ce produit est dans le carton ?'),
            trailing: FilledButton(
              onPressed: _signaler,
              child: const Text('Le signaler'),
            ),
          ),
        if (modele != null)
          ListTile(
            title: Text('Étiquettes à l\'avance : ${modele.nom}'),
            trailing: TextButton(
              onPressed: () => _choisirModele(envoi!),
              child: const Text('Changer'),
            ),
          ),
      ],
    );
  }
}
