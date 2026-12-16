---
type: "epic"
title: "Fondations `zcrud_study_kernel` + remontée `ZStudyFolder`"
parent: "initiative-zcrud"
status: "done"
covers: ["R27", "R28", "R29", "R132"]
after: []
risk: "low"
---

# Fondations `zcrud_study_kernel` + remontée `ZStudyFolder`

## Description

créer le socle bas-niveau `zcrud_study_kernel` (dépend de `zcrud_core` seul), y remonter `ZStudyFolder` + hiérarchie depuis `zcrud_flashcard` (option A, AD-18), extraire les utilitaires purs partagés (AD-17) et réconcilier la convention de métadonnées de sync (AD-19).

## Outcome

Remontée de `ZStudyFolder` vers `zcrud_study_kernel` (option A), acyclicité prouvée; Utilitaires domaine purs partagés; Réconciliation des métadonnées de sync (open question canonique #3); Gates CI d'extension (anti-`reflectable`, secrets, codegen, compat de sérialisation).

## Requirements

- R1 (parent R27) — Remontée de `ZStudyFolder` vers `zcrud_study_kernel` (option A), acyclicité prouvée
- R2 (parent R28) — Utilitaires domaine purs partagés
- R3 (parent R29) — Réconciliation des métadonnées de sync (open question canonique #3)
- R4 (parent R132) — Gates CI d'extension (anti-`reflectable`, secrets, codegen, compat de sérialisation)

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - [TÊTE BLOQUANTE] Remontée de `ZStudyFolder` vers `zcrud_study_kernel` + refactor non-régressif de `zcrud_flashcard`
  - Utilitaires domaine purs partagés (`ZColorPalette`, `applyOrder<T>`, `normalizeTagTitle`)
  - Réconciliation des métadonnées de sync — `ZSyncMeta` hors-entité (OQ #3)
  - Gates CI d'extension (anti-`reflectable`, secrets, codegen, compat de sérialisation)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-1`.

Retrospective: epic-noyau-etude-retrospective.md
