---
type: "epic"
title: "Seams IA / communauté / examens (UI + ports)"
parent: "initiative-zcrud"
status: "done"
covers: ["R55", "R56", "R57", "R58"]
after: ["epic-donnees-hors-ligne"]
risk: "low"
---

# Seams IA / communauté / examens (UI + ports)

## Description

exposer tout l'app-specific derrière des ports neutres (`Either<ZFailure,T>`), jamais dans le cœur ; examens (UI+rappels), podcasts, communauté/partage en extension optionnelle activable.

## Outcome

Seams IA neutres (génération, explication, résumé, quota); Examens & rappels (UI); Podcasts (seam de génération); Communauté / partage optionnelle + modération.

## Requirements

- R1 (parent R55) — Seams IA neutres (génération, explication, résumé, quota)
- R2 (parent R56) — Examens & rappels (UI)
- R3 (parent R57) — Podcasts (seam de génération)
- R4 (parent R58) — Communauté / partage optionnelle + modération

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Seams IA neutres (génération, explication, résumé, quota)
  - Examens & rappels (UI)
  - Podcasts (seam de génération)
  - Communauté / partage optionnelle + modération
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-9`.

Retrospective: epic-ia-communaute-examens-retrospective.md
