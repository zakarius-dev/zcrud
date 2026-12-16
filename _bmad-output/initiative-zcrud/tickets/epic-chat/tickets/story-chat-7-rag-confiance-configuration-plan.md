---
ticket: 7
status: "done"
type: "feature"
v6_key: "chat-7-rag-confiance-configuration"
v6_status: "done"
---

# Rag confiance configuration

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [S][∥ après C2 ; LE PLUS LOURD, aucun équivalent existant] Experts IA (agent configurable, prompt système CÔTÉ SERVEUR comme lex — jamais exposé client comme IFFD) + sheet « Outils » (sélecteur, niveau, bascules, corpus) + CITATIONS VÉRIFIÉES à provenance typée + SCORE DE CONFIANCE explicable + micro-clarification interactive + suggestions de suivi actionnables ⚠️ poser le contrat d'action AVANT 🔴 REDÉCOUPÉ le 2026-08-01 après exploration VÉRIFIÉE des DEUX backends (IFFD ~/DEV/smart_learn_cloudfunctions/iffd/v3 + shared/ ; lex ~/DEV/lex_douane/backend/). C7 S'EFFONDRE : ce n'était PAS un lot d'implémentation. Le serveur de lex fait DÉJÀ tout ce que je comptais construire et n'envoie que des VERDICTS — citations vérifiées par machine (nodes/citation_guard.py), faithfulness_score / completeness_score / quality_grade / coverage_status / source_freshness, tous sérialisés dans done.metadata (routes.py:72-99, :1310-1322). ⇒ C7 = MODÉLISER done.metadata (carte ouverte, AD-10 : tout champ absent possible), PAS calculer de la confiance. Le client reçoit des verdicts, il n'en calcule aucun ✅ LIVRÉ 2026-08-01 (v0.31.0). Mesuré : dart analyze 0 issue, 309 tests, -p node 253. A LU le backend plutôt que deviner : 7 clés de confiance et pas une de plus, valeurs exactes des statuts, et une clé présente à null est ÉMISE TELLE QUELLE — jamais convertie en zéro. ZChatResponseConfidence et ZChatSourceFreshness CÂBLÉS (une seule déclaration dans tout le dépôt, vérifié). Garde anti-motif : 5 clés PLAUSIBLES MAIS JAMAIS OBSERVÉES interdites — riposte directe aux 5 codes d'erreur fantômes de la revue adversariale. 🔴 RÉGRESSION ATTRAPÉE PAR L'ORCHESTRATEUR AU GATE GLOBAL : la carte extra reversait les clés de sync réservées (updated_at, is_deleted) => gate reserved-keys RC=1 ; l'agent ne pouvait pas la voir (gates globaux interdits pendant la parallélisation) ; corrigé par zSanitizeExtra sur le patron ZChatConversation, verify repassé RC=0. ⚠️ Aucun adaptateur de transport : la fixture est recopiée à la main, donc si lex change une clé RIEN ICI NE ROUGIRA — le tripwire doit vivre côté hôte

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-7-rag-confiance-configuration

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
