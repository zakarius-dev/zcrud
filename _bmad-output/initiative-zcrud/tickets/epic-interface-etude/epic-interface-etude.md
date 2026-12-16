---
type: "epic"
title: "Révision et gestion des cartes"
parent: "initiative-zcrud"
status: "done"
covers: ["R61", "R62", "R63", "R64", "R65", "R66", "R67", "R68", "R69", "R70", "R71", "R72", "R73", "R74", "R75", "R76", "R77", "R78", "R79", "R137", "R138"]
after: []
risk: "low"
---

# Révision et gestion des cartes

## Description

Doter zcrud de la couche présentation d'étude best-of-breed (session lex + saisie et gamification
IFFD) pour que la migration des deux apps se fasse sans perte fonctionnelle.

## Outcome

Carte de révision adaptative; Saisie interactive notée; Indices; Minuteur de réponse; Avance post-soumission; Pile de session swipeable; Modes de session; Écran de fin de session; Feedback pédagogique; Sélecteur de session; Streak quotidien canonique; Filtres test/examen; UI d'examen blanc; Liste de flashcards + filtres; Flux UI de génération IA; Gabarit PDF flashcards; Carte en lecture seule; Édition riche de nœud; Port de génération de mindmap; Socle — types partagés, gardes et slots; Parcours assemblé dans l'app example.

## Requirements

- R1 (parent R61) — Carte de révision adaptative
- R2 (parent R62) — Saisie interactive notée
- R3 (parent R63) — Indices
- R4 (parent R64) — Minuteur de réponse
- R5 (parent R65) — Avance post-soumission
- R6 (parent R66) — Pile de session swipeable
- R7 (parent R67) — Modes de session
- R8 (parent R68) — Écran de fin de session
- R9 (parent R69) — Feedback pédagogique
- R10 (parent R70) — Sélecteur de session
- R11 (parent R71) — Streak quotidien canonique
- R12 (parent R72) — Filtres test/examen
- R13 (parent R73) — UI d'examen blanc
- R14 (parent R74) — Liste de flashcards + filtres
- R15 (parent R75) — Flux UI de génération IA
- R16 (parent R76) — Gabarit PDF flashcards
- R17 (parent R77) — Carte en lecture seule
- R18 (parent R78) — Édition riche de nœud
- R19 (parent R79) — Port de génération de mindmap
- R20 (parent R137) — Socle — types partagés, gardes et slots
- R21 (parent R138) — Parcours assemblé dans l'app example

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Socle — types partagés, gardes et slots
  - Carte de révision adaptative
  - Saisie interactive notée, indices, minuteur et avance
  - Pile de session swipeable et modes
  - Écran de fin de session et feedback pédagogique
  - Sélecteur de session, streak et filtres test/examen
  - UI d'examen blanc
  - Liste de flashcards, filtres et ordre manuel
  - Flux UI de génération IA
  - Parcours assemblé dans l'app example
  - Gabarit PDF flashcards et satellite d'export UI
  - Édition riche de nœud mindmap et port de génération
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-su`.

Retrospective: epic-interface-etude-retrospective.md
