# Handoff v3.62.0 — composer du chat, étapes de travail, résumé puis détail, indicateur de chargement

Release du 2026-12-22, tag `v3.62.0`.

Origine : Lex CR-172 à CR-182 (registre `lex_douane/docs/zcrud-change-requests.md`, émises du 2026-11-04 au 2026-11-28, mesurées par Lex au tag `v3.61.0`). Aucune CR neuve chez DODLP, IFFD ni DLCFTI au balayage du 2026-12-22. Aucun document déjà persisté n'est invalidé.

Les compensations des handoffs précédents qui n'ont pas encore été retirées le restent : cette note ne les annule pas. Les CR Lex plus anciennes encore ouvertes (CR-119, CR-154 à CR-161) ne sont pas traitées ici.

## État par CR

| CR | État | Ce qui est livré | Ce qui ne l'est pas |
|---|---|---|---|
| 172 | livré | ligne de plan et option verrouillée du sélecteur de modèle | — |
| 173 | livré | étapes de travail : projection, liste, conservation sur la réponse | — |
| 174 | livré | `ZChatPromptField`, zone de saisie d'amorce sans conversation | — |
| 175 | livré, forme minimale | pied de fil d'hôte dans la conversation, aperçu masqué | pas de type « tour verrouillé » dans le contrôleur : l'hôte assemble son tour local dans le pied de fil |
| 176 | **partiel** | présentation « résumé puis détail » de la tuile | les briques de rendu (verdict, références vérifiées, liste à cocher, action suivante, colonnes par entité) |
| 177 | livré | `ZChatQuickAnswer`, réponse courte hors du fil | — |
| 178 | livré | créneau de tête, disposition « une ligne », envoi en bande ; saisie jamais démontée | — |
| 179 | livré | `ZTextInput`, champ texte autonome | — |
| 180 | **partiel** | même interligne entre blocs, tuile en cours et tuile établie | la tenue en place du contenu quand la réponse grandit par le bas |
| 181 | livré | indicateur de chargement de l'hôte, sur les six sites du dépôt | — |
| 182 | livré | menu « + » ouvert au-dessus du déclencheur | — |

## Hôte passif

Un hôte qui n'appelle aucun paramètre nouveau compile encore et garde son rendu, à trois exceptions près, toutes des corrections de défaut :

- **Menu « + » du composer** (`ZChatComposerPickerTrigger`, donc `ZDefaultChatComposer` avec des `pickers`) : il s'ouvre désormais au-dessus du déclencheur. Sur téléphone il tombait en bas de l'écran, sur la zone de saisie.
- **Réponse en cours de plusieurs blocs** : la tuile en cours pose `gapM` (8 px par défaut) entre deux blocs, comme la tuile établie. Elle est donc plus haute de `(N − 1) × gapM` pendant le flux, et ne change plus de hauteur au règlement.
- **Saisie du composer** : elle n'est plus recréée quand deux créneaux changent ensemble. Un hôte qui n'observait pas le défaut ne voit rien.

Le reste est sans effet sans les paramètres nouveaux :

- Sans `loadingIndicatorBuilder`, les six sites rendent le même cercle Material, à la même géométrie.
- Sans `caption` ni `locked`, le menu du sélecteur de modèle est identique.
- Sans `restLayout`, `sendInBand` ni `leadingBuilder`, `ZDefaultChatComposer` garde sa bande sous le champ et son envoi à côté du champ ; la zone de saisie n'est pas reconstruite par la frappe.
- Sans `summaryDetail`, la tuile rend tous les blocs dans leur ordre. Sans `footerBuilder`, la liste a le même nombre d'éléments et l'état vide est appelé comme avant.

**Persistance.** Une réponse produite par un tour qui a annoncé des avis d'avancement porte désormais `ZChatMessage.statusNotices`, sérialisé sous la clé `status_notices`. Un hôte qui persiste `toMap()` voit cette clé apparaître dans ses documents ; les documents anciens se relisent sans elle. Un hôte qui rangeait une clé `status_notices` de son cru dans `extra` la verra lue comme ce champ.

**Égalité.** `ZChatModelOption` compare aussi `caption`, `captionKey` et `locked`. `ZChatMessage` compare aussi `statusNotices`.

## Hôte qui compensait

Retirer la compensation, sinon elle s'additionne au comportement natif.

| Compensation locale (Lex) | Retrait |
|---|---|
| `_compensateBlockGap` : interligne ajouté à l'adoption du fil | **À retirer.** Elle s'additionne au correctif : `gapM` de trop par bloc. Le test Lex « ne bouge à AUCUN cadre » rougit tant qu'elle reste. |
| Clé posée par Lex sur le champ, créneaux `editingBanner` / `progress` / `attachments` / `tools` toujours fournis avec un widget vide | Retirables : la saisie de `ZChatComposer` garde son identité quelle que soit la combinaison de créneaux. Fournir un créneau vide n'est plus nécessaire. |
| Assemblage `LexChatComposer` sur `ZChatComposerSurface` + `ZChatComposer` pour la ligne unique et l'envoi en bas | `ZDefaultChatComposer(restLayout: ZChatComposerRestLayout.singleLine, sendInBand: true)`, plus `leadingBuilder` au besoin. Voir « Écarts » : au repos, la dictée est sans libellé et les bascules ne sont pas montées. |
| Second `LayerLink` de `lex_chat_attach_menu.dart` | Retirable, **à condition** que le `menuBuilder` rende un widget à sa taille propre. Un `menuBuilder` qui rend `SizedBox.expand` occupe encore tout l'écran, avant comme après : son contenu doit alors continuer de se placer lui-même. |
| `LexChatMenuEntry.caption`, verrou dans le `onSelect` de l'hôte | `ZChatModelOption(caption:, locked: true)` et `onLockedSelect` (ou `ZDefaultChatComposer.onSelectLockedModel`). Le `select` passé à un `menuBuilder` applique la même règle : un menu d'hôte n'a plus à filtrer. |
| `ZChatController` porteur de saisie monté à l'accueil pour un simple champ | `ZChatPromptField`. La fenêtre anti-double envoi d'une seconde et le vidage du champ à l'ouverture sont dans le socle. |
| `LexiaWorkStepsList`, `ChatMessage.statusSteps` | `ZChatTurnWorkSteps.slot(controller:, labelOf:, announced:)` dans `thinkingBuilder`. `labelOf` reprend la correspondance et le filtre de `lexiaWorkSteps` (rendre `''` écarte un avis). Les avis sont conservés par `ZChatMessage.statusNotices`. |
| `LexiaAnswerCardsBlockGate`, provider de dépli, bloc `answer_cards` rendu vide à sa position | `ZChatSummaryDetail(summaryBlockOf:)`. `AnswerCardsView` reste le rendu du bloc de résumé. |
| Feuille modale `answer_ready_paywall.dart` | `footerBuilder` : la question en `ZChatMessageTile`, le gabarit sous `ZChatObscuredPreview`, les choix de l'hôte. Rien n'entre dans le fil du contrôleur. |
| `_AnswerCard`, `lexiaQuickAnswerText` | `ZChatQuickAnswer`. La coupe à trois phrases reste côté hôte (`plainTextOf`) si elle est voulue : le socle borne en lignes. |
| `TextField` de `_CreateKeyDialog` | `ZTextInput(maxLength: 60, autofocus: true)`. |
| — (aucune) | Brancher `LexLoadingIndicator` par `ZcrudScope(loadingIndicatorBuilder:)` au composition-root. |

`LexChatSettleHold` (tenue en place au règlement) **reste** : le second point de CR-180 n'est pas livré.

### Tripwire recommandé

Sur chaque compensation gardée, un test qui affirme la perte du côté hôte : quand le socle corrige, il rougit et désigne le doublon. Le test Lex de CR-180 en est l'exemple — il rougit de 8 px tant que `_compensateBlockGap` reste.

## Ce qui est livré, par paquet

### `zcrud_core`

- `ZcrudScope.loadingIndicatorBuilder`, `ZLoadingIndicatorBuilder`, `ZLoadingIndicatorSize` (`page`, `inline`), `ZLoadingIndicator`. Le paramètre est relayé par `copyWith` et `derive` et comparé par `updateShouldNotify`. Sites : `ZSubmitButton`, `ZAppFileField` (résolution, envoi), `DynamicList` en chargement. En gabarit `inline`, l'indicateur de l'hôte reçoit des contraintes serrées (20×20 ou 16×16). L'annonce « chargement » reste portée par le widget appelant.
- `ZTextInput` : sans `ZFormController`, `ZFieldSpec` ni `ZcrudScope`. `maxLength` et compteur « n / max » (annonce des caractères restants par la localisation Material), `showCounter`, `autofocus`, `onChanged`, `onSubmitted`, `label`, `hintText`, `helperText`, `errorText`, `prefixIcon`, `suffixIcon`, `enabled`, `readOnly`, `obscureText`, `minLines`, `maxLines`, `keyboardType`, `textInputAction`, `textCapitalization`, `inputFormatters`. Décoration et libellé viennent des mêmes sources que les champs de formulaire.
- Garde de source : aucun `CircularProgressIndicator(` dans le `lib/` d'un paquet hors de `z_loading_indicator.dart`.

### `zcrud_ui_kit`, `zcrud_list`

- `ZLoadingState` et le chargement de page de `ZSfDataGridRenderer` passent par `ZLoadingIndicator`. Le second n'était pas dans la demande (Lex ne consomme pas `zcrud_list`) : il est traité pour que le seam soit sans exception. Recensement du dépôt : six cercles, pas un de plus.

### `zcrud_chat_kernel`

- `ZChatMessage.statusNotices`.

### `zcrud_chat`

- **Sélecteur de modèle** : `ZChatModelOption.caption` / `captionKey` / `locked` ; `ZChatComposerModelSelector.onLockedSelect` / `lockedMark` ; `ZDefaultChatComposer.onSelectLockedModel` / `modelLockedMark` ; clé `zchat.modelLocked` (repli « Verrouillé »). Sans `onLockedSelect`, une option verrouillée est inerte et le menu reste ouvert.
- **Amorce** : `ZChatPromptField`, `ZChatPromptSendTarget`. Texte rendu sans ses espaces de début et de fin ; saisie vide ignorée ; deux appuis rapprochés donnent un appel ; `clearOnSubmit` vrai par défaut.
- **Composer par défaut** : `leadingBuilder`, `restLayout`, `sendInBand`. L'envoi en bande est épinglé hors de la zone qui défile.
- **Étapes de travail** : `ZChatWorkStep`, `ZChatWorkStepState`, `ZChatWorkStepLabel`, `zChatProjectWorkSteps`, `ZChatWorkStepList`, `ZChatTurnWorkSteps` ; clés `zchat.workSteps`, `zchat.workStepDone`, `zchat.workStepActive`, `zchat.workStepPending`. Une étape annoncée que le flux n'a jamais atteinte disparaît au règlement, sauf `completeAnnounced`.
- **Résumé puis détail** : `ZChatSummaryDetail` ; `summaryDetail` sur `ZChatMessageTile`, `ZChatConversationView`, `ZChatConversationScreen` ; clés `zchat.showDetail`, `zchat.hideDetail`. Une réponse en cours se rend dans l'ordre d'arrivée ; le résumé passe en tête au règlement.
- **Fil** : `footerBuilder` sur `ZChatConversationView` et `ZChatConversationScreen` ; `ZChatObscuredPreview` ; `zChatBlockGap`.
- **Hors du fil** : `ZChatQuickAnswer`, `zChatFlattenMarkdown`.

## Écarts à la demande, et ce qui n'est pas livré

- **CR-173 — le modèle d'étape vit dans `zcrud_chat`, pas dans le noyau.** Une garde du noyau interdit un libellé d'affichage dans le domaine ; elle a raison. Seule la donnée (`statusNotices`) est au noyau.
- **CR-175 — pas de « tour verrouillé » typé.** Le socle fournit la place (pied de fil) et l'aperçu masqué ; l'hôte y monte sa question et ses choix. La question locale n'a ni identité ni existence dans le contrôleur. Une coquille de liste tierce ne reçoit pas le pied de fil.
- **CR-176 — briques de rendu non livrées.** Verdict, références avec état de vérification, liste à cocher, action suivante, colonnes par entité : `zcrud_chat` est un paquet sans Material qui n'invente ni glyphe ni couleur, et ces briques ont besoin de marques visuelles. Elles relèvent d'un satellite ou de jetons à concevoir. `ZContentBlock` reste scellé : aucune variante neuve. `ZChatNotebookView` et `ZChatNotebookScreen` ne relaient pas `summaryDetail`.
- **CR-178 — disposition « une ligne ».** Saisie vide, seuls le `+`, la dictée (sans libellé), l'arrêt et l'envoi sont montés ; bascules, outils, effort et modèle reviennent avec la bande au premier caractère.
- **CR-180 — tenue en place non livrée.** Dans une liste inversée, garder le texte en place quand la réponse grandit par le bas demande une correction de défilement dans le cadre même de la mise en page, ce que seule une liste à slivers sait émettre. Un rappel après règlement arriverait un cadre trop tard, soit ce que la compensation de Lex fait déjà.
- **CR-182 — la correction suggérée ne suffisait pas.** Sous `Positioned.fill`, un `Align` à `widthFactor: 1` garde la taille de l'écran. La boîte suiveuse est désormais le menu lui-même, comme pour le sélecteur de modèle et le menu d'actions d'une conversation, qui n'avaient pas le défaut. Le menu « longueur de réponse » garde une boîte plein écran, sans recalage : il n'a pas le défaut et n'est pas modifié.
- **Ligne secondaire en italique** (CR-172, CR-173, CR-177) : le paquet n'a pas de jeton de texte secondaire. Un hôte qui veut une couleur ou une taille passe par son `menuBuilder` ou ses glyphes.

## Gardes de source ajustées

Trois gardes existantes de `zcrud_chat` ont été ajustées, sans changer la propriété qu'elles tiennent :

- CMP-F5 (le composer ne fabrique aucun contrôleur de saisie) : son témoin de non-vacuité suit le nouveau point de liaison, `composer: widget.controller.composer`.
- G-R10 (aucun littéral porteur de mot dans un fichier de rendu) : les directives `part` sont exemptées au même titre que `import` et `export`. Rejouée par mutation : un littéral dans le fichier `part` la fait rougir.
- Le champ d'amorce vit dans `z_chat_prompt_field.dart`, partie de la bibliothèque du composer : il crée son propre contrôleur de saisie, ce que le fichier du composer n'a pas le droit de faire.

## Vérification

Rejouée au repos le 2026-12-22, après la montée de version :

- `melos run generate` : RC=0, aucun fichier généré modifié.
- `melos run analyze` : RC=0 sur tout le dépôt, sans erreur ni avertissement.
- `melos run verify` : RC=0 (tous les gates, dont `consumption-recipe`, `web`, `reserved-keys`, `codegen-distribution`, `compat`).
- `flutter test --no-pub` depuis le dossier de **chacun** des 42 paquets : 41 verts, 14937 tests. Paquets modifiés : `zcrud_core` 2746 tests (2715 avant), `zcrud_chat` 1224 (1108), `zcrud_chat_kernel` 729 (725), `zcrud_ui_kit` 422 (419), `zcrud_list` 70 (69), `zcrud_html` 25.
- `zcrud_generator` : rouge **environnemental** connu, 75 échecs de même cause (`Unsupported operation: Isolate.packageConfig`, via `build_test`). Son `lib/` et son `test/` sont identiques à l'octet au tag `v3.61.0`.

Chaque garde ajoutée a été jouée par mutation : rouge par assertion, fichier restauré par copie, empreinte identique avant et après, aucun marqueur d'injection restant. Les trois défauts corrigés (menu « + », saisie démontée, interligne) ont d'abord été reproduits par un test rouge.

### Un défaut livrable trouvé par le balayage, hors vague

`zcrud_html` ne compilait plus : `flutter_html` 3.0.0 accepte `html ^0.15.5`, et `html` 0.15.7 a retiré une fonction qu'il appelle. Le verrou de dépendances local avait glissé vers 0.15.7 ; un hôte qui résout à neuf aurait eu le même échec. `zcrud_html` déclare désormais `html: '>=0.15.5 <0.15.7'`, sans l'importer. Un hôte qui consomme `zcrud_html` et forçait lui-même cette version peut retirer son forçage.

## Versions

Les 42 versions de paquets et leurs dépendances internes sont alignées sur `3.62.0`. La recette `docs/private-git-consumption.md` épingle `v3.62.0`. Les outils `tool/binding_conformance` et `tool/reserved_keys_gate` restent en `0.0.1`. Pas de publication pub.dev, pas de dépôt hôte, pas de site.
