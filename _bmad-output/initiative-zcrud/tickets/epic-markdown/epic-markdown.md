---
type: "epic"
title: "Markdown & rich text (zcrud_markdown)"
parent: "initiative-zcrud"
status: "done"
covers: ["R14", "R15"]
after: ["epic-coeur-et-codegen"]
risk: "low"
---

# Markdown & rich text (zcrud_markdown)

## Description

éditeur/lecteur riches + embeds, codec pluggable.

## Outcome

Édition et lecture Markdown riche; Embeds LaTeX et tableaux.

## Requirements

- R1 (parent R14) — Édition et lecture Markdown riche
- R2 (parent R15) — Embeds LaTeX et tableaux

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Éditeur Quill + champ rich-text à controller isolé
  - `ZCodec` pluggable (Delta/Markdown/HTML)
  - Embed LaTeX
  - Embed tableau
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-6`.

Retrospective: epic-markdown-retrospective.md
