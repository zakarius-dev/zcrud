---
type: "epic"
title: "Cartes mentales (zcrud_mindmap) — v1.x"
parent: "initiative-zcrud"
status: "done"
covers: ["R19"]
after: ["epic-coeur-et-codegen", "epic-markdown"]
risk: "low"
---

# Cartes mentales (zcrud_mindmap) — v1.x

## Description

modèle/tree-ops/vue, additifs pour lex_douane.

## Outcome

Affichage et édition de cartes mentales.

## Requirements

- R1 (parent R19) — Affichage et édition de cartes mentales

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - `ZMindmapNode`/`ZMindmap` + `ZMindmapTreeOps`
  - `ZMindmapView` (graphite auto-layout + vue liste a11y)
  - Éditeur outline corrigé
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-10`.

Retrospective: epic-mindmaps-retrospective.md
