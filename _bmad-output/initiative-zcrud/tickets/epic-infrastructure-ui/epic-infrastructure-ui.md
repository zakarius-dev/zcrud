---
type: "epic"
title: "Infrastructure UI transverse (responsive / navigation / ui-kit)"
parent: "initiative-zcrud"
status: "done"
covers: ["R127"]
after: []
risk: "low"
---

# Infrastructure UI transverse (responsive / navigation / ui-kit)

## Description

externaliser best-of-breed les trois capacités UI dupliquées des 4 apps en trois packages purs (`zcrud_responsive`, `zcrud_navigation`, `zcrud_ui_kit`, `publish_to: none`), poser la politique manquante de dérivation présentation↔breakpoint, et fournir un présentateur GetX de référence en binding — sans toucher aucune app (câblage in-place déféré, DW-EXUI-1).

## Outcome

Infrastructure UI transverse (responsive / navigation / ui-kit).

## Requirements

- R1 (parent R127) — Infrastructure UI transverse (responsive / navigation / ui-kit)

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - [TÊTE BLOQUANTE] Scaffolding `zcrud_responsive` + breakpoints purs (`ZBreakpoint`/`ZWindowSizeClass`/`ZBreakpointValue<T>`)
  - `ZResponsiveLayout` — trois builders (mobile / tablette / desktop) avec repli en cascade
  - `ZResponsiveGrid` + `computeCrossAxisCount` (best-of-breed, clamp ≥ 1, largeur locale, garde vide)
  - `ZEditionPresentation` + `ZPresentationPolicy` — le maillon manquant (breakpoint → mode)
  - Port `ZFormPresenter` (non-`sealed`) + `ZAdaptivePresenter` par défaut pur-Flutter
  - États de contenu (`ZContentState`) + `ZEmptyState`/`ZLoadingState`/`ZErrorState` + `ZConfirmDialog`
  - Port `ZToaster` + `ZToastSeverity` + implémentation par défaut ScaffoldMessenger
  - `ZDiscardChangesGuard` — garde anti-perte de saisie liée au dirty du `ZFormController`
  - `ZAlphabetIndexBar` + transitions de route RTL-aware
  - [BINDING] Présentateur GetX + toaster GetX dans `zcrud_get` (impls de port)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-ex-ui`.

Retrospective: epic-infrastructure-ui-retrospective.md
