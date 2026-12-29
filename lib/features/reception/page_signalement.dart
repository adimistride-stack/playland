import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/operation.dart';
import '../synchronisation/synchronisation.dart';

/// Rend la photo réduite, ou null si le vendeur renonce. Remplacé dans les tests.
final appareilPhotoProvider = Provider<Future<Uint8List?> Function()>(
  (ref) => () async {
    final photo = await ImagePicker().pickImage(
      source: ImageSource.camera,
      maxWidth: 1024,
      maxHeight: 1024,
      imageQuality: 80,
    );
    return photo?.readAsBytes();
  },
);

/// F18 : un produit que l'envoi ne connaît pas, avec sa photo.
class PageSignalement extends ConsumerStatefulWidget {
  const PageSignalement({required this.envoi, required this.code, super.key});

  final String envoi;
  final String code;

  @override
  ConsumerState<PageSignalement> createState() => _PageSignalementState();
}

class _PageSignalementState extends ConsumerState<PageSignalement> {
  final _commentaire = TextEditingController();
  Uint8List? _photo;
  String? _erreur;

  @override
  void dispose() {
    _commentaire.dispose();
    super.dispose();
  }

  Future<void> _photographier() async {
    try {
      final photo = await ref.read(appareilPhotoProvider)();
      if (photo == null || !mounted) return;
      setState(() {
        _photo = photo;
        _erreur = null;
      });
    } on PlatformException {
      if (!mounted) return;
      setState(
        () => _erreur = 'L\'appareil photo ne s\'ouvre pas. Autorisez la caméra dans les réglages du téléphone.',
      );
    }
  }

  Future<void> _envoyer() async {
    if (_photo == null) {
      setState(() => _erreur = 'Prenez d\'abord une photo du produit.');
      return;
    }
    final navigation = Navigator.of(context);
    try {
      await ref.read(synchronisationProvider.notifier).ajouter(
        Nature.produitInconnu,
        {
          'envoi': widget.envoi,
          'code': widget.code,
          'commentaire': _commentaire.text.trim(),
        },
        photo: _photo,
      );
      navigation.pop(true);
    } on Exception {
      if (!mounted) return;
      setState(
        () => _erreur = 'Ce geste n\'a pas pu être enregistré sur le téléphone. Vérifiez la place libre.',
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Produit inconnu')),
      bottomNavigationBar: SafeArea(
        minimum: const EdgeInsets.all(16),
        child: FilledButton(
          onPressed: _envoyer,
          child: const Text('Envoyer à l\'administrateur'),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(widget.code, style: theme.textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text(
              'Photographiez le produit et sa boîte. Votre administrateur l\'ajoutera à l\'envoi.',
            ),
            const SizedBox(height: 16),
            if (_photo case final photo?) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.memory(photo, semanticLabel: 'Photo du produit'),
              ),
              const SizedBox(height: 8),
            ],
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size(48, 48),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              onPressed: _photographier,
              icon: const Icon(Icons.photo_camera_outlined),
              label: Text(
                _photo == null ? 'Prendre une photo' : 'Reprendre la photo',
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _commentaire,
              minLines: 1,
              maxLines: 5,
              maxLength: 500,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Commentaire (facultatif)',
                hintText: 'Marque, modèle, nombre de pièces',
                border: OutlineInputBorder(),
              ),
            ),
            if (_erreur case final erreur?) ...[
              const SizedBox(height: 8),
              Semantics(
                liveRegion: true,
                child: Text(
                  erreur,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
