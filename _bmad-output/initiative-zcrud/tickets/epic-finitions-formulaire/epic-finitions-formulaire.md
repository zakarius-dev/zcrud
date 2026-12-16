---
type: "epic"
title: "Finitions (cœur additif · field_extras · geo)"
parent: "initiative-zcrud"
status: "done"
covers: ["R94", "R109", "R115", "R116", "R117", "R118", "R121"]
after: ["epic-fondations-formulaire"]
risk: "low"
---

# Finitions (cœur additif · field_extras · geo)

## Description

Phase Finitions. **Story 5.1 écrit `zcrud_core`** (2 écritures cœur regroupées, **CORE-SÉRIALISÉE**,
une seule à la fois). **Stories 5.2/5.3 sont des satellites disjoints parallélisables**. FR-13/FR-37
restent en repli `ZUnsupportedFieldWidget` **étiqueté ABSENT** tant que non déclenchés (OQ-6).

## Outcome

`subItems` variante `itemsAreTags` `[Finitions]` `[Matrice #15b]`; `geoArea` + UI style-picker fill/stroke `[Finitions]` `[Matrice #21]`; PIN `[Finitions]` `[Matrice §hors-enum (pinput)]`; Autocomplétion `[Finitions]` `[Matrice §hors-enum (autocomplete)]`; Table éditable `[Finitions]` `[Matrice §hors-enum (editable)]`; `icon` picker `[Finitions]` `[Matrice #29]`; Showcase tous types × variantes × états `[MVP]` `[Matrice §5.1]`.

## Requirements

- R1 (parent R94) — `subItems` variante `itemsAreTags` `[Finitions]` `[Matrice #15b]`
- R2 (parent R109) — `geoArea` + UI style-picker fill/stroke `[Finitions]` `[Matrice #21]`
- R3 (parent R115) — PIN `[Finitions]` `[Matrice §hors-enum (pinput)]`
- R4 (parent R116) — Autocomplétion `[Finitions]` `[Matrice §hors-enum (autocomplete)]`
- R5 (parent R117) — Table éditable `[Finitions]` `[Matrice §hors-enum (editable)]`
- R6 (parent R118) — `icon` picker `[Finitions]` `[Matrice #29]`
- R7 (parent R121) — Showcase tous types × variantes × états `[MVP]` `[Matrice §5.1]`

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Additions cœur Finitions — enum pin/autocomplete/editableTable + `itemsAreTags`
  - Champs extras complets (`zcrud_field_extras`)
  - `geoArea` — UI style-picker fill/stroke (`zcrud_geo`)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-fp-5`.

Retrospective: epic-finitions-formulaire-retrospective.md (commune aux cinq épopées FP).
