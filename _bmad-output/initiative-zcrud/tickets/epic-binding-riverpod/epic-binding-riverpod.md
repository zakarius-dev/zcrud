---
type: "epic"
title: "Binding Riverpod (lex_douane)"
parent: "initiative-zcrud"
status: "done"
covers: ["R59"]
after: ["epic-session-et-srs", "epic-outils-etude", "epic-notes-markdown", "epic-integration-mindmap", "epic-tags-annotations", "epic-ia-communaute-examens"]
risk: "low"
---

# Binding Riverpod (lex_douane)

## Description

relier `zcrud_study` à Riverpod par un binding mince (AD-15), l'égalité profonde de `ZStudySessionConfig` vivant au binding (AD-24), puis remplacer les repos « education » lex un par un.

## Outcome

Binding Riverpod (lex_douane).

## Requirements

- R1 (parent R59) — Binding Riverpod (lex_douane)

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Providers Riverpod + égalité profonde de `ZStudySessionConfig` au binding
  - Intégration lex_douane — remplacement progressif repo par repo
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-10`.

Retrospective: epic-binding-riverpod-retrospective.md
