---
type: "epic"
title: "Layout « study tools » apparence IFFD"
parent: "initiative-zcrud"
status: "done"
covers: ["R48", "R49", "R50"]
after: ["epic-donnees-hors-ligne"]
risk: "low"
---

# Layout « study tools » apparence IFFD

## Description

reproduire l'apparence de référence IFFD (`folder_study_tools_page.dart`) comme défaut, chaque section à scoping `ValueListenable` isolé (AD-2, zéro rebuild global) ; porte l'invariant SM-1.

## Outcome

Page « study tools » à apparence IFFD, rebuilds granulaires; Sections réordonnables, hub d'ajout, menu d'actions; Disponibilité progressive des éditeurs injectable.

## Requirements

- R1 (parent R48) — Page « study tools » à apparence IFFD, rebuilds granulaires
- R2 (parent R49) — Sections réordonnables, hub d'ajout, menu d'actions
- R3 (parent R50) — Disponibilité progressive des éditeurs injectable

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - [TÊTE — golden] Décomposabilité de `folder_study_tools_page.dart` en sections paramétriques
  - `ZStudyToolsPage` — sections à scoping isolé + non-régression SM-1
  - Sections réordonnables, hub d'ajout, menu d'actions
  - Disponibilité progressive des éditeurs injectable (`ZFeatureAvailability`)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-5`.

Retrospective: epic-outils-etude-retrospective.md
