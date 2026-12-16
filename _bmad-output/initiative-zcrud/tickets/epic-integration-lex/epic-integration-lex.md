---
type: "epic"
title: "Intégration formulaires riches lex_douane_admin"
parent: "initiative-zcrud"
status: "dropped"
covers: ["R123"]
after: ["epic-edition-granulaire", "epic-markdown"]
risk: "low"
---

# Intégration formulaires riches lex_douane_admin

## Description

remplacer des écrans hand-rolled par le moteur zcrud.

## Outcome

Intégration formulaires riches lex_douane_admin.

## Requirements

- R1 (parent R123) — Intégration formulaires riches lex_douane_admin

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Migration de ≥3 écrans admin (article/code/tec)
  - Non-régression de résolution & contraintes lex
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-8`.

Remplacement des bindings par ES-10 et ES-11. Les migrations applicatives restent bloquées hors du dépôt.
