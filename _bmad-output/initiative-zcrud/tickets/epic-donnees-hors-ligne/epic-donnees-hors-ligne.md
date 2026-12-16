---
type: "epic"
title: "Ports & couche data offline-first bi-topologie"
parent: "initiative-zcrud"
status: "done"
covers: ["R38", "R39", "R40", "R41", "R42", "R135"]
after: ["epic-modeles-etude"]
risk: "low"
---

# Ports & couche data offline-first bi-topologie

## Description

factoriser le contrat de dépôt répété ~15× dans lex, réconcilier les deux topologies (flat IFFD / nested lex) par adapters, sans qu'aucun chemin/type backend ne fuie dans le domaine (AD-5/AD-11/AD-16).

## Outcome

Dépôt d'étude générique; Helper offline-first + résolveur de chemins bi-topologie; Cascade de suppression déclarative bornée; Orchestrateur de sync paramétré; Compatibilité de sérialisation camelCase↔snake_case + `ZSyncMeta` additif; Le registre préserve l'extension typée + immuabilité PATRON des canaux Map/List.

## Requirements

- R1 (parent R38) — Dépôt d'étude générique
- R2 (parent R39) — Helper offline-first + résolveur de chemins bi-topologie
- R3 (parent R40) — Cascade de suppression déclarative bornée
- R4 (parent R41) — Orchestrateur de sync paramétré
- R5 (parent R42) — Compatibilité de sérialisation camelCase↔snake_case + `ZSyncMeta` additif
- R6 (parent R135) — Le registre préserve l'extension typée + immuabilité PATRON des canaux Map/List

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Le registre préserve l'extension typée + immuabilité PATRON des canaux Map/List
  - Dépôt d'étude générique (`ZStudyRepository<T>`)
  - Helper offline-first + résolveur de chemins bi-topologie
  - Cascade de suppression déclarative bornée
  - Orchestrateur de sync paramétré
  - Compat de sérialisation camelCase↔snake_case + `ZSyncMeta` additif + gate CI
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-3`.

Retrospective: epic-donnees-hors-ligne-retrospective.md
