# Changelog

Toutes les modifications notables de `zcrud_exam` sont documentées dans ce
fichier. Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

## 4.1.0 — 2026-12-26

### Corrigé

- `ZExam.fromMap` ne lève plus quand `reminder_time` n'est pas une chaîne
  (nombre, booléen, map, liste) : l'heure est alors absente (`null`) et le reste
  de l'examen est lu. `toMap()` omet la clé, la valeur écartée n'est donc pas
  réécrite.
- `ZReminderRecurrence.fromJsonSafe` écarte un seuil ou un jour non fini (NaN,
  infini) au lieu de lever.
- `reminder_days_before` se lit élément par élément comme un champ entier : un seuil écrit en texte (`'3'`) ou en décimal (`3.0`) est gardé au lieu d'être écarté (code généré régénéré).

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.

## [0.86.0] — Chantier documentation

### Ajouté

- `README.md` du paquet (gabarit de la charte documentaire) : aperçu,
  installation, démarrage rapide, concepts clés, API principale, cas limites
  et invariants.
- Fiche `docs/site/paquets/zcrud_exam.md` (rôle, quand l'utiliser, types
  clés).
- `public_member_api_docs` activé dans `analysis_options.yaml` : l'exhaustivité
  de la documentation de l'API publique devient un invariant vérifié par
  l'analyse statique.
- `CHANGELOG.md` (ce fichier).

### Modifié

- Normalisation de la dartdoc de l'ensemble de l'API publique exportée par le
  barrel : première phrase autonome, exemples compilables, invariants
  d'architecture cités par leur nom stable (`docs/site/concepts/invariants.md`).
  Purge des références de story et d'epic, des emoji de journal et des
  historiques de correctifs — conservation des invariants, cas limites et
  avertissements de contrat. Aucun changement de code — la revue ne porte que
  sur des commentaires.

Historique antérieur : voir `git log` sur `packages/zcrud_exam/`.
