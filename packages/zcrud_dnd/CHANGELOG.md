# Changelog

Toutes les modifications notables de `zcrud_dnd` sont documentées dans ce
fichier. Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- `super_native_extensions` et `irondash_engine_context` viennent des copies corrigées du dépôt (`third_party/`) : l'application pose leurs overrides (`docs/private-git-consumption.md`), sinon `pub get` échoue. Elles acceptent `device_info_plus` 13 : un override plus ancien est à retirer.

### Corrigé

- Le paquet se construit sur Android sous Gradle 9.

## [0.86.0] — Chantier documentation

### Ajouté

- `README.md` du paquet (gabarit de la charte documentaire) : aperçu,
  installation, démarrage rapide, concepts clés, API principale, cas limites
  et invariants.
- Fiche `docs/site/paquets/zcrud_dnd.md` (rôle, quand l'utiliser, types clés).
- `public_member_api_docs` activé dans `analysis_options.yaml` : l'exhaustivité
  de la documentation de l'API publique devient un invariant vérifié par
  l'analyse statique.
- `CHANGELOG.md` (ce fichier).

### Modifié

- Normalisation de la dartdoc de l'ensemble de l'API publique exportée par le
  barrel : purge des références internes de décision d'architecture non
  canoniques et conservation des invariants citables (`AD-10`). Aucun
  changement de code — la revue ne porte que sur des commentaires.

Historique antérieur : voir `git log` sur `packages/zcrud_dnd/`.
