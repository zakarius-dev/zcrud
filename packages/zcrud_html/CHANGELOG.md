# Changelog

Toutes les modifications notables de `zcrud_html` sont documentées dans ce
fichier. Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

## 3.62.0 — 2026-12-22

### Corrigé

- Le paquet ne compilait plus pour un hôte qui résolvait `html` 0.15.7 : `flutter_html` 3.0.0 l'accepte mais appelle une fonction que cette version a retirée. `html` est désormais borné à `>=0.15.5 <0.15.7`.

## [0.86.0] — Chantier documentation

### Ajouté

- `README.md` du paquet réécrit en français, au gabarit de la charte
  documentaire : aperçu, installation, démarrage rapide, concepts clés, API
  principale, cas limites et invariants.
- Fiche `docs/site/paquets/zcrud_html.md` (rôle, quand l'utiliser, types
  clés).
- `public_member_api_docs` activé dans `analysis_options.yaml` : l'exhaustivité
  de la documentation de l'API publique devient un invariant vérifié par
  l'analyse statique.

### Modifié

- Normalisation de la dartdoc de l'ensemble de l'API publique exportée par le
  barrel : première phrase autonome, invariants d'architecture cités par leur
  nom stable (`docs/site/concepts/invariants.md`). Purge des emoji de journal
  et des noms d'applications legacy utilisés comme justification —
  conservation des invariants, cas limites et avertissements de contrat.
  Aucun changement de code — la revue ne porte que sur des commentaires.

Historique antérieur : voir `git log` sur `packages/zcrud_html/`.
