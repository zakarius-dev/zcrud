---
type: "epic"
title: "Domaine canonique éducatif + codegen"
parent: "initiative-zcrud"
status: "done"
covers: ["R30", "R31", "R32", "R33", "R34", "R35", "R36", "R37", "R133", "R134"]
after: ["epic-noyau-etude"]
risk: "low"
---

# Domaine canonique éducatif + codegen

## Description

porter les entités éducatives manquantes vers le canonique lex, chacune `@ZcrudModel`, désérialisation défensive, round-trip testé, `ZSyncMeta` hors-entité (AD-19).

## Outcome

Document d'étude + état de lecture; Note intelligente à contenu typé; Tags de flashcard first-class; Ordre de contenu de dossier; Annotation de document; Examen daté + rappels; Résultat de session + agrégation quotidienne; Podcast content-addressed; [TÊTE BLOQUANTE ES-2] `registry.decode` préserve `extra` (DW-ES14-1) — la voie registre cesse de détruire les clés métier inconnues; [TÊTE BLOQUANTE] Gardes systémiques du slot `extra` — `copyWith` rouvre le filtre réservé (DW-ES22-3) + égalité superficielle (DW-ES22-4).

## Requirements

- R1 (parent R30) — Document d'étude + état de lecture
- R2 (parent R31) — Note intelligente à contenu typé
- R3 (parent R32) — Tags de flashcard first-class
- R4 (parent R33) — Ordre de contenu de dossier
- R5 (parent R34) — Annotation de document
- R6 (parent R35) — Examen daté + rappels
- R7 (parent R36) — Résultat de session + agrégation quotidienne
- R8 (parent R37) — Podcast content-addressed
- R9 (parent R133) — [TÊTE BLOQUANTE ES-2] `registry.decode` préserve `extra` (DW-ES14-1) — la voie registre cesse de détruire les clés métier inconnues
- R10 (parent R134) — [TÊTE BLOQUANTE] Gardes systémiques du slot `extra` — `copyWith` rouvre le filtre réservé (DW-ES22-3) + égalité superficielle (DW-ES22-4)

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - [TÊTE BLOQUANTE ES-2] `registry.decode` préserve `extra` (DW-ES14-1) — la voie registre cesse de détruire les clés métier inconnues
  - Document d'étude + état de lecture personnel
  - Note intelligente à contenu typé (`ZSmartNote`)
  - [TÊTE BLOQUANTE] Gardes systémiques du slot `extra` — `copyWith` rouvre le filtre réservé (DW-ES22-3) + égalité superficielle (DW-ES22-4)
  - Tags de flashcard first-class (`ZFlashcardTag`/`ZSuggestedTag`)
  - Ordre de contenu de dossier (`ZFolderContentsOrder`)
  - Annotation de document (`ZDocumentAnnotation`/`ZAnnotationBounds`)
  - Examen daté + rappels (`ZExam`/`ZReminderTime`)
  - Résultat de session + agrégation quotidienne
  - Podcast content-addressed (`ZStudyPodcast`)
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-es-2`.

Retrospective: epic-modeles-etude-retrospective.md
