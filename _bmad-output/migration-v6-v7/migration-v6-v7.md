---
type: migration
title: "Migration de zcrud vers BMAD 7 et suivi à v3.61.0"
status: done
created: 2026-12-16
---

# Migration de zcrud vers BMAD 7

[Tableau au tag v3.61.0](../initiative-zcrud/suivi-v3.61.0.md) · [Registre des livraisons](../initiative-zcrud/livraisons.md) · [Contrôles](#contrôles)

## Décisions et périmètre

Les cinq volets du monorepo partagent le même sprint. L’initiative unique `initiative-zcrud` conserve les quatre PRD, les cinq architectures, les briefs, leurs annexes et toutes les versions datées. Aucun déplacement de `docs/` ni dépôt séparé. Copie vérifiée des 408 fichiers et de la configuration dans `.v6-v7-migration-backup-20261216-1415`, exclue de Git.

La présence de cinq fichiers epics.md, du sprint et des dossiers datés déclenche la migration Method 6 → 7. Aucun dossier de préversion. Le format cible inclut directement les sous-dossiers tickets/. Les sources historiques du suivi restent inchangées sous archive-v6/. Les plans reprennent les critères des épopées et les preuves existantes, sans inventer de révision de départ. Aucun travail en cours de développement ni en revue à terminer au préalable. Aucun fichier de story non commencée à replier.

Le sprint fait foi pour les états. Sur 196 entrées, 186 restent terminées, 3 remplacées sont retirées et 7 restent bloquées (six reports applicatifs et une action propriétaire). Les épopées 7 et 8 sont remplacées. Les identifiants composés E3-3b-1 à 3 deviennent 3b1 à 3b3 et les deux tickets MIN restent sous DP. Le dossier E3-3b commun reste une preuve partagée. La rétrospective FP commune accompagne les cinq épopées. Les critères de clôture reprennent les exigences et critères d’acceptation de chaque volet avec génération, analyse, tests et revue pour tout nouveau développement.

Le dossier autonome Lex CR-102/103 (v3.55.0) est dans backlog/ avec son plan terminé. Un registre séparé de livraisons relie les 153 tags et 193 commits de `f41acf2fd..v3.61.0` aux notes disponibles, sans créer de stories terminées par déduction. Les preuves de revue restent consultables dans l’initiative. Aucun fichier source sans destination.

Configuration personnelle active dans `_bmad/custom/config.user.toml` et sortie inchangée. Commits locaux BMAD par étape, y compris l’installation v7 précédente, sans les trois lockfiles Dart, sans publication. Les références externes restent inventoriées à part selon la règle de migration. Mise à jour approuvée et appliquée des consignes actives AGENTS.md et CLAUDE.md après migration pour éviter le retour au sprint archivé.

## Entrées et plans

| Épopée | ID | Clé historique | État cible | Dossier d’origine |
|---|---|---|---|---|
| epic-fondations-monorepo | 1 | e1-1-workspace-melos-resolution-workspace | done | présent |
| epic-fondations-monorepo | 2 | e1-2-squelettes-packages-api-barrel | done | présent |
| epic-fondations-monorepo | 3 | e1-3-lint-analyse-build-runner-gates-ci | done | présent |
| epic-fondations-monorepo | 4 | e1-4-gate-compatibilite-dependances | done | présent |
| epic-fondations-monorepo | 5 | e1-5-revocation-cle-google-maps | blocked | présent |
| epic-coeur-et-codegen | 1 | e2-1-contrats-de-base | done | présent |
| epic-coeur-et-codegen | 2 | e2-2-ports-donnees | done | présent |
| epic-coeur-et-codegen | 3 | e2-3-registre-extensibilite | done | présent |
| epic-coeur-et-codegen | 4 | e2-4-annotations | done | présent |
| epic-coeur-et-codegen | 5 | e2-5-generateur-build-runner | done | présent |
| epic-coeur-et-codegen | 6 | e2-6-adaptateurs-schema-existant | done | présent |
| epic-coeur-et-codegen | 7 | e2-7-reactivite-flutter-native | done | présent |
| epic-coeur-et-codegen | 8 | e2-8-l10n-theme-rtl-injectables | done | présent |
| epic-coeur-et-codegen | 9 | e2-9-bindings-multi-gestionnaire | done | présent |
| epic-coeur-et-codegen | 10 | e2-10-gate-retro-compatibilite-serialisation | done | présent |
| epic-edition-granulaire | 1 | e3-1-rendu-champ-tranche | done | présent |
| epic-edition-granulaire | 2 | e3-2-controllers-keys-stables | done | présent |
| epic-edition-granulaire | 3a | e3-3a-dispatcher-familles-base | done | présent |
| epic-edition-granulaire | 3b1 | e3-3b-1-registre-widgets-feuilles-simples | done | plan minimal ou preuve partagée |
| epic-edition-granulaire | 3b2 | e3-3b-2-sous-listes-mini-crud | done | plan minimal ou preuve partagée |
| epic-edition-granulaire | 3b3 | e3-3b-3-signature-widget-libre | done | plan minimal ou preuve partagée |
| epic-edition-granulaire | 3c | e3-3c-champ-fichier-image-document | done | présent |
| epic-edition-granulaire | 4 | e3-4-sections-conditionnels-lecture-grille | done | présent |
| epic-edition-granulaire | 5 | e3-5-stepper-multi-etapes | done | présent |
| epic-edition-granulaire | 6 | e3-6-soumission-create-update-dirty | done | présent |
| epic-liste-dynamique | 1 | e4-1-zlistrenderer-sfdatagrid | done | présent |
| epic-liste-dynamique | 2 | e4-2-colonnes-derivees-vues-etats | done | présent |
| epic-liste-dynamique | 3 | e4-3-recherche-filtres-tri-pagination | done | présent |
| epic-liste-dynamique | 4 | e4-4-actions-ligne-zacl-selection-corbeille | done | présent |
| epic-liste-dynamique | 5 | e4-5-sous-listes-relations-onglets | done | présent |
| epic-firestore-hors-ligne | 1 | e5-1-firebase-zrepository-impl | done | présent |
| epic-firestore-hors-ligne | 2 | e5-2-zlocalstore-zremotestore | done | présent |
| epic-firestore-hors-ligne | 3 | e5-3-offline-first-lww-soft-delete | done | présent |
| epic-firestore-hors-ligne | 4 | e5-4-zsyncorchestrator | done | présent |
| epic-markdown | 1 | e6-1-editeur-quill-richtext-isole | done | présent |
| epic-markdown | 2 | e6-2-zcodec-pluggable | done | présent |
| epic-markdown | 3 | e6-3-embed-latex | done | présent |
| epic-markdown | 4 | e6-4-embed-tableau | done | présent |
| epic-parite-dodlp-mvp | 1 | e11a-1-zcrud-geo-champ-geo-carte | done | présent |
| epic-parite-dodlp-mvp | 2 | e11a-2-zcrud-intl-telephone-pays-adresse | done | présent |
| epic-parite-dodlp-mvp | 3 | e11a-3-zcrud-export-datagrid-excel-pdf | done | présent |
| epic-integration-dodlp | 1 | e7-1-binding-zcrud-get-zcrudscope | dropped | plan minimal ou preuve partagée |
| epic-integration-dodlp | 2 | e7-2-reflectablecodec-zcrudregistry-bootstrap | blocked | plan minimal ou preuve partagée |
| epic-integration-dodlp | 3 | e7-3-migration-ecrans-generiques-imports | blocked | plan minimal ou preuve partagée |
| epic-integration-dodlp | 4 | e7-4-verification-parite | blocked | plan minimal ou preuve partagée |
| epic-integration-lex | 1 | e8-1-binding-zcrud-riverpod-adaptateur | dropped | plan minimal ou preuve partagée |
| epic-integration-lex | 2 | e8-2-migration-ecrans-admin | blocked | plan minimal ou preuve partagée |
| epic-integration-lex | 3 | e8-3-non-regression-resolution-contraintes | blocked | plan minimal ou preuve partagée |
| epic-flashcards | 1 | e9-1-zflashcard-zchoice-type-provenance | done | présent |
| epic-flashcards | 2 | e9-2-srs-pluggable-zsrsscheduler | done | présent |
| epic-flashcards | 3 | e9-3-dossiers-sessions-etude | done | présent |
| epic-flashcards | 4 | e9-4-depot-offline-first-invariant-srs | done | présent |
| epic-flashcards | 5 | e9-5-edition-widgets-additifs | done | présent |
| epic-mindmaps | 1 | e10-1-zmindmapnode-treeops | done | présent |
| epic-mindmaps | 2 | e10-2-zmindmapview-graphite | done | présent |
| epic-mindmaps | 3 | e10-3-editeur-outline-corrige | done | présent |
| epic-geo-intl-export | 1 | e11b-1-zcrud-geo-complet | done | présent |
| epic-geo-intl-export | 2 | e11b-2-zcrud-intl-complet | done | présent |
| epic-geo-intl-export | 3 | e11b-3-zcrud-export-complet | done | présent |
| epic-demonstration | 1 | ex-1-scaffold-edition-demo | done | présent |
| epic-demonstration | 2 | ex-2-list-demo | done | présent |
| epic-demonstration | 3 | ex-3-reste-features-demo | done | présent |
| epic-distribution-git | 1 | rel-1-prep-packages-publiables | done | présent |
| epic-distribution-git | 2 | rel-2-dry-run-et-publication | done | plan minimal ou preuve partagée |
| epic-parite-dodlp | 1 | dp-1-layout-fieldsize-decoration | done | présent |
| epic-parite-dodlp | 2 | dp-2-displaycondition-etendu | done | présent |
| epic-parite-dodlp | 3 | dp-3-richtext-lecture-seule-modes | done | présent |
| epic-parite-dodlp | 4 | dp-4-champ-html-codec | done | présent |
| epic-parite-dodlp | 5 | dp-5-relation-dynamique-cruddataselect | done | présent |
| epic-parite-dodlp | 6 | dp-6-subitems-compact-dialog | done | présent |
| epic-parite-dodlp | 7 | dp-7-geo-editor-toolbar | done | présent |
| epic-parite-dodlp | 8 | dp-8-adresse-string-places | done | présent |
| epic-parite-dodlp | 9 | dp-9-stepperconfig-imbrique | done | présent |
| epic-parite-dodlp | 10 | dp-10-dates-bornes-datetime | done | présent |
| epic-parite-dodlp | 11 | dp-11-timestamp-persistance-hint | done | présent |
| epic-parite-dodlp | 12 | dp-12-decoration-champ-leading-suffix-label-hint | done | présent |
| epic-parite-dodlp | 13 | dp-13-mode-lecture-fiche-showifnull | done | présent |
| epic-parite-dodlp | 14 | dp-14-acl-edition-etendu | done | présent |
| epic-parite-dodlp | 15 | dp-15-select-modal-multi-crud-choix-dynamiques | done | présent |
| epic-parite-dodlp | 16 | dp-16-validation-password-format-seul | done | présent |
| epic-parite-dodlp | 17 | dp-17-number-devise-color-picker | done | présent |
| epic-parite-dodlp | 18 | dp-18-signature-codec-png | done | présent |
| epic-parite-dodlp | 19 | dp-19-subitems-restore-dynamicitem-gabarits | done | présent |
| epic-parite-dodlp | 20 | dp-20-validateur-telephone-national | done | présent |
| epic-parite-dodlp | 21 | dp-21-geo-formes-polyline-style-metadata | done | présent |
| epic-parite-dodlp | 22 | dp-22-markdown-embed-image-video-toolbar | done | présent |
| epic-parite-dodlp | min1 | min-1-markdown-mineurs | done | présent |
| epic-parite-dodlp | min2 | min-2-core-mineurs | done | présent |
| epic-noyau-etude | 1 | es-1-1-remontee-zstudyfolder-kernel | done | présent |
| epic-noyau-etude | 2 | es-1-2-utilitaires-domaine-purs | done | présent |
| epic-noyau-etude | 3 | es-1-3-reconciliation-zsyncmeta | done | présent |
| epic-noyau-etude | 4 | es-1-4-gates-ci-extension | done | présent |
| epic-modeles-etude | 0 | es-2-0-registry-decode-preserve-extra | done | présent |
| epic-modeles-etude | 1 | es-2-1-document-etat-lecture | done | présent |
| epic-modeles-etude | 2 | es-2-2-note-intelligente-contenu-type | done | présent |
| epic-modeles-etude | 2b | es-2-2b-gardes-extra-systemiques | done | présent |
| epic-modeles-etude | 3 | es-2-3-tags-flashcard-first-class | done | présent |
| epic-modeles-etude | 4 | es-2-4-ordre-contenu-dossier | done | présent |
| epic-modeles-etude | 5 | es-2-5-annotation-document | done | présent |
| epic-modeles-etude | 6 | es-2-6-examen-date-rappels | done | présent |
| epic-modeles-etude | 7 | es-2-7-resultat-session-agregation-quotidienne | done | présent |
| epic-modeles-etude | 8 | es-2-8-podcast-content-addressed | done | présent |
| epic-donnees-hors-ligne | 0 | es-3-0-registre-preserve-extension-immuabilite | done | présent |
| epic-donnees-hors-ligne | 1 | es-3-1-depot-etude-generique | done | présent |
| epic-donnees-hors-ligne | 2 | es-3-2-helper-offline-first-path-resolver | done | présent |
| epic-donnees-hors-ligne | 3 | es-3-3-cascade-suppression-declarative-bornee | done | présent |
| epic-donnees-hors-ligne | 4 | es-3-4-orchestrateur-sync-parametre | done | présent |
| epic-donnees-hors-ligne | 5 | es-3-5-compat-serialisation-camelcase-snake | done | présent |
| epic-session-et-srs | 0 | es-4-0-plancher-gate-serialisation | done | présent |
| epic-session-et-srs | 1 | es-4-1-convergence-sm2-tests-contrat | done | présent |
| epic-session-et-srs | 2 | es-4-2-runtime-session-srs-cycle | done | présent |
| epic-session-et-srs | 3 | es-4-3-runtimes-cramming-liste | done | présent |
| epic-session-et-srs | 4 | es-4-4-examen-blanc-session-engine | done | présent |
| epic-session-et-srs | 5 | es-4-5-widgets-qualite-progression | done | présent |
| epic-outils-etude | 1 | es-5-1-decomposabilite-layout-golden | done | présent |
| epic-outils-etude | 2 | es-5-2-zstudytoolspage-scoping-isole-sm1 | done | présent |
| epic-outils-etude | 3 | es-5-3-sections-reordonnables-hub-menu | done | présent |
| epic-outils-etude | 4 | es-5-4-feature-availability-injectable | done | présent |
| epic-notes-markdown | 1 | es-6-1-edition-lecture-notes-markdown | done | présent |
| epic-notes-markdown | 2 | es-6-2-migration-tables-markdown-sticky-notes | done | présent |
| epic-integration-mindmap | 1 | es-7-1-integration-mindmap-study-tools | done | présent |
| epic-integration-mindmap | 2 | es-7-2-comblement-ecarts-mindmap-richtext | done | présent |
| epic-tags-annotations | 1 | es-8-1-ui-tags-integrite-referentielle | done | présent |
| epic-tags-annotations | 2 | es-8-2-ui-annotations-accessible-wcag | done | présent |
| epic-ia-communaute-examens | 1 | es-9-1-seams-ia-neutres | done | présent |
| epic-ia-communaute-examens | 2 | es-9-2-examens-rappels-ui | done | présent |
| epic-ia-communaute-examens | 3 | es-9-3-podcasts-seam-generation | done | présent |
| epic-ia-communaute-examens | 4 | es-9-4-communaute-partage-optionnelle-moderation | done | présent |
| epic-binding-riverpod | 1 | es-10-1-providers-riverpod-egalite-config | done | présent |
| epic-binding-riverpod | 2 | es-10-2-integration-lex-douane-repo-par-repo | done | présent |
| epic-binding-get | 1 | es-11-1-binding-getx-zcrud-study | done | présent |
| epic-binding-get | 2 | es-11-2-migration-donnees-iffd-flat-canonique | done | présent |
| epic-binding-get | 3 | es-11-3-suppression-data-crud-legacy-god-controller | blocked | plan minimal ou preuve partagée |
| epic-infrastructure-ui | 1 | ex-ui-1-scaffolding-responsive-breakpoints | done | présent |
| epic-infrastructure-ui | 2 | ex-ui-2-responsive-layout | done | présent |
| epic-infrastructure-ui | 3 | ex-ui-3-responsive-grid-compute-cross-axis-count | done | présent |
| epic-infrastructure-ui | 4 | ex-ui-4-responsive-form-row-col-12 | dropped | plan minimal ou preuve partagée |
| epic-infrastructure-ui | 5 | ex-ui-5-edition-presentation-policy | done | présent |
| epic-infrastructure-ui | 6 | ex-ui-6-form-presenter-adaptive-presenter | done | présent |
| epic-infrastructure-ui | 7 | ex-ui-7-content-state-confirm-dialog | done | présent |
| epic-infrastructure-ui | 8 | ex-ui-8-toaster-port-severity | done | présent |
| epic-infrastructure-ui | 9 | ex-ui-9-discard-changes-guard | done | présent |
| epic-infrastructure-ui | 10 | ex-ui-10-alphabet-index-bar-transitions | done | présent |
| epic-infrastructure-ui | 11 | ex-ui-11-binding-getx-presenter-toaster | done | présent |
| epic-interface-etude | 1 | su-1-socle-types-partages-gardes-slots | done | présent |
| epic-interface-etude | 2 | su-2-carte-revision-adaptative | done | présent |
| epic-interface-etude | 3 | su-3-saisie-notee-indices-minuteur-avance | done | présent |
| epic-interface-etude | 4 | su-4-pile-swipeable-modes | done | présent |
| epic-interface-etude | 5 | su-5-ecran-fin-feedback-pedagogique | done | présent |
| epic-interface-etude | 6 | su-6-selecteur-streak-filtres | done | présent |
| epic-interface-etude | 7 | su-7-ui-examen-blanc | done | présent |
| epic-interface-etude | 8 | su-8-liste-filtres-ordre-manuel | done | présent |
| epic-interface-etude | 9 | su-9-flux-generation-ia | done | présent |
| epic-interface-etude | 10 | su-10-parcours-assemble-example | done | présent |
| epic-interface-etude | 11 | su-11-gabarit-pdf-export-ui | done | présent |
| epic-interface-etude | 12 | su-12-mindmap-edition-riche-port-generation | done | présent |
| epic-edition-multiple | 1 | me-1-capacite-moteur-selection-actions-lot | done | présent |
| epic-edition-multiple | 2 | me-2-multi-editeur-flashcards | done | présent |
| epic-edition-multiple | 3 | me-3-branchement-selection-liste-flashcards | done | présent |
| epic-fondations-formulaire | 1 | fp-1-1-seams-types-coeur-mvp | done | présent |
| epic-fondations-formulaire | 2 | fp-1-2-substrat-satellites-vendoring | done | présent |
| epic-champs-natifs | 1 | fp-2-1-champs-natifs-base-specialises | done | présent |
| epic-champs-natifs | 2 | fp-2-2-composition-binding-cablage | done | présent |
| epic-preuve-de-parite | 1 | fp-3-1-preuve-mvp-showcase-harnais | done | présent |
| epic-preuve-de-parite | 2 | fp-3-2-parite-totale-consolidation | done | présent |
| epic-satellites-riches | 1 | fp-4-1-selections-riches-awesome-select | done | présent |
| epic-satellites-riches | 2 | fp-4-2-media-fichiers | done | présent |
| epic-satellites-riches | 3 | fp-4-3-html-wysiwyg | done | présent |
| epic-satellites-riches | 4 | fp-4-4-color-multiple-coeur | done | présent |
| epic-finitions-formulaire | 1 | fp-5-1-additions-coeur-finitions | done | présent |
| epic-finitions-formulaire | 2 | fp-5-2-champs-extras | done | présent |
| epic-finitions-formulaire | 3 | fp-5-3-geoarea-style-picker | done | présent |
| epic-dossiers | 1 | suf-1-page-shell-searchable-appbar | done | présent |
| epic-dossiers | 2 | suf-2-carte-dossier | done | présent |
| epic-dossiers | 3 | suf-3-page-detail-dossier-sous-dossiers-adaptatifs | done | présent |
| epic-dossiers | 4 | suf-4-audit-session-demo-assemblee | done | présent |
| epic-identite-visuelle | 1 | vis-1-tokens-look-couture-degrade | done | présent |
| epic-identite-visuelle | 2 | vis-2-carte-dossier-accent-badges | done | présent |
| epic-identite-visuelle | 3 | vis-3-degrades-type-question | done | présent |
| epic-identite-visuelle | 4 | vis-4-celebration-preset-demo | done | présent |
| epic-chat | 0 | chat-0-modele-conversation-neutre | done | présent |
| epic-chat | 0r | chat-0r-relocalisation-kernel | done | plan minimal ou preuve partagée |
| epic-chat | 0b | chat-0b-contrat-action-message | done | présent |
| epic-chat | 1 | chat-1-ports-ia | done | plan minimal ou preuve partagée |
| epic-chat | 1b | chat-1b-reprise-et-effort | done | plan minimal ou preuve partagée |
| epic-chat | 2 | chat-2-controller | done | plan minimal ou preuve partagée |
| epic-chat | 3 | chat-3-rendu-neutre | done | plan minimal ou preuve partagée |
| epic-chat | 4 | chat-4-menu-decouple | done | plan minimal ou preuve partagée |
| epic-chat | 3b | chat-3b-seam-conversation | done | plan minimal ou preuve partagée |
| epic-chat | 4b | chat-4b-migration-menu | done | plan minimal ou preuve partagée |
| epic-chat | 5 | chat-5-attachments-export | done | plan minimal ou preuve partagée |
| epic-chat | 6 | chat-6-adapter-syncfusion | done | plan minimal ou preuve partagée |
| epic-chat | 7 | chat-7-rag-confiance-configuration | done | plan minimal ou preuve partagée |
| epic-chat | 8 | chat-8-conversation-vers-srs | done | plan minimal ou preuve partagée |
| epic-chat | 9 | chat-9-rendu-enrichi-diffusion | done | plan minimal ou preuve partagée |
| epic-chat | 10 | chat-10-saisie-assistee | done | plan minimal ou preuve partagée |

## Inventaire des déplacements

Chemins relatifs à la racine du dépôt au moment de la sauvegarde.

- `_bmad-output/implementation-artifacts/code-review-cr-102-103.md` → `_bmad-output/initiative-zcrud/revues/code-review-cr-102-103.md`
- `_bmad-output/implementation-artifacts/spec-cr-102-103-release.md` → `_bmad-output/backlog/story-cr-102-103-release-plan.md`
- `_bmad-output/implementation-artifacts/sprint-status.yaml` → `_bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml`
- `_bmad-output/implementation-artifacts/stories/chat-0-modele-conversation-neutre.md` → `_bmad-output/initiative-zcrud/tickets/epic-chat/tickets/story-chat-0-modele-conversation-neutre-plan.md`
- `_bmad-output/implementation-artifacts/stories/chat-0b-contrat-action-message.md` → `_bmad-output/initiative-zcrud/tickets/epic-chat/tickets/story-chat-0b-contrat-action-message-plan.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-10.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-10.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-11.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-11.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-6.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-6.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-7.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-7.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-8.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-8.md`
- `_bmad-output/implementation-artifacts/stories/code-review-dp-9.md` → `_bmad-output/initiative-zcrud/revues/code-review-dp-9.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e1-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e1-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e1-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e1-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e1-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e1-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e1-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-e1-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e1-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-e1-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e10-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e10-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e10-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e10-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e10-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e10-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e11a-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e11a-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e11a-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e11a-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e11a-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e11a-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e11b-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e11b-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e11b-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e11b-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e11b-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e11b-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-10.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-10.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-6.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-6.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-7.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-7.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-8.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-8.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e2-9.md` → `_bmad-output/initiative-zcrud/revues/code-review-e2-9.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-3a.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-3a.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-3b-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-3b-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-3b-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-3b-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-3b-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-3b-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-3c.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-3c.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e3-6.md` → `_bmad-output/initiative-zcrud/revues/code-review-e3-6.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e4-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e4-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e4-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e4-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e4-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e4-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e4-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-e4-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e4-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-e4-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e5-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e5-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e5-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e5-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e5-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e5-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e5-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-e5-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e6-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e6-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e6-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e6-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e6-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e6-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e6-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-e6-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e9-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-e9-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e9-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-e9-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e9-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-e9-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e9-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-e9-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-e9-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-e9-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-chat-a11y-l10n.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-chat-a11y-l10n.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-chat-adversariale.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-chat-adversariale.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-chat-conformite-ad.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-chat-conformite-ad.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-chat-tests-porteurs.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-chat-tests-porteurs.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-suf-a11y-rtl.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-suf-a11y-rtl.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-suf-adversariale.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-suf-adversariale.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-suf-conformite-ad.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-suf-conformite-ad.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-suf-l10n-theme.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-suf-l10n-theme.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-suf-realite-code.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-suf-realite-code.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-suf-sm1-perf.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-suf-sm1-perf.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-suf-tests-porteurs.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-suf-tests-porteurs.md`
- `_bmad-output/implementation-artifacts/stories/code-review-epic-vis.md` → `_bmad-output/initiative-zcrud/revues/code-review-epic-vis.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-1-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-1-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-1-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-1-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-1-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-1-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-1-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-1-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-10-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-10-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-10-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-10-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-11-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-11-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-11-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-11-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-0.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-0.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-2b.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-2b.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-6.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-6.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-7.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-7.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-2-8.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-2-8.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-3-0.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-3-0.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-3-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-3-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-3-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-3-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-3-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-3-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-3-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-3-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-3-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-3-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-4-0.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-4-0.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-4-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-4-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-4-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-4-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-4-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-4-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-4-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-4-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-4-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-4-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-5-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-5-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-5-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-5-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-5-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-5-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-5-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-5-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-6-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-6-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-6-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-6-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-7-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-7-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-7-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-7-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-8-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-8-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-8-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-8-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-9-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-9-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-9-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-9-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-9-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-9-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-es-9-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-es-9-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-10.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-10.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-11.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-11.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-3-ac9.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-3-ac9.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-6.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-6.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-7.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-7.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-8.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-8.md`
- `_bmad-output/implementation-artifacts/stories/code-review-ex-ui-9.md` → `_bmad-output/initiative-zcrud/revues/code-review-ex-ui-9.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-1-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-1-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-1-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-1-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-2-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-2-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-2-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-2-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-3-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-3-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-3-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-3-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-4-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-4-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-4-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-4-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-4-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-4-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-4-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-4-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-5-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-5-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-5-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-5-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-fp-5-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-fp-5-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-majeurs-A.md` → `_bmad-output/initiative-zcrud/revues/code-review-majeurs-A.md`
- `_bmad-output/implementation-artifacts/stories/code-review-majeurs-B.md` → `_bmad-output/initiative-zcrud/revues/code-review-majeurs-B.md`
- `_bmad-output/implementation-artifacts/stories/code-review-me-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-me-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-me-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-me-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-me-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-me-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-mineurs.md` → `_bmad-output/initiative-zcrud/revues/code-review-mineurs.md`
- `_bmad-output/implementation-artifacts/stories/code-review-rel-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-rel-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-1.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-1.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-10.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-10.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-2.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-2.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-3.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-3.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-4.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-4.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-5.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-5.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-6.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-6.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-7.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-7.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-8.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-8.md`
- `_bmad-output/implementation-artifacts/stories/code-review-su-9.md` → `_bmad-output/initiative-zcrud/revues/code-review-su-9.md`
- `_bmad-output/implementation-artifacts/stories/dp-1-layout-fieldsize-decoration.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-1-layout-fieldsize-decoration-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-10-dates-bornes-datetime.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-10-dates-bornes-datetime-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-11-timestamp-persistance-hint.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-11-timestamp-persistance-hint-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-12-decoration-champ-leading-suffix-label-hint.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-12-decoration-champ-leading-suffix-label-hint-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-13-mode-lecture-fiche-showifnull.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-13-mode-lecture-fiche-showifnull-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-14-acl-edition-etendu.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-14-acl-edition-etendu-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-15-select-modal-multi-crud-choix-dynamiques.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-15-select-modal-multi-crud-choix-dynamiques-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-16-validation-password-format-seul.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-16-validation-password-format-seul-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-17-number-devise-pourcentage-color-picker.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-17-number-devise-color-picker-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-18-signature-codec-strokes-png.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-18-signature-codec-png-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-19-sublist-softdelete-templates-dynamicitem.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-19-subitems-restore-dynamicitem-gabarits-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-2-displaycondition-etendu.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-2-displaycondition-etendu-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-20-validateur-telephone-national.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-20-validateur-telephone-national-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-21-geo-formes-polyline-style-metadata.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-21-geo-formes-polyline-style-metadata-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-22-markdown-embed-image-video-toolbar.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-22-markdown-embed-image-video-toolbar-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-3-richtext-lecture-seule-modes.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-3-richtext-lecture-seule-modes-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-4-champ-html-codec.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-4-champ-html-codec-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-5-relation-dynamique-cruddataselect.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-5-relation-dynamique-cruddataselect-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-6-subitems-compact-dialog.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-6-subitems-compact-dialog-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-7-geo-editor-toolbar.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-7-geo-editor-toolbar-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-8-adresse-string-places.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-8-adresse-string-places-plan.md`
- `_bmad-output/implementation-artifacts/stories/dp-9-stepperconfig-imbrique.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-dp-9-stepperconfig-imbrique-plan.md`
- `_bmad-output/implementation-artifacts/stories/e1-1-workspace-melos-resolution-workspace.md` → `_bmad-output/initiative-zcrud/tickets/epic-fondations-monorepo/tickets/story-e1-1-workspace-melos-resolution-workspace-plan.md`
- `_bmad-output/implementation-artifacts/stories/e1-2-squelettes-packages-api-barrel.md` → `_bmad-output/initiative-zcrud/tickets/epic-fondations-monorepo/tickets/story-e1-2-squelettes-packages-api-barrel-plan.md`
- `_bmad-output/implementation-artifacts/stories/e1-3-lint-analyse-build-runner-gates-ci.md` → `_bmad-output/initiative-zcrud/tickets/epic-fondations-monorepo/tickets/story-e1-3-lint-analyse-build-runner-gates-ci-plan.md`
- `_bmad-output/implementation-artifacts/stories/e1-4-gate-compatibilite-dependances.md` → `_bmad-output/initiative-zcrud/tickets/epic-fondations-monorepo/tickets/story-e1-4-gate-compatibilite-dependances-plan.md`
- `_bmad-output/implementation-artifacts/stories/e1-5-revocation-cle-google-maps.md` → `_bmad-output/initiative-zcrud/tickets/epic-fondations-monorepo/tickets/story-e1-5-revocation-cle-google-maps-plan.md`
- `_bmad-output/implementation-artifacts/stories/e10-1-zmindmapnode-treeops.md` → `_bmad-output/initiative-zcrud/tickets/epic-mindmaps/tickets/story-e10-1-zmindmapnode-treeops-plan.md`
- `_bmad-output/implementation-artifacts/stories/e10-2-zmindmapview-graphite.md` → `_bmad-output/initiative-zcrud/tickets/epic-mindmaps/tickets/story-e10-2-zmindmapview-graphite-plan.md`
- `_bmad-output/implementation-artifacts/stories/e10-3-editeur-outline-corrige.md` → `_bmad-output/initiative-zcrud/tickets/epic-mindmaps/tickets/story-e10-3-editeur-outline-corrige-plan.md`
- `_bmad-output/implementation-artifacts/stories/e11a-1-zcrud-geo-champ-geo-carte.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp-mvp/tickets/story-e11a-1-zcrud-geo-champ-geo-carte-plan.md`
- `_bmad-output/implementation-artifacts/stories/e11a-2-zcrud-intl-telephone-pays-adresse.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp-mvp/tickets/story-e11a-2-zcrud-intl-telephone-pays-adresse-plan.md`
- `_bmad-output/implementation-artifacts/stories/e11a-3-zcrud-export-datagrid-excel-pdf.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp-mvp/tickets/story-e11a-3-zcrud-export-datagrid-excel-pdf-plan.md`
- `_bmad-output/implementation-artifacts/stories/e11b-1-zcrud-geo-complet.md` → `_bmad-output/initiative-zcrud/tickets/epic-geo-intl-export/tickets/story-e11b-1-zcrud-geo-complet-plan.md`
- `_bmad-output/implementation-artifacts/stories/e11b-2-zcrud-intl-complet.md` → `_bmad-output/initiative-zcrud/tickets/epic-geo-intl-export/tickets/story-e11b-2-zcrud-intl-complet-plan.md`
- `_bmad-output/implementation-artifacts/stories/e11b-3-zcrud-export-complet.md` → `_bmad-output/initiative-zcrud/tickets/epic-geo-intl-export/tickets/story-e11b-3-zcrud-export-complet-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-1-contrats-de-base.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-1-contrats-de-base-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-10-gate-retro-compatibilite-serialisation.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-10-gate-retro-compatibilite-serialisation-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-2-ports-donnees.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-2-ports-donnees-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-3-registre-extensibilite.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-3-registre-extensibilite-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-4-annotations.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-4-annotations-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-5-generateur-build-runner.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-5-generateur-build-runner-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-6-adaptateurs-schema-existant.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-6-adaptateurs-schema-existant-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-7-reactivite-flutter-native.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-7-reactivite-flutter-native-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-8-l10n-theme-rtl-injectables.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-8-l10n-theme-rtl-injectables-plan.md`
- `_bmad-output/implementation-artifacts/stories/e2-9-bindings-multi-gestionnaire.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/tickets/story-e2-9-bindings-multi-gestionnaire-plan.md`
- `_bmad-output/implementation-artifacts/stories/e3-1-rendu-champ-tranche.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-granulaire/tickets/story-e3-1-rendu-champ-tranche-plan.md`
- `_bmad-output/implementation-artifacts/stories/e3-2-controllers-keys-stables.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-granulaire/tickets/story-e3-2-controllers-keys-stables-plan.md`
- `_bmad-output/implementation-artifacts/stories/e3-3a-dispatcher-familles-base.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-granulaire/tickets/story-e3-3a-dispatcher-familles-base-plan.md`
- `_bmad-output/implementation-artifacts/stories/e3-3b-familles-avancees-sous-listes.md` → `_bmad-output/initiative-zcrud/revues/e3-3b-familles-avancees-sous-listes.md`
- `_bmad-output/implementation-artifacts/stories/e3-3c-champ-fichier-image-document.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-granulaire/tickets/story-e3-3c-champ-fichier-image-document-plan.md`
- `_bmad-output/implementation-artifacts/stories/e3-4-sections-conditionnels-lecture-grille.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-granulaire/tickets/story-e3-4-sections-conditionnels-lecture-grille-plan.md`
- `_bmad-output/implementation-artifacts/stories/e3-5-stepper-multi-etapes.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-granulaire/tickets/story-e3-5-stepper-multi-etapes-plan.md`
- `_bmad-output/implementation-artifacts/stories/e3-6-soumission-create-update-dirty.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-granulaire/tickets/story-e3-6-soumission-create-update-dirty-plan.md`
- `_bmad-output/implementation-artifacts/stories/e4-1-zlistrenderer-sfdatagrid.md` → `_bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/tickets/story-e4-1-zlistrenderer-sfdatagrid-plan.md`
- `_bmad-output/implementation-artifacts/stories/e4-2-colonnes-derivees-vues-etats.md` → `_bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/tickets/story-e4-2-colonnes-derivees-vues-etats-plan.md`
- `_bmad-output/implementation-artifacts/stories/e4-3-recherche-filtres-tri-pagination.md` → `_bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/tickets/story-e4-3-recherche-filtres-tri-pagination-plan.md`
- `_bmad-output/implementation-artifacts/stories/e4-4-actions-ligne-zacl-selection-corbeille.md` → `_bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/tickets/story-e4-4-actions-ligne-zacl-selection-corbeille-plan.md`
- `_bmad-output/implementation-artifacts/stories/e4-5-sous-listes-relations-onglets.md` → `_bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/tickets/story-e4-5-sous-listes-relations-onglets-plan.md`
- `_bmad-output/implementation-artifacts/stories/e5-1-firebase-zrepository-impl.md` → `_bmad-output/initiative-zcrud/tickets/epic-firestore-hors-ligne/tickets/story-e5-1-firebase-zrepository-impl-plan.md`
- `_bmad-output/implementation-artifacts/stories/e5-2-zlocalstore-zremotestore.md` → `_bmad-output/initiative-zcrud/tickets/epic-firestore-hors-ligne/tickets/story-e5-2-zlocalstore-zremotestore-plan.md`
- `_bmad-output/implementation-artifacts/stories/e5-3-offline-first-lww-soft-delete.md` → `_bmad-output/initiative-zcrud/tickets/epic-firestore-hors-ligne/tickets/story-e5-3-offline-first-lww-soft-delete-plan.md`
- `_bmad-output/implementation-artifacts/stories/e5-4-zsyncorchestrator.md` → `_bmad-output/initiative-zcrud/tickets/epic-firestore-hors-ligne/tickets/story-e5-4-zsyncorchestrator-plan.md`
- `_bmad-output/implementation-artifacts/stories/e6-1-editeur-quill-richtext-isole.md` → `_bmad-output/initiative-zcrud/tickets/epic-markdown/tickets/story-e6-1-editeur-quill-richtext-isole-plan.md`
- `_bmad-output/implementation-artifacts/stories/e6-2-zcodec-pluggable.md` → `_bmad-output/initiative-zcrud/tickets/epic-markdown/tickets/story-e6-2-zcodec-pluggable-plan.md`
- `_bmad-output/implementation-artifacts/stories/e6-3-embed-latex.md` → `_bmad-output/initiative-zcrud/tickets/epic-markdown/tickets/story-e6-3-embed-latex-plan.md`
- `_bmad-output/implementation-artifacts/stories/e6-4-embed-tableau.md` → `_bmad-output/initiative-zcrud/tickets/epic-markdown/tickets/story-e6-4-embed-tableau-plan.md`
- `_bmad-output/implementation-artifacts/stories/e9-1-zflashcard-zchoice-type-provenance.md` → `_bmad-output/initiative-zcrud/tickets/epic-flashcards/tickets/story-e9-1-zflashcard-zchoice-type-provenance-plan.md`
- `_bmad-output/implementation-artifacts/stories/e9-2-srs-pluggable-zsrsscheduler.md` → `_bmad-output/initiative-zcrud/tickets/epic-flashcards/tickets/story-e9-2-srs-pluggable-zsrsscheduler-plan.md`
- `_bmad-output/implementation-artifacts/stories/e9-3-dossiers-sessions-etude.md` → `_bmad-output/initiative-zcrud/tickets/epic-flashcards/tickets/story-e9-3-dossiers-sessions-etude-plan.md`
- `_bmad-output/implementation-artifacts/stories/e9-4-depot-offline-first-invariant-srs.md` → `_bmad-output/initiative-zcrud/tickets/epic-flashcards/tickets/story-e9-4-depot-offline-first-invariant-srs-plan.md`
- `_bmad-output/implementation-artifacts/stories/e9-5-edition-widgets-additifs.md` → `_bmad-output/initiative-zcrud/tickets/epic-flashcards/tickets/story-e9-5-edition-widgets-additifs-plan.md`
- `_bmad-output/implementation-artifacts/stories/epic-10-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-mindmaps/epic-mindmaps-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-11a-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp-mvp/epic-parite-dodlp-mvp-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-11b-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-geo-intl-export/epic-geo-intl-export-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-2-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-coeur-et-codegen/epic-coeur-et-codegen-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-3-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-granulaire/epic-edition-granulaire-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-4-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/epic-liste-dynamique-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-5-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-firestore-hors-ligne/epic-firestore-hors-ligne-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-6-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-markdown/epic-markdown-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-9-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-flashcards/epic-flashcards-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-chat-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-chat/epic-chat-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-dp-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/epic-parite-dodlp-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-1-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-noyau-etude/epic-noyau-etude-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-10-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-binding-riverpod/epic-binding-riverpod-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-11-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-binding-get/epic-binding-get-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-2-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/epic-modeles-etude-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-3-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-donnees-hors-ligne/epic-donnees-hors-ligne-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-4-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-session-et-srs/epic-session-et-srs-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-5-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-outils-etude/epic-outils-etude-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-6-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-notes-markdown/epic-notes-markdown-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-7-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-integration-mindmap/epic-integration-mindmap-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-8-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-tags-annotations/epic-tags-annotations-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-es-9-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-ia-communaute-examens/epic-ia-communaute-examens-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-ex-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-demonstration/epic-demonstration-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-ex-ui-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/epic-infrastructure-ui-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-fp-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-fondations-formulaire/epic-fondations-formulaire-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-me-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-multiple/epic-edition-multiple-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-study-ui-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/epic-interface-etude-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-suf-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-dossiers/epic-dossiers-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/epic-vis-retrospective.md` → `_bmad-output/initiative-zcrud/tickets/epic-identite-visuelle/epic-identite-visuelle-retrospective.md`
- `_bmad-output/implementation-artifacts/stories/es-1-1-remontee-zstudyfolder-kernel.md` → `_bmad-output/initiative-zcrud/tickets/epic-noyau-etude/tickets/story-es-1-1-remontee-zstudyfolder-kernel-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-1-2-utilitaires-domaine-purs.md` → `_bmad-output/initiative-zcrud/tickets/epic-noyau-etude/tickets/story-es-1-2-utilitaires-domaine-purs-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-1-3-reconciliation-zsyncmeta.md` → `_bmad-output/initiative-zcrud/tickets/epic-noyau-etude/tickets/story-es-1-3-reconciliation-zsyncmeta-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-1-4-gates-ci-extension.md` → `_bmad-output/initiative-zcrud/tickets/epic-noyau-etude/tickets/story-es-1-4-gates-ci-extension-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-10-1-providers-riverpod-egalite-config.md` → `_bmad-output/initiative-zcrud/tickets/epic-binding-riverpod/tickets/story-es-10-1-providers-riverpod-egalite-config-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-10-2-integration-lex-douane-repo-par-repo.md` → `_bmad-output/initiative-zcrud/tickets/epic-binding-riverpod/tickets/story-es-10-2-integration-lex-douane-repo-par-repo-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-11-1-binding-getx-zcrud-study.md` → `_bmad-output/initiative-zcrud/tickets/epic-binding-get/tickets/story-es-11-1-binding-getx-zcrud-study-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-11-2-migration-donnees-iffd-flat-canonique.md` → `_bmad-output/initiative-zcrud/tickets/epic-binding-get/tickets/story-es-11-2-migration-donnees-iffd-flat-canonique-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-0-registry-decode-preserve-extra.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-0-registry-decode-preserve-extra-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-1-document-etat-lecture.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-1-document-etat-lecture-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-2-note-intelligente-contenu-type.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-2-note-intelligente-contenu-type-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-2b-gardes-extra-systemiques.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-2b-gardes-extra-systemiques-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-3-tags-flashcard-first-class.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-3-tags-flashcard-first-class-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-4-ordre-contenu-dossier.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-4-ordre-contenu-dossier-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-5-annotation-document.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-5-annotation-document-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-6-examen-date-rappels.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-6-examen-date-rappels-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-7-resultat-session-agregation-quotidienne.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-7-resultat-session-agregation-quotidienne-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-2-8-podcast-content-addressed.md` → `_bmad-output/initiative-zcrud/tickets/epic-modeles-etude/tickets/story-es-2-8-podcast-content-addressed-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-3-0-registre-preserve-extension-immuabilite.md` → `_bmad-output/initiative-zcrud/tickets/epic-donnees-hors-ligne/tickets/story-es-3-0-registre-preserve-extension-immuabilite-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-3-1-depot-etude-generique.md` → `_bmad-output/initiative-zcrud/tickets/epic-donnees-hors-ligne/tickets/story-es-3-1-depot-etude-generique-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-3-2-helper-offline-first-path-resolver.md` → `_bmad-output/initiative-zcrud/tickets/epic-donnees-hors-ligne/tickets/story-es-3-2-helper-offline-first-path-resolver-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-3-3-cascade-suppression-declarative-bornee.md` → `_bmad-output/initiative-zcrud/tickets/epic-donnees-hors-ligne/tickets/story-es-3-3-cascade-suppression-declarative-bornee-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-3-4-orchestrateur-sync-parametre.md` → `_bmad-output/initiative-zcrud/tickets/epic-donnees-hors-ligne/tickets/story-es-3-4-orchestrateur-sync-parametre-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-3-5-compat-serialisation-camelcase-snake.md` → `_bmad-output/initiative-zcrud/tickets/epic-donnees-hors-ligne/tickets/story-es-3-5-compat-serialisation-camelcase-snake-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-4-0-plancher-gate-serialisation.md` → `_bmad-output/initiative-zcrud/tickets/epic-session-et-srs/tickets/story-es-4-0-plancher-gate-serialisation-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-4-1-convergence-sm2-tests-contrat.md` → `_bmad-output/initiative-zcrud/tickets/epic-session-et-srs/tickets/story-es-4-1-convergence-sm2-tests-contrat-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-4-2-runtime-session-srs-cycle.md` → `_bmad-output/initiative-zcrud/tickets/epic-session-et-srs/tickets/story-es-4-2-runtime-session-srs-cycle-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-4-3-runtimes-cramming-liste.md` → `_bmad-output/initiative-zcrud/tickets/epic-session-et-srs/tickets/story-es-4-3-runtimes-cramming-liste-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-4-4-examen-blanc-session-engine.md` → `_bmad-output/initiative-zcrud/tickets/epic-session-et-srs/tickets/story-es-4-4-examen-blanc-session-engine-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-4-5-widgets-qualite-progression.md` → `_bmad-output/initiative-zcrud/tickets/epic-session-et-srs/tickets/story-es-4-5-widgets-qualite-progression-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-5-1-decomposabilite-layout-golden.md` → `_bmad-output/initiative-zcrud/tickets/epic-outils-etude/tickets/story-es-5-1-decomposabilite-layout-golden-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-5-2-zstudytoolspage-scoping-isole-sm1.md` → `_bmad-output/initiative-zcrud/tickets/epic-outils-etude/tickets/story-es-5-2-zstudytoolspage-scoping-isole-sm1-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-5-3-sections-reordonnables-hub-menu.md` → `_bmad-output/initiative-zcrud/tickets/epic-outils-etude/tickets/story-es-5-3-sections-reordonnables-hub-menu-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-5-4-feature-availability-injectable.md` → `_bmad-output/initiative-zcrud/tickets/epic-outils-etude/tickets/story-es-5-4-feature-availability-injectable-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-6-1-edition-lecture-notes-markdown.md` → `_bmad-output/initiative-zcrud/tickets/epic-notes-markdown/tickets/story-es-6-1-edition-lecture-notes-markdown-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-6-2-migration-tables-markdown-sticky-notes.md` → `_bmad-output/initiative-zcrud/tickets/epic-notes-markdown/tickets/story-es-6-2-migration-tables-markdown-sticky-notes-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-7-1-integration-mindmap-study-tools.md` → `_bmad-output/initiative-zcrud/tickets/epic-integration-mindmap/tickets/story-es-7-1-integration-mindmap-study-tools-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-7-2-comblement-ecarts-mindmap-richtext.md` → `_bmad-output/initiative-zcrud/tickets/epic-integration-mindmap/tickets/story-es-7-2-comblement-ecarts-mindmap-richtext-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-8-1-ui-tags-integrite-referentielle.md` → `_bmad-output/initiative-zcrud/tickets/epic-tags-annotations/tickets/story-es-8-1-ui-tags-integrite-referentielle-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-8-2-ui-annotations-accessible-wcag.md` → `_bmad-output/initiative-zcrud/tickets/epic-tags-annotations/tickets/story-es-8-2-ui-annotations-accessible-wcag-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-9-1-seams-ia-neutres.md` → `_bmad-output/initiative-zcrud/tickets/epic-ia-communaute-examens/tickets/story-es-9-1-seams-ia-neutres-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-9-2-examens-rappels-ui.md` → `_bmad-output/initiative-zcrud/tickets/epic-ia-communaute-examens/tickets/story-es-9-2-examens-rappels-ui-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-9-3-podcasts-seam-generation.md` → `_bmad-output/initiative-zcrud/tickets/epic-ia-communaute-examens/tickets/story-es-9-3-podcasts-seam-generation-plan.md`
- `_bmad-output/implementation-artifacts/stories/es-9-4-communaute-partage-optionnelle-moderation.md` → `_bmad-output/initiative-zcrud/tickets/epic-ia-communaute-examens/tickets/story-es-9-4-communaute-partage-optionnelle-moderation-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-1-scaffold-edition-demo.md` → `_bmad-output/initiative-zcrud/tickets/epic-demonstration/tickets/story-ex-1-scaffold-edition-demo-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-2-list-demo.md` → `_bmad-output/initiative-zcrud/tickets/epic-demonstration/tickets/story-ex-2-list-demo-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-3-reste-features-demo.md` → `_bmad-output/initiative-zcrud/tickets/epic-demonstration/tickets/story-ex-3-reste-features-demo-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-1-scaffolding-responsive-breakpoints.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-1-scaffolding-responsive-breakpoints-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-10-alphabet-index-transitions.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-10-alphabet-index-bar-transitions-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-11-binding-getx-presenter-toaster.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-11-binding-getx-presenter-toaster-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-2-responsive-layout.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-2-responsive-layout-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-3-adaptive-grid.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-3-responsive-grid-compute-cross-axis-count-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-5-edition-presentation-policy.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-5-edition-presentation-policy-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-6-form-presenter-adaptive-presenter.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-6-form-presenter-adaptive-presenter-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-7-content-state-confirm-dialog.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-7-content-state-confirm-dialog-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-8-toaster-port-severity.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-8-toaster-port-severity-plan.md`
- `_bmad-output/implementation-artifacts/stories/ex-ui-9-discard-changes-guard.md` → `_bmad-output/initiative-zcrud/tickets/epic-infrastructure-ui/tickets/story-ex-ui-9-discard-changes-guard-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-1-1-seams-types-coeur-mvp.md` → `_bmad-output/initiative-zcrud/tickets/epic-fondations-formulaire/tickets/story-fp-1-1-seams-types-coeur-mvp-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-1-2-substrat-satellites-vendoring.md` → `_bmad-output/initiative-zcrud/tickets/epic-fondations-formulaire/tickets/story-fp-1-2-substrat-satellites-vendoring-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-2-1-champs-natifs-base-specialises.md` → `_bmad-output/initiative-zcrud/tickets/epic-champs-natifs/tickets/story-fp-2-1-champs-natifs-base-specialises-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-2-2-composition-binding-cablage.md` → `_bmad-output/initiative-zcrud/tickets/epic-champs-natifs/tickets/story-fp-2-2-composition-binding-cablage-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-3-1-preuve-mvp-showcase-harnais.md` → `_bmad-output/initiative-zcrud/tickets/epic-preuve-de-parite/tickets/story-fp-3-1-preuve-mvp-showcase-harnais-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-3-2-parite-totale-consolidation.md` → `_bmad-output/initiative-zcrud/tickets/epic-preuve-de-parite/tickets/story-fp-3-2-parite-totale-consolidation-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-4-1-selections-riches-awesome-select.md` → `_bmad-output/initiative-zcrud/tickets/epic-satellites-riches/tickets/story-fp-4-1-selections-riches-awesome-select-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-4-2-media-fichiers.md` → `_bmad-output/initiative-zcrud/tickets/epic-satellites-riches/tickets/story-fp-4-2-media-fichiers-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-4-3-html-wysiwyg.md` → `_bmad-output/initiative-zcrud/tickets/epic-satellites-riches/tickets/story-fp-4-3-html-wysiwyg-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-4-4-color-multiple-coeur.md` → `_bmad-output/initiative-zcrud/tickets/epic-satellites-riches/tickets/story-fp-4-4-color-multiple-coeur-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-5-1-additions-coeur-finitions.md` → `_bmad-output/initiative-zcrud/tickets/epic-finitions-formulaire/tickets/story-fp-5-1-additions-coeur-finitions-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-5-2-champs-extras.md` → `_bmad-output/initiative-zcrud/tickets/epic-finitions-formulaire/tickets/story-fp-5-2-champs-extras-plan.md`
- `_bmad-output/implementation-artifacts/stories/fp-5-3-geoarea-style-picker.md` → `_bmad-output/initiative-zcrud/tickets/epic-finitions-formulaire/tickets/story-fp-5-3-geoarea-style-picker-plan.md`
- `_bmad-output/implementation-artifacts/stories/me-1-capacite-moteur-selection-actions-lot.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-multiple/tickets/story-me-1-capacite-moteur-selection-actions-lot-plan.md`
- `_bmad-output/implementation-artifacts/stories/me-2-multi-editeur-flashcards.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-multiple/tickets/story-me-2-multi-editeur-flashcards-plan.md`
- `_bmad-output/implementation-artifacts/stories/me-3-branchement-selection-liste-flashcards.md` → `_bmad-output/initiative-zcrud/tickets/epic-edition-multiple/tickets/story-me-3-branchement-selection-liste-flashcards-plan.md`
- `_bmad-output/implementation-artifacts/stories/min-1-markdown-mineurs.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-min-1-markdown-mineurs-plan.md`
- `_bmad-output/implementation-artifacts/stories/min-2-core-mineurs.md` → `_bmad-output/initiative-zcrud/tickets/epic-parite-dodlp/tickets/story-min-2-core-mineurs-plan.md`
- `_bmad-output/implementation-artifacts/stories/rel-1-prep-packages-publiables.md` → `_bmad-output/initiative-zcrud/tickets/epic-distribution-git/tickets/story-rel-1-prep-packages-publiables-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-1-socle-types-partages-gardes-slots.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-1-socle-types-partages-gardes-slots-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-10-parcours-assemble-example.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-10-parcours-assemble-example-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-11-gabarit-pdf-export-ui.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-11-gabarit-pdf-export-ui-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-12-mindmap-edition-riche-port-generation.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-12-mindmap-edition-riche-port-generation-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-2-carte-revision-adaptative.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-2-carte-revision-adaptative-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-3-saisie-notee-indices-minuteur-avance.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-3-saisie-notee-indices-minuteur-avance-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-4-pile-swipeable-modes.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-4-pile-swipeable-modes-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-5-ecran-fin-feedback-pedagogique.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-5-ecran-fin-feedback-pedagogique-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-6-selecteur-streak-filtres.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-6-selecteur-streak-filtres-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-7-ui-examen-blanc.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-7-ui-examen-blanc-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-8-liste-filtres-ordre-manuel.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-8-liste-filtres-ordre-manuel-plan.md`
- `_bmad-output/implementation-artifacts/stories/su-9-flux-generation-ia.md` → `_bmad-output/initiative-zcrud/tickets/epic-interface-etude/tickets/story-su-9-flux-generation-ia-plan.md`
- `_bmad-output/implementation-artifacts/stories/suf-1-page-shell-searchable-appbar.md` → `_bmad-output/initiative-zcrud/tickets/epic-dossiers/tickets/story-suf-1-page-shell-searchable-appbar-plan.md`
- `_bmad-output/implementation-artifacts/stories/suf-2-carte-dossier.md` → `_bmad-output/initiative-zcrud/tickets/epic-dossiers/tickets/story-suf-2-carte-dossier-plan.md`
- `_bmad-output/implementation-artifacts/stories/suf-3-page-detail-dossier-sous-dossiers-adaptatifs.md` → `_bmad-output/initiative-zcrud/tickets/epic-dossiers/tickets/story-suf-3-page-detail-dossier-sous-dossiers-adaptatifs-plan.md`
- `_bmad-output/implementation-artifacts/stories/suf-4-audit-session-demo-assemblee.md` → `_bmad-output/initiative-zcrud/tickets/epic-dossiers/tickets/story-suf-4-audit-session-demo-assemblee-plan.md`
- `_bmad-output/implementation-artifacts/stories/vis-1-tokens-look-couture-degrade.md` → `_bmad-output/initiative-zcrud/tickets/epic-identite-visuelle/tickets/story-vis-1-tokens-look-couture-degrade-plan.md`
- `_bmad-output/implementation-artifacts/stories/vis-2-carte-dossier-accent-badges.md` → `_bmad-output/initiative-zcrud/tickets/epic-identite-visuelle/tickets/story-vis-2-carte-dossier-accent-badges-plan.md`
- `_bmad-output/implementation-artifacts/stories/vis-3-degrades-type-question.md` → `_bmad-output/initiative-zcrud/tickets/epic-identite-visuelle/tickets/story-vis-3-degrades-type-question-plan.md`
- `_bmad-output/implementation-artifacts/stories/vis-4-celebration-preset-demo.md` → `_bmad-output/initiative-zcrud/tickets/epic-identite-visuelle/tickets/story-vis-4-celebration-preset-demo-plan.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-2026-07-09/.memlog.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-2026-07-09/.memlog.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-2026-07-09/architecture.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-2026-07-09/architecture-zcrud-2026-07-09.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-form-parity-2026-07-18/.memlog.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-form-parity-2026-07-18/.memlog.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-form-parity-2026-07-18/ARCHITECTURE-SPINE.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-form-parity-2026-07-18/architecture-zcrud-form-parity-2026-07-18.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-study-2026-07-12/.memlog.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-study-2026-07-12/.memlog.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-study-2026-07-12/architecture.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-study-2026-07-12/architecture-zcrud-study-2026-07-12.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-study-ui-2026-07-16/.memlog.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-study-ui-2026-07-16/.memlog.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-study-ui-2026-07-16/ARCHITECTURE-SPINE.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-study-ui-2026-07-16/architecture-zcrud-study-ui-2026-07-16.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-study-ui-2026-07-16/review-adversarial.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-study-ui-2026-07-16/review-adversarial.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-study-ui-2026-07-16/review-reality-check.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-study-ui-2026-07-16/review-reality-check.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-study-ui-2026-07-16/review-rubric-reconcile.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-study-ui-2026-07-16/review-rubric-reconcile.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-ui-2026-07-16/.memlog.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-ui-2026-07-16/.memlog.md`
- `_bmad-output/planning-artifacts/architecture/architecture-zcrud-ui-2026-07-16/architecture.md` → `_bmad-output/initiative-zcrud/architecture-zcrud-ui-2026-07-16/architecture-zcrud-ui-2026-07-16.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-2026-07-09/.memlog.md` → `_bmad-output/initiative-zcrud/brief-zcrud-2026-07-09/.memlog.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-2026-07-09/addendum.md` → `_bmad-output/initiative-zcrud/brief-zcrud-2026-07-09/addendum.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-2026-07-09/brief.md` → `_bmad-output/initiative-zcrud/brief-zcrud-2026-07-09/brief-zcrud-2026-07-09.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-form-parity-2026-07-18/.memlog.md` → `_bmad-output/initiative-zcrud/brief-zcrud-form-parity-2026-07-18/.memlog.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-form-parity-2026-07-18/brief.md` → `_bmad-output/initiative-zcrud/brief-zcrud-form-parity-2026-07-18/brief-zcrud-form-parity-2026-07-18.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-study-2026-07-12/.memlog.md` → `_bmad-output/initiative-zcrud/brief-zcrud-study-2026-07-12/.memlog.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-study-2026-07-12/brief.md` → `_bmad-output/initiative-zcrud/brief-zcrud-study-2026-07-12/brief-zcrud-study-2026-07-12.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-study-ui-2026-07-16/.memlog.md` → `_bmad-output/initiative-zcrud/brief-zcrud-study-ui-2026-07-16/.memlog.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-study-ui-2026-07-16/addendum.md` → `_bmad-output/initiative-zcrud/brief-zcrud-study-ui-2026-07-16/addendum.md`
- `_bmad-output/planning-artifacts/briefs/brief-zcrud-study-ui-2026-07-16/brief.md` → `_bmad-output/initiative-zcrud/brief-zcrud-study-ui-2026-07-16/brief-zcrud-study-ui-2026-07-16.md`
- `_bmad-output/planning-artifacts/epics/epics-zcrud-2026-07-09/.memlog.md` → `_bmad-output/initiative-zcrud/archive-v6/epics/epics-zcrud-2026-07-09/.memlog.md`
- `_bmad-output/planning-artifacts/epics/epics-zcrud-2026-07-09/epics.md` → `_bmad-output/initiative-zcrud/archive-v6/epics/epics-zcrud-2026-07-09/epics.md`
- `_bmad-output/planning-artifacts/epics/epics-zcrud-form-parity-2026-07-18/epics.md` → `_bmad-output/initiative-zcrud/archive-v6/epics/epics-zcrud-form-parity-2026-07-18/epics.md`
- `_bmad-output/planning-artifacts/epics/epics-zcrud-study-2026-07-12/epics.md` → `_bmad-output/initiative-zcrud/archive-v6/epics/epics-zcrud-study-2026-07-12/epics.md`
- `_bmad-output/planning-artifacts/epics/epics-zcrud-study-ui-2026-07-16/epics.md` → `_bmad-output/initiative-zcrud/archive-v6/epics/epics-zcrud-study-ui-2026-07-16/epics.md`
- `_bmad-output/planning-artifacts/epics/epics-zcrud-ui-2026-07-16/epics.md` → `_bmad-output/initiative-zcrud/archive-v6/epics/epics-zcrud-ui-2026-07-16/epics.md`
- `_bmad-output/planning-artifacts/implementation-readiness-report-2026-07-09.md` → `_bmad-output/initiative-zcrud/implementation-readiness-report-2026-07-09/implementation-readiness-report-2026-07-09.md`
- `_bmad-output/planning-artifacts/implementation-readiness-report-2026-07-18.md` → `_bmad-output/initiative-zcrud/implementation-readiness-report-2026-07-18/implementation-readiness-report-2026-07-18.md`
- `_bmad-output/planning-artifacts/implementation-readiness-report-study-2026-07-12.md` → `_bmad-output/initiative-zcrud/implementation-readiness-report-study-2026-07-12/implementation-readiness-report-study-2026-07-12.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-2026-07-09/.memlog.md` → `_bmad-output/initiative-zcrud/prd-zcrud-2026-07-09/.memlog.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-2026-07-09/prd.md` → `_bmad-output/initiative-zcrud/prd-zcrud-2026-07-09/prd-zcrud-2026-07-09.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-form-parity-2026-07-18/.memlog.md` → `_bmad-output/initiative-zcrud/prd-zcrud-form-parity-2026-07-18/.memlog.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-form-parity-2026-07-18/prd.md` → `_bmad-output/initiative-zcrud/prd-zcrud-form-parity-2026-07-18/prd-zcrud-form-parity-2026-07-18.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-study-2026-07-12/.memlog.md` → `_bmad-output/initiative-zcrud/prd-zcrud-study-2026-07-12/.memlog.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-study-2026-07-12/prd.md` → `_bmad-output/initiative-zcrud/prd-zcrud-study-2026-07-12/prd-zcrud-study-2026-07-12.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-study-ui-2026-07-16/.memlog.md` → `_bmad-output/initiative-zcrud/prd-zcrud-study-ui-2026-07-16/.memlog.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-study-ui-2026-07-16/prd.md` → `_bmad-output/initiative-zcrud/prd-zcrud-study-ui-2026-07-16/prd-zcrud-study-ui-2026-07-16.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-study-ui-2026-07-16/reconcile-brief.md` → `_bmad-output/initiative-zcrud/prd-zcrud-study-ui-2026-07-16/reconcile-brief.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-study-ui-2026-07-16/reconcile-rapport.md` → `_bmad-output/initiative-zcrud/prd-zcrud-study-ui-2026-07-16/reconcile-rapport.md`
- `_bmad-output/planning-artifacts/prds/prd-zcrud-study-ui-2026-07-16/review-rubric.md` → `_bmad-output/initiative-zcrud/prd-zcrud-study-ui-2026-07-16/review-rubric.md`

## Références externes initiales

- `AGENTS.md:39`
- `AGENTS.md:108`
- `AGENTS.md:122`
- `AGENTS.md:129`
- `AGENTS.md:130`
- `AGENTS.md:131`
- `AGENTS.md:132`
- `AGENTS.md:133`
- `CLAUDE.md:194`
- `CLAUDE.md:332`
- `CLAUDE.md:497`
- `CLAUDE.md:498`
- `CLAUDE.md:499`
- `CLAUDE.md:500`
- `CLAUDE.md:501`
- `CLAUDE.md:502`
- `CLAUDE.md:503`
- `CLAUDE.md:504`
- `CLAUDE.md:505`
- `CLAUDE.md:521`
- `docs/cr-exploration-dodlp-2026-08-06.md:134`
- `docs/dodlp-form-integration-study-2026-07-17/07-field-color.md:9`
- `docs/dodlp-form-integration-study-2026-07-17/10-field-richtext-html-markdown.md:146`
- `docs/handoff-v3.55.0.md:90`
- `docs/prompt-session-migration-iffd.md:85`
- `docs/prompt-session-migration-iffd.md:337`
- `docs/prompt-session-migration-lex-douane.md:56`
- `docs/prompt-session-migration-lex-douane.md:93`
- `docs/prompt-session-migration-lex-douane.md:108`
- `docs/prompt-session-migration-lex-douane.md:124`
- `docs/security/api-keys-injection-runbook.md:284`

## Contrôles

Plan approuvé le 16 décembre 2026 avec confirmation du regroupement, de la conservation de toutes les éditions, des états particuliers, des commits locaux et de la mise à jour des deux guides. Aucune publication. Le format de préversion de la seconde migration n’a pas été détecté après conversion.

| N° | Vérification | Résultat |
|---|---|---|
| 1 | Inventaire | 408 destinations distinctes retrouvées pour 408 fichiers suivis. Aucune source laissée en place. Les sept fichiers historiques sous archive-v6 sont identiques octet par octet. |
| 2 | Dossiers | Initiative, backlog et archive présents. Les documents conservent leur nom de dossier et leur fichier principal porte le même nom. Le dossier archive vide contient un marqueur Git. |
| 3 | Versions | Quatre PRD, quatre briefs, cinq architectures, trois rapports de préparation et cinq découpages historiques conservés. |
| 4 | Tableau | Commande status réussie sur initiative-zcrud et backlog. 37 épopées, 196 stories dont 186 done, 7 blocked et 3 dropped. Une story autonome done à part. |
| 5 | Rattachement | 196 clés v6 uniques et 196 plans joints par identifiant. 169 dossiers individuels, 3 sous-stories partageant un dossier et 24 plans sans dossier individuel. Aucun fichier feuille de story sous les épopées. |
| 6 | Plans et rétrospectives | Types et états vérifiés. 107 révisions de départ vérifiables sur 196, dont le début du lot commun E3-3b pour sa première sous-story. La révision du dossier autonome est vérifiée séparément. 33 rétrospectives sans verdict ajouté, issues de 29 rapports. |
| 7 | Exigences | trace renvoie clean pour l’initiative et le backlog. Les 121 exigences PRD sont couvertes. R122 et R123 désignent des intégrations remplacées, déclarées comme telles. Aucune dépendance non déclarée ni inversion de l’ordre de construction signalée. |
| 8 | Anciennes spécifications | Aucun dossier de spécification de préversion ni arbre stories.yaml à replier. Pas de seconde migration applicable. |
| 9 | Chemins | Les liens locaux, chemins complets du suivi et entrées de sources et compagnons ont été vérifiés. Les exceptions antérieures figurent ci-dessous. |
| 10 | Configuration | Le dossier de sortie reste _bmad-output. L’initiative active est sélectionnée dans la configuration personnelle ignorée par Git. La commande status sans argument la retrouve. |
| 11 | Autres modules | Aucun chemin de module personnalisé à déplacer. |
| 12 | Dépôt | Même dépôt Git, sans espace de travail séparé. Les trois lockfiles Dart sont hors commits. |
| 13 | Sauvegarde | Les 408 fichiers sauvegardés ont été comparés au contenu Git de v3.61.0. La sauvegarde contient aussi la configuration BMAD et reste exclue de Git. |
| 14 | Décisions et preuves | Approbation, inventaire, statuts, références externes et contrôles consignés dans ce rapport. |

## Limites et références externes

Les 20 mentions dans AGENTS.md et CLAUDE.md ont été traitées séparément après autorisation. Les onze mentions historiques dans les sept documents de docs/ listés plus haut restent inchangées. Consulter l’inventaire pour retrouver leurs cibles déplacées. Certaines cibles extérieures à l’inventaire étaient déjà absentes.

Les notes de reconnaissance EX-UI sous `scratchpad/explore/` (SYNTHESE.md, dodlp.md, iffd.md, lex.md, dlcfti.md) étaient absentes avant migration. Leur provenance reste sous `historical_sources_unavailable`. Les deux mentions de LICENSE dans les revues EX-UI.1 et EX-UI.5 sont des extraits historiques de README, pas des liens du suivi.

Les 193 commits après v0.31.0 comprennent 153 tags et 40 commits complémentaires. 152 tags ont une note de livraison identifiable par nom. Pour v0.33.1, la preuve est le commit Git seul. La vérification des 42 versions de packages a porté sur les manifestes de v3.61.0. Aucun test Flutter, analyse Dart ou codegen rejoué pour cette opération documentaire.

## Révisions de départ non établies

Les 89 clés suivantes n’ont pas de révision individuelle démontrée. Aucune n’a été déduite du HEAD. Le dossier commun E3-3b documente le début du lot, sans établir de nouvelle révision de départ pour les deuxième et troisième sous-stories.

- `e3-3b-2-sous-listes-mini-crud`
- `e3-3b-3-signature-widget-libre`
- `e5-1-firebase-zrepository-impl`
- `e5-3-offline-first-lww-soft-delete`
- `e5-4-zsyncorchestrator`
- `e6-2-zcodec-pluggable`
- `e11a-1-zcrud-geo-champ-geo-carte`
- `e7-1-binding-zcrud-get-zcrudscope`
- `e7-2-reflectablecodec-zcrudregistry-bootstrap`
- `e7-3-migration-ecrans-generiques-imports`
- `e7-4-verification-parite`
- `e8-1-binding-zcrud-riverpod-adaptateur`
- `e8-2-migration-ecrans-admin`
- `e8-3-non-regression-resolution-contraintes`
- `rel-2-dry-run-et-publication`
- `dp-1-layout-fieldsize-decoration`
- `dp-2-displaycondition-etendu`
- `dp-6-subitems-compact-dialog`
- `dp-9-stepperconfig-imbrique`
- `dp-10-dates-bornes-datetime`
- `dp-11-timestamp-persistance-hint`
- `dp-12-decoration-champ-leading-suffix-label-hint`
- `dp-13-mode-lecture-fiche-showifnull`
- `dp-14-acl-edition-etendu`
- `dp-16-validation-password-format-seul`
- `dp-17-number-devise-color-picker`
- `dp-18-signature-codec-png`
- `dp-19-subitems-restore-dynamicitem-gabarits`
- `dp-21-geo-formes-polyline-style-metadata`
- `dp-22-markdown-embed-image-video-toolbar`
- `min-1-markdown-mineurs`
- `min-2-core-mineurs`
- `es-1-1-remontee-zstudyfolder-kernel`
- `es-1-2-utilitaires-domaine-purs`
- `es-1-3-reconciliation-zsyncmeta`
- `es-1-4-gates-ci-extension`
- `es-2-0-registry-decode-preserve-extra`
- `es-2-1-document-etat-lecture`
- `es-2-4-ordre-contenu-dossier`
- `es-2-5-annotation-document`
- `es-2-6-examen-date-rappels`
- `es-3-0-registre-preserve-extension-immuabilite`
- `es-3-1-depot-etude-generique`
- `es-4-2-runtime-session-srs-cycle`
- `es-4-3-runtimes-cramming-liste`
- `es-4-4-examen-blanc-session-engine`
- `es-4-5-widgets-qualite-progression`
- `es-5-1-decomposabilite-layout-golden`
- `es-5-2-zstudytoolspage-scoping-isole-sm1`
- `es-9-1-seams-ia-neutres`
- `es-9-3-podcasts-seam-generation`
- `es-11-3-suppression-data-crud-legacy-god-controller`
- `ex-ui-1-scaffolding-responsive-breakpoints`
- `ex-ui-2-responsive-layout`
- `ex-ui-3-responsive-grid-compute-cross-axis-count`
- `ex-ui-4-responsive-form-row-col-12`
- `ex-ui-5-edition-presentation-policy`
- `ex-ui-6-form-presenter-adaptive-presenter`
- `su-1-socle-types-partages-gardes-slots`
- `su-7-ui-examen-blanc`
- `su-10-parcours-assemble-example`
- `su-11-gabarit-pdf-export-ui`
- `me-2-multi-editeur-flashcards`
- `me-3-branchement-selection-liste-flashcards`
- `fp-1-1-seams-types-coeur-mvp`
- `fp-2-1-champs-natifs-base-specialises`
- `fp-3-1-preuve-mvp-showcase-harnais`
- `fp-3-2-parite-totale-consolidation`
- `fp-4-1-selections-riches-awesome-select`
- `fp-4-3-html-wysiwyg`
- `fp-4-4-color-multiple-coeur`
- `fp-5-1-additions-coeur-finitions`
- `fp-5-2-champs-extras`
- `fp-5-3-geoarea-style-picker`
- `vis-3-degrades-type-question`
- `chat-0r-relocalisation-kernel`
- `chat-1-ports-ia`
- `chat-1b-reprise-et-effort`
- `chat-2-controller`
- `chat-3-rendu-neutre`
- `chat-4-menu-decouple`
- `chat-3b-seam-conversation`
- `chat-4b-migration-menu`
- `chat-5-attachments-export`
- `chat-6-adapter-syncfusion`
- `chat-7-rag-confiance-configuration`
- `chat-8-conversation-vers-srs`
- `chat-9-rendu-enrichi-diffusion`
- `chat-10-saisie-assistee`
