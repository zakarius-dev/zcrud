---
type: "epic"
title: "Fondations du monorepo, outillage & sécurité"
parent: "initiative-zcrud"
status: "in-progress"
covers: ["R25", "R26", "R131"]
after: []
risk: "high"
---

# Fondations du monorepo, outillage & sécurité

## Description

workspace melos opérationnel, gates CI, et traitement immédiat du secret fuité.

## Outcome

Importation sélective sans dépendances superflues; Gate de compatibilité de résolution de dépendances; 🔴 Révocation de la clé Google Maps fuitée (immédiat, AD-12).

## Requirements

- R1 (parent R25) — Importation sélective sans dépendances superflues
- R2 (parent R26) — Gate de compatibilité de résolution de dépendances
- R3 (parent R131) — 🔴 Révocation de la clé Google Maps fuitée (immédiat, AD-12)

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Workspace melos + resolution workspace
  - Squelettes de packages avec API/barrel
  - Lint, analyse, build_runner & gates CI (SM-6)
  - Gate de compatibilité de dépendances (FR-25)
  - 🔴 Révocation de la clé Google Maps fuitée (immédiat, AD-12)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-1`.
