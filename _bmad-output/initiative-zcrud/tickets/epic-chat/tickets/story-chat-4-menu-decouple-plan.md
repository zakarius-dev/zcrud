---
ticket: 4
status: "done"
type: "feature"
v6_key: "chat-4-menu-decouple"
v6_status: "done"
---

# Menu decouple

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [M][∥ ; NOUVEAU package zcrud_menu] ZMenuRenderer trigger/contenu découplés — l'app fournit SON package de menus. Contournement actuel mesuré chez lex : subfolder_nav_zcrud.dart:151-154 ✅ LIVRÉ 2026-08-01 — VERDICT (B) VRAI PACKAGE, tranché par le OWNER puis étayé sur disque. Mesuré par l'orchestrateur : flutter analyze 0 issue, 51 tests, aucun résidu, AUCUN 'Chat'/'Message' dans la surface publique (le package sert item de liste, carte de matériel, app-bar ET message). 🔴 CE QUI INTERDISAIT LE SIMPLE CÂBLAGE, prouvé : (1) FOYER INATTEIGNABLE — ZItemActionsMenu vit dans le satellite MÉTIER zcrud_study, zcrud_chat ne peut pas en dépendre, et zcrud_core non plus (CORE OUT=0) : la dartdoc normative de z_chat_action.dart ('types de rendu RÉUTILISÉS, pas dupliqués') n'avait AUCUNE cible ; (2) DÉCLENCHEUR FIGÉ — les 3 implémentations construisent PopupMenuButton EN DUR, menuBuilder n'ouvre que le contenu, ni le geste ni la surface ni le placement ; (3) ÉTAT INEXPRIMABLE — `onSelected == null => ABSENTE` est absolu, d'où les 297 lignes que lex réécrit (lex_ui/study_item_actions_menu.dart) pour 3 entrées PRÉSENTES, INERTES et MOTIVÉES. 🔵 CE QUE LA DIRECTIVE OWNER A CHANGÉ (12 sites PopupMenuButton mesurés chez IFFD, dont workflow/agenda/récurrence — HORS étude et HORS chat) : relecture de iffd/features/folders/zcrud/folder_actions_menu_zcrud.dart, un hôte DÉJÀ branché sur nous => 3 ajouts absents de la conception initiale : ZMenuEntry.permitted (IFFD avait dû écrire sa propre data-class parce que le socle CONFOND droit et effet), ZMenuEntryIds en constantes de chaîne et NON un 4e enum (un enum d'ici serait inadoptable par zcrud_core), ZMenuEntryTile qui annule le renoncement a11y écrit dans menuBuilder. GARDE permitted REJOUÉE PAR L'ORCHESTRATEUR : rouge d'ASSERTION sur 'AD-4 — les TROIS états, dont celui que le socle ne savait pas dire'. 🟢 3 DÉFAUTS DE HARNAIS trouvés en qualifiant les rouges : un Directionality sous MaterialApp NE S'APPLIQUE PAS à la surface flottante (rendue dans l'Overlay) — la garde RTL testait un rendu LTR, la croire aurait fait 'corriger' le code ; PopupMenuItem pose une frontière de fusion au label vide => garde retendue sur getSemanticsData() (ce que le lecteur d'écran ÉNONCE) ; un assert en littéral const échoue à la COMPILATION => retendu sur une valeur runtime. ⚠️ NON COUVERT : ZItemActionsMenu n'est PAS ENCORE consommateur de la couture (le lot n'a pas le droit d'écrire zcrud_study) — migration prouvée sans perte par z_menu_supersedes_test.dart (15 capacités + 6 supériorités) mais LOT DE SUITE REQUIS, sinon deux menus coexistent et le risque CR-LEX-78 est DIFFÉRÉ, pas éliminé ; ZcrudScope.menuRenderer non posé (hôte doit monter un 2e widget) ; ZBatchActionBar/ZPageShell gardent leur PopupMenuButton en dur ; aucun hôte migré => additif pour un hôte PASSIF, à retravailler pour IFFD (retirer IffdMenuAction/iffdMenuActions) et lex (study_item_actions_menu.dart)

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-4-menu-decouple

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
