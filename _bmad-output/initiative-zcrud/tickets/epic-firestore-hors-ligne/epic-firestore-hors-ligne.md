---
type: "epic"
title: "Backend Firestore & offline-first (zcrud_firestore)"
parent: "initiative-zcrud"
status: "done"
covers: ["R12", "R13"]
after: ["epic-coeur-et-codegen"]
risk: "high"
---

# Backend Firestore & offline-first (zcrud_firestore)

## Description

adaptateur Firestore débogué + patron offline-first.

## Outcome

Contrats de dépôt neutres et backend-agnostiques; Patron offline-first & orchestrateur de sync.

## Requirements

- R1 (parent R12) — Contrats de dépôt neutres et backend-agnostiques
- R2 (parent R13) — Patron offline-first & orchestrateur de sync

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - `FirebaseZRepositoryImpl<T>` + traduction `DataRequest→Filter`
  - `ZLocalStore` (Hive) + `ZRemoteStore`
  - Patron offline-first LWW + soft-delete + `ZSyncMeta`
  - `ZSyncOrchestrator`
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-5`.

Retrospective: epic-firestore-hors-ligne-retrospective.md
