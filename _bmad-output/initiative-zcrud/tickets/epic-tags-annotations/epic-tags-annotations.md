---
type: "epic"
title: "Tags & annotations (UI)"
parent: "initiative-zcrud"
status: "done"
covers: ["R53", "R54"]
after: ["epic-modeles-etude", "epic-donnees-hors-ligne"]
risk: "low"
---

# Tags & annotations (UI)

## Description

éditeur/chips/confirmation IA de tags (palette injectable, intégrité référentielle) et outils d'annotation (a11y WCAG stricte).

## Outcome

UI de tags + intégrité référentielle; UI d'annotations accessible.

## Requirements

- R1 (parent R53) — UI de tags + intégrité référentielle
- R2 (parent R54) — UI d'annotations accessible

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - UI de tags + intégrité référentielle
  - UI d'annotations accessible (WCAG)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-8`.

Retrospective: epic-tags-annotations-retrospective.md
