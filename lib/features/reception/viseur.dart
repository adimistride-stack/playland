import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// Remplacé dans les tests, qui n'ont pas de caméra.
final viseurProvider = Provider<Widget Function(ValueChanged<String> auCode)>(
  (ref) =>
      (auCode) => Viseur(auCode: auCode),
);

/// La caméra. Un code resté devant l'objectif n'est lu qu'une fois.
class Viseur extends StatefulWidget {
  const Viseur({required this.auCode, super.key});

  final ValueChanged<String> auCode;

  @override
  State<Viseur> createState() => _ViseurState();
}

class _ViseurState extends State<Viseur> {
  static const _repos = Duration(seconds: 2);

  final _camera = MobileScannerController(
    // Assez fin pour le code-barres d'une boîte, plus dense qu'une étiquette.
    cameraResolution: const Size(1280, 720),
    formats: const [
      BarcodeFormat.qrCode,
      BarcodeFormat.code128,
      BarcodeFormat.ean13,
      BarcodeFormat.ean8,
      BarcodeFormat.upcA,
      BarcodeFormat.upcE,
      BarcodeFormat.code39,
    ],
  );
  late final AppLifecycleListener _cycle;
  String? _dernier;
  DateTime _vuLe = DateTime(0);

  @override
  void initState() {
    super.initState();
    _cycle = AppLifecycleListener(
      onResume: () => unawaited(_camera.start()),
      onInactive: () => unawaited(_camera.stop()),
    );
  }

  @override
  void dispose() {
    _cycle.dispose();
    unawaited(_camera.dispose());
    super.dispose();
  }

  void _lire(BarcodeCapture lecture) {
    final code = lecture.barcodes.firstOrNull?.rawValue;
    if (code == null || code.isEmpty) return;
    final maintenant = DateTime.now();
    final reste = code == _dernier && maintenant.difference(_vuLe) < _repos;
    _dernier = code;
    _vuLe = maintenant;
    if (reste) return;
    unawaited(HapticFeedback.mediumImpact());
    widget.auCode(code);
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      MobileScanner(
        controller: _camera,
        onDetect: _lire,
        errorBuilder: (context, erreur) => ColoredBox(
          color: Theme.of(context).colorScheme.surfaceContainer,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text(
                erreur.errorCode == MobileScannerErrorCode.permissionDenied
                    ? 'La caméra n\'est pas autorisée. Ouvrez les réglages du téléphone, Applications, '
                          'Playland, Autorisations. Vous pouvez aussi taper le code.'
                    : 'La caméra ne démarre pas. Tapez le code écrit sous l\'étiquette.',
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      ),
      Align(
        alignment: Alignment.bottomRight,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: ValueListenableBuilder(
            valueListenable: _camera,
            builder: (context, etat, _) =>
                etat.torchState == TorchState.unavailable
                ? const SizedBox.shrink()
                : IconButton.filled(
                    onPressed: _camera.toggleTorch,
                    tooltip: etat.torchState == TorchState.on
                        ? 'Éteindre la lampe'
                        : 'Allumer la lampe',
                    icon: Icon(
                      etat.torchState == TorchState.on
                          ? Icons.flash_off
                          : Icons.flash_on,
                    ),
                  ),
          ),
        ),
      ),
    ],
  );
}
