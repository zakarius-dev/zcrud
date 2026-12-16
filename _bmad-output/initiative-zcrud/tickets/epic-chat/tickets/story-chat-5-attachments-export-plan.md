---
ticket: 5
status: "done"
type: "feature"
v6_key: "chat-5-attachments-export"
v6_status: "done"
---

# Attachments export

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [M][∥ ; zcrud_chat] pièces jointes (ChatAttachmentController de lex : ZÉRO ref.*, portable à l'identique) + export multi-format (service lex déjà conforme Either/AD-5) ; ports nullables — l'app porte ce qu'elle veut ✅ LIVRÉ 2026-08-01. Mesuré par l'orchestrateur : flutter analyze 0 issue, 140 tests (74 -> +66, les 74 TOUS conservés), aucun résidu d'injection, pubspec limité à {flutter, zcrud_chat_kernel, zcrud_core}, ZPdfShareService déclaré UNE SEULE FOIS dans tout le dépôt. PORTÉ plutôt que créé : ChatAttachmentController de lex (bornes et ORDRE DE VALIDATION conservés à l'identique) et ChatExportServiceImpl ; CÂBLÉ : ZChatAttachment du kernel, ZPdfShareService de zcrud_export_ui via le port ZChatExportSink. Syncfusion et printing tenus dehors par DEUX coutures (patron z_chat_renderer.dart) : le socle produit le Markdown neutre, l'hôte rend les octets. NON PORTÉ volontairement : les 3 options MORTES du composer + d'IFFD. 🔴 R3 : 15 injections, 15 rouges d'ASSERTION ; le script s'est ARRÊTÉ SEUL sur I14 (motif ambigu, 5 occurrences) et a été réancré — c'est la garde anti-faux-vert qui a fonctionné. 🟢 DEUX DÉFAUTS DE CODE TROUVÉS PAR SES PROPRES GARDES : (1) AD-13 violé dans son propre widget — theme.formPadding écrasait minHeight:48, hauteur utile réelle 40 dp : le code DÉCLARAIT la cible sans la tenir ; (2) DÉFAUT LATENT DE C2 — _canSend n'était recalculé que par le listener du TextEditingController, donc joindre un fichier SANS RIEN TAPER laissait le bouton d'envoi éteint alors que send() acceptait le cas : la garde d'UI et celle du domaine SE CONTREDISAIENT. 🔴🔴 GARDE PRÉEXISTANTE NON MORDANTE, portée REPO-WIDE : z_chat_purity_test n'exigeait que 'flutter OU un paquet zcrud_*' — or dépendre d'un satellite zcrud SUFFIT à faire entrer une dép tierce (zcrud_export_ui tire printing, zcrud_export tire Syncfusion, zcrud_markdown tire Quill, zcrud_riverpod tire flutter_riverpod...). PREUVE REJOUÉE : avec zcrud_export_ui au pubspec la garde de pureté passait +8 VERTE. Retendue en ÉGALITÉ D'ENSEMBLE sur les arêtes sortantes. ⚠️ À VÉRIFIER DANS LES AUTRES PAQUETS : 22 satellites portent une dép tierce (cartographie faite par l'orchestrateur) — toute garde AD-57 formulée en 'flutter ou zcrud_*' est FAIBLE par construction. ⚠️ NON COUVERT : AUCUNE implémentation concrète de couture (ni picker, ni composeur PDF, ni sink) => PDF, partage et sélection de fichier ne fonctionnent chez AUCUN hôte tant que personne ne les écrit ; pas d'aperçu d'image (décodage refusé pour SM-1, thumbnailBuilder à l'hôte) ; pas de progression d'upload (lex n'en a pas non plus) ; 2 clés de libellé absentes de la table en intégrée => clé brute chez un hôte non configuré (POINT DE HANDOFF) ; slug de nom de fichier ASCII-only ('Étude' -> 'tude'), parité lex conservée et comportement lossy FIGÉ PAR UNE GARDE — à trancher avec l'owner si un hôte non-latin arrive

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-5-attachments-export

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
