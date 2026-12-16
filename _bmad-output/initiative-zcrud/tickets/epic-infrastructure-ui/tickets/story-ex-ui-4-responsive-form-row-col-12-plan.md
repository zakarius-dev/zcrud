---
ticket: 4
status: "dropped"
type: "feature"
v6_key: "ex-ui-4-responsive-form-row-col-12"
v6_status: "superseded-core-e34"
---

# `ZResponsiveFormRow` / `ZResponsiveFormCol` — grille 12 colonnes de formulaire

Aucun dossier individuel v6. État repris du sprint archivé.

## Critères issus du découpage initial

### Story EX-UI.4 : `ZResponsiveFormRow` / `ZResponsiveFormCol` — grille 12 colonnes de formulaire

As a **développeur de formulaires adaptatifs**,
I want **une grille 12 colonnes (`ZResponsiveFormRow` + `ZResponsiveFormCol`) dont l'empan de chaque champ varie par palier via `ZBreakpointValue<T>`**,
So that **je compose des formulaires responsive sans alourdir `zcrud_core` ni imposer une dépendance de layout au moteur d'édition, qui reste agnostique et câble la grille autour de ses champs**.

> **Métadonnées** — Taille : **M** · Statut : `backlog` · Parallélisation : **PARALLÉLISABLE intra-P1 après EX-UI.1** (fichier disjoint) · Packages/fichiers : `packages/zcrud_responsive/lib/src/presentation/{z_responsive_form_row.dart, z_responsive_form_col.dart}`. Base : dodlp `responsive_utils.dart` (`ResponsiveFormRow/Col`, 12-col, couplage ~nul). **OQ à valider** : emplacement dans `zcrud_responsive` (et non `zcrud_core`) confirmé vs besoin réel du moteur d'édition (E3).

**Acceptance Criteria :**

1. **Given** une rangée de champs avec empans (`span`) par palier
   **When** on compose `ZResponsiveFormRow(children: [ZResponsiveFormCol(span: ..., child: ...)])`
   **Then** la somme des empans est répartie sur **12 colonnes**, l'empan effectif de chaque `Col` étant résolu par `ZBreakpointValue<T>` (échelle multi-paliers) selon la largeur locale.

2. **Given** un empan qui déborderait la ligne
   **When** la rangée se compose
   **Then** le retour à la ligne (wrap) est **déterministe** et le rendu **directionnel** (RTL-aware, `EdgeInsetsDirectional`/`AlignmentDirectional`, AD-13/NFR-U4) ; aucun `setState` à l'échelle formulaire (AD-2/NFR-U3).

3. **Given** l'empan piloté par palier
   **When** on inspecte l'API publique
   **Then** l'empan est un **entier borné [1..12]** et le palier un `ZWindowSizeClass`/`ZBreakpointValue` — **aucun** `bool` multi-état (NFR-U7) ; le widget ne dépend que de `flutter`, `zcrud_core` reste agnostique (AD-1/NFR-U1).

**Tests :** widget test répartition 12-col aux 3 paliers, wrap au débordement, rendu RTL ; pureté de la résolution d'empan via `ZBreakpointValue`.

---

## Décision de suivi

La grille du cœur couvre déjà le besoin. [SUPPRIMÉE — réconciliation Option A] grille 12-col de formulaire déjà fournie par zcrud_core ZResponsiveGrid/ZResponsiveSpan (E3-4) ; aucun livrable

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · ex-ui-4-responsive-form-row-col-12

Exigences locales — R1.
