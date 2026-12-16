---
type: "epic"
title: "Notes & markdown (réutilisation `zcrud_markdown`)"
parent: "initiative-zcrud"
status: "done"
covers: ["R51"]
after: ["epic-modeles-etude", "epic-outils-etude"]
risk: "low"
---

# Notes & markdown (réutilisation `zcrud_markdown`)

## Description

monter l'édition/lecture de `ZSmartNote` sur `zcrud_markdown` réutilisé tel quel (aucun nouveau codec), plus la migration des tables.

## Outcome

Édition/lecture de notes via `zcrud_markdown`.

## Requirements

- R1 (parent R51) — Édition/lecture de notes via `zcrud_markdown`

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Édition/lecture de notes via `zcrud_markdown`
  - Migration des tables markdown + upgrade des sticky-notes
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-6`.

Retrospective: epic-notes-markdown-retrospective.md
