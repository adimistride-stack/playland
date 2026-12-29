import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/application.dart';
import 'core/configuration.dart';
import 'core/echec.dart';
import 'core/reseau_local.dart';
import 'core/session_securisee.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  ErrorWidget.builder = (_) => const EcranCasse();
  Configuration.verifier();
  await Supabase.initialize(
    url: Configuration.urlServeur,
    publishableKey: Configuration.clePublique,
    httpClient: ClientLocal.pour(Configuration.urlServeur),
    authOptions: const FlutterAuthClientOptions(
      localStorage: SessionSecurisee(),
      detectSessionInUri: false,
    ),
  );
  runApp(const ProviderScope(child: Application()));
}
