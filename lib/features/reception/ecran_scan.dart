import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../synchronisation/bandeau.dart';
import 'viseur.dart';

/// La caméra, le résultat du dernier scan et la saisie à la main. Un code à la fois : ceux lus
/// pendant que `auCode` travaille sont ignorés.
class EcranScan extends ConsumerStatefulWidget {
  const EcranScan({
    required this.titre,
    required this.message,
    required this.alerte,
    required this.auCode,
    this.actions = const [],
    super.key,
  });

  final String titre;
  final String message;
  final bool alerte;
  final Future<void> Function(String code) auCode;
  final List<Widget> actions;

  @override
  ConsumerState<EcranScan> createState() => _EcranScanState();
}

class _EcranScanState extends ConsumerState<EcranScan> {
  final _saisie = TextEditingController();
  bool _occupe = false;

  @override
  void dispose() {
    _saisie.dispose();
    super.dispose();
  }

  Future<void> _lire(String code) async {
    if (_occupe || code.trim().isEmpty) return;
    _occupe = true;
    try {
      await widget.auCode(code);
    } finally {
      _occupe = false;
    }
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
    return Scaffold(
      appBar: AppBar(title: Text(widget.titre)),
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(child: ref.watch(viseurProvider)(_lire)),
            Semantics(
              liveRegion: true,
              child: Container(
                width: double.infinity,
                color: widget.alerte
                    ? couleurs.errorContainer
                    : couleurs.surfaceContainer,
                padding: const EdgeInsets.all(16),
                child: Text(
                  widget.message,
                  style: theme.textTheme.titleMedium?.copyWith(
                    color: widget.alerte
                        ? couleurs.onErrorContainer
                        : couleurs.onSurface,
                  ),
                ),
              ),
            ),
            ...widget.actions,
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
