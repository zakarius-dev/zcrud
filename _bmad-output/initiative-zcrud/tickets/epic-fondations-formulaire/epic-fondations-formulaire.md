---
type: "epic"
title: "Fondations transverses (cœur sérialisé + substrat satellites)"
parent: "initiative-zcrud"
status: "done"
covers: ["R86", "R119", "R139"]
after: []
risk: "low"
---

# Fondations transverses (cœur sérialisé + substrat satellites)

## Description

Pose le substrat commun. **Story 1.1 écrit `zcrud_core`** (3 écritures cœur regroupées en **une seule
story sérialisée** — le cœur n'est touché que par cette story à la fois). **Story 1.2** est sur des
packages neufs disjoints, parallélisable une fois le cœur au repos.

## Outcome

Champ `dateRange` `[MVP]` `[Matrice §2 P1 / hors-enum]`; Tokens de layout & 3 écarts d'aération `[MVP]` `[Matrice §aération]`; Substrat satellites — squelettes des 4 packages neufs + vendoring `awesome_select`.

## Requirements

- R1 (parent R86) — Champ `dateRange` `[MVP]` `[Matrice §2 P1 / hors-enum]`
- R2 (parent R119) — Tokens de layout & 3 écarts d'aération `[MVP]` `[Matrice §aération]`
- R3 (parent R139) — Substrat satellites — squelettes des 4 packages neufs + vendoring `awesome_select`

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Seams & types cœur MVP — `dateRange`, tokens d'aération, `ZSelectPresenter`
  - Substrat satellites — squelettes des 4 packages neufs + vendoring `awesome_select`
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-fp-1`.

Retrospective: epic-fondations-formulaire-retrospective.md (commune aux cinq épopées FP).
