# Playland

Suivi du stock et des ventes entre l'Europe et l'Afrique.

| Partie | Utilisateur | Entrée |
|---|---|---|
| Espace administrateur, site Next.js | le propriétaire | `admin/` |
| Application Android, Flutter | les vendeurs | `lib/` |
| Serveur | commun aux deux | `serveur/`, `supabase/` |

Le plan est dans `docs/plan.md`, l'avancement dans `PROJECT_STATE.md`.

## Prérequis

- Node.js 24 ou plus récent
- Flutter 3.50.4, SDK Android avec `adb`, JDK 17
- Docker avec Compose (sous Windows, dans WSL)

## Lancer

1. Serveur local, dans un terminal Linux ou WSL ouvert à la racine du projet :

   ```sh
   sh serveur/preparer-env.sh
   (cd serveur && docker compose up -d --wait)
   sh serveur/migrer.sh
   sh serveur/comptes-essai.sh
   ```

   La dernière commande crée un administrateur et un vendeur d'essai, dont les identifiants sont
   écrits dans `serveur/.env.essai`, hors de git. Pour un vrai compte : `serveur/creer-compte.sh`.

2. Copier `admin/.env.example` vers `admin/.env.local` et `config/exemple.json` vers
   `config/local.json`, puis y mettre les valeurs lues dans `serveur/.env` : `ANON_KEY` dans les deux,
   `SERVICE_ROLE_KEY` dans `admin/.env.local` seulement. Ces fichiers restent hors de git.

3. Espace administrateur, sur http://localhost:3100 :

   ```sh
   cd admin
   npm install
   npm run dev
   ```

4. Application vendeur, sur un téléphone branché en USB :

   ```sh
   adb reverse tcp:8421 tcp:8421
   flutter run --dart-define-from-file=config/local.json
   ```

## Vérifier

```sh
flutter analyze
flutter test
(cd admin && npm run lint && npm run typecheck && npm test && npm run build)
sh serveur/tester.sh
```
