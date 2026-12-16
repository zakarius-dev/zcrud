---
type: "epic"
title: "Parité migration DODLP (post-v1.x)"
parent: "initiative-zcrud"
status: "done"
covers: ["R126"]
after: ["epic-coeur-et-codegen", "epic-edition-granulaire", "epic-markdown", "epic-parite-dodlp-mvp", "epic-geo-intl-export"]
risk: "low"
---

# Parité migration DODLP (post-v1.x)

## Description

rendre la migration de DODLP sur zcrud **structurellement fidèle** (rien ne devient structurellement différent). **Source de vérité détaillée (comportements DODLP réels + gaps + actions) :** `docs/dodlp-edition-parity-gap.md` (matrice ≈117 features : 14 bloquants, ~24 majeurs).

## Outcome

Parité migration DODLP (post-v1.x).

## Requirements

- R1 (parent R126) — Parité migration DODLP (post-v1.x)

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - Layout & décoration de formulaire
  - `displayCondition` étendu
  - Rich-text : lecture seule + modes
  - Champ HTML + `ZHtmlCodec`
  - Relation dynamique `crudDataSelect`
  - `subItems` mode compact + dialog
  - Barre d'outils éditeur geo
  - Adresse String + Places
  - `StepperConfig` + steppers imbriqués
  - Dates : bornes + `dateTime`
  - Hint de persistance `timestamp`
  - Décoration de champ enrichie — leading/prefix/suffix + label requis + hint/helper (parité DODLP, M1 + M5 + M6)
  - Mode lecture dédié (fiche Card label/valeur + copie presse-papier) + `showIfNull` défaut inversé (parité DODLP — M3 + M4)
  - ACL édition étendu (parité DODLP, gap M7)
  - `select` modal/multi + choix dynamiques cross-champ + CRUD inline relation (parité DODLP — M8 + M22)
  - Validation — politique mot de passe paramétrable + validateurs « format seul » non bloquants (parité DODLP, gaps M10+M11)
  - Nombre devise/% + picker couleur enrichi (parité DODLP — M17 + M14)
  - ZSignatureCodec strokes ↔ PNG (parité DODLP — M15)
  - Sous-liste soft-delete/gabarits + item dynamique gabarits (parité DODLP — M18 + M19)
  - Validateur téléphone national paramétrable (parité DODLP, gap M9)
  - DP-21 — Geo : style des formes + polyline + holes/metadata (gap MAJEUR M13)
  - DP-22 — Rich-text : embed image/vidéo neutres + `ZRichTextToolbarConfig` granulaire
  - MIN-1 — Gaps MINEURS rich-text de parité DODLP (`zcrud_markdown`)
  - MIN-2 — Gaps MINEURS de parité DODLP (zcrud_core)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-dp`.

Retrospective: epic-parite-dodlp-retrospective.md
