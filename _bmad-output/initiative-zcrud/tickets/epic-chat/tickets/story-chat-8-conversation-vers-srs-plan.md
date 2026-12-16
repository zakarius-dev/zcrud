---
ticket: 8
status: "done"
type: "feature"
v6_key: "chat-8-conversation-vers-srs"
v6_status: "done"
---

# Conversation vers srs

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [S][∥ ; RÉDUIT à un mapper + un filtre] « Commencer à apprendre » : pool de flashcards dossier + conversation, 3 modes. zcrud_flashcard/zcrud_session ont DÉJÀ tout — ne rien recréer ⚠️ IFFD est la RÉFÉRENCE ici, pas lex (qui ajoute un aller-retour par le dossier) ✅ LIVRÉ 2026-08-01 (v0.31.0) — NOUVEAU paquet pont packages/zcrud_chat_study, 67 tests, analyze 0 issue. Le lot est resté un PONT : 4 fichiers de domaine, 7 briques réutilisées telles quelles. Vérifié par l'orchestrateur : zcrud_chat et zcrud_chat_kernel ne dépendent NI de zcrud_flashcard NI de zcrud_study — c'est la raison d'être du paquet, désormais gardée par une preuve d'acyclicité qui LIT LES PUBSPECS RÉELS (graphe, CORE OUT=0, paquet puits, arêtes exactes, contrôle positif anti-vacuité). 🔴 L'AGENT A CORRIGÉ TROIS DE MES AFFIRMATIONS, mesures à l'appui : (1) la suppression de lex n'est PAS un hard-delete (toutes ses voies sont soft) — le hard-delete est chez IFFD et porte sur des MESSAGES ; (2) '3 modes vifs, 2 morts' est faux : un seul est mort, un autre est vivant par une AUTRE PORTE, le troisième n'est pas un mode ('non porté != mort', consigné) ; (3) PIÈGE DE PORTAGE : chez IFFD libellé et enum sont DÉCALÉS D'UN CRAN (la tuile 'à réviser' construit .test, la tuile 'Test' construit .whiteExam) — porter par le LIBELLÉ échangerait deux modes, bug invisible hors session ; mapping figé par test. 🟢 R3 a trouvé 2 vrais défauts : sa clé de dédoublonnage plaçait les deux familles dans des ESPACES DISJOINTS (une carte du dossier et sa régénération ne pouvaient JAMAIS collisionner — le cas dominant) ; et une de ses gardes était verte sous sa régression : « je mesurais BIEN mais LA MAUVAISE PROPRIÉTÉ ». ⚠️ Aucune UI, aucun câblage au moteur de session : le dernier centimètre pool -> session reste à l'hôte

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-8-conversation-vers-srs

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
