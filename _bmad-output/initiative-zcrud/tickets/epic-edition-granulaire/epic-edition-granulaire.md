---
type: "epic"
title: "Moteur DynamicEdition à rebuilds granulaires"
parent: "initiative-zcrud"
status: "done"
covers: ["R1", "R2", "R3", "R4", "R5"]
after: ["epic-coeur-et-codegen"]
risk: "high"
---

# Moteur DynamicEdition à rebuilds granulaires

## Description

moteur d'édition qui **corrige le bug de rebuild** (objectif produit n°1).

## Outcome

Édition d'un champ sans rebuild global; Catalogue de types de champs de référence; Sections, champs conditionnels, mode lecture, responsive; Stepper multi-étapes fonctionnel; Soumission et détection dirty.

## Requirements

- R1 (parent R1) — Édition d'un champ sans rebuild global
- R2 (parent R2) — Catalogue de types de champs de référence
- R3 (parent R3) — Sections, champs conditionnels, mode lecture, responsive
- R4 (parent R4) — Stepper multi-étapes fonctionnel
- R5 (parent R5) — Soumission et détection dirty

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Rendu d'un champ = widget écoutant sa tranche (`ValueListenableBuilder`)
  - Controllers & keys stables, validation ciblée
  - Dispatcher de champs + familles de base
  - Registre widgets feuilles simples
  - Sous listes mini crud
  - Signature widget libre
  - Champ fichier / image / document (`ZAppFileField`)
  - Sections repliables, champs conditionnels, mode lecture, grille responsive
  - Stepper multi-étapes (même `ZFormController`)
  - Soumission create/update + détection dirty + états UI
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-3`.

Retrospective: epic-edition-granulaire-retrospective.md
