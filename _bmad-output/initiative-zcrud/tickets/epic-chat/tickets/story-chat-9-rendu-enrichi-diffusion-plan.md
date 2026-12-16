---
ticket: 9
status: "done"
type: "feature"
v6_key: "chat-9-rendu-enrichi-diffusion"
v6_status: "done"
---

# Rendu enrichi diffusion

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [M][∥] blocs structurés (tableau comparatif, chronologie, diagramme — 8/9 chez lex) + épinglage et recherche de conversation + TTS à triple repli + export multi-format ⚠️ s'appuyer sur zcrud_export et ZPdfShareService EXISTANTS (piège de duplication nommé) ✅ LIVRÉ 2026-08-01 (v0.31.0). kernel 343 (+34), zcrud_chat 185 (+16), analyze 0 issue, -p node 278. 🔴 ZÉRO NOUVEAU VARIANT CRÉÉ, et c'est le résultat : les 11 types de lex ont été lus CHAMP PAR CHAMP côté serveur ET client, les 9 génériques sont DÉJÀ typés avec parité vérifiée. 3 REFUS motivés : LegalReference (vocabulaire juridique douanier), Flashcards et Mindmap (porteraient ZFlashcard/ZMindmap => arête kernel -> satellite, AD-1 ROUGE). Ils traversent en bloc ouvert, payload verbatim, round-trip exact. À la place d'un variant : une garde assertant alias ∪ refusés == catalogue lex — UN 12e TYPE CHEZ LEX ROUGIRA ICI. 🔴 A CORRIGÉ MON BRIEF : la suppression de CONVERSATION de lex est un SOFT-delete (pose deleted_at, la recherche filtre dessus) ; le hard-delete est la TRONCATURE DE MESSAGES — c'est celle-là qui est refusée, avec restore() en contrepartie. 🟢 DEUX GARDES AVEUGLES + UN BUG RÉEL : un Align sans widthFactor/heightFactor occupait toute la contrainte => cible mesurée à 600 dp (la hauteur de la FENÊTRE), garde '>= 48 dp' verte pour une raison sans rapport ; corrigé, et garde bornée PAR LE HAUT. Et « chaque bloc s'annonce » était TAUTOLOGIQUE (le repli sur le kind la satisfaisait) => exige désormais la DONNÉE. Preuve de non-morsure fournie en rejouant sur l'ancienne garde (verte) et la nouvelle (rouge). ⚠️ ZChatAttachmentStrip porte LE MÊME patron Align sans facteurs — borné aujourd'hui donc sans bug, mais sa garde a le même angle mort : LOT DÉDIÉ REQUIS

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-9-rendu-enrichi-diffusion

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
