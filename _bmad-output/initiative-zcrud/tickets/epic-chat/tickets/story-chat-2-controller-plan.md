---
ticket: 2
status: "done"
type: "feature"
v6_key: "chat-2-controller"
v6_status: "done"
---

# Controller

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [M][SÉQ — après C1, CORE-SÉRIALISÉE] ZChatController ChangeNotifier PUR (AD-2, aucun gestionnaire d'état) ; rebuilds granulaires par ValueListenable ⚠️ le tic d'un flux ne doit PAS reconstruire toute la conversation (précédent CR-69 : garde à compteur de builds) ✅ LIVRÉ 2026-08-01. NOUVEAU package Flutter packages/zcrud_chat (le kernel étant PUR-DART, un ChangeNotifier ne peut pas y vivre) — patron exact zcrud_study_kernel -> zcrud_study. Mesuré par l'orchestrateur : flutter analyze 0 issue, 38 tests ; REPO-WIDE melos analyze RC=0 / 0 ERREUR et melos verify RC=0 (ACYCLIQUE, CORE OUT=0, 33 packages, tous les gates). 🔴 CAMPAGNE R3 JOUÉE PAR L'ORCHESTRATEUR LUI-MÊME (l'agent s'est figé 32 min au mot près où il l'ouvrait, puis son remplaçant a été arrêté en cours) — 4 injections dans le VRAI code de production, toutes rouges d'ASSERTION (0 erreur d'analyse), vertes après retrait, restauration par copie et md5sum conforme : (A) notifyListeners() a chaque frappe => LES DEUX moitiés de SM-1 tombent — c'est l'objectif produit n°1 du dépôt, et la garde COMPTE les rebuilds par tranche (composer/messages/streamText/progress/live/global), ce n'est pas une garde de présence ; (B) jeton d'INSTANCE _current (le défaut IFFD exact) => garde structurelle G-CH3 + test de concurrence tombent ensemble ; (C) confirmation court-circuitée => 3 tests du flux d'action tombent, dont 'une cascade Q+R exige la confirmation MEME sur un verbe déclaré non destructeur' ; (D) saisie jetée au lieu d'être restituée (défaut IFFD l.3647) => 'la saisie tapée PENDANT le flux survit à l'annulation' tombe ; (E) import de provider => la garde de pureté AD-2/AD-15 tombe. ⚠️ INCIDENT : l'agent R3 arrêté avait laissé SON injection en place (jeton d'instance + 2 sites d'usage) — paquet trouvé ROUGE, injection identifiée par son marqueur et retirée à la main, annulation restaurée sur _tokens[action.requestId] conformément au noyau qui documente 'jamais la courante'. Leçon : APRÈS TOUT ARRET D'AGENT, VÉRIFIER QU'AUCUNE INJECTION NE SUBSISTE (grep du marqueur ET rejeu des tests) — un agent arrêté en pleine campagne R3 laisse le code CASSÉ PAR CONSTRUCTION

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-2-controller

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
