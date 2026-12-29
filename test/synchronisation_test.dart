import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:playland/core/base_locale.dart';
import 'package:playland/core/operation.dart';
import 'package:playland/features/connexion/depot_comptes.dart';
import 'package:playland/features/synchronisation/depot_synchronisation.dart';
import 'package:playland/features/synchronisation/historique.dart';
import 'package:playland/features/synchronisation/synchronisation.dart';

import 'faux.dart';

void main() {
  late BaseLocale base;
  late FauxServeur serveur;
  setUp(() async {
    base = await ouvrirBase();
    serveur = FauxServeur([envoiServeur()]);
  });
  tearDown(() => base.fermer());

  Future<ProviderContainer> ouvrir({String compte = 'awa'}) async {
    final boite = ProviderContainer(
      overrides: [
        baseLocaleProvider.overrideWith((ref) => base),
        sessionProvider.overrideWith((ref) => Stream.value(compte)),
        depotSynchronisationProvider.overrideWithValue(serveur),
      ],
    );
    addTearDown(boite.dispose);
    boite.listen(synchronisationProvider, (_, _) {});
    await boite.read(synchronisationProvider.future);
    return boite;
  }

  EtatLocal lire(ProviderContainer boite) =>
      boite.read(synchronisationProvider).requireValue;
  Synchronisation file(ProviderContainer boite) =>
      boite.read(synchronisationProvider.notifier);
  Map<String, dynamic> telephone(String code) => {
    'envoi': 'envoi',
    'code': code,
  };

  test(
    'une coupure garde les gestes, le retour du réseau les envoie',
    () async {
      final boite = await ouvrir();
      await file(boite).synchroniser();
      serveur.coupure = true;
      await file(boite).ajouter(Nature.telephoneRecu, telephone('PL00000001'));
      await file(boite).synchroniser();
      expect(lire(boite).enAttente, 1);
      expect(lire(boite).horsLigne, isTrue);
      expect(
        lire(boite).envois.single.recu,
        2,
        reason: 'visible tout de suite',
      );

      serveur.coupure = false;
      await file(boite).synchroniser();
      expect(lire(boite).enAttente, 0);
      expect(lire(boite).horsLigne, isFalse);
      expect(serveur.recues, hasLength(1));
    },
  );

  test('une réponse perdue ne fait pas compter deux fois', () async {
    final boite = await ouvrir();
    await file(boite).synchroniser();
    serveur.reponsePerdue = true;
    await file(boite).ajouter(Nature.telephoneRecu, telephone('PL00000001'));
    await file(boite).synchroniser();
    expect(lire(boite).enAttente, 1);
    serveur.reponsePerdue = false;
    await file(boite).synchroniser();
    expect(lire(boite).enAttente, 0);
    expect(serveur.recues, hasLength(1));
  });

  test('les gestes survivent à la fermeture de l\'application', () async {
    final dossier = await Directory.systemTemp.createTemp('playland');
    addTearDown(() => dossier.delete(recursive: true));
    final chemin = '${dossier.path}/essai.db';
    final avant = await ouvrirBase(chemin);
    await avant.ajouter(
      'awa',
      Operation.nouvelle(Nature.telephoneRecu, telephone('PL00000001')),
    );
    await avant.fermer();
    final apres = await ouvrirBase(chemin);
    expect(await apres.lireOperations('awa'), hasLength(1));
    await apres.fermer();
  });

  test('un vendeur n\'envoie pas les gestes d\'un autre', () async {
    await base.ajouter(
      'binta',
      Operation.nouvelle(Nature.telephoneRecu, telephone('PL00000001')),
    );
    final boite = await ouvrir();
    await file(boite).synchroniser();
    expect(serveur.recues, isEmpty);
    expect(await base.lireOperations('binta'), hasLength(1));
  });

  test('un refus reste affiché jusqu\'à ce qu\'on le retire', () async {
    final boite = await ouvrir();
    await file(boite).synchroniser();
    serveur.refus['PL00000001'] = 'Déjà réceptionné.';
    await file(boite).ajouter(Nature.telephoneRecu, telephone('PL00000001'));
    await file(boite).synchroniser();
    expect(lire(boite).enAttente, 0);
    expect(lire(boite).envois.single.recu, 1);
    final refusee = lire(boite).refusees.single;
    expect(refusee.refus, 'Déjà réceptionné.');
    await file(boite).oublierRefus(refusee.id);
    expect(lire(boite).refusees, isEmpty);
  });

  test('une opération en attente ne s\'efface pas', () async {
    final operation = Operation.nouvelle(
      Nature.telephoneRecu,
      telephone('PL00000001'),
    );
    await base.ajouter('awa', operation);
    await base.oublierRefus(operation.id);
    expect(await base.lireOperations('awa'), hasLength(1));
  });

  test('une longue file part en entier, dans l\'ordre', () async {
    for (var rang = 0; rang < 120; rang++) {
      await base.ajouter(
        'awa',
        Operation.nouvelle(Nature.telephoneRecu, telephone('$rang')),
      );
    }
    final boite = await ouvrir();
    await file(boite).synchroniser();
    expect(
      [
        for (final operation in serveur.recues.values)
          operation.contenu['code'],
      ],
      [for (var rang = 0; rang < 120; rang++) '$rang'],
    );
    expect(serveur.appels, 3);
  });

  test(
    'la synchronisation montre ce qui attend puis ce qui est parti',
    () async {
      final boite = await ouvrir();
      await file(boite).synchroniser();
      serveur.coupure = true;
      await file(boite).ajouter(Nature.telephoneRecu, telephone('PL00000001'));
      await file(boite).ajouter(Nature.accessoiresRecus, {
        'envoi': 'envoi',
        'modele': 'acc',
        'quantite': 22,
      });
      await file(boite).synchroniser();
      final attente = resumer(lire(boite).operations, lire(boite)).single;
      expect(attente.titre, 'Réception ENV-1');
      expect(attente.detail, '23 articles');

      serveur.coupure = false;
      await file(boite).synchroniser();
      expect(lire(boite).synchroniseLe, isNotNull);
      expect(
        resumer(lire(boite).envoyees, lire(boite)).single.detail,
        '23 articles',
      );
    },
  );

  test('la photo d\'un retour part avant lui', () async {
    final boite = await ouvrir();
    await file(boite).synchroniser();
    final id = await file(boite).ajouter(Nature.retour, {
      'code': 'PL0000000V',
      'motif': 'Autre',
      'montant': 0,
      'rembourse': false,
      'photo': true,
    }, photo: Uint8List.fromList([1]));
    await file(boite).synchroniser();
    expect(serveur.photos, contains(id));
  });
}
