---
type: "epic"
title: "Cœur : contrats, modèle canonique, codegen & bindings d'état"
parent: "initiative-zcrud"
status: "done"
covers: ["R1", "R9", "R10", "R11", "R12", "R22", "R23", "R24"]
after: ["epic-fondations-monorepo"]
risk: "low"
---

# Cœur : contrats, modèle canonique, codegen & bindings d'état

## Description

`zcrud_core` (contrats + `ZFormController` + seams) + `zcrud_annotations`/`zcrud_generator` + les bindings multi-gestionnaire.

## Outcome

Édition d'un champ sans rebuild global; Génération à partir d'annotations; Extension d'un modèle canonique par une app; Adaptation d'un schéma existant (sans imposer de modèle); Contrats de dépôt neutres et backend-agnostiques; Injection & état multi-gestionnaire; l10n injectable et RTL/a11y; Thème & design-tokens injectables.

## Requirements

- R1 (parent R1) — Édition d'un champ sans rebuild global
- R2 (parent R9) — Génération à partir d'annotations
- R3 (parent R10) — Extension d'un modèle canonique par une app
- R4 (parent R11) — Adaptation d'un schéma existant (sans imposer de modèle)
- R5 (parent R12) — Contrats de dépôt neutres et backend-agnostiques
- R6 (parent R22) — Injection & état multi-gestionnaire
- R7 (parent R23) — l10n injectable et RTL/a11y
- R8 (parent R24) — Thème & design-tokens injectables

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Contrats de base (ZEntity/ZNode/ZSyncable/ZFailure/ZSyncMeta)
  - Ports données (`ZRepository<T>`, `DataRequest`/`ZQuery` incl. curseur, `ZDataState`, `ZAcl`)
  - Registre & extensibilité (`ZcrudRegistry`/`ZTypeRegistry`/`ZSourceRegistry`)
  - Annotations (`@ZcrudModel`/`@ZcrudField`/`@ZcrudId`)
  - Générateur build_runner
  - Adaptateurs de schéma existant (`ZCodec`/`ReflectableCodec`/`JsonSerializableAdapter`)
  - Réactivité Flutter-native (`ZFormController`) + seams d'injection
  - l10n, thème & RTL injectables
  - Bindings multi-gestionnaire (`zcrud_riverpod`, `zcrud_get`, `zcrud_provider`)
  - Gate de test rétro-compatibilité de sérialisation (AD-10)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-2`.

Retrospective: epic-coeur-et-codegen-retrospective.md
