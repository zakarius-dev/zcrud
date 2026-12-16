---
type: "epic"
title: "Champs natifs & câblage des satellites existants"
parent: "initiative-zcrud"
status: "done"
covers: ["R82", "R83", "R84", "R85", "R91", "R92", "R93", "R95", "R100", "R102", "R105", "R106", "R107", "R108", "R110", "R111", "R112", "R113", "R114"]
after: ["epic-fondations-formulaire"]
risk: "low"
---

# Champs natifs & câblage des satellites existants

## Description

Toute la surface MVP native/câblée en 2 livrables. **Story 2.1** touche la **présentation de
`zcrud_core`** (polish, **aucun** ajout structurel d'enum) — à séquencer après la story cœur 1.1, hors
de toute écriture cœur concurrente. **Story 2.2** est côté binding/satellites existants.

## Outcome

Texte, multiligne, mot de passe `[MVP]` `[Matrice #1, #2, #37]`; Numériques (number, integer, float) `[MVP]` `[Matrice #3, #4, #5]`; Booléen `[MVP]` `[Matrice #6]`; Date & heure `[MVP]` `[Matrice #7, #8]`; `rowChips` `[MVP]` `[Matrice #13]`; `tags` (saisie libre) `[MVP]` `[Matrice #14]`; `subItems` (mini-CRUD + réordonnancement) `[MVP]` `[Matrice #15]`; `dynamicItem` (sous-formulaire) `[MVP]` `[Matrice #16]`; `color` simple (+ roue HSV / opacité) `[MVP]` `[Matrice #28]`; `markdown` / `inlineMarkdown` / `richText` `[MVP]` `[Matrice #30, #31, #35]`; `phoneNumber` (câblage `zcrud_intl`) `[MVP]` `[Matrice #22]`; `country` (câblage `zcrud_intl`) `[MVP]` `[Matrice #23]`; `address` (câblage `zcrud_intl`) `[MVP]` `[Matrice #24]`; `location` `[MVP]` `[Matrice #20]`; `rating` `[MVP]` `[Matrice #25]`; `slider` `[MVP]` `[Matrice #26]`; `signature` `[MVP]` `[Matrice #27]`; `stepper` / sections `[MVP]` `[Matrice #36]`; Seams `hidden` / `widget` / `custom` `[MVP]` `[Matrice #38, #39, #40]`.

## Requirements

- R1 (parent R82) — Texte, multiligne, mot de passe `[MVP]` `[Matrice #1, #2, #37]`
- R2 (parent R83) — Numériques (number, integer, float) `[MVP]` `[Matrice #3, #4, #5]`
- R3 (parent R84) — Booléen `[MVP]` `[Matrice #6]`
- R4 (parent R85) — Date & heure `[MVP]` `[Matrice #7, #8]`
- R5 (parent R91) — `rowChips` `[MVP]` `[Matrice #13]`
- R6 (parent R92) — `tags` (saisie libre) `[MVP]` `[Matrice #14]`
- R7 (parent R93) — `subItems` (mini-CRUD + réordonnancement) `[MVP]` `[Matrice #15]`
- R8 (parent R95) — `dynamicItem` (sous-formulaire) `[MVP]` `[Matrice #16]`
- R9 (parent R100) — `color` simple (+ roue HSV / opacité) `[MVP]` `[Matrice #28]`
- R10 (parent R102) — `markdown` / `inlineMarkdown` / `richText` `[MVP]` `[Matrice #30, #31, #35]`
- R11 (parent R105) — `phoneNumber` (câblage `zcrud_intl`) `[MVP]` `[Matrice #22]`
- R12 (parent R106) — `country` (câblage `zcrud_intl`) `[MVP]` `[Matrice #23]`
- R13 (parent R107) — `address` (câblage `zcrud_intl`) `[MVP]` `[Matrice #24]`
- R14 (parent R108) — `location` `[MVP]` `[Matrice #20]`
- R15 (parent R110) — `rating` `[MVP]` `[Matrice #25]`
- R16 (parent R111) — `slider` `[MVP]` `[Matrice #26]`
- R17 (parent R112) — `signature` `[MVP]` `[Matrice #27]`
- R18 (parent R113) — `stepper` / sections `[MVP]` `[Matrice #36]`
- R19 (parent R114) — Seams `hidden` / `widget` / `custom` `[MVP]` `[Matrice #38, #39, #40]`

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Champs natifs de base & spécialisés (confirmés & polis)
  - Point de composition binding + câblage markdown / intl / geo
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-fp-2`.

Retrospective: epic-champs-natifs-retrospective.md (commune aux cinq épopées FP).
