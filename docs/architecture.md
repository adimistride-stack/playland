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
- La base locale et la file hors ligne arrivent à l'incrément 9.
