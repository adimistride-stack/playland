# Playland

Suivi du stock et des ventes entre l'Europe et l'Afrique.

| Partie | Utilisateur | Entrée |
|---|---|---|
| Espace administrateur, site Next.js | le propriétaire | `admin/` |
| Application Android, Flutter | les vendeurs | `lib/` |
| Serveur | commun aux deux | `serveur/`, `supabase/` |

Le plan est dans `docs/plan.md`, l'avancement dans `PROJECT_STATE.md`.

## Démarrer après avoir éteint le PC

Tout est déjà installé sur ce PC. Les commandes se lancent dans PowerShell, depuis le dossier du
projet :

```powershell
cd "$env:USERPROFILE\Documents\PROJETS PERSO\stock"
```

### Tout en une fois

1. Allumer le PC et le connecter à un Wi-Fi (ou au partage de connexion du téléphone).
2. Lancer le serveur et l'espace administrateur :

   ```powershell
   powershell -ExecutionPolicy Bypass -File .\serveur\demarrer.ps1
   ```

3. Attendre « Serveur pret », puis **laisser cette fenêtre ouverte** : la fermer arrête le site.
4. Ouvrir l'espace administrateur : http://localhost:3100
5. Connecter le téléphone au **même Wi-Fi** que le PC et ouvrir l'application. Rien à régler.

Les identifiants des comptes sont sur le PC, dans `serveur/.env.demo` (données de démonstration)
ou `serveur/.env.essai`, deux fichiers hors de git.

Pour tout arrêter : fermer la fenêtre, puis éteindre le PC.

### L'espace administrateur seul

Si le serveur tourne déjà et que seule la fenêtre du site a été fermée :

```powershell
cd admin
npm run dev
```

### Installer ou mettre à jour l'application sur le téléphone

L'application reste installée sur le téléphone : ceci n'est utile qu'après une modification.

1. Construire le fichier d'installation :

   ```powershell
   & "$env:USERPROFILE\dev\flutter-3.50.4\bin\flutter.bat" build apk --release --dart-define-from-file=config/local.json
   ```

2. Copier `build\app\outputs\flutter-apk\app-release.apk` sur le téléphone (câble, Drive, WhatsApp),
   l'ouvrir et accepter l'installation.

Dans `config/local.json`, `URL_SERVEUR` doit être une adresse de réseau local, par exemple
`http://192.168.1.4:8421` : l'application retrouve ensuite le PC seule, même si son adresse change.
Avec `localhost`, elle ne le cherche pas.

### Si quelque chose ne marche pas

- **L'application ne trouve pas le serveur** : vérifier que le téléphone et le PC sont sur le même
  réseau, puis fermer et rouvrir l'application.
- **Sur un Wi-Fi d'hôtel ou de café** : ces réseaux empêchent souvent les appareils de se voir.
  Utiliser le partage de connexion du téléphone.
- **Le serveur répond-il ?** http://localhost:8421/auth/v1/health doit afficher une réponse sur le
  PC. Sinon, relancer `demarrer.ps1`.
- **Sur un autre PC** : lancer une fois `serveur\ouvrir-reseau.ps1` en administrateur et autoriser
  le port TCP 8421 dans le pare-feu.

## Prérequis

- Node.js 24 ou plus récent
- Flutter 3.50.4, SDK Android avec `adb`, JDK 17
- Docker avec Compose (sous Windows, dans WSL)

## Première installation

1. Serveur local, dans un terminal Linux ou WSL ouvert à la racine du projet :

   ```sh
   sh serveur/preparer-env.sh
   (cd serveur && docker compose up -d --wait)
   sh serveur/migrer.sh
   sh serveur/comptes-essai.sh
   ```

   La dernière commande crée un administrateur et un vendeur d'essai, dont les identifiants sont
   écrits dans `serveur/.env.essai`, hors de git. Pour un vrai compte : `serveur/creer-compte.sh`. Des données de
   démonstration complètes se chargent avec `sh serveur/donnees-demo.sh` (comptes dans
   `serveur/.env.demo`, hors de git).

2. Copier `admin/.env.example` vers `admin/.env.local` et `config/exemple.json` vers
   `config/local.json`, puis y mettre les valeurs lues dans `serveur/.env` : `ANON_KEY` dans les deux,
   `SERVICE_ROLE_KEY` dans `admin/.env.local` seulement. Ces fichiers restent hors de git.

3. Espace administrateur, sur http://localhost:3100 :

   ```sh
   cd admin
   npm install
   npm run dev
   ```

4. Application vendeur : voir « Installer ou mettre à jour l'application sur le téléphone ».
   Avec un câble et `adb`, `URL_SERVEUR` peut aussi valoir `http://localhost:8421` :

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
