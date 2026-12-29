import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../synchronisation/bandeau.dart';
import 'viseur.dart';

/// La caméra, le résultat du dernier scan et la saisie à la main. Une douchette Bluetooth, vue
/// comme un clavier, scanne sans toucher l'écran (F28). Un code à la fois : ceux lus
/// pendant que `auCode` travaille sont ignorés.
class EcranScan extends ConsumerStatefulWidget {
  const EcranScan({
    required this.titre,
    required this.message,
    required this.alerte,
    required this.auCode,
    this.actions = const [],
    this.chercher,
    this.propositions,
    this.sousTitre,
    this.barre = const [],
    this.bas,
    this.saisie = false,
    super.key,
  });

  final String titre;
  final String message;
  final bool alerte;
  final Future<void> Function(String code) auCode;
  final List<Widget> actions;

  /// Renseigné par la vente, qui suit la planche 06 : caméra encadrée, cartes dessous, champ de
  /// recherche. Reçoit le texte du champ.
  final Future<void> Function(String recherche)? chercher;

  /// Les articles qui correspondent au texte en cours de frappe, et vident le champ au toucher.
  final List<Widget> Function(String texte, VoidCallback vider)? propositions;
  final String? sousTitre;
  final List<Widget> barre;

  /// Le bouton fixé en bas.
  final Widget? bas;

  /// Le clavier s'ouvre tout de suite, pour « Saisir un code manuellement ».
  final bool saisie;

  @override
  ConsumerState<EcranScan> createState() => _EcranScanState();
}

class _EcranScanState extends ConsumerState<EcranScan> {
  final _saisie = TextEditingController();
  final _champ = FocusNode();
  final _douchette = StringBuffer();
  Duration _derniereTouche = Duration.zero;
  bool _occupe = false;

  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_touche);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_touche);
    _champ.dispose();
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

  /// Les frappes hors du champ de saisie, jusqu'à la touche Entrée.
  bool _touche(KeyEvent touche) {
    if (touche is! KeyDownEvent ||
        _champ.hasFocus ||
        !(ModalRoute.of(context)?.isCurrent ?? false)) {
      return false;
    }
    // Une douchette tape d'un trait : une pause commence un autre code.
    if (touche.timeStamp - _derniereTouche > const Duration(seconds: 1)) {
      _douchette.clear();
    }
    _derniereTouche = touche.timeStamp;
    if (touche.logicalKey
        case LogicalKeyboardKey.enter ||
            LogicalKeyboardKey.numpadEnter ||
            LogicalKeyboardKey.tab) {
      final code = _douchette.toString();
      _douchette.clear();
      if (code.isEmpty) return false;
      _lire(code);
      return true;
    }
    final caractere = touche.character;
    if (caractere != null && caractere.trim().isNotEmpty) {
      _douchette.write(caractere);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    if (widget.chercher case final chercher?) {
      return _encadre(context, chercher);
    }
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
                focusNode: _champ,
                autofocus: widget.saisie,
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

  void _vider() => setState(_saisie.clear);

  Widget _encadre(
    BuildContext context,
    Future<void> Function(String) chercher,
  ) {
    final theme = Theme.of(context);
    final couleurs = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text(widget.titre), actions: widget.barre),
      bottomNavigationBar: switch (widget.bas) {
        final bas? => SafeArea(minimum: const EdgeInsets.all(16), child: bas),
        null => null,
      },
      body: SafeArea(
        child: Column(
          children: [
            const Bandeau(),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: [
                    if (widget.sousTitre case final sousTitre?)
                      Text(
                        sousTitre,
                        style: TextStyle(color: couleurs.onSurfaceVariant),
                      ),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 240,
                        child: CustomPaint(
                          foregroundPainter: const _Reperes(),
                          child: ColoredBox(
                            color: const Color(0xFF2B3940),
                            child: ref.watch(viseurProvider)(_lire),
                          ),
                        ),
                      ),
                    ),
                    Semantics(
                      liveRegion: true,
                      child: Container(
                        padding: widget.alerte
                            ? const EdgeInsets.all(12)
                            : EdgeInsets.zero,
                        decoration: BoxDecoration(
                          color: widget.alerte ? couleurs.errorContainer : null,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          widget.message,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: widget.alerte
                                ? couleurs.onErrorContainer
                                : couleurs.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                    ...widget.actions,
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _saisie,
                            focusNode: _champ,
                            autocorrect: false,
                            enableSuggestions: false,
                            textInputAction: TextInputAction.done,
                            inputFormatters: [
                              LengthLimitingTextInputFormatter(48),
                            ],
                            onChanged: (_) => setState(() {}),
                            onSubmitted: (_) => _taper(),
                            decoration: const InputDecoration(
                              hintText: 'Rechercher un article',
                              prefixIcon: Icon(Icons.search),
                            ),
                          ),
                        ),
                        IconButton.outlined(
                          onPressed: () {
                            final recherche = _saisie.text;
                            _saisie.clear();
                            chercher(recherche);
                          },
                          style: IconButton.styleFrom(
                            minimumSize: const Size(52, 52),
                            backgroundColor: couleurs.surface,
                            side: BorderSide(color: couleurs.outline),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          tooltip: 'Chercher dans le stock',
                          icon: const Icon(Icons.search),
                        ),
                      ],
                    ),
                    if (widget.propositions?.call(_saisie.text, _vider)
                        case final trouves? when trouves.isNotEmpty)
                      Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: Column(children: trouves),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Les quatre coins et le trait de visée.
class _Reperes extends CustomPainter {
  const _Reperes();

  @override
  void paint(Canvas canvas, Size size) {
    final trait = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..color = Colors.white;
    const marge = 30.0, coin = 30.0;
    for (final (x, sensX) in [(marge, 1.0), (size.width - marge, -1.0)]) {
      for (final (y, sensY) in [(marge, 1.0), (size.height - marge, -1.0)]) {
        canvas.drawPath(
          Path()
            ..moveTo(x, y + coin * sensY)
            ..lineTo(x, y)
            ..lineTo(x + coin * sensX, y),
          trait,
        );
      }
    }
    canvas.drawLine(
      Offset(marge, size.height / 2),
      Offset(size.width - marge, size.height / 2),
      Paint()
        ..strokeWidth = 2
        ..color = const Color(0xFF3FE0A0),
    );
  }

  @override
  bool shouldRepaint(_Reperes ancien) => false;
}
