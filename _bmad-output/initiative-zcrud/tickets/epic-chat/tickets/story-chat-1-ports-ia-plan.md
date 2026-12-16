---
ticket: 1
status: "done"
type: "feature"
v6_key: "chat-1-ports-ia"
v6_status: "done"
---

# Ports ia

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [M][SÉQ — après C0, CORE-SÉRIALISÉE] ZChatTransformPort (résumer/expliquer/reformuler — réconcilie les 3 enums IFFD redondants) + ZChatStreamEvent scellé porté de lex (plus robuste que les sentinelles textuelles <RAG_THINKING> d'IFFD) ; brancher les 7 ports IA DÉJÀ posés dans zcrud_study/zcrud_flashcard, ne pas les doubler ✅ LIVRÉ 2026-08-01 : 239 tests (183→+56), analyze 0 issue, -p node 200. Port de génération UNIQUE paramétré par style ouvert (ZTypeRegistry), streaming Stream<ZResult<ZChatStreamEvent>> forme lex, jeton PAR REQUÊTE, port de contexte à site d'assemblage unique. ZQuotaExceededFailure enfin CONSTRUITE (z_chat_ai_failure.dart:218) — premier consommateur réel. Garde anti-jeton-partagé REJOUÉE PAR L'ORCHESTRATEUR (rouge d'assertion nommant fichier:ligne). 2 divergences ASSUMÉES d'avec lex : aucun variant d'erreur dans la famille scellée (lex met ChatErrorEvent dans le Right — un échec y passe pour un succès, AD-5 tranche) ; type inconnu => événement custom verbatim (lex le convertit en erreur : une extension backend y passe pour une panne). ⚠️ TROU : mes corrections backend sont arrivées APRÈS la fin du lot => reprise de flux ABSENTE, axe calcul refusé sur un argument devenu faux => CHAT-1b

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-1-ports-ia

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
