---
type: "epic"
title: "Moteur DynamicList (zcrud_list, Syncfusion par défaut)"
parent: "initiative-zcrud"
status: "done"
covers: ["R6", "R7", "R8"]
after: ["epic-coeur-et-codegen"]
risk: "low"
---

# Moteur DynamicList (zcrud_list, Syncfusion par défaut)

## Description

liste/tableau dérivés du `ZFieldSpec[]`, Syncfusion isolé.

## Outcome

Rendu liste/tableau dérivé du schéma; Recherche, filtres, tri, pagination curseur; Actions par ligne avec ACL, sélection, corbeille, export.

## Requirements

- R1 (parent R6) — Rendu liste/tableau dérivé du schéma
- R2 (parent R7) — Recherche, filtres, tri, pagination curseur
- R3 (parent R8) — Actions par ligne avec ACL, sélection, corbeille, export

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - `ZListRenderer` (port) + backend SfDataGrid par défaut
  - Colonnes dérivées du schéma + vues (liste/DataGrid/custom) + états UI
  - Recherche, filtres, tri, pagination curseur
  - Actions ligne + `ZAcl`, sélection multiple, corbeille
  - Sous-listes/relations & onglets (étend FR-6)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-4`.

Retrospective: epic-liste-dynamique-retrospective.md
