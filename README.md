# Playland

Suivi du stock et des ventes entre l'Europe et l'Afrique.

| Partie | Utilisateur | Entrée |
|---|---|---|
| Espace administrateur, site web | le propriétaire | `lib/main_admin.dart` |
| Application Android | les vendeurs | `lib/main_vendeur.dart` |
| Serveur | commun aux deux | `serveur/`, `supabase/` |

Le plan est dans `docs/plan.md`, l'avancement dans `PROJECT_STATE.md`.

## Prérequis

- Flutter 3.50.4
- Docker avec Compose (sous Windows, dans WSL)

## Lancer

1. Serveur local, dans un terminal Linux ou WSL ouvert à la racine du projet :

   ```sh
   sh serveur/preparer-env.sh
   (cd serveur && docker compose up -d --wait)
   sh serveur/migrer.sh
   ```

2. Copier `config/exemple.json` vers `config/local.json` et y mettre la valeur de `ANON_KEY` lue
   dans `serveur/.env`. Ces deux fichiers restent hors de git.

3. Espace administrateur :

   ```sh
   flutter run -d chrome -t lib/main_admin.dart --dart-define-from-file=config/local.json
   ```

4. Application vendeur, sur un téléphone branché en USB :

   ```sh
   adb reverse tcp:8421 tcp:8421
   flutter run -t lib/main_vendeur.dart --dart-define-from-file=config/local.json
   ```

## Vérifier

```sh
flutter analyze
flutter test
sh serveur/tester.sh
```
