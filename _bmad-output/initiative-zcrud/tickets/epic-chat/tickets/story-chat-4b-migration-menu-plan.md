---
ticket: "4b"
status: "done"
type: "feature"
v6_key: "chat-4b-migration-menu"
v6_status: "done"
---

# Migration menu

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [M] ✅ LIVRÉ 2026-08-01 — ZItemActionsMenu est DÉSORMAIS CONSOMMATEUR de la couture zcrud_menu ; le doublon CR-LEX-78 est ÉLIMINÉ, plus différé. Mesuré par l'orchestrateur : zcrud_study 797 tests (780 -> +17) et 0 erreur/warning ; zcrud_menu 67 tests (51 -> +16) et 0 issue ; aucun résidu d'injection ; AUCUN PopupMenuButton construit dans la façade (les 8 occurrences restantes sont de la dartdoc) ; zcrud_menu n'importe QUE zcrud_core — AD-1 prouvé, pas supposé. 🔴🔴 DÉFAUT RÉEL TROUVÉ DANS zcrud_menu (livré le jour même par C4) : ZActionMenu.select filtrait par visible.contains(entry), or ZMenuEntry.== compare onSelected donc une IDENTITÉ DE CLOSURE — tout hôte écrivant `onSelected: () => faire(x)` (le patron NORMAL) en refabrique à chaque rebuild, si bien qu'un rebuild PENDANT que le menu est ouvert AVALAIT LA SÉLECTION SANS AUCUNE TRACE. Le no-op silencieux que AD-4 proscrit, entré par la porte de derrière du garde-fou censé le prévenir. Résolu par identité puis id+label, l'effet invoqué étant celui de l'entrée COURANTE. C'est la migration qui l'a révélé : une couture non consommée n'est pas prouvée. 🟢 GARDE NON MORDANTE : sa première garde >= 48 dp mesurait l'ancêtre PopupMenuItem, or Material impose déjà kMinInteractiveDimension à ses items — elle mesurait LE PLANCHER DU SDK, JAMAIS LE NÔTRE, et restait verte sous injection ; retendue hors PopupMenuItem et en composition HORIZONTALE (le cas du slot, celui d'IFFD) : rend 24.0 dp sous injection. La garde supersedes de C4 a été REPOINTÉE (elle comparait deux menus coexistants, ce que la façade rend faux par construction) : 32 assertions au lieu de 21, aucun affaiblissement. ⚠️ RUPTURE DÉCLARÉE : le paramètre de type des items passe de PopupMenuItem<ZItemAction> à PopupMenuItem<ZMenuEntry> — aucun impact production, mais un hôte qui asserte ce type DANS SES TESTS devra l'ajuster (4 sites dans 2 fichiers de zcrud_study). Divergence de rendu assumée, UNE seule : un menu sans aucune action visible et sans menuBuilder rend un déclencheur INERTE (AD-10) au lieu d'une surface vide ; aucun appelant du dépôt n'est dans ce cas. ⚠️ zcrud_study tire un paquet NEUF => récidive du Piège 1 de docs/private-git-consumption.md (v0.16.0 / zcrud_export_pdf) : l'hôte doit ajouter zcrud_menu à son dependency_overrides. ⚠️ LE DÉPÔT PORTE ENCORE TROIS MENUS : ZBatchActionBar._OverflowMenu (zcrud_core — IMPOSSIBLE par construction tant que la couture n'est pas dans le cœur, CORE OUT=0) et le débordement de ZPageShell (zcrud_ui_kit — MIGRABLE, non fait). ⚠️ Rouge d'INFRA diagnostiqué en cours de lot : chaque flutter test réécrit le .dart_tool/package_config PARTAGÉ du workspace, et le workstream parallèle en déclenche aussi => 3 échecs de CHARGEMENT, pas de code ; isolé puis rejoué vert

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-4b-migration-menu

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
