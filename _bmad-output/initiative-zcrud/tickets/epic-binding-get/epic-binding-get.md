---
type: "epic"
title: "Binding GetX + migration IFFD (données flat→canonique)"
parent: "initiative-zcrud"
status: "done"
covers: ["R60"]
after: ["epic-binding-riverpod"]
risk: "low"
---

# Binding GetX + migration IFFD (données flat→canonique)

## Description

relier `zcrud_study` à GetX (AD-15), migrer les données IFFD top-level plates vers le canonique (ajout additif de `ZSyncMeta`) sans perte, et supprimer le `data_crud` legacy + le god-controller — apparence préservée.

## Outcome

Binding GetX + migration IFFD (données flat→canonique).

## Requirements

- R1 (parent R60) — Binding GetX + migration IFFD (données flat→canonique)

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Binding GetX (`zcrud_get`) pour `zcrud_study`
  - Migration des données IFFD flat→canonique + `ZSyncMeta` additif
  - Suppression du `data_crud` legacy + god-controller (apparence préservée)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-11`.

Retrospective: epic-binding-get-retrospective.md Le livrable zcrud est terminé. Le retrait du contrôleur hérité reste à la charge d’IFFD.
