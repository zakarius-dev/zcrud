---
type: "story"
title: "Apprentissage confirmé et ensemble visible"
status_source: "story-cr-102-103-release-plan.md"
risk: "low"
hitl: false
refined: true
---

# Lex CR-102 et CR-103

## Description

Livrer une file d’apprentissage cyclique configurable et communiquer à l’hôte les cartes visibles pendant la recherche. Version concernée `v3.55.0`.

## Requirements

Verify: contrôler le retour typé du palier, la confirmation et la cohérence entre compteur et session sur les cartes visibles.

## Tasks & Acceptance

**Execution:**
- [x] `packages/zcrud_session/lib/` : ajouter retour typé, confirmation avec palier et politique injectable ; conserver les anciens défauts.
- [x] `packages/zcrud_study/lib/src/presentation/z_study_session_host.dart` et scaffold : câbler les capacités d’apprentissage, réutiliser progression et aperçu, compléter les surfaces manquantes.
- [x] `packages/zcrud_study/lib/src/presentation/z_flashcard_list_view.dart` : snapshot immuable requête/tri/cartes, callback additif publié hors build et dédupliqué.
- [x] `packages/zcrud_session/test/` et `packages/zcrud_study/test/` : prouver scénarios métier, inertie, cycle de vie et câblage.
- [x] `docs/handoff-v3.55.0.md`, recette et versions : documenter migration, contrôles et publication après revue.

**Acceptance Criteria:**
- Given une session historique, when aucun nouveau paramètre n’est fourni, then les tests existants et le comportement restent valides.
- Given une session d’apprentissage montée depuis le scaffold, when une réponse est confirmée, then le palier visible atteint le reviewer une fois et la politique pilote la file.
- Given un retour typé, when il est affiché, then titre, message et explication sont accessibles et personnalisables par l’hôte.
- Given une liste filtrée et triée, when son résultat change, then l’hôte reçoit exactement les cartes rendues après debounce, sans second prédicat.
- Given un callback qui reconstruit son parent, when un snapshot est publié, then la notification ne provoque ni erreur pendant build ni boucle infinie.


## References

- [Revue](../initiative-zcrud/revues/code-review-cr-102-103.md)
- [Livraison](../../docs/handoff-v3.55.0.md)
