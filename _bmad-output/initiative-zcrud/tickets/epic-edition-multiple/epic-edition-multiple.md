---
type: "epic"
title: "Édition multiple"
parent: "initiative-zcrud"
status: "done"
covers: ["R80", "R81"]
after: []
risk: "low"
---

# Édition multiple

## Description

Doter le moteur CRUD d'une capacité générique de sélection multiple et d'actions de lot, dont les
flashcards sont le premier consommateur. **Seul epic autorisé à écrire dans `zcrud_core`** — une
story à la fois. Séquence : 2.1 (capacité moteur) → 2.2 (multi-éditeur) → 2.3 (branchement sur la
liste de 1.8).

## Outcome

Capacité moteur de sélection et d'actions de lot; Multi-éditeur de flashcards.

## Requirements

- R1 (parent R80) — Capacité moteur de sélection et d'actions de lot
- R2 (parent R81) — Multi-éditeur de flashcards

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Capacité moteur de sélection et d'actions de lot
  - Multi-éditeur de flashcards
  - Branchement de la sélection multiple sur la liste de flashcards
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-me`.

Retrospective: epic-edition-multiple-retrospective.md
