---
type: "epic"
title: "Navigation et dossiers d’étude"
parent: "initiative-zcrud"
status: "done"
covers: ["R128"]
after: []
risk: "low"
---

# Navigation et dossiers d’étude

## Description

Navigation et dossiers d’étude.

## Outcome

Navigation et dossiers d’étude.

## Requirements

- R1 (parent R128) — Navigation et dossiers d’étude

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - `ZPageScaffold` / `ZSearchableAppBar` — page-shell déclaratif (FONDATION)
  - `ZFolderCard` — carte de dossier d'étude thémable
  - `ZStudyFolderDetail` — ossature page-détail + study-tools + sous-dossiers adaptatifs
  - Audit de parité session + fermeture des manques + démo assemblée
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-suf`.

Retrospective: epic-dossiers-retrospective.md
