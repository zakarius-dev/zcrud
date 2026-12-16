---
type: "epic"
title: "Lot parité DODLP (sous-ensemble MVP de geo/intl/export)"
parent: "initiative-zcrud"
status: "done"
covers: ["R8", "R20", "R21"]
after: ["epic-coeur-et-codegen"]
risk: "low"
---

# Lot parité DODLP (sous-ensemble MVP de geo/intl/export)

## Description

fournir, **avant E7**, les champs et l'export requis par la parité DODLP (SM-2).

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
  - `zcrud_geo` (sous-ensemble) : `ZGeoShape` + champ géo/carte
  - `zcrud_intl` (sous-ensemble) : téléphone/pays/adresse
  - `zcrud_export` (sous-ensemble) : export DataGrid Excel/PDF
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-11a`.

Retrospective: epic-parite-dodlp-mvp-retrospective.md
