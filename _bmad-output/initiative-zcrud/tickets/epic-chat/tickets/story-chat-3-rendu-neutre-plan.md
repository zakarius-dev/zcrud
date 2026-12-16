---
ticket: 3
status: "done"
type: "feature"
v6_key: "chat-3-rendu-neutre"
v6_status: "done"
---

# Rendu neutre

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [L][∥ après C2 ; NOUVEAU package zcrud_chat] ZChatRenderer sur le patron EXACT de ZListRenderer/ZReorderRenderer/ZGradientResolver + rendu neutre par défaut ZÉRO dépendance tierce ; rendu riche via ZCodec (zcrud_markdown, AD-7) ⚠️ Semantics/live region sur un contenu qui arrive progressivement — IFFD ne l'a pas ✅ LIVRÉ 2026-08-01. Mesuré par l'orchestrateur : flutter analyze 0 issue, 74 tests (38 -> +36), aucun résidu d'injection, AD-57 tenu (aucune dép. tierce au pubspec). ZChatRenderer sur le patron LITTÉRAL de ZListRenderer/ZReorderRenderer + zResolveChatBlock en chaîne TOTALE (patron zResolveGradient, même limite documentée). 🔵 DEUX DÉCISIONS STRUCTURANTES : (1) le seam est interrogé BLOC PAR BLOC et non message par message — c'est ce qui rend la prise en charge PARTIELLE possible (un hôte rend son 'mindmap' sans réimplémenter les 9 variantes) et la neutralité VÉRIFIABLE ; (2) le scope est LOCAL à zcrud_chat et non un champ de ZcrudScope — l'y mettre ferait traverser ZContentBlock la signature d'un port du cœur => arête zcrud_core -> zcrud_chat_kernel, AD-1 ROUGE. ⚠️ zcrud_markdown DÉLIBÉRÉMENT non branché en dur (il tire Quill : l'imposer à un hôte qui n'affiche que du texte est exactement ce que ZListRenderer évite pour Syncfusion) — atteignable par la couture, défaut zéro-dépendance = texte source, dégradé mais jamais absent. 🔴 R3 : 7 injections, dont le shadowing showAll d'IFFD reconstitué (rouge d'assertion 'Expected > 108.0 / Actual 108.0') et ListView(children:) => 'SliverChildListDelegate(estimated child count: 200)' — la virtualisation est donc prouvée PAR SON MÉCANISME, pas par comptage. 🟢 GARDE NON MORDANTE TROUVÉE ET RETENDUE : la règle anti-libellé-en-dur était ancrée sur `Text(` + guillemet en scan LIGNE À LIGNE ; le témoin réel (littéral à la ligne suivante ET pas premier argument) passait — 'littéral en position d'argument' n'est PAS décidable par regex, donc CIBLE DÉPLACÉE (aucun littéral porteur de mot >= 4 lettres dans les fichiers de rendu), plus stricte et indépendante de la mise en forme. ⚠️ NON COUVERT : aucun rendu riche RÉEL (markdown/LaTeX/mermaid atteignables mais non rendus — mermaid affiche son code source) ; aucun composer ni barre d'actions de bulle => runAction n'a AUCUN site d'appel d'UI ; pas de golden (neutralité prouvée sur l'arbre de textes, pas au pixel) ; SM-1 non mesuré sur le RENDU (garanti par construction, aucune garde ne compte les rebuilds du rendu) ; défilement auto pendant le streaming non traité

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-3-rendu-neutre

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
