---
ticket: 6
status: "done"
type: "feature"
v6_key: "chat-6-adapter-syncfusion"
v6_status: "done"
---

# Adapter syncfusion

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [M][∥ ; NOUVEAU package zcrud_chat_syncfusion] adapter optionnel pour IFFD ⚠️ AD-57 : Syncfusion vit ICI et NULLE PART ailleurs ; garde par grep négatif prouvé (aucun type Syncfusion hors de cet adapter) 🔴 REDÉCOUPÉ le 2026-08-01 après exploration VÉRIFIÉE des DEUX backends (IFFD ~/DEV/smart_learn_cloudfunctions/iffd/v3 + shared/ ; lex ~/DEV/lex_douane/backend/). 🔴 PÉRIMÈTRE ÉLARGI — l'adaptateur ne sert plus seulement à isoler Syncfusion : IFFD N'A PAS DE CONTRAT, il a un flux de TEXTE où raisonnement, erreurs, télémétrie et réponse sont MULTIPLEXÉS par des balises pseudo-XML PRODUITES PAR LE SERVEUR (<RAG_THINKING> shared/layers/orchestrator/coordinator.py, <ROUND n>, <RAG_ITERATION_n>, <CACHE_HIT>, <FINAL_ANSWER_PAYLOAD>) + un encodage des sauts de ligne en ###LINE### (tools.py:42) + des erreurs écrites en clair avec emoji dans le flux + une réponse non-stream réduite à {"data": "<markdown>"}. ⇒ La NORMALISATION de ce flux vers les événements typés du kernel est une affaire d'ADAPTATEUR, JAMAIS du noyau. Sans cette règle, les compensations d'IFFD entreraient dans le socle et DODLP/DLCFTI les porteraient sans usage — exactement l'erreur corrigée par CHAT-0r ✅ LIVRÉ 2026-08-01. Mesuré par l'orchestrateur : flutter analyze 0 issue, 48 tests, aucun résidu ; AD-57 VÉRIFIÉ (la seule occurrence hors paquet est de la PROSE dans z_chat_renderer.dart, aucun import). REPO-WIDE au repos : melos analyze RC=0 / 0 erreur, melos verify RC=0, ACYCLIQUE, CORE OUT=0, 35 paquets. 5 membres de SfAIAssistView adaptés (les 4 consommés par IFFD + messageContentBuilder par lequel le contenu REPART vers le seam de l'hôte). 🔴 LE RENDERER DÉCLINE TOUS LES BLOCS, et c'est un CHOIX MESURÉ : syncfusion_flutter_chat n'expose AUCUN widget de bloc (bulle, suggestions, toolbar, shimmer sont tous PRIVÉS) — fabriquer des puces 'façon Syncfusion' aurait été une FAUSSE adaptation. Normalisation du flux textuel d'IFFD confinée dans lib/src/data/ (pur-Dart, zéro Flutter, zéro Syncfusion, contre-garde dédiée) : sentinelle non refermée => contenu émis au fil de l'eau ; balise INCONNUE => canal thinking (>= 12 balises relevées et le backend en ajoute — un repli 'réponse' ferait réapparaître du raisonnement dans le corps) ; fermante orpheline ignorée ; marqueur coupé entre 2 fragments SSE => retenue bornée 64 car. ; '⚠️ Erreur' => Left(ZChatProviderFailure) sur TOUS les canaux (défaut n°4 d'IFFD) tandis que '⚠️ ATTENTION'/'⚠️ ÉCART' restent du CONTENU (contrôle négatif testé). 🔵 DÉCISION FORTE : AUCUN sequenceId n'est fabriqué — le fil d'IFFD n'en porte pas et son serveur n'a aucun point de reprise ; en inventer ferait croire que resumeFrom est honoré alors qu'une reconnexion REJOUERAIT le tour (quota consommé 2x). 🟢 DEUX DÉFAUTS DE GARDE : (1) la garde AD-57 grepait le mot brut et rougissait sur 21 fichiers dont les COMMENTAIRES documentent l'isolation — une garde qui rougit sur la prose expliquant son propre invariant finit désactivée ; corrigée par stripDartComments lui-même sous double contrôle ; (2) le test RTL restait VERT sous injection car sans streamingRequestId le seul Align du paquet n'était pas monté — retendu en assertant d'abord que des Align sous garde EXISTENT. 🔴🔴 INSUFFISANCE DE LA COUTURE C3, constatée et NON corrigée (périmètre) : le seam est PAR BLOC, il n'existe AUCUN seam de CONVERSATION. SfAIAssistView est une coquille de LISTE et ne s'exprime pas par ZChatRenderer => widget PARALLÈLE à ZChatConversationView au lieu d'un backend du port. Conséquence : un hôte qui choisit Syncfusion PERD la région live, le dépli inline et ZChatMessageTile, et les deux vues devront évoluer en parallèle. Un ZChatShellRenderer (port au niveau LISTE, patron ZListRenderer) aurait évité ce doublon => LOT DE SUITE À ARBITRER. Autres manques signalés : ZChatBlockRenderRequest ne porte pas le texte en cours de streaming ; ZChatMessage n'expose AUCUN résumé textuel accessible (AssistMessage.data exige un String) => un accessibleText sur ZContentBlock côté kernel réglerait le problème UNE FOIS pour tous les adaptateurs au lieu d'une réimplémentation par satellite. ⚠️ NON COUVERT : aucun ZChatRetrievalProgressEvent ni ZChatSourcesPreviewEvent émis (le fil d'IFFD ne transporte ni compte ni sources structurées — en dériver aurait été une donnée INVENTÉE) ; injection de sentinelle par le modèle non fermable (irréductible avec un protocole textuel) ; aucune golden

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-6-adapter-syncfusion

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
