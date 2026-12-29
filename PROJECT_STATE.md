# État du projet - Playland

> Tableau de bord tenu par Claude à chaque événement (lot démarré, confié, terminé, blocage,
> décision), pas seulement en fin de phase. Il montre où en est le projet et permet de reprendre
> le travail dans une nouvelle session. Toujours lire ce fichier avant d'agir.
> Règles de tenue et code couleur : `.claude/skills/common/14-live-tracking.md`.

## En un coup d'oeil

```mermaid
flowchart TB
  t1["Phase<br/>4 Implémentation<br/>Inc-20 à 22 en local"]
  t2["Incréments faits<br/>22 sur 29"]
  t3["Santé<br/>bonne"]
  t4["Blocages<br/>aucun"]
  t5["À toi<br/>commit Inc-20 à 22"]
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

- **Prochaine action** : commit d'Inc-20 à 22 (`COMMANDE_GIT.md`), puis Inc-23 dans une conversation neuve.
- **Conversation en cours** : Inc-16 poussé (27ef695) ; Inc-17, 18 et 19 poussés (ce50590) ;
  Inc-20, 21 et 22 terminés en local, à commiter.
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
  c5["J5 Cas particuliers : 3 sur 7"] ~~~ I20["Inc-20 Retours<br/>Web + Android<br/>en local"] --> I21["Inc-21 Inventaire<br/>Web + Android<br/>en local"] --> I22["Inc-22 Pertes<br/>Web<br/>en local"] --> I23["Inc-23 Transferts<br/>Web + Android"] --> I24["Inc-24 Stock de départ<br/>Web + Android"] --> I25["Inc-25 Notifications<br/>Web"] --> I26["Inc-26 Historique, export<br/>Web + Android"]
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
  h1(["Inc-20 à 22"]) --> L1["Base<br/>retours, inventaire, pertes,<br/>tests SQL verts"]
  h1 --> L2["Android et site<br/>retours, inventaire, pertes,<br/>58 et 106 tests verts"]
  L1 --> L4["À commiter<br/>COMMANDE_GIT.md"]
  L2 --> L4
  classDef fait fill:#0aac23,stroke:#067a18,color:#ffffff
  classDef encours fill:#257de0,stroke:#0f4a96,color:#ffffff,stroke-width:3px
  classDef toi fill:#fbb315,stroke:#8a5a00,color:#0b0b0b,stroke-width:3px
  classDef bloque fill:#dc3c3d,stroke:#7a1414,color:#ffffff,stroke-width:3px
  classDef afaire fill:none,stroke:#8c8c8c,stroke-dasharray:5 3
  class h1,L1,L2 fait
  class L4 toi
```

## À toi : décisions, blocages, PR à fusionner, tâches manuelles

```mermaid
flowchart TB
  c1["Décisions à prendre"] ~~~ d1["Urgent, dépôt public :<br/>le passer en privé"] --> d2["Commiter Inc-20 à 22"]
  c2["Blocages"] ~~~ b1["aucun"]
  c3["PR à fusionner"] ~~~ p1["aucune, tout va<br/>sur main"]
  c4["Tâches manuelles"] ~~~ m2["Signature du client"] --> m3["Vérifier compte Play"] --> m4["3 autres<br/>docs/manual-tasks.md"]
  classDef fait fill:#0aac23,stroke:#067a18,color:#ffffff
  classDef encours fill:#257de0,stroke:#0f4a96,color:#ffffff,stroke-width:3px
  classDef toi fill:#fbb315,stroke:#8a5a00,color:#0b0b0b,stroke-width:3px
  classDef bloque fill:#dc3c3d,stroke:#7a1414,color:#ffffff,stroke-width:3px
  classDef afaire fill:none,stroke:#8c8c8c,stroke-dasharray:5 3
  classDef titre fill:none,stroke:none,font-weight:bold
  class c1,c2,c3,c4 titre
  class b1,p1 fait
  class d1,d2,m2,m3,m4 toi
```

## Journal (10 entrées au plus, 3 lignes par entrée, la plus récente en haut)

- 2026-12-29 : Inc-20, 21 et 22 terminés en local, essayés sur le site (1920, 1366, 375 px) et dans l'émulateur avec coupure du serveur ; vraie caméra à essayer.
- 2026-12-29 : Inc-17, 18 et 19 poussés (ce50590).
- 2026-12-29 : Inc-17, 18 et 19 terminés en local, essayés sur le site (1920, 1366, 375 px) et dans l'émulateur avec coupure du serveur.
- 2026-12-29 : Inc-16 et les pages sans vide poussés (27ef695).
- 2026-12-29 : vides retirés entre les blocs sur toutes les pages du site (ADR-030), vu à 1920, 1366 et 375 px.
- 2026-12-29 : Inc-16 terminé en local, essayé sur le site et dans l'émulateur avec coupure du serveur.
- 2026-12-29 : Inc-13 à 15 poussés (9635f7d), CI verte.
- 2026-12-29 : Inc-13, 14 et 15 terminés en local, essayés dans l'émulateur avec coupure du serveur et sur le site ; vraie douchette et vraie caméra à essayer.
- 2026-12-29 : Inc-11 et Inc-12 poussés (39de349), CI verte.
- 2026-12-29 : interface du site resserrée sur toutes les pages (listes en cases compactes, fiches sur deux colonnes, champs et boutons de 36 px).
