import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/synchronisation.dart';
import 'envoi.dart';

/// Demande le total reçu et n'envoie que la différence : deux vendeurs qui comptent des cartons
/// différents s'additionnent. Rend le nouveau total, ou null si rien n'a changé.
Future<int?> saisirQuantite(
  BuildContext context,
  WidgetRef ref,
  String envoi,
  Ligne ligne,
) async {
  final total = await showDialog<int>(
    context: context,
    builder: (_) => _Quantite(ligne: ligne),
  );
  if (total == null || total == ligne.recue) return null;
  await ref.read(synchronisationProvider.notifier).ajouter(
    Nature.accessoiresRecus,
    {'envoi': envoi, 'modele': ligne.modele, 'quantite': total - ligne.recue},
  );
  return total;
}

class _Quantite extends StatefulWidget {
  const _Quantite({required this.ligne});

  final Ligne ligne;

  @override
  State<_Quantite> createState() => _QuantiteState();
}

class _QuantiteState extends State<_Quantite> {
  late final _total = TextEditingController(
    text: widget.ligne.recue == 0 ? '' : '${widget.ligne.recue}',
  );

  @override
  void initState() {
    super.initState();
    _total.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _total.text.length,
    );
  }

  @override
  void dispose() {
    _total.dispose();
    super.dispose();
  }

  void _valider() {
    if (int.tryParse(_total.text) case final total?) {
      Navigator.pop(context, total);
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.ligne.nom),
    content: TextField(
      controller: _total,
      autofocus: true,
      keyboardType: TextInputType.number,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(5),
      ],
      onSubmitted: (_) => _valider(),
      decoration: InputDecoration(
        labelText: 'Quantité reçue en tout',
        helperText: '${widget.ligne.attendue} attendus',
        border: const OutlineInputBorder(),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Annuler'),
      ),
      FilledButton(onPressed: _valider, child: const Text('Enregistrer')),
    ],
  );
}
