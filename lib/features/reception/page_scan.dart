import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/bandeau.dart';
import '../synchronisation/synchronisation.dart';
import 'envoi.dart';
import 'lecture.dart';
import 'page_envoi.dart';
import 'quantite.dart';
import 'viseur.dart';

/// Un scan après l'autre, sans quitter la caméra (F16).
class PageScan extends ConsumerStatefulWidget {
  const PageScan({required this.envoi, super.key});

  final String envoi;

  @override
  ConsumerState<PageScan> createState() => _PageScanState();
}

class _PageScanState extends ConsumerState<PageScan> {
  final _saisie = TextEditingController();
  bool _occupe = false;
  String _message = 'Scannez l\'étiquette d\'un téléphone ou une boîte.';
  bool _alerte = false;

  /// Le modèle donné aux étiquettes préparées à l'avance.
  String? _modele;

  @override
  void dispose() {
    _saisie.dispose();
    super.dispose();
  }

  void _dire(String message, {bool alerte = false}) {
    if (!mounted) return;
    setState(() {
      _message = message;
      _alerte = alerte;
    });
  }

  Future<void> _lire(String code) async {
    if (_occupe || code.trim().isEmpty) return;
    _occupe = true;
    try {
      await _traiter(code);
    } on Exception {
      _dire(
        'Ce geste n\'a pas pu être enregistré sur le téléphone. Vérifiez la place libre, puis recommencez.',
        alerte: true,
      );
    } finally {
      _occupe = false;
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
        _dire('$code ne correspond à rien dans cet envoi.', alerte: true);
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

  void _taper() {
    final code = _saisie.text;
    _saisie.clear();
    _lire(code);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    final envoi = ref.watch(envoiProvider(widget.envoi));
    final modele = envoi?.ligneDe(_modele);
    return Scaffold(
      appBar: AppBar(title: Text('Scanner ${envoi?.reference ?? ''}')),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(child: ref.watch(viseurProvider)(_lire)),
            Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                color: _alerte
                    ? couleurs.errorContainer
                    : couleurs.surfaceContainer,
                padding: const EdgeInsets.all(16),
                child: Text(
                  _message,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: _alerte
                        ? couleurs.onErrorContainer
                        : couleurs.onSurface,
                  ),
                ),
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
            Padding(
              padding: const EdgeInsets.all(16),
              child: TextField(
                controller: _saisie,
                autocorrect: false,
                enableSuggestions: false,
                textCapitalization: TextCapitalization.characters,
                textInputAction: TextInputAction.done,
                inputFormatters: [LengthLimitingTextInputFormatter(48)],
                onSubmitted: (_) => _taper(),
                decoration: InputDecoration(
                  labelText: 'Ou tapez le code',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    onPressed: _taper,
                    tooltip: 'Valider le code',
                    icon: const Icon(Icons.check),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
