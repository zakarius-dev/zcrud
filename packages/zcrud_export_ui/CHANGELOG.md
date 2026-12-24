# Changelog

Toutes les modifications notables de `zcrud_export_ui` sont documentées dans
ce fichier. Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `printing` passe à `^6.0.0`.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `flutter_math_fork` vient de la copie corrigée du dépôt (`third_party/`) : l'application pose son override (`docs/private-git-consumption.md`), sinon `pub get` échoue.

### Modifié

- `ZPdfPreview` affiche l'indicateur de chargement déclaré par `ZcrudScope.loadingIndicatorBuilder`.

## 3.59.0 — 2026-10-02

### Adaptation

- La pile Syncfusion consommée via l'export est `^35.1.37`.

## [0.86.0] — Chantier documentation

### Ajouté

- `README.md` du paquet en français au gabarit de la charte documentaire
  (remplace le README anglais initial) : aperçu, installation, démarrage
  rapide, concepts clés, API principale, cas limites et invariants.
- Fiche `docs/site/paquets/zcrud_export_ui.md` (rôle, quand l'utiliser, types
  clés).
- `public_member_api_docs` activé dans `analysis_options.yaml` : l'exhaustivité
  de la documentation de l'API publique devient un invariant vérifié par
  l'analyse statique.

### Modifié

- Normalisation de la dartdoc de l'ensemble de l'API publique exportée par le
  barrel : purge des références de story/epic (`su-11`, `E-STUDY-UI`,
  `FR-SU16`, `AC4`, `AC6`, `AC9`) et des mentions `origine:`/emoji de journal,
  conservation des invariants citables (`AD-1`, `AD-8`, `AD-10`, `AD-13`).
  Aucun changement de code — la revue ne porte que sur des commentaires.

Historique antérieur : voir `git log` sur `packages/zcrud_export_ui/`.
