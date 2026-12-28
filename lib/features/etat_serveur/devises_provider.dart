import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'devise.dart';

final devisesProvider = FutureProvider.autoDispose<List<Devise>>((ref) async {
  final lignes = await Supabase.instance.client
      .from('devise')
      .select('code, libelle, decimales')
      .order('code', ascending: true)
      .timeout(const Duration(seconds: 10));
  return lignes.map(Devise.depuisLigne).toList();
}, retry: (_, _) => null);
