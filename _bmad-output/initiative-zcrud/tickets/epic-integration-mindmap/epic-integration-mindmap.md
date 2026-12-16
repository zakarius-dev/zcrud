---
type: "epic"
title: "Intégration mindmap (réutilisation `zcrud_mindmap`)"
parent: "initiative-zcrud"
status: "done"
covers: ["R52"]
after: ["epic-outils-etude"]
risk: "low"
---

# Intégration mindmap (réutilisation `zcrud_mindmap`)

## Description

composer `ZMindmapView`/`ZMindmapOutlineController` dans la page study-tools ; les écarts sont comblés dans `zcrud_mindmap`, pas dupliqués ; pas de `graphview`/`flowchart`.

## Outcome

Intégration mindmap dans study-tools.

## Requirements

- R1 (parent R52) — Intégration mindmap dans study-tools

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Intégration mindmap dans study-tools
  - Comblement des écarts mindmap + décision rich-text du `content` de nœud
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-7`.

Retrospective: epic-integration-mindmap-retrospective.md
