import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'application.dart';
import 'configuration.dart';
import 'espace.dart';

Future<void> demarrer(Espace espace) async {
  WidgetsFlutterBinding.ensureInitialized();
  Configuration.verifier();
  await Supabase.initialize(
    url: Configuration.urlServeur,
    publishableKey: Configuration.clePublique,
  );
  runApp(ProviderScope(child: Application(espace: espace)));
}
