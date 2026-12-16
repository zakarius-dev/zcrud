---
type: "epic"
title: "SRS convergé + runtimes de session"
parent: "initiative-zcrud"
status: "done"
covers: ["R43", "R44", "R45", "R46", "R47", "R136"]
after: ["epic-donnees-hors-ligne"]
risk: "low"
---

# SRS convergé + runtimes de session

## Description

converger les trois SM-2 vers `ZSm2Scheduler` (source unique, tests de contrat), extraire les state machines de session en classes pures (aucun gestionnaire d'état), fournir les widgets qualité/progression thème injecté.

## Outcome

Convergence SM-2 vers une source unique; Runtime de session SRS en cycle (pur); Runtimes cramming/liste (zéro écriture SM-2 par construction); Examen blanc; Widgets qualité & progression (thème injecté); Plancher constant du gate de rétro-compat sérialisation.

## Requirements

- R1 (parent R43) — Convergence SM-2 vers une source unique
- R2 (parent R44) — Runtime de session SRS en cycle (pur)
- R3 (parent R45) — Runtimes cramming/liste (zéro écriture SM-2 par construction)
- R4 (parent R46) — Examen blanc
- R5 (parent R47) — Widgets qualité & progression (thème injecté)
- R6 (parent R136) — Plancher constant du gate de rétro-compat sérialisation

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Plancher constant du gate de rétro-compat sérialisation
  - [TÊTE — résolution différée] Convergence SM-2 chiffrée + tests de contrat de planification
  - Runtime de session SRS en cycle (pur)
  - Runtimes cramming/liste (zéro écriture SM-2 par construction)
  - Examen blanc (`ZWhiteExamSessionEngine`)
  - Widgets qualité & progression (thème injecté)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-4`.

Retrospective: epic-session-et-srs-retrospective.md
