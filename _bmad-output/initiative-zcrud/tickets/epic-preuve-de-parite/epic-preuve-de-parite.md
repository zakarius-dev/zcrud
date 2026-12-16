---
type: "epic"
title: "Preuve — showcase exhaustive & harnais 6 axes"
parent: "initiative-zcrud"
status: "done"
covers: ["R120", "R121"]
after: ["epic-fondations-formulaire", "epic-champs-natifs"]
risk: "low"
---

# Preuve — showcase exhaustive & harnais 6 axes

## Description

Epic de **preuve** dans `example/` (AR-6/AD-56), **incrémental**. La story 3.1 (socle) n'exerce **que**
des champs déjà livrés (Epics 1-2) — aucune dépendance vers un epic futur. La story 3.2 assemble la
preuve totale après tous les epics de champs.

## Outcome

Harnais 6 formulaires dans `example/` `[MVP]` `[Matrice §5.2]`; Showcase tous types × variantes × états `[MVP]` `[Matrice §5.1]`.

## Requirements

- R1 (parent R120) — Harnais 6 formulaires dans `example/` `[MVP]` `[Matrice §5.2]`
- R2 (parent R121) — Showcase tous types × variantes × états `[MVP]` `[Matrice §5.1]`

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Preuve MVP — showcase socle + états transverses + banc SM-1 + harnais axes MVP
  - Parité totale — consolidation showcase 40 types & harnais 6 formulaires
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-fp-3`.

Retrospective: epic-preuve-de-parite-retrospective.md (commune aux cinq épopées FP).
