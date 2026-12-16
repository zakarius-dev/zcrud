---
type: "epic"
title: "Intégration DODLP (banc d'essai prioritaire)"
parent: "initiative-zcrud"
status: "dropped"
covers: ["R122"]
after: ["epic-edition-granulaire", "epic-liste-dynamique", "epic-firestore-hors-ligne", "epic-markdown", "epic-parite-dodlp-mvp"]
risk: "low"
---

# Intégration DODLP (banc d'essai prioritaire)

## Description

DODLP importe zcrud sans casser GetX/reflectable/Firebase, **sans ajouter Riverpod**.

## Outcome

Intégration DODLP (banc d'essai prioritaire).

## Requirements

- R1 (parent R122) — Intégration DODLP (banc d'essai prioritaire)

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - `ReflectableCodec` + `ZcrudRegistry` au bootstrap
  - Migration des écrans génériques + imports (par lots)
  - Vérification de parité (SM-2)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-7`.

Remplacement des bindings par ES-10 et ES-11. Les migrations applicatives restent bloquées hors du dépôt.
