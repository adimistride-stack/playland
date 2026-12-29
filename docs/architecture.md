# Architecture

```mermaid
flowchart LR
  W["Espace administrateur<br/>site Next.js"] --> C["Caddy<br/>HTTPS, entrée unique"]
  A["Application vendeur<br/>Flutter Android"] --> C
  C --> G["Comptes<br/>GoTrue"]
  C --> R["Données<br/>PostgREST"]
  C --> T["Temps réel<br/>Realtime"]
  C --> F["Photos<br/>Storage"]
  G --> P[("Postgres")]
  R --> P
  T --> P
  F --> P
```

- Deux applications séparées : `admin/` (Next.js, TypeScript) et la racine (Flutter, Android). Les
  règles métier et les droits vivent dans Postgres, jamais dans une seule des deux.
- `admin/src/app/` : pages. `admin/src/lib/` : accès au serveur, testé sans navigateur.
- `lib/core/` : démarrage, configuration, thème. `lib/features/<sujet>/` : écran, état Riverpod et
  accès aux données d'un même sujet.
- L'adresse du serveur et la clé publique viennent de `admin/.env.local` pour le site et de
  `--dart-define-from-file` pour Android. La
  clé publique n'ouvre aucun droit : ce sont les règles RLS qui protègent.
- Une seule description du serveur (`serveur/compose.yml`) pour le poste, la CI et la production.
- Rien n'est accordé par défaut dans la base : chaque migration ouvre les droits de ce qu'elle crée,
  et un test refuse toute table sans RLS.

## Connexion

1. Le compte est vérifié par le service `auth`, puis son rôle est lu dans `profil`.
2. Site : le navigateur ne parle qu'à Next.js. `proxy.ts` renouvelle la session, puis chaque page et
   chaque action appelle `exigerAdministrateur()`.
3. Android : `Aiguillage` ouvre l'espace vendeur, la connexion ou un message de refus.
4. Base : `prive.role_courant()` rend null pour un compte désactivé ou sans profil ; les règles RLS
   s'appuient dessus. Il rend null aussi tant que le mot de passe est provisoire.

## Comptes vendeurs

1. Le site crée le compte auprès du service `auth` avec `SERVICE_ROLE_KEY` (`lib/administration.ts`),
   puis `creer_vendeur` écrit le profil. Si cette seconde étape échoue, le compte est retiré.
2. À la première connexion, l'application n'ouvre que le changement de mot de passe. C'est la base
   qui lève l'obligation, quand elle voit le mot de passe changer.
3. Désactiver coupe les lectures tout de suite, même avec un jeton encore valide. L'application
   relit le compte à chaque retour au premier plan et ferme alors l'espace.

## Photos des modèles

1. Le navigateur réduit la photo à 1024 pixels, en JPEG, avant l'envoi.
2. Le site la dépose sous un nom nouveau, puis enregistre le modèle. En cas de refus elle est
   retirée ; quand elle en remplace une autre, l'ancienne est effacée.
3. `/photos/<nom>` la rend avec les droits du compte connecté.

## Étiquettes et scan au départ

1. La base crée les codes ; `/etiquettes/pdf` les dessine aux mesures du papier choisi
   (`lib/formats-etiquettes.ts`). Un papier de plus est une ligne dans ce fichier.
2. Un scan vient d'une douchette, du clavier ou de la caméra. Les trois appellent `scanner_depart`,
   qui accepte ou refuse avec la raison.
3. La caméra ne s'ouvre qu'en HTTPS ou sur `localhost`. Son lecteur est servi par le site.

## Travail sans Internet et réception

1. `Synchronisation` écrit chaque geste dans la base du téléphone (`core/base_locale.dart`), puis
   appelle `synchroniser`. Elle réessaie à l'ouverture, au retour au premier plan et toutes les 15 s.
2. L'écran montre le dernier état du serveur, plus les gestes en attente (`Envoi.avec`).
3. Un geste ne quitte la file qu'avec la réponse du serveur, dans une même transaction. Il est rangé
   par compte : un autre vendeur ne l'envoie pas.
4. Plus de 10 minutes de décalage d'horloge : l'opération est acceptée, et signalée des deux côtés.
5. Une nouvelle sorte d'opération s'ajoute dans `Nature`, `Envoi.avec`, `Stock.avec` et
   `prive.appliquer_operation`.

## Signalement et vente

1. La photo d'un produit signalé est gardée dans la base du téléphone avec son opération. Elle part
   avant elle, sous le même identifiant, et s'efface avec la réponse du serveur.
2. La vente se contrôle sur le dernier stock connu (`interpreterVente`). Un code refusé en ligne est
   revérifié une fois auprès du serveur, qui tranche toujours à l'enregistrement.
3. `prive.figer_benefices` calcule les coûts manquants à chaque vente et à chaque taux saisi, sans
   toucher aux bénéfices déjà figés.

## Panier, annulation, prix négocié, double vente

1. Le panier vit en mémoire sur le téléphone ; la validation en fait une seule opération `vente`.
2. L'annulation est une opération `annulation`, appliquée après la vente qu'elle vise, même envoyées ensemble. Le serveur juge le délai.
3. Une vente refusée reste dans `operation`. La page « Ventes » la lit par `ventes_refusees` et la règle par `traiter_vente_refusee`.
4. Une vente annulée garde sa ligne de `cout_vente` : les calculs à venir écartent `vente.annulee_le`.

## Stock

1. La base compte ce que chaque boutique a reçu (`prive.stock_point`) ; une ligne à zéro reste, pour alerter.
2. Site : `consulter_stock` et `chercher_telephone`, relus toutes les 30 s sur la page « Stock ».
3. Android : le stock reçu par `synchroniser`, plus les gestes en attente (`Stock.avec`), sert à la consultation et à l'alerte.

### À régler avec le vrai serveur (Inc-27)

Les connexions du site partent de Next.js : le service `auth` voit une seule adresse IP pour tous les
visiteurs. Trente essais d'un inconnu bloqueraient donc aussi l'administrateur. À faire :

- transmettre le `X-Forwarded-For` reçu par Next.js dans `lib/serveur.ts` et `proxy.ts` ;
- déclarer l'adresse fixe de Next.js, et elle seule, dans `trusted_proxies` de Caddy ;
- ne pas publier le port de Next.js, et exposer Caddy directement.
