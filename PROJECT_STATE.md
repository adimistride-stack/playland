# État du projet - Playland

> Tableau de bord tenu à jour à chaque événement (lot démarré, confié, terminé, blocage,
> décision), pas seulement en fin de phase. Il montre où en est le projet et permet de reprendre
> le travail dans une nouvelle session. Toujours lire ce fichier avant d'agir.
> Règles de tenue et code couleur : `.claude/skills/common/14-live-tracking.md`.

## En un coup d'oeil

```mermaid
flowchart TB
  t1["Phase<br/>4 Implémentation<br/>mise au point maquette"]
  t2["Incréments faits<br/>22 sur 29"]
  t3["Santé<br/>bonne"]
  t4["Blocages<br/>aucun"]
  t5["À toi<br/>essai puis commit"]
  t3 ~~~ leg
  subgraph leg ["Code couleur"]
    direction LR
    l1["fait"] ~~~ l2["en cours"] ~~~ l3["à toi"] ~~~ l4["bloqué"] ~~~ l5["à faire"]
  end
  classDef fait fill:#0aac23,stroke:#067a18,color:#ffffff
  classDef encours fill:#257de0,stroke:#0f4a96,color:#ffffff,stroke-width:3px
  classDef toi fill:#fbb315,stroke:#8a5a00,color:#0b0b0b,stroke-width:3px
  classDef bloque fill:#dc3c3d,stroke:#7a1414,color:#ffffff,stroke-width:3px
  classDef afaire fill:none,stroke:#8c8c8c,stroke-dasharray:5 3
  classDef groupe fill:none,stroke:#8c8c8c
  class leg groupe
  class t3,t4,l1 fait
  class t1,l2 encours
  class t5,l3 toi
  class l4 bloque
  class t2,l5 afaire
```

- **Prochaine action** : essayer le site et l'APK (compte vendeur1@gmail.com, données d'essai de
  Douala · Akwa), puis commiter avec `COMMANDE_GIT.md`.
- **Dernier lot, non commité** : écran « Ajouter un article » et prix de vente par téléphone (DECISION_LOG.md). Dans « Mon stock », chaque téléphone montre son prix et ouvre sa fiche (APK reconstruit). Fiche pas encore vue sur un téléphone ; l'APK d'essai cherche désormais le PC sur le réseau (PC réglé, démarrage par `serveur/demarrer.ps1`, partage de connexion pas encore essayé) ; envoi depuis cet écran couvert par les tests de la base seulement.
- **Dernier lot, non commité** : mise au point du site et de l'application (écarts de la maquette,
  logos, thème clair, recherches en direct, menus, suppressions, panneau du stock sans menu caché, notifications lues, pages d'erreur,
  20 lignes par page). Non vu sur appareil : la dernière version de l'application.
- **Profil** : STANDARD
- **Mise à jour** : 2026-12-29

## Les trois parties du produit

```mermaid
flowchart LR
  W["Espace administrateur<br/>site Next.js<br/>en cours : 18 sur 23"] --> S["Serveur commun<br/>base, droits, calculs<br/>en cours"]
  A["Application vendeur<br/>Flutter Android<br/>en cours : 13 sur 19"] --> S
  classDef fait fill:#0aac23,stroke:#067a18,color:#ffffff
  classDef encours fill:#257de0,stroke:#0f4a96,color:#ffffff,stroke-width:3px
  classDef toi fill:#fbb315,stroke:#8a5a00,color:#0b0b0b,stroke-width:3px
  classDef bloque fill:#dc3c3d,stroke:#7a1414,color:#ffffff,stroke-width:3px
  classDef afaire fill:none,stroke:#8c8c8c,stroke-dasharray:5 3
  class W,A,S encours
```

- **Web, administrateur** : comptes, points de vente, catalogue, prix, coûts, envois, étiquettes,
  confirmations, stock, bénéfices, analyses, exports, notifications.
- **Android, vendeur** : réception, vente, retours, inventaire, versements, travail sans Internet.
- Un incrément peut toucher les deux ; chaque case ci-dessous dit lesquels.

## Phases

```mermaid
flowchart LR
  subgraph g1 ["Préparer"]
    direction TB
    P0["0 Cadrage<br/>validé 2026-12-28"] --> P1["1 Produit<br/>dans docs/plan.md"] --> P2["2 Plan<br/>29 incréments"]
  end
  subgraph g2 ["Construire"]
    direction TB
    P3["3 Architecture<br/>dans docs/"] --> P4["4 Implémentation<br/>Inc-23 à lancer"] --> P5["5 Qualité<br/>et performance"]
  end
  subgraph g3 ["Livrer"]
    direction TB
    P6["6 Publication<br/>stores"] --> P7["7 Documentation"] --> P8["8 Maintenance"]
  end
  g1 --> g2 --> g3
  classDef fait fill:#0aac23,stroke:#067a18,color:#ffffff
  classDef encours fill:#257de0,stroke:#0f4a96,color:#ffffff,stroke-width:3px
  classDef toi fill:#fbb315,stroke:#8a5a00,color:#0b0b0b,stroke-width:3px
  classDef bloque fill:#dc3c3d,stroke:#7a1414,color:#ffffff,stroke-width:3px
  classDef afaire fill:none,stroke:#8c8c8c,stroke-dasharray:5 3
  classDef groupe fill:none,stroke:#8c8c8c
  class g1,g2,g3 groupe
  class P0,P1,P2,P3 fait
  class P4 encours
  class P5,P6,P7,P8 afaire
```

## Incréments

```mermaid
flowchart TB
  c1["J1 Accès : 4 sur 4"] ~~~ I1["Inc-1 Squelette<br/>Web + Android<br/>fait, CI verte"] --> I2["Inc-2 Connexion<br/>Web + Android<br/>fait, CI verte"] --> I3["Inc-3 Points de vente<br/>Web<br/>fait, CI verte"] --> I4["Inc-4 Vendeurs<br/>Web + Android<br/>fait, CI verte"]
  c2["J2 Entrée en stock : 7 sur 7"] ~~~ I5["Inc-5 Catalogue<br/>Web<br/>fait, CI verte"] --> I6["Inc-6 Prix et devises<br/>Web<br/>fait, CI verte"] --> I7["Inc-7 Envois<br/>Web<br/>fait, CI verte"] --> I8["Inc-8 Étiquettes<br/>Web<br/>fait, CI verte"] --> I9["Inc-9 Hors ligne<br/>Android<br/>fait, CI verte"] --> I10["Inc-10 Réception<br/>Android<br/>fait, CI verte"] --> I11["Inc-11 Écarts<br/>Web + Android<br/>fait, CI verte"]
  c3["J3 Vente : 4 sur 4"] ~~~ I12["Inc-12 Vente par scan<br/>Android<br/>fait, CI verte"] --> I13["Inc-13 Panier<br/>Android<br/>fait, CI verte"] --> I14["Inc-14 Prix négocié<br/>Web + Android<br/>fait, CI verte"] --> I15["Inc-15 Double vente<br/>Web + Android<br/>fait, CI verte"]
  c4["J4 Pilotage : 4 sur 4"] ~~~ I16["Inc-16 Stock<br/>Web + Android<br/>fait, CI verte"] --> I17["Inc-17 Tableau de bord<br/>Web<br/>poussé"] --> I18["Inc-18 Analyses<br/>Web<br/>poussé"] --> I19["Inc-19 Versements<br/>Web + Android<br/>poussé"]
  c5["J5 Cas particuliers : 3 sur 7"] ~~~ I20["Inc-20 Retours<br/>Web + Android<br/>poussé"] --> I21["Inc-21 Inventaire<br/>Web + Android<br/>poussé"] --> I22["Inc-22 Pertes<br/>Web<br/>poussé"] --> I23["Inc-23 Transferts<br/>Web + Android"] --> I24["Inc-24 Stock de départ<br/>Web + Android"] --> I25["Inc-25 Notifications<br/>Web"] --> I26["Inc-26 Historique, export<br/>Web + Android"]
  c6["J6 Production : 0 sur 3"] ~~~ I27["Inc-27 Serveur<br/>Serveur"] --> I28["Inc-28 Play Store<br/>Android"] --> I29["Inc-29 Prise en main<br/>Web + Android"]
  classDef fait fill:#0aac23,stroke:#067a18,color:#ffffff
  classDef encours fill:#257de0,stroke:#0f4a96,color:#ffffff,stroke-width:3px
  classDef toi fill:#fbb315,stroke:#8a5a00,color:#0b0b0b,stroke-width:3px
  classDef bloque fill:#dc3c3d,stroke:#7a1414,color:#ffffff,stroke-width:3px
  classDef afaire fill:none,stroke:#8c8c8c,stroke-dasharray:5 3
  classDef titre fill:none,stroke:none,font-weight:bold
  class c1,c2,c3,c4,c5,c6 titre
  class I1,I2,I3,I4,I5,I6,I7,I8,I9,I10,I11,I12,I13,I14,I15,I16 fait
  class I17,I18,I19,I20,I21,I22 fait
  class I23,I24,I25,I26,I27,I28,I29 afaire
```

## En cours : qui fait quoi

```mermaid
flowchart LR
  h1(["Refonte maquette"]) --> S0["Socle<br/>données de démonstration, numéros<br/>fait"]
  S0 --> L1["executant sonnet<br/>site : catalogue, stock, envois"]
  S0 --> L2["executant sonnet<br/>site : inventaires, retours,<br/>versements, historique"]
  S0 --> L3["executant sonnet<br/>site : menu, rapports, équipe,<br/>paramètres"]
  S0 --> L4["executant sonnet<br/>Android : accueil, stock,<br/>réception, vente"]
  S0 --> L5["executant sonnet<br/>Android : inventaire, retour,<br/>versement, synchro"]
  classDef fait fill:#0aac23,stroke:#067a18,color:#ffffff
  classDef encours fill:#257de0,stroke:#0f4a96,color:#ffffff,stroke-width:3px
  classDef toi fill:#fbb315,stroke:#8a5a00,color:#0b0b0b,stroke-width:3px
  classDef bloque fill:#dc3c3d,stroke:#7a1414,color:#ffffff,stroke-width:3px
  classDef afaire fill:none,stroke:#8c8c8c,stroke-dasharray:5 3
  class h1,S0 fait
  class L1,L2,L3,L4,L5 fait
```

## À toi : décisions, blocages, PR à fusionner, tâches manuelles

```mermaid
flowchart TB
  c1["Décisions à prendre"] ~~~ d1["Urgent, dépôt public :<br/>le passer en privé"] --> d2["Commiter la mise au point"]
  c2["Blocages"] ~~~ b1["aucun"]
  c3["PR à fusionner"] ~~~ p1["aucune, tout va<br/>sur main"]
  c4["Tâches manuelles"] ~~~ m3["Vérifier compte Play"] --> m4["voir<br/>docs/manual-tasks.md"]
  classDef fait fill:#0aac23,stroke:#067a18,color:#ffffff
  classDef encours fill:#257de0,stroke:#0f4a96,color:#ffffff,stroke-width:3px
  classDef toi fill:#fbb315,stroke:#8a5a00,color:#0b0b0b,stroke-width:3px
  classDef bloque fill:#dc3c3d,stroke:#7a1414,color:#ffffff,stroke-width:3px
  classDef afaire fill:none,stroke:#8c8c8c,stroke-dasharray:5 3
  classDef titre fill:none,stroke:none,font-weight:bold
  class c1,c2,c3,c4 titre
  class b1,p1 fait
  class d1,d2,m3,m4 toi
```

## Journal (10 entrées au plus, 3 lignes par entrée, la plus récente en haut)

- 2026-12-29 : mise au point des deux plateformes : lint, types, 112 tests et construction du site, 65 tests de l'application et tests SQL verts ;
  pages principales du site revues à l'écran ; documents mis à jour ; non commité.
- 2026-12-29 : données de démonstration permanentes chargées (`serveur/donnees-demo.sh`, comptes dans `serveur/.env.demo`), numéros V-, R-, VR-, INV- ;
  refonte textuelle de tous les écrans refonte R3 à R7 rendue (listes compactes, pleine largeur) ; SQL, site 112 tests et Flutter 65 tests verts ; sombre et appareil réel non vérifiés ; codes internes au format ST-1021, barre latérale permanente.
- 2026-12-29 : R2 (vente) fait : scan, panier, confirmation sur Android ; détail d'une vente sur le site, essayé à 1400 et 375 px ;
  58 et 104 tests verts, APK reconstruit ; application non essayée sur appareil.
- 2026-12-29 : e-mail seul confirmé, annulation à 15 minutes (ADR-044) ; R2 (vente) passe dans une nouvelle conversation.
- 2026-12-29 : refonte selon la maquette du client lancée (ADR-043) ; R1 : couleurs, menu, en-tête et tableau de bord du site faits et vus à 1400 et 375 px ; application : couleurs, barre du bas, accueil, onglet Plus faits, 58 tests verts, APK reconstruit, non essayée sur appareil.
- 2026-12-29 : menu dans l'ordre d'utilisation et ajout direct au stock (site : saisie, scan, Excel ; application : saisie et scan de l'IMEI), ADR-041 et 042 ; essayé sur le site, pas dans l'émulateur.
- 2026-12-29 : retour du client : rentabilité classée en pourcentage (ADR-038), faite, ainsi que la couleur d'accent (ADR-039) et la fiche batterie, état, remarque (ADR-040), non vues dans l'émulateur.
- 2026-12-29 : connexion par e-mail seul (ADR-036), mot de passe de 8 caractères (ADR-037), page de connexion à deux colonnes, APK pour le Wi-Fi ; à commiter.
- 2026-12-29 : Inc-20, 21 et 22 poussés (d9b1361).
- 2026-12-29 : Inc-20, 21 et 22 terminés en local, essayés sur le site (1920, 1366, 375 px) et dans l'émulateur avec coupure du serveur ; vraie caméra à essayer.
