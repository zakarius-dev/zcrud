---
ticket: "3b"
status: "done"
type: "feature"
v6_key: "chat-3b-seam-conversation"
v6_status: "done"
---

# Seam conversation

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [M] ✅ LIVRÉ 2026-08-01 — le seam de CONVERSATION manquant, + accessibleText au kernel. Mesuré par l'orchestrateur : kernel 283 (269 -> +14) et -p node 236 ; zcrud_chat 152 (140 -> +12) ; zcrud_chat_syncfusion 52 (48 -> +4) ; 0 issue partout ; aucun résidu ; UN SEUL site d'instanciation de ZChatMessageTile dans tout le dépôt (le 2e hit est la déclaration du constructeur — vérifié). REPO-WIDE au repos : melos analyze RC=0 / 0 erreur, melos verify RC=0, ACYCLIQUE, CORE OUT=0, 35 paquets, tous gates. 🔵 LA NON-PERTE N'EST PAS PROMISE, ELLE EST STRUCTURELLE — c'est la PLACE du seam : la région live est AU-DESSUS, l'itemBuilder EN DESSOUS, le seam ne porte QUE le conteneur défilant. Les deux branches (coquille tierce / ListView.builder) partagent LA MÊME FABRIQUE de tuile : un backend ne CONSTRUIT pas la tuile, il la RAPPELLE. Sans cette fabrique paresseuse, la coquille devrait reconstruire la tuile (le doublon de C6) ou le socle matérialiser N tuiles (la dette IFFD). Seule dégradation restante : ne pas appeler itemBuilder => n'affiche RIEN, panne BRUYANTE, prouvée par un témoin BlindShellRenderer. 🔵 ARBITRAGE accessibleText : le kernel n'émet QUE la donnée du bloc + ponctuation — aucune phrase, aucune langue, MÊME PAS un repli français (un libellé figé dans un socle multi-consommateurs est une régression SILENCIEUSE ; un jeton brut est BRUYANT donc corrigé). Le localisable est injecté par la couche qui possède un BuildContext via le seam ZAccessibleTextResolver, consulté pour TOUTE variante et pas seulement les blocs custom. Repli final = le kind, JAMAIS '' (un bloc muet serait invisible sans que rien ne le signale). switch exhaustif : oublier une variante casse la COMPILATION. DOUBLON SUPPRIMÉ dans l'adaptateur : la vue parallèle (217 l.), sa tuile de streaming recopiée, son résumé accessible local, son paramètre streamingText, un passe-plat de 54 l. et DEUX clés de libellé jumelles que l'hôte devait alimenter en double. La contrainte 48 dp a été REMONTÉE dans le rendu neutre, où elle vaut pour les DEUX chemins. 🟢 GARDE JUMELLE NON MORDANTE — cas d'école de la règle CLAUDE.md : la règle FR-26 du satellite Syncfusion était restée sur la forme FAIBLE (RegExp Text\(\s*['\"]) que zcrud_chat avait DÉJÀ mesurée aveugle par R3 et resserrée. Preuve : l'injection 8 laisse la règle faible VERTE et ne fait rougir que la resserrée. Deux autres cibles remontées : une garde de COMPTAGE (sources.length >= 7) se satisfait de n'importe quel fichier => assertion NOMINATIVE ; et find.byType(ListView) findsNothing ne mordait pas (SfAIAssistView monte le sien) => 'la tuile du socle est un DESCENDANT de SfAIAssistView'. ⚠️ RUPTURE D'API pour un consommateur de zcrud_chat_syncfusion : ZSfAssistConversationView, ZSfAssistRenderer et les 2 clés zchat.sf.* DISPARAISSENT => passer à ZChatConversationView + ZChatShellRendererScope(ZSfAssistShellRenderer()) et retirer les libellés jumeaux. À PORTER AU HANDOFF. ⚠️ NON COUVERT : padding/reverse non honorés par la coquille Syncfusion (SfAIAssistView ne les expose pas — on ne peut pas exiger d'un tiers ce qu'il n'a pas) ; aucune garde n'oblige un backend à APPELER itemBuilder (indécidable, on prouve seulement que ne pas l'appeler est bruyant) ; la requête ne porte pas la progression (lacune COMMUNE, pas une régression) ; le resolver n'est pas branché sur ZcrudLabels (l'hôte écrit la closure) ; streamingText n'est honoré que pour un ZTextBlock

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-3b-seam-conversation

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
