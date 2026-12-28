# Architecture

```mermaid
flowchart LR
  W["Espace administrateur<br/>Flutter web"] --> C["Caddy<br/>HTTPS, entrée unique"]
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

- Une base de code Flutter, deux points d'entrée. L'application vendeur n'importe aucun écran
  d'administration.
- `lib/core/` : démarrage, configuration, thème. `lib/features/<sujet>/` : écran, état Riverpod et
  accès aux données d'un même sujet.
- L'adresse du serveur et la clé publique entrent à la compilation (`--dart-define-from-file`). La
  clé publique n'ouvre aucun droit : ce sont les règles RLS qui protègent.
- Une seule description du serveur (`serveur/compose.yml`) pour le poste, la CI et la production.
- Rien n'est accordé par défaut dans la base : chaque migration ouvre les droits de ce qu'elle crée,
  et un test refuse toute table sans RLS.
- La base locale et la file hors ligne arrivent à l'incrément 9.
