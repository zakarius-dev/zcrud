---
type: "epic"
title: "Reste géo / intl / export — v1.x/v2"
parent: "initiative-zcrud"
status: "done"
covers: ["R8", "R20", "R21"]
after: ["epic-parite-dodlp-mvp"]
risk: "low"
---

# Reste géo / intl / export — v1.x/v2

## Description

compléter au-delà du lot parité MVP.

## Outcome

Actions par ligne avec ACL, sélection, corbeille, export; Champ géo/carte isolé; Champs téléphone/pays/devise.

## Requirements

- R1 (parent R8) — Actions par ligne avec ACL, sélection, corbeille, export
- R2 (parent R20) — Champ géo/carte isolé
- R3 (parent R21) — Champs téléphone/pays/devise

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - `zcrud_geo` complet : polygone/cercle + 2ᵉ adaptateur (Google
  - `zcrud_intl` complet : devise + états + surcharges
  - `zcrud_export` complet : PDF documents + `FileSaveHelper` web
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-11b`.

Retrospective: epic-geo-intl-export-retrospective.md
