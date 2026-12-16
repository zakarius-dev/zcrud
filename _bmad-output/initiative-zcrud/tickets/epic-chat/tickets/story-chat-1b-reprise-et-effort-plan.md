---
ticket: "1b"
status: "done"
type: "feature"
v6_key: "chat-1b-reprise-et-effort"
v6_status: "done"
---

# Reprise et effort

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [S][SÉQ — correctif ciblé de C1, avant C2] 🔴 Trois faits établis APRÈS le lancement de C1 : (1) le contrat SSE de lex est REPRENABLE — id: monotone (routes.py:1479-1485), le client DOIT renvoyer Last-Event-ID (routes.py:371) + Idempotency-Key (routes.py:348) ; c'est la SEULE obligation active du client de tout le contrat, et une API zcrud est IRRÉVERSIBLE ; à modéliser SANS faire fuiter HTTP/SSE dans le domaine (AD-11), en ÉTENDANT ZChatRequestToken.requestId (l'identité de reprise EST celle d'annulation, cf. ZChatActionExecutor.cancelRequest de CHAT-0b) et non par un second mécanisme. (2) L'axe d'effort de CALCUL est DÉMONTRÉ, contrairement à la conclusion de C1 : thinkingEffort entier 1..5 existe dans LES DEUX backends (lex models/chat.py:261, IFFD base_request.py:104) — deux axes distincts, calcul (commun) et verbosité (ZChatResponseLength, propre à lex) ; la garde G16 interdisant *Effort* doit être RETENDUE, jamais affaiblie. (3) Le quota arrive par EN-TÊTES HTTP (X-Chat-Quota-*, X-Prepaid-Balance, Retry-After), jamais dans le corps => ZChatQuotaSnapshot alimentable depuis une carte de métadonnées neutre au transport. ⚠️ PIÈGE AD-10 : CHAT_QUOTA_ENABLED=False par défaut (settings.py:270) — le code de quota est écrit ET INERTE, les en-têtes NE SORTENT PAS ; une douzaine d'autres drapeaux idem => ces champs sont ABSENTS POSSIBLES, jamais garantis, et un 0 de quota restant n'est PAS une absence ✅ LIVRÉ 2026-08-01 — les 3 faits INTÉGRÉS. Mesuré par l'orchestrateur : analyze 0 issue, 269 tests (183 -> +86), -p node 222, aucun résidu d'injection. (1) REPRISE : sequenceId sur les 9 variants scellés + ZChatRequestToken.lastSequenceId/isResumption/resumeFrom — AUCUNE signature de port ajoutee, la reprise EST le jeton, et UNE SEULE identité (requestId invariant à travers resumeFrom). GARDE REJOUÉE PAR L'ORCHESTRATEUR : injection 'requestId renouvelé à la reprise' => rouge d'ASSERTION sur le test 'le flux repart APRÈS la position reçue, sous la MÊME identité' ; vert après retrait, md5sum identique. (2) EFFORT : ZChatComputeEffort = entier 1..5 (et non un enum, qui perdrait les paliers 2 et 4), low/medium/high d'IFFD PROJETÉS dessus ; G16 RETENDUE et non affaiblie — WorkflowEffort reste interdit sans exception, seules les 2 orthographes ZChatComputeEffort/computeEffort sont autorisées. (3) QUOTA : zChatQuotaFromMetadata(carte NEUTRE au transport, clés injectables) — les noms d'en-tête HTTP mis en défaut par l'état intermédiaire ont été REMPLACÉS par des clés logiques + garde G-C9b contre la récidive (AD-11). 🔵 GAIN SUR LA RÉFÉRENCE : le code d'erreur fournisseur est TOUJOURS conservé (famille typée ou ZChatProviderFailure) là où le client de lex le JETTE. ⚠️ NON COUVERT, à dire au handoff : les ports n'ont AUCUN implémenteur réel (ils rejoignent la liste des ports à 0 consommateur) ; la reprise n'est prouvée que contre un DOUBLE — la garde prouve que la position EXISTE, pas qu'un implémenteur l'HONORE, donc tripwire hôte nécessaire ; la projection low/medium/high -> 1/3/5 est un CHOIX non mesuré sur le comportement réel des backends ; la garde anti-chaîne-en-dur ne détecte que les littéraux ACCENTUÉS (un libellé anglais passerait). 🔴 INCIDENT : DEUXIÈME collision de rédacteurs sur ce paquet — un TaskStop n'a pas pris effet immédiatement et l'agent arrêté a continué d'écrire ~10 min. Le paquet est resté cohérent (arrêt du second AVANT toute injection), mais la leçon tient : après un TaskStop, VÉRIFIER l'arrêt réel par les horodatages avant de lancer un remplaçant

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-1b-reprise-et-effort

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
