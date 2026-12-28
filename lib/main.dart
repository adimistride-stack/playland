import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'core/application.dart';
import 'core/configuration.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Configuration.verifier();
  await Supabase.initialize(
    url: Configuration.urlServeur,
    publishableKey: Configuration.clePublique,
  );
  runApp(const ProviderScope(child: Application()));
}
