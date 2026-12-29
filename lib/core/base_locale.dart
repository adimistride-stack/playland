import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import 'operation.dart';

/// Ce que le téléphone garde pour travailler sans Internet, séparé par compte.
class BaseLocale {
  const BaseLocale(this._base);

  final Database _base;

  static Future<BaseLocale> ouvrir(
    DatabaseFactory moteur,
    String chemin,
  ) async => BaseLocale(
    await moteur.openDatabase(
      chemin,
      options: OpenDatabaseOptions(
        version: 2,
        onCreate: (base, _) async {
          await base.execute('''
                create table operation (
                  rang integer primary key autoincrement,
                  id text not null unique,
                  compte text not null,
                  nature text not null,
                  contenu text not null,
                  faite_le text not null,
                  refus text
                )''');
          await base.execute('''
                create table instantane (
                  compte text not null,
                  nom text not null,
                  contenu text not null,
                  primary key (compte, nom)
                )''');
          await _creerFichier(base);
        },
        onUpgrade: (base, _, _) => _creerFichier(base),
      ),
    ),
  );

  static Future<void> _creerFichier(Database base) => base.execute(
    'create table fichier (nom text primary key, contenu blob not null)',
  );

  /// La photo porte l'identifiant de son opération, et disparaît avec elle.
  Future<void> ajouter(
    String compte,
    Operation operation, {
    Uint8List? photo,
  }) => _base.transaction((lot) async {
    await lot.insert('operation', {
      'compte': compte,
      ...operation.enLigne(),
      'contenu': jsonEncode(operation.contenu),
    });
    if (photo != null) await _garderFichier(lot, operation.id, photo);
  });

  Future<Uint8List?> lireFichier(String nom) async {
    final lignes = await _base.query(
      'fichier',
      where: 'nom = ?',
      whereArgs: [nom],
    );
    return lignes.firstOrNull?['contenu'] as Uint8List?;
  }

  Future<void> garderFichier(String nom, Uint8List contenu) =>
      _garderFichier(_base, nom, contenu);

  static Future<void> _garderFichier(
    DatabaseExecutor base,
    String nom,
    Uint8List contenu,
  ) => base.insert('fichier', {
    'nom': nom,
    'contenu': contenu,
  }, conflictAlgorithm: ConflictAlgorithm.replace);

  /// Dans l'ordre où elles ont été faites, refusées comprises.
  Future<List<Operation>> lireOperations(String compte) async {
    final lignes = await _base.query(
      'operation',
      where: 'compte = ?',
      whereArgs: [compte],
      orderBy: 'rang',
    );
    return [
      for (final ligne in lignes)
        Operation.depuisLigne({
          ...ligne,
          'contenu': jsonDecode(ligne['contenu']! as String),
        }),
    ];
  }

  /// Le seul effacement d'une opération : l'administrateur en garde la trace sur le serveur.
  Future<void> oublierRefus(String id) => _base.delete(
    'operation',
    where: 'id = ? and refus is not null',
    whereArgs: [id],
  );

  Future<Object?> lire(String compte, String nom) async {
    final lignes = await _base.query(
      'instantane',
      where: 'compte = ? and nom = ?',
      whereArgs: [compte, nom],
    );
    return lignes.isEmpty
        ? null
        : jsonDecode(lignes.single['contenu']! as String);
  }

  Future<void> garder(String compte, String nom, Object? contenu) =>
      _garder(_base, compte, nom, contenu);

  /// La réponse du serveur, en entier ou pas du tout : une opération ne quitte la file qu'avec
  /// l'état qui la contient.
  Future<void> recevoir(
    String compte,
    Map<String, String?> refusParOperation,
    Map<String, Object?> instantanes,
  ) => _base.transaction((lot) async {
    for (final MapEntry(key: id, value: refus) in refusParOperation.entries) {
      await lot.delete('fichier', where: 'nom = ?', whereArgs: [id]);
      if (refus == null) {
        await lot.delete('operation', where: 'id = ?', whereArgs: [id]);
      } else {
        await lot.update(
          'operation',
          {'refus': refus},
          where: 'id = ?',
          whereArgs: [id],
        );
      }
    }
    for (final MapEntry(key: nom, value: contenu) in instantanes.entries) {
      await _garder(lot, compte, nom, contenu);
    }
  });

  Future<void> fermer() => _base.close();

  static Future<void> _garder(
    DatabaseExecutor base,
    String compte,
    String nom,
    Object? contenu,
  ) => base.insert('instantane', {
    'compte': compte,
    'nom': nom,
    'contenu': jsonEncode(contenu),
  }, conflictAlgorithm: ConflictAlgorithm.replace);
}

final baseLocaleProvider = FutureProvider((ref) async {
  final base = await BaseLocale.ouvrir(databaseFactory, 'playland.db');
  ref.onDispose(base.fermer);
  return base;
});
