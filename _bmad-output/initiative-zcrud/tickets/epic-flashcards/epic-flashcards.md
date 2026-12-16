---
type: "epic"
title: "Flashcards (zcrud_flashcard) — v1.x"
parent: "initiative-zcrud"
status: "done"
covers: ["R16", "R17", "R18"]
after: ["epic-coeur-et-codegen", "epic-firestore-hors-ligne", "epic-markdown", "epic-parite-dodlp-mvp"]
risk: "low"
---

# Flashcards (zcrud_flashcard) — v1.x

## Description

modèles canoniques SRS, additifs pour lex_douane.

## Outcome

Modèle et édition de flashcards canoniques; Répétition espacée pluggable; Organisation & sessions d'étude.

## Requirements

- R1 (parent R16) — Modèle et édition de flashcards canoniques
- R2 (parent R17) — Répétition espacée pluggable
- R3 (parent R18) — Organisation & sessions d'étude

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - `ZFlashcard` + `ZChoice` + `ZFlashcardType` + provenance registre
  - SRS pluggable (`ZSrsScheduler`, SuperMemo-2 par défaut)
  - Dossiers & sessions d'étude
  - Dépôt offline-first `ZFlashcard` + invariant SRS
  - Édition & widgets additifs pour lex_douane
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-9`.

Retrospective: epic-flashcards-retrospective.md
