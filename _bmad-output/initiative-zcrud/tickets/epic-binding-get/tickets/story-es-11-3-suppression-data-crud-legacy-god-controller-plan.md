---
ticket: 3
status: "blocked"
type: "feature"
v6_key: "es-11-3-suppression-data-crud-legacy-god-controller"
v6_status: "deferred-app-side"
blocked_reason: "Intervention reportée dans l’application hôte."
---

# Suppression du `data_crud` legacy + god-controller (apparence préservée)

Aucun dossier individuel v6. État repris du sprint archivé.

## Critères issus du découpage initial

### Story ES-11.3 : Suppression du `data_crud` legacy + god-controller (apparence préservée)

As a **intégrateur IFFD**,
I want **remplacer les écrans par `ZStudyToolsPage`, supprimer le `data_crud` legacy et le god-controller GetX**,
So that **IFFD tourne à parité, l'apparence study-tools préservée et l'éditeur de flashcards ne perdant plus le focus**.

> **Métadonnées** — Taille : **M** · Statut : `backlog` · Parallélisation : **SÉQUENTIELLE** (dépend d'ES-11.1/11.2) · Packages/fichiers : app IFFD (`lib/data_crud/**` supprimé, `lib/src/presentation/features/folders/**` remplacé par `ZStudyToolsPage`).

**Acceptance Criteria :**

**Given** l'app IFFD sur `zcrud_study`
**When** on remplace les écrans par `ZStudyToolsPage`
**Then** l'**apparence study-tools est préservée** (UJ-S1) et l'éditeur de flashcards **ne perd plus le focus** (SM-1/SM-S3).

**Given** le `data_crud` legacy + le god-controller GetX
**When** on les retire
**Then** ils sont **supprimés** ; les corrections profitent désormais aussi à lex_douane (SM-S1).

---

## Décision de suivi

Intervention reportée dans l’application hôte. [M] 100% APP-SIDE IFFD (aucun livrable zcrud ; ZStudyToolsPage existe déjà ES-5) → DÉFÉRÉ session IFFD, DW-ES113-1

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · es-11-3-suppression-data-crud-legacy-god-controller

Exigences locales — R1.
