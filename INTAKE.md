# Cahier des charges (INTAKE) - Application Mobile

> Rempli par Claude depuis "Cahier des charges - Gestion de stock - Kelenix Tech - v1.2.docx", qui
> fait foi. La mention (hypothèse) marque ce que ce document ne dit pas.

## 1. Vision & objectif
- **Nom de l'app** : Playland
- **En une phrase, l'app sert à** : suivre depuis l'Europe le stock, les ventes et les bénéfices de vendeurs en Afrique, par scan.
- **Problème résolu** : le client perd toute visibilité une fois les produits remis au vendeur.
- **Indicateur de succès** : chaque vente visible en temps réel, stock exact, bénéfice calculé, prix d'achat jamais accessible au vendeur.

## 2. Plateformes & appareils
- **Cibles** : application Android pour les vendeurs ; espace web pour l'administrateur (ordinateur, Android, iPhone). Pas d'application iPhone.
- **Versions OS minimales** : Android 8+ (hypothèse)
- **Tablettes / responsive** : espace web adapté à l'ordinateur et au téléphone
- **Mode hors-ligne (offline) requis ?** : oui, côté vendeur (F48, F49, F55)

## 3. Utilisateurs
- **Cible principale** : un administrateur en Europe, un ou plusieurs vendeurs en Afrique
- **Rôles / types de comptes** : administrateur, vendeur (rattaché à un point de vente, créé par l'administrateur)

## 4. Fonctionnalités
- **Version 1** : F01 à F50 et F54 à F56, soit 53 fonctionnalités. F51 à F53 n'existent pas dans le document. Priorités Essentiel et Important conservées, toutes deux dues en version 1.
- **Souhaitables (plus tard)** : application iPhone pour les vendeurs
- **Hors périmètre** : achats et import depuis la Chine, caisse fiscale et imprimante, comptabilité, vente en ligne, caméra de surveillance

## 5. Capacités natives
- **Notifications push ?** : oui, par le navigateur, pour l'administrateur
- **Caméra / photos / galerie ?** : oui, scan et photos (produit inconnu, défaut, reçu)
- **Géolocalisation / cartes ?** : non
- **Biométrie (Face/Touch ID) ?** : non
- **Paiements in-app / abonnements ?** : non, le mode de paiement est seulement noté
- **Autre** : douchette Bluetooth

## 6. Contenu & données
- **Principales entités** : voir la partie 4 du cahier des charges
- **Données sensibles / personnelles** : prix d'achat, frais et bénéfices (administrateur seulement) ; nom, téléphone et e-mail des vendeurs
- **API / services tiers** : aucun service payant

## 7. Design & marque
- **Charte existante ?** : logo Playland Electronique&Multimedia fourni (violet et magenta)
- **Style** : Material adapté à la charte (hypothèse)
- **Langues** : français (hypothèse)

## 8. Contraintes techniques
- **Stack imposée ?** : oui pour le web, Next.js (choix du 2026-12-28) ; Flutter + Riverpod pour Android ; Supabase
- **Backend imposé ?** : base et application sur un VPS Hostinger KVM 1 (1 processeur, 4 Go, 50 Go)
- **Intégrations obligatoires** : aucune

## 9. Publication & contraintes métier
- **Comptes développeur déjà créés ?** : Google Play de Kelenix Tech, type à préciser ; pas d'App Store
- **Budget** : réalisation 800 € ; fonctionnement 242 à 290 € au démarrage, serveur inclus pour 2 ans
- **Échéance / délai** : non précisée
- **Réglementations applicables** : RGPD (comptes vendeurs), règles Google Play

## 10. Préférences de décision
- Sur les choix sans impact fort, Claude décide seul : OUI (défaut)
- **Profil du projet** : STANDARD (choisi par Claude)
- **Documentation publiable** : NON (défaut)
- **Rythme** : 3 incréments au maximum par conversation, puis on repart d'une conversation neuve.
- **Commits** : MOI. Claude prépare des fichiers vérifiés sur `main` et donne les commandes.
- **Mise en production** : MOI, quand je le décide
- **Push** : MOI, toujours. Claude ne pousse jamais, sur aucune branche.
- **Pull requests** : aucune, tout arrive directement sur `main`

## 11. Existant
- **Dépôt** : https://github.com/adimistride-stack/playland.git (aucun code existant au départ)
- **Maquettes / documents fournis** : cahier des charges v1.2 avec 6 schémas, signé par le prestataire, pas encore par le client
