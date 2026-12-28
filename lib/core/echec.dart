import 'package:material_ui/material_ui.dart';

const messagePanne =
    'Le serveur ne répond pas. Vérifiez la connexion Internet, puis réessayez.';

class Echec extends StatelessWidget {
  const Echec({required this.reessayer, super.key});

  final VoidCallback reessayer;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      const Text(messagePanne),
      const SizedBox(height: 16),
      FilledButton(onPressed: reessayer, child: const Text('Réessayer')),
    ],
  );
}
