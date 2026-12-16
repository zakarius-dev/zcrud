---
type: "epic"
title: "Satellites riches Média-rich (sélections · média · HTML · color multiple)"
parent: "initiative-zcrud"
status: "done"
covers: ["R87", "R88", "R89", "R90", "R96", "R97", "R98", "R99", "R101", "R103", "R104", "R120", "R121"]
after: ["epic-fondations-formulaire"]
risk: "low"
---

# Satellites riches Média-rich (sélections · média · HTML · color multiple)

## Description

Phase Média-rich. Dépend d'Epic 1 (seam `ZSelectPresenter` + vendor + squelettes). **Stories 4.1/4.2/4.3
sont des satellites disjoints parallélisables** (≤ 3 en vol, fichiers disjoints ; le regroupement s'est
fait DANS chaque satellite). **Story 4.4 écrit `zcrud_core`** — isolée, **CORE-SÉRIALISÉE**, jamais
noyée dans un satellite ; exécutée quand le cœur est au repos.

## Outcome

`select` (choix unique, modal riche) `[Média-rich]` `[Matrice #9]`; `radio` (modal) `[Média-rich]` `[Matrice #10]`; `checkbox` / multiselect `[Média-rich]` `[Matrice #11]`; `relation` + CRUD inline `[Média-rich]` `[Matrice #12]`; `file` (multi-sources + fichier avancé) `[Média-rich]` `[Matrice #17]`; `image` (galerie / caméra + recadrage) `[Média-rich]` `[Matrice #18]`; `document` (scan → PDF) `[Média-rich]` `[Matrice #19]`; Vignette vidéo `[Média-rich]` `[Matrice §média (video_thumbnail)]`; `color` multiple `[Média-rich]` `[Matrice #28b]`; `html` / `inlineHtml` WYSIWYG (édition) `[Média-rich]` `[Matrice #32, #34]`; Rendu HTML natif (lecture) `[Média-rich]` `[Matrice #32b]`; Harnais 6 formulaires dans `example/` `[MVP]` `[Matrice §5.2]`; Showcase tous types × variantes × états `[MVP]` `[Matrice §5.1]`.

## Requirements

- R1 (parent R87) — `select` (choix unique, modal riche) `[Média-rich]` `[Matrice #9]`
- R2 (parent R88) — `radio` (modal) `[Média-rich]` `[Matrice #10]`
- R3 (parent R89) — `checkbox` / multiselect `[Média-rich]` `[Matrice #11]`
- R4 (parent R90) — `relation` + CRUD inline `[Média-rich]` `[Matrice #12]`
- R5 (parent R96) — `file` (multi-sources + fichier avancé) `[Média-rich]` `[Matrice #17]`
- R6 (parent R97) — `image` (galerie / caméra + recadrage) `[Média-rich]` `[Matrice #18]`
- R7 (parent R98) — `document` (scan → PDF) `[Média-rich]` `[Matrice #19]`
- R8 (parent R99) — Vignette vidéo `[Média-rich]` `[Matrice §média (video_thumbnail)]`
- R9 (parent R101) — `color` multiple `[Média-rich]` `[Matrice #28b]`
- R10 (parent R103) — `html` / `inlineHtml` WYSIWYG (édition) `[Média-rich]` `[Matrice #32, #34]`
- R11 (parent R104) — Rendu HTML natif (lecture) `[Média-rich]` `[Matrice #32b]`
- R12 (parent R120) — Harnais 6 formulaires dans `example/` `[MVP]` `[Matrice §5.2]`
- R13 (parent R121) — Showcase tous types × variantes × états `[MVP]` `[Matrice §5.1]`

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Sélections riches complètes (`zcrud_select` + fork `awesome_select`)
  - Média & fichiers complets (`zcrud_media`)
  - HTML WYSIWYG complet (`zcrud_html`)
  - `ZColorConfig.multiple` natif au cœur
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-fp-4`.

Retrospective: epic-satellites-riches-retrospective.md (commune aux cinq épopées FP).
