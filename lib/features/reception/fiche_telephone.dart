import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/synchronisation.dart';
import 'lecture.dart';
import 'viseur.dart';

/// F56 : l'IMEI s'ajoute à tout moment, par scan ou à la main, sans jamais être demandé.
class FicheTelephone extends ConsumerStatefulWidget {
  const FicheTelephone({
    required this.code,
    required this.imeis,
    required this.nom,
    this.envoi,
    super.key,
  });

  final String code;
  final List<String> imeis;
  final String nom;

  /// L'envoi en cours de réception, dont ce téléphone peut encore sortir.
  final String? envoi;

  @override
  ConsumerState<FicheTelephone> createState() => _FicheTelephoneState();
}

class _FicheTelephoneState extends ConsumerState<FicheTelephone> {
  late final _imeis = [
    for (var i = 0; i < 2; i++)
      TextEditingController(text: widget.imeis.elementAtOrNull(i)),
  ];
  String? _erreur;

  @override
  void dispose() {
    for (final imei in _imeis) {
      imei.dispose();
    }
    super.dispose();
  }

  Future<void> _ajouter(Nature nature, Map<String, dynamic> contenu) async {
    final navigation = Navigator.of(context);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(nature, {
        'envoi': ?widget.envoi,
        'code': widget.code,
        ...contenu,
      });
      navigation.pop();
    } on Exception {
      if (mounted) {
        setState(
          () => _erreur = 'Ce geste n\'a pas pu être enregistré sur le téléphone. Vérifiez la place libre.',
        );
      }
    }
  }

  void _enregistrer() {
    final imeis = {
      for (final imei in _imeis)
        if (imei.text.isNotEmpty) imei.text,
    };
    if (!imeis.every(imeiValide)) {
      setState(
        () => _erreur = 'Un IMEI a 15 chiffres. Vérifiez la saisie : l\'un d\'eux ne convient pas.',
      );
      return;
    }
    _ajouter(Nature.imeis, {'imeis': imeis.toList()});
  }

  Future<void> _annuler() async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Annuler cette réception ?'),
        content: Text('${widget.code} sortira de votre stock.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Garder'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Annuler la réception'),
          ),
        ],
      ),
    );
    if (confirme == true) await _ajouter(Nature.receptionAnnulee, const {});
  }

  Future<void> _scanner(TextEditingController imei) async {
    final lu = await Navigator.of(context)
        .push<String>(MaterialPageRoute(builder: (_) => const ScanImei()));
    if (lu != null) imei.text = lu;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(widget.code)),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.nom, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text(
              'L\'IMEI est facultatif. Un téléphone à deux cartes SIM en a deux.',
            ),
            for (final (rang, imei) in _imeis.indexed) ...[
              const SizedBox(height: 16),
              TextField(
                controller: imei,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(15),
                ],
                decoration: InputDecoration(
                  labelText: rang == 0 ? 'IMEI' : 'Second IMEI',
                  border: const OutlineInputBorder(),
                  suffixIcon: IconButton(
                    onPressed: () => _scanner(imei),
                    tooltip: rang == 0
                        ? 'Scanner l\'IMEI'
                        : 'Scanner le second IMEI',
                    icon: const Icon(Icons.qr_code_scanner),
                  ),
                ),
              ),
            ],
            if (_erreur case final erreur?) ...[
              const SizedBox(height: 16),
              Semantics(
                liveRegion: true,
                child: Text(
                  erreur,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _enregistrer,
              child: const Text('Enregistrer'),
            ),
            if (widget.envoi != null) ...[
              const SizedBox(height: 8),
              TextButton(
                onPressed: _annuler,
                child: const Text('Annuler la réception de ce téléphone'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Rend l'IMEI lu sur la boîte.
class ScanImei extends ConsumerStatefulWidget {
  const ScanImei({super.key});

  @override
  ConsumerState<ScanImei> createState() => _ScanImeiState();
}

class _ScanImeiState extends ConsumerState<ScanImei> {
  bool _trouve = false;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Scanner l\'IMEI')),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ref.watch(viseurProvider)((code) {
              if (_trouve || !imeiValide(code.trim())) return;
              _trouve = true;
              Navigator.pop(context, code.trim());
            }),
          ),
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Visez le code-barres IMEI de la boîte. Les autres codes sont ignorés.',
            ),
          ),
        ],
      ),
    ),
  );
}
