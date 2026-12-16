---
type: "initiative"
title: "zcrud"
status: "in-progress"
sources: ["_bmad-output/initiative-zcrud/prd-zcrud-2026-07-09/prd-zcrud-2026-07-09.md", "_bmad-output/initiative-zcrud/prd-zcrud-form-parity-2026-07-18/prd-zcrud-form-parity-2026-07-18.md", "_bmad-output/initiative-zcrud/prd-zcrud-study-2026-07-12/prd-zcrud-study-2026-07-12.md", "_bmad-output/initiative-zcrud/prd-zcrud-study-ui-2026-07-16/prd-zcrud-study-ui-2026-07-16.md"]
companions: ["_bmad-output/initiative-zcrud/architecture-zcrud-2026-07-09/architecture-zcrud-2026-07-09.md", "_bmad-output/initiative-zcrud/architecture-zcrud-form-parity-2026-07-18/architecture-zcrud-form-parity-2026-07-18.md", "_bmad-output/initiative-zcrud/architecture-zcrud-study-2026-07-12/architecture-zcrud-study-2026-07-12.md", "_bmad-output/initiative-zcrud/architecture-zcrud-study-ui-2026-07-16/architecture-zcrud-study-ui-2026-07-16.md", "_bmad-output/initiative-zcrud/architecture-zcrud-ui-2026-07-16/architecture-zcrud-ui-2026-07-16.md"]
risk: "high"
---

# zcrud

## Description

Un modèle annoté alimente les formulaires et les listes Flutter des applications DODLP, Lex et IFFD. Les satellites apportent les champs spécialisés, la persistance, le contenu riche et les fonctions d’étude.

## Outcome

Les applications réutilisent le même schéma sans perdre le focus ni reconstruire le formulaire entier à chaque frappe.

## Requirements

- R1 (base · FR-1) — Édition d'un champ sans rebuild global
- R2 (base · FR-2) — Catalogue de types de champs de référence
- R3 (base · FR-3) — Sections, champs conditionnels, mode lecture, responsive
- R4 (base · FR-4) — Stepper multi-étapes fonctionnel
- R5 (base · FR-5) — Soumission et détection dirty
- R6 (base · FR-6) — Rendu liste/tableau dérivé du schéma
- R7 (base · FR-7) — Recherche, filtres, tri, pagination curseur
- R8 (base · FR-8) — Actions par ligne avec ACL, sélection, corbeille, export
- R9 (base · FR-9) — Génération à partir d'annotations
- R10 (base · FR-10) — Extension d'un modèle canonique par une app
- R11 (base · FR-11) — Adaptation d'un schéma existant (sans imposer de modèle)
- R12 (base · FR-12) — Contrats de dépôt neutres et backend-agnostiques
- R13 (base · FR-13) — Patron offline-first & orchestrateur de sync
- R14 (base · FR-14) — Édition et lecture Markdown riche
- R15 (base · FR-15) — Embeds LaTeX et tableaux
- R16 (base · FR-16) — Modèle et édition de flashcards canoniques
- R17 (base · FR-17) — Répétition espacée pluggable
- R18 (base · FR-18) — Organisation & sessions d'étude
- R19 (base · FR-19) — Affichage et édition de cartes mentales
- R20 (base · FR-20) — Champ géo/carte isolé
- R21 (base · FR-21) — Champs téléphone/pays/devise
- R22 (base · FR-22) — Injection & état multi-gestionnaire
- R23 (base · FR-23) — l10n injectable et RTL/a11y
- R24 (base · FR-26) — Thème & design-tokens injectables
- R25 (base · FR-24) — Importation sélective sans dépendances superflues
- R26 (base · FR-25) — Gate de compatibilité de résolution de dépendances
- R27 (study · FR-S1) — Remontée de `ZStudyFolder` vers `zcrud_study_kernel` (option A), acyclicité prouvée
- R28 (study · FR-S2) — Utilitaires domaine purs partagés
- R29 (study · FR-S3) — Réconciliation des métadonnées de sync (open question canonique #3)
- R30 (study · FR-S4) — Document d'étude + état de lecture
- R31 (study · FR-S5) — Note intelligente à contenu typé
- R32 (study · FR-S6) — Tags de flashcard first-class
- R33 (study · FR-S7) — Ordre de contenu de dossier
- R34 (study · FR-S8) — Annotation de document
- R35 (study · FR-S9) — Examen daté + rappels
- R36 (study · FR-S10) — Résultat de session + agrégation quotidienne
- R37 (study · FR-S11) — Podcast content-addressed
- R38 (study · FR-S12) — Dépôt d'étude générique
- R39 (study · FR-S13) — Helper offline-first + résolveur de chemins bi-topologie
- R40 (study · FR-S14) — Cascade de suppression déclarative bornée
- R41 (study · FR-S15) — Orchestrateur de sync paramétré
- R42 (study · FR-S16) — Compatibilité de sérialisation camelCase↔snake_case + `ZSyncMeta` additif
- R43 (study · FR-S17) — Convergence SM-2 vers une source unique
- R44 (study · FR-S18) — Runtime de session SRS en cycle (pur)
- R45 (study · FR-S19) — Runtimes cramming/liste (zéro écriture SM-2 par construction)
- R46 (study · FR-S20) — Examen blanc
- R47 (study · FR-S21) — Widgets qualité & progression (thème injecté)
- R48 (study · FR-S22) — Page « study tools » à apparence IFFD, rebuilds granulaires
- R49 (study · FR-S23) — Sections réordonnables, hub d'ajout, menu d'actions
- R50 (study · FR-S24) — Disponibilité progressive des éditeurs injectable
- R51 (study · FR-S25) — Édition/lecture de notes via `zcrud_markdown`
- R52 (study · FR-S26) — Intégration mindmap dans study-tools
- R53 (study · FR-S27) — UI de tags + intégrité référentielle
- R54 (study · FR-S28) — UI d'annotations accessible
- R55 (study · FR-S29) — Seams IA neutres (génération, explication, résumé, quota)
- R56 (study · FR-S30) — Examens & rappels (UI)
- R57 (study · FR-S31) — Podcasts (seam de génération)
- R58 (study · FR-S32) — Communauté / partage optionnelle + modération
- R59 (study · FR-S33) — Binding Riverpod (lex_douane)
- R60 (study · FR-S34) — Binding GetX + migration IFFD (données flat→canonique)
- R61 (study-ui · FR-SU1) — Carte de révision adaptative
- R62 (study-ui · FR-SU2) — Saisie interactive notée
- R63 (study-ui · FR-SU3) — Indices
- R64 (study-ui · FR-SU4) — Minuteur de réponse
- R65 (study-ui · FR-SU5) — Avance post-soumission
- R66 (study-ui · FR-SU6) — Pile de session swipeable
- R67 (study-ui · FR-SU7) — Modes de session
- R68 (study-ui · FR-SU8) — Écran de fin de session
- R69 (study-ui · FR-SU9) — Feedback pédagogique
- R70 (study-ui · FR-SU10) — Sélecteur de session
- R71 (study-ui · FR-SU11) — Streak quotidien canonique
- R72 (study-ui · FR-SU12) — Filtres test/examen
- R73 (study-ui · FR-SU13) — UI d'examen blanc
- R74 (study-ui · FR-SU14) — Liste de flashcards + filtres
- R75 (study-ui · FR-SU15) — Flux UI de génération IA
- R76 (study-ui · FR-SU16) — Gabarit PDF flashcards
- R77 (study-ui · FR-SU21) — Carte en lecture seule
- R78 (study-ui · FR-SU17) — Édition riche de nœud
- R79 (study-ui · FR-SU18) — Port de génération de mindmap
- R80 (study-ui · FR-SU19) — Capacité moteur de sélection et d'actions de lot
- R81 (study-ui · FR-SU20) — Multi-éditeur de flashcards
- R82 (form-parity · FR-1) — Texte, multiligne, mot de passe `[MVP]` `[Matrice #1, #2, #37]`
- R83 (form-parity · FR-2) — Numériques (number, integer, float) `[MVP]` `[Matrice #3, #4, #5]`
- R84 (form-parity · FR-3) — Booléen `[MVP]` `[Matrice #6]`
- R85 (form-parity · FR-4) — Date & heure `[MVP]` `[Matrice #7, #8]`
- R86 (form-parity · FR-5) — Champ `dateRange` `[MVP]` `[Matrice §2 P1 / hors-enum]`
- R87 (form-parity · FR-6) — `select` (choix unique, modal riche) `[Média-rich]` `[Matrice #9]`
- R88 (form-parity · FR-7) — `radio` (modal) `[Média-rich]` `[Matrice #10]`
- R89 (form-parity · FR-8) — `checkbox` / multiselect `[Média-rich]` `[Matrice #11]`
- R90 (form-parity · FR-9) — `relation` + CRUD inline `[Média-rich]` `[Matrice #12]`
- R91 (form-parity · FR-10) — `rowChips` `[MVP]` `[Matrice #13]`
- R92 (form-parity · FR-11) — `tags` (saisie libre) `[MVP]` `[Matrice #14]`
- R93 (form-parity · FR-12) — `subItems` (mini-CRUD + réordonnancement) `[MVP]` `[Matrice #15]`
- R94 (form-parity · FR-13) — `subItems` variante `itemsAreTags` `[Finitions]` `[Matrice #15b]`
- R95 (form-parity · FR-14) — `dynamicItem` (sous-formulaire) `[MVP]` `[Matrice #16]`
- R96 (form-parity · FR-15) — `file` (multi-sources + fichier avancé) `[Média-rich]` `[Matrice #17]`
- R97 (form-parity · FR-16) — `image` (galerie / caméra + recadrage) `[Média-rich]` `[Matrice #18]`
- R98 (form-parity · FR-17) — `document` (scan → PDF) `[Média-rich]` `[Matrice #19]`
- R99 (form-parity · FR-18) — Vignette vidéo `[Média-rich]` `[Matrice §média (video_thumbnail)]`
- R100 (form-parity · FR-19) — `color` simple (+ roue HSV / opacité) `[MVP]` `[Matrice #28]`
- R101 (form-parity · FR-20) — `color` multiple `[Média-rich]` `[Matrice #28b]`
- R102 (form-parity · FR-21) — `markdown` / `inlineMarkdown` / `richText` `[MVP]` `[Matrice #30, #31, #35]`
- R103 (form-parity · FR-22) — `html` / `inlineHtml` WYSIWYG (édition) `[Média-rich]` `[Matrice #32, #34]`
- R104 (form-parity · FR-23) — Rendu HTML natif (lecture) `[Média-rich]` `[Matrice #32b]`
- R105 (form-parity · FR-24) — `phoneNumber` (câblage `zcrud_intl`) `[MVP]` `[Matrice #22]`
- R106 (form-parity · FR-25) — `country` (câblage `zcrud_intl`) `[MVP]` `[Matrice #23]`
- R107 (form-parity · FR-26) — `address` (câblage `zcrud_intl`) `[MVP]` `[Matrice #24]`
- R108 (form-parity · FR-27) — `location` `[MVP]` `[Matrice #20]`
- R109 (form-parity · FR-28) — `geoArea` + UI style-picker fill/stroke `[Finitions]` `[Matrice #21]`
- R110 (form-parity · FR-29) — `rating` `[MVP]` `[Matrice #25]`
- R111 (form-parity · FR-30) — `slider` `[MVP]` `[Matrice #26]`
- R112 (form-parity · FR-31) — `signature` `[MVP]` `[Matrice #27]`
- R113 (form-parity · FR-32) — `stepper` / sections `[MVP]` `[Matrice #36]`
- R114 (form-parity · FR-33) — Seams `hidden` / `widget` / `custom` `[MVP]` `[Matrice #38, #39, #40]`
- R115 (form-parity · FR-34) — PIN `[Finitions]` `[Matrice §hors-enum (pinput)]`
- R116 (form-parity · FR-35) — Autocomplétion `[Finitions]` `[Matrice §hors-enum (autocomplete)]`
- R117 (form-parity · FR-36) — Table éditable `[Finitions]` `[Matrice §hors-enum (editable)]`
- R118 (form-parity · FR-37) — `icon` picker `[Finitions]` `[Matrice #29]`
- R119 (form-parity · FR-38) — Tokens de layout & 3 écarts d'aération `[MVP]` `[Matrice §aération]`
- R120 (form-parity · FR-39) — Harnais 6 formulaires dans `example/` `[MVP]` `[Matrice §5.2]`
- R121 (form-parity · FR-40) — Showcase tous types × variantes × états `[MVP]` `[Matrice §5.1]`
- R122 (Sprint 7) — Intégration DODLP (banc d'essai prioritaire)
- R123 (Sprint 8) — Intégration formulaires riches lex_douane_admin
- R124 (Sprint EX) — Démonstration des packages
- R125 (Sprint REL) — Distribution Git
- R126 (Sprint DP) — Parité migration DODLP (post-v1.x)
- R127 (Sprint EX-UI) — Infrastructure UI transverse (responsive / navigation / ui-kit)
- R128 (Sprint SUF) — Navigation et dossiers d’étude
- R129 (Sprint VIS) — Identité visuelle des cartes
- R130 (Sprint CHAT) — Conversation, diffusion et outils d’étude
- R131 (e1-5-revocation-cle-google-maps) — 🔴 Révocation de la clé Google Maps fuitée (immédiat, AD-12)
- R132 (es-1-4-gates-ci-extension) — Gates CI d'extension (anti-`reflectable`, secrets, codegen, compat de sérialisation)
- R133 (es-2-0-registry-decode-preserve-extra) — [TÊTE BLOQUANTE ES-2] `registry.decode` préserve `extra` (DW-ES14-1) — la voie registre cesse de détruire les clés métier inconnues
- R134 (es-2-2b-gardes-extra-systemiques) — [TÊTE BLOQUANTE] Gardes systémiques du slot `extra` — `copyWith` rouvre le filtre réservé (DW-ES22-3) + égalité superficielle (DW-ES22-4)
- R135 (es-3-0-registre-preserve-extension-immuabilite) — Le registre préserve l'extension typée + immuabilité PATRON des canaux Map/List
- R136 (es-4-0-plancher-gate-serialisation) — Plancher constant du gate de rétro-compat sérialisation
- R137 (su-1-socle-types-partages-gardes-slots) — Socle — types partagés, gardes et slots
- R138 (su-10-parcours-assemble-example) — Parcours assemblé dans l'app example
- R139 (fp-1-2-substrat-satellites-vendoring) — Substrat satellites — squelettes des 4 packages neufs + vendoring `awesome_select`

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Une frappe ne reconstruit que la tranche du champ modifié (SM-1).
- Un même schéma alimente la liste et le formulaire avec les adaptateurs des applications.
- Les tests de sérialisation et de compatibilité protègent les données et les consommateurs Git.
- Les reports côté applications et la révocation propriétaire sont documentés et suivis séparément.

## Boundaries

Les déploiements et les secrets des applications hôtes restent sous leur responsabilité.

## References

- prd-zcrud-2026-07-09 — _bmad-output/initiative-zcrud/prd-zcrud-2026-07-09/prd-zcrud-2026-07-09.md
- prd-zcrud-form-parity-2026-07-18 — _bmad-output/initiative-zcrud/prd-zcrud-form-parity-2026-07-18/prd-zcrud-form-parity-2026-07-18.md
- prd-zcrud-study-2026-07-12 — _bmad-output/initiative-zcrud/prd-zcrud-study-2026-07-12/prd-zcrud-study-2026-07-12.md
- prd-zcrud-study-ui-2026-07-16 — _bmad-output/initiative-zcrud/prd-zcrud-study-ui-2026-07-16/prd-zcrud-study-ui-2026-07-16.md
- architecture-zcrud-2026-07-09 — _bmad-output/initiative-zcrud/architecture-zcrud-2026-07-09/architecture-zcrud-2026-07-09.md
- architecture-zcrud-form-parity-2026-07-18 — _bmad-output/initiative-zcrud/architecture-zcrud-form-parity-2026-07-18/architecture-zcrud-form-parity-2026-07-18.md
- architecture-zcrud-study-2026-07-12 — _bmad-output/initiative-zcrud/architecture-zcrud-study-2026-07-12/architecture-zcrud-study-2026-07-12.md
- architecture-zcrud-study-ui-2026-07-16 — _bmad-output/initiative-zcrud/architecture-zcrud-study-ui-2026-07-16/architecture-zcrud-study-ui-2026-07-16.md
- architecture-zcrud-ui-2026-07-16 — _bmad-output/initiative-zcrud/architecture-zcrud-ui-2026-07-16/architecture-zcrud-ui-2026-07-16.md

## Notes

[Point de livraison à la v3.61.0](suivi-v3.61.0.md) · [Historique du sprint](archive-v6/sprint-status.yaml)

Les 121 premières exigences proviennent des PRD. Les suivantes identifient les ajouts du sprint sans numéro FR propre. Les états historiques ne certifient pas une nouvelle exécution des tests.

Dropped: R122, R123 — Les bindings ont été repris par ES-10 et ES-11. Les travaux propres aux applications restent identifiés dans les plans bloqués.
