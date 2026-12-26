# Changelog

Toutes les modifications notables de `zcrud_chat` sont documentées dans ce
fichier. Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

## 4.1.0 — 2026-12-26

### Ajouté

- `ZChatNotebookScreen.confirmRemoveSource` : confirmation demandée avant de retirer une source du panneau. `null` (défaut) : le retrait reste immédiat.

### Corrigé

- Clavier : toutes les commandes du chat s'atteignent par Tab, s'activent par Entrée ou Espace (web compris) et portent, au clavier seulement, un anneau à la couleur de focus du thème — envoi, artefacts, palette de transformation, sources, étapes de travail, capture, diffusion, sélecteur de modèle, rangée du composeur (dont « Ajouter » et le réglage de longueur), candidats de saisie, citations, feuille de réglages, export, pièces jointes, « Afficher plus », tuiles et liste de conversations. Une commande désactivée n'est pas focalisable. L'appui long d'une conversation s'obtient par Maj+Entrée, la touche de menu ou Maj+F10.
- Menus au clavier : ouvert au clavier, un menu porte le focus sur sa première entrée ; Échap le ferme et rend le focus au déclencheur. Sur la feuille de réglages, Échap appelle `onClose`.
- `ZChatObscuredPreview` retire son contenu du parcours clavier, comme du toucher et de la sémantique.
- Message replié : chaque commande est jugée sur sa propre boîte. Entièrement visible, elle s'atteint par Tab, Maj+Tab et les flèches et s'active, même quand le reste de son bloc dépasse — renvois, bouton de détail, boutons d'un rendu fourni par l'application. Sous « Afficher plus », même à moitié, elle s'atteint une fois le message déplié, et celle qui avait le focus au moment du repli ne s'active plus. Un champ de saisie garde ses touches.
- Lecteurs d'écran : chaque renvoi `[n]` d'une réponse est un bouton à part, sous le résumé du message, qui reste dit une seule fois.
- Le focus se pose sur le nœud qui porte le nom de la commande (« Retirer », « Afficher plus », étapes de travail, capture, diffusion, retrait d'une source, en-tête de groupe…), et non sur celui de son entourage ; les noms n'y sont plus répétés. Sur le Web avec la sémantique activée, la tabulation ne boucle plus après le retrait d'une pièce jointe.
- Au toucher et à la souris, le rendu et les gestes ne changent pas ; la souris montre le curseur de clic.

### Adaptation

- Une application qui doublait des commandes du chat pour le clavier (bouton superposé, `Focus` ou `Shortcuts` autour) peut retirer ces doublons : ils ajouteraient un second arrêt de tabulation.
- Les widgets fournis par l'application (`menuBuilder`, `triggerBuilder`, `actionsMenuBuilder`, `headerBuilder`, `groupHeaderBuilder`, `sourceItemBuilder`…) portent leur propre cible clavier.
- Un menu ouvert à la souris prend le focus sans rien cercler : Échap le ferme. Au toucher, les menus d'artefacts, de longueur de réponse et `actionsMenuBuilder` ne déplacent pas le focus.
- Une feuille de réglages avec `onClose` consomme désormais Échap.
- La sémantique des commandes du chat annonce le focus : un test qui compare un de ces nœuds par `matchesSemantics` ajoute `isFocusable: true` et `hasFocusAction: true`.
- Chaque commande du chat forme son propre nœud sémantique : un test qui lit le nœud qui l'entoure (arbre sémantique, libellé d'une pièce jointe ou d'une réponse) est à mettre à jour. Le nœud d'une réponse qui cite ses sources a désormais des enfants, les renvois.
- Une application qui montait son propre `ZNotebookSourcesPanel` dans `headerBuilder` pour obtenir la confirmation peut passer à `sourcesPort` et `confirmRemoveSource` ; garder les deux afficherait deux panneaux.

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.

## 3.63.0 — 2026-12-22

### Ajouté

- `threadOverlayBuilder` sur `ZChatConversationView` et `ZChatConversationScreen` : surcouche d'hôte posée sur le fil seul, jamais sur la zone de saisie.
- `ZNotebookSourcesPanel` : `sourceItemBuilder` (ligne d'hôte qui garde le retrait du panneau par `onRemove`), `importingBuilder`, `emptyBuilder`, `loadingBuilder`.
- `ZTransformPaletteBar.entryStateBuilder` et `ZTransformPaletteEntryState` : un rendu d'hôte reçoit le focus clavier, le survol et l'appui.

### Corrigé

- Le menu de `ZChatComposerModelSelector` prend le focus à un champ déjà focalisé : Échap le referme et le focus revient au champ. Un menu d'hôte (`menuBuilder`) reçoit le même focus, pour le sélecteur comme pour le déclencheur `+`.
- Le menu d'actions d'une conversation montre l'icône **et** le libellé de chaque verbe. Un verbe `isDestructive` prend la couleur d'erreur du thème, dans le menu comme dans la rangée.
- `ZNotebookSourcesPanel(shrinkWrap: true)` : la liste défile quand le parent plafonne la hauteur, au lieu de déborder.
- `ZTransformPaletteBar` : une entrée focalisée au clavier porte un anneau à la couleur de focus du thème.

### Adaptation

- Un verbe destructif d'une conversation était rendu dans la couleur ambiante ; il est désormais à la couleur d'erreur (`ZcrudTheme.errorColor`). Un glyphe d'hôte qui fixe sa propre couleur la garde.

## 3.62.0 — 2026-12-22

### Ajouté

- `ZChatModelOption.caption` / `captionKey` : ligne secondaire sous la description. `ZChatModelOption.locked`, `ZChatComposerModelSelector.onLockedSelect` et `lockedMark` : une option verrouillée n'est jamais remontée par `onSelect`. Relais `ZDefaultChatComposer.onSelectLockedModel` et `modelLockedMark`. Clé de libellé `zchat.modelLocked`.
- `ZChatPromptField` et `ZChatPromptSendTarget` : zone de saisie d'amorce, sans `ZChatController`, avec la surface, la politique de soumission et la cible d'envoi du composer.
- `ZDefaultChatComposer.leadingBuilder`, `restLayout` (`ZChatComposerRestLayout.singleLine` : tout sur une ligne tant que la saisie est vide) et `sendInBand` (arrêt et envoi épinglés en fin de bande).
- `ZChatWorkStep`, `ZChatWorkStepState`, `zChatProjectWorkSteps`, `ZChatWorkStepList` et `ZChatTurnWorkSteps` : étapes de travail d'un tour, en direct pendant le flux puis conservées sur la réponse. Clés `zchat.workSteps`, `zchat.workStepDone`, `zchat.workStepActive`, `zchat.workStepPending`.
- `ZChatSummaryDetail` et `summaryDetail` sur `ZChatMessageTile`, `ZChatConversationView` et `ZChatConversationScreen` : le bloc de résumé désigné par l'hôte est rendu en tête, les autres blocs derrière un dépli. Clés `zchat.showDetail` et `zchat.hideDetail`.
- `footerBuilder` sur `ZChatConversationView` et `ZChatConversationScreen` : contenu d'hôte posé dans le fil après le dernier message. `ZChatObscuredPreview` : aperçu flouté, inerte et muet.
- `ZChatQuickAnswer` et `zChatFlattenMarkdown` : réponse rendue en bref hors du fil.
- `zChatBlockGap` : interligne entre deux blocs d'un même message.

### Corrigé

- Le menu du déclencheur `+` s'ouvre au-dessus du déclencheur. Il tombait en bas de l'écran, sur la zone de saisie, dès que le déclencheur était en bas.
- La saisie de `ZChatComposer` n'est plus démontée quand des créneaux apparaissent ou disparaissent de part et d'autre du champ, ni quand la bande change de côté.
- La tuile d'une réponse en cours pose le même interligne entre blocs que la tuile établie : une réponse de plusieurs blocs ne change plus de hauteur au règlement.

### Adaptation

- Un hôte qui compensait l'écart d'interligne au règlement (`gapM` par bloc) retire sa compensation, sinon elle s'additionne au correctif.
- `ZChatModelOption` : `==` et `hashCode` tiennent compte de `caption`, `captionKey` et `locked`.
- Le tour d'un message établi conserve ses avis d'avancement (`ZChatMessage.statusNotices`) ; un dépôt qui persiste `toMap()` voit apparaître la clé `status_notices`.

## 3.60.0 — 2026-10-02

### Ajouté

- `adoptTurn` accepte `afterMessageId` et `insertAt`. Le tour en vol est rendu à cette position, et les messages qui suivent restent visibles. `afterMessageId` l'emporte tant que ce message est dans le fil. `displayIndexOf` relit la position sur le fil courant.
- `ZChatShellRenderRequest.streamAnchors` et `zChatThreadSlots` donnent le même ordre à une coquille tierce.

### Adaptation

- Un hôte qui tronquait le fil pendant une régénération pour coller le tour sous sa question passe `afterMessageId` et garde le fil entier. Voir `docs/handoff-v3.60.0.md`.

## 3.59.0 — 2026-10-02

### Ajouté

- `adoptTurn` appelle `onStarted` avec le jeton avant le premier événement. `requestId` fixe cette identité. `settle: false` n'insère pas de message à la fin du flux.
- `adoptMessages` remplace le fil pendant un tour adopté. Un envoi du socle encore en vol bloque toujours le remplacement.
- `itemFrameBuilder` sur la vue et l'écran enveloppe chaque tuile de la liste par défaut. Le message vaut `null` pour un tour en vol.
- `pickerMenuBuilder` sur le composer par défaut et l'écran. `ZChatMenuSurface`, `ZChatOverlayDismiss` et `ZChatClampShift` sont exportés.
- `ZTransformPaletteBar` active ses entrées au clavier. `sectionHeaderBuilder` remplace le titre de section.
- `ZChatScopeGeneration.generate` transmet `modelId`, `providerId`, `languageTag` et `extra`. Une portée déjà occupée rend `ZChatScopeBusyFailure`.
- `ZNotebookSourcesPanel` accepte `headerBuilder`, `importingNames` et `shrinkWrap`.

### Corrigé

- Un menu recalé dans l'écran reçoit le tap sur ses entrées. Le décalage s'applique à la boîte suiveuse.
- La surface de menu par défaut a un rayon, une marge, une largeur maximale et un libellé sur deux lignes. Le focus est demandé à l'ouverture, y compris quand un champ le tient déjà.

### Adaptation

- La surface par défaut n'est plus un aplat sans marge. Un hôte qui compensait le menu, la liste à bulles, la barre de transformations, le panneau de sources ou la génération de portée retire sa compensation. Voir `docs/handoff-v3.59.0.md`.

## 3.58.0 — 2026-10-02

### Ajouté

- `ZChatController.adoptTurn` rend un tour déjà ouvert par l'hôte. Le port de flux n'est pas appelé. Sans `emitsUserMessage`, le fil n'a pas de question et la saisie n'est pas touchée.
- `send` accepte un `draft` explicite et `emitsUserMessage`. Un brouillon passé en argument n'efface pas le compositeur.
- `zChatStreamingMessageId` distingue le message fantôme de la réponse (`requestId/reply`) du message utilisateur optimiste.
- Le message posé reprend les sources, les suggestions et le niveau portés par la fin de flux.
- `menuBuilder` sur le menu `+`, les actions de conversation et le sélecteur de modèle. À défaut, la surface reprend les jetons du thème. Le menu se ferme au choix, au retour, à Échap et sur la barrière, et reste dans l'écran.
- `scrollController` et `emptyBuilder` sur la vue et l'écran. L'écran transmet `pickersEnabled`, `pickerGlyph`, les interrupteurs de réflexion, de recherche web et d'effort, et `onDictate`.
- La liste par défaut inversée conserve l'ordre du dialogue. Une coquille qui fournit `itemBuilder` reçoit l'index chronologique.
- `zChatPluralCategory` choisit le singulier des durées relatives. Les formes « un » sont des clés distinctes.
- `ZTransformPaletteBar.busyKeys`, `oneAtATime` (défaut `true`), `entryBuilder` et `sections`. Une entrée verrouillée qui a un `onLocked` reste activable et annonce l'état.
- Le panneau de sources annonce le nombre de pages, l'état vide, le chargement, l'import en cours et l'indisponibilité. Une clé d'erreur inconnue retombe sur elle-même.
- `ZChatScopeGeneration` génère un artefact de portée sans contrôleur de fil. `scopeBusy` expose les portées occupées. `onGenerated` enregistre le contenu à la place du magasin.

### Corrigé

- Le titre d'une conversation prend la largeur restante. La date ne dépasse pas 40 % de la ligne.
- La barre de transformations n'écrit plus son occupation après la destruction du widget.
- Une chaîne d'ingestion non reconnue n'est plus affichée comme prête.

### Adaptation

- Une transformation en cours bloque les autres tant que `oneAtATime` reste à son défaut.
- L'identité du message en cours est `zChatStreamingMessageId(requestId)`, plus `requestId`.
- Le temps relatif par défaut dit « il y a 1 an », plus « il y a 1 an(s) ». Un hôte qui passe `timeFormatter` ne change pas.
- Les hôtes qui redessinaient le tour adopté, les menus, la liste, le titre, la barre de transformations, le panneau de sources ou la génération de portée retirent cette compensation. Voir `docs/handoff-v3.58.0.md`.

## 3.57.0 — 2026-10-01

### Ajouté

- `ZChatController.streamBlocks` expose, pendant le tour, les segments déjà fermés et le texte encore ouvert. La tuile en cours les rend dans cet ordre dès qu'un bloc structuré est arrivé. Un tour encore tout en texte continue de passer par `streamText`.
- `ZChatCitationTap` sur la vue et les deux écrans : le rappel reçoit le message et l'index (à partir de 1). La tuile et le rendu de bloc gardent `void Function(int)`.
- Le menu d'actions replié d'une conversation s'ouvre en overlay. `actionsGlyph` remplace le libellé du déclencheur ; le nom accessible de l'action reste annoncé quand une icône tient lieu de texte.
- `ZTransformPaletteEntry.lockedWhen` laisse une entrée visible mais inactive. La barre appelle `onLocked` et ignore un second geste tant que le futur de `onSelect` n'est pas terminé.
- `generateForScope` accepte un fil vide : la requête part avec `allowEmptyNotes`. Un sujet exigé et vide est toujours refusé.
- `ZNotebookSource.errorKey` et `pageCount`. `attach` accepte `fileId`. Le panneau peut confirmer un retrait et propose Actualiser.
- `ZChatComposerPickerTrigger.enabled` et `ZDefaultChatComposer.pickersEnabled`. Au repos, le menu `+` se désactive tant qu'une requête du contrôleur est en vol.

### Corrigé

- Le menu du sélecteur de modèle reste dans l'écran, dans les deux axes et les deux sens de lecture. Un libellé trop long est tronqué.

### Adaptation

- Un rappel `onCitationTap` passé à l'écran ou à la vue doit accepter `(ZChatMessage message, int index)`. Celui de la tuile ne change pas.
- Une redéfinition de `ZNotebookSourcesPort.attach` doit accepter `fileId`.
- `ZTransformPaletteBar.onSelect` renvoie un `Future<void>`.
- Les hôtes qui redessinaient le tour en cours, le menu de modèle, le menu d'historique, la barre de transformations, le panneau de sources ou le `+` désactivé retirent cette compensation. Voir `docs/handoff-v3.57.0.md`.

## 3.56.0 — 2026-09-30

### Ajouté

- Créneau `thinkingBuilder` sur la tuile, entre l'identité et le premier bloc, y compris sur la bulle en cours. `ZChatStreamProgress` porte les avis `statuses` et le raisonnement cumulé. Les événements `status` et `reasoning` n'exigent aucun agent.
- `onCitationTap` sur le rendu d'un bloc de texte. Les renvois `[n]` sont activables ; l'index part de 1. `ZChatController.citationSource` résout la source sur le message, sinon sur la progression de la requête.
- Les écrans de conversation et de notebook acceptent un contrôleur externe. Fourni, l'écran ne le crée pas et ne le libère pas.
- Au repos, un instantané suivant du dépôt remplace le fil sans `attach`. Une génération en vol n'est ni annulée ni écrasée.
- `generateForScope` et la barre de portée (`artifactScopeId`, `transformPalette`) sur l'écran notebook, à côté du créneau d'en-tête.
- Panneau de sources, barre de palette et vue de référence d'un artefact (titre et corps). L'export PDF du fil n'apparaît que si un `ZChatExportPort` est fourni.
- `retainFailed` sur le contrôleur de pièces jointes (défaut `true`). `false` retire un envoi refusé de la file, qui ne consomme plus `maxFiles`.
- `ZChatAttachmentPicker.pick` reçoit `maxBytes`. `fileTooLarge` est une cause de refus relayée, avant lecture du fichier.
- Sous 360 dp, les actions d'une tuile de conversation se replient dans un menu. La date se tronque.

### Corrigé

- À la clôture d'un tour, chaque bloc structuré ferme le segment de texte ouvert. L'ordre de lecture est celui du flux. Le texte en cours de streaming reste la concaténation du canal.
- Le menu du sélecteur de modèle s'ancre au-dessus du déclencheur. Un déclencheur en bas d'écran ne place plus le menu hors cadre.

### Adaptation

- Toute redéfinition de `ZChatAttachmentPicker.pick` doit accepter le paramètre nommé `maxBytes`. Les appels qui ne le passent pas compilent encore.
- Les hôtes qui réordonnaient les segments, remplaçaient le menu de modèle, compensaient la date ou le débordement des actions, affichaient la réflexion dans le créneau d'identité, réécrivaient `[n]`, ou exportaient eux-mêmes le notebook, retirent cette compensation. Voir `docs/handoff-v3.56.0.md`.

## 3.34.0 — 2026-08-29

### Modifié (aucun changement du rendu par défaut)

- Le défaut global du socle passe à `ZReferenceProfile.neutral`
  (cf. `zcrud_core`). **Le carnet de chat ne suit pas ce défaut** : il possède
  sa propre référence auditée (`ZChatNotebookReference`) et la garde comme
  rendu par défaut. Un hôte qui n'a rien déclaré voit **exactement** le même
  chat qu'avant — accent d'outils, neuf accents de capacité, séquence
  d'occupation de 7 teintes et tempo de 2 s inchangés.
- La bascule aurait éteint ce rendu : `zBusyPaletteOf` et `zLegacyOrIn` rendent
  désormais la valeur neutre dès que le profil est absent. Le repli **local** de
  `ZChatNotebookSkin.resolve` retombe donc explicitement sur
  `ZChatNotebookReference` au lieu de l'arbitrage global.
- L'échappatoire reste entière et inchangée :
  `ZcrudScope(theme: ZcrudTheme(referenceProfile: ZReferenceProfile.neutral))`
  éteint la référence du carnet comme avant (accents au rôle
  `ZColorSlot.primary`, séquence d'occupation vide, canaux non chromatiques
  intacts). La chaîne **paramètre > jeton > référence** est inchangée.

### Tests

- Les gardes d'inertie APPD-2 sont conservées **telles quelles** et restent
  vertes : ce sont elles qui ont détecté la dégradation.
- Garde ajoutée : « le carnet garde sa référence quand le socle, lui, ne la
  garde pas » — elle vérifie d'abord, par sonde, que `zBusyPaletteOf` rend bien
  `null` sans profil (sinon elle ne prouverait rien), puis que le rendu par
  défaut est identique sans `ZcrudScope` et sous un `ZcrudScope` muet, et
  qu'un `neutral` déclaré éteint toujours.

## 3.32.0 — 2026-08-29

### Modifié (gardes — aucun changement de comportement)
- 🔴 **La garde de pureté anti-couleurs voyait deux formes sur onze.** `z_chat_purity_test.dart` ne portait que `\bColors\.` et `\bColor\(0x` : neuf façons d'écrire une couleur littérale y étaient **inertes**, mesuré par injection dans `lib/` — `Color.fromARGB(`, `Color.fromRGBO(`, `Color( 0xFF…)` (une simple espace après la parenthèse suffisait à passer), `Color(4280391411)` en base 10, la même en **multi-ligne**, `Color.from(red: 0.2, …)` à composantes littérales, un hexadécimal de couleur écrit **hors** de `Color(` (`0x2196F3`, `0x80112233`), et un entier décimal nu de la plage ARGB opaque.
- La garde applique désormais **deux passes** : ligne à ligne (numéro exact) puis **contenu joint** hors commentaires — c'est cette seconde passe qui traverse les sauts de ligne et attrape les formes multi-lignes. Les motifs sont ceux du patron de `zcrud_core`, adaptés aux exemptions du paquet.
- L'exemption FR-26 encadrée reste **nominative et de même portée** : `z_chat_notebook_reference.dart` et `z_chat_composer_reference.dart`, exemptés des seules règles de COULEUR, jamais des règles AD-13 ni de `TextStyle(`. Les cardinaux (5 règles couleur ligne à ligne, 3 sur contenu joint, 5 règles hors exemption, 2 fichiers exemptés) sont assertés : une exemption ou une règle ne bouge que délibérément.
- **Renoncement documenté** : un hexadécimal de 8 chiffres dont l'octet de tête n'est ni `F…` ni `80` n'est pas distinguable textuellement d'un masque de bits, d'une sentinelle ou d'une graine de hachage. Élargir à `0x[0-9a-fA-F]{8}` rougirait sur du code correct — dont le `clamp(1, 0x7fffffff)` réel de `z_chat_tile_shell.dart`. Le coin est laissé non couvert plutôt que la garde rendue désactivable ; huit usages légitimes sont figés en contre-preuves de non-faux-positif.
- Le durcissement rejoué sur tout `lib/` n'exhume **aucun défaut livré** : le seul site hexadécimal hors fichiers de référence est cette sentinelle de `clamp`, légitime et muette.

### Notes de portage
- **Aucun impact consommateur** : `lib/` est inchangé à l'octet, aucune API ne bouge. Le lot ne touche que `test/`.

## 3.30.0 — 2026-08-29

### Modifié
- 🔴 **La palette de l'indicateur d'occupation est désormais un ALIAS de la référence du socle** : `ZChatNotebookReference.busyPalette` pointe sur `ZBusyPaletteReference.colors` (`zcrud_core`) au lieu de recopier les sept teintes. Le signal « quelque chose se génère » n'appartient à aucun module — une feuille de génération d'étude et une conversation le rendent à l'identique. **Aucune valeur ne change** : les sept teintes et le tempo de 2 s du chat sont inchangés à l'octet.
- **Le jeton de socle `ZcrudTheme.busyPalette` atteint le chat** : la chaîne de `ZChatNotebookSkin.resolve` devient paramètre > `chatBusyPalette` > `busyPalette` (socle) > référence. Un hôte qui posait déjà `chatBusyPalette` garde exactement sa préséance.

### Ajouté (profil de référence)
- **`ZChatNotebookSkin.resolve` honore `ZcrudTheme.referenceProfile`** au dernier maillon de ses membres **couleur**. Sous `legacy` (le défaut) le rendu est inchangé, valeur par valeur. Sous `neutral` : l'accent d'outils et les accents de capacité prennent le rôle Material 3 de l'hôte (premier plan du slot `primary`), et l'indicateur d'occupation tombe à **une** teinte `ColorScheme.primary` — donc sans animation. Les canaux non chromatiques des capacités (libellé, pastille) et toute la géométrie restent intacts : un profil neutre efface des couleurs, jamais une information.
- `ZChatNotebookStyle.neutralAccent` — la teinte qui remplace les accents de référence sous un profil neutre, `null` sous le profil par défaut. `ZChatNotebookStyle.busyPalette` peut désormais être **vide** : « aucune séquence n'est due », l'appelant peint une teinte ambiante unique.

### Notes de portage
- **Hôte passif** : rien à faire — le rendu par défaut est figé par une garde d'inertie (séquence, tempo, accent d'outils, neuf accents de capacité, en toutes lettres).
- **Hôte qui pose son propre `ZChatNotebookSkin` ou ses jetons `chat*`** : sa déclaration prime toujours, y compris sous un profil neutre. Rien à retirer.
- **Hôte qui passe à `ZReferenceProfile.neutral`** : il perd volontairement le code-couleur de référence des capacités (elles prennent toutes le rôle `primary`) ; la distinction reste portée par le libellé et la pastille. S'il tient à des accents distincts, il les déclare par `capabilityAccents` ou par jeton.

## 3.27.0 — 2026-08-28

### Modifié
- 🔴 **Le menu d'artefact s'ancre de façon ADAPTATIVE par défaut** : vers le bas quand la place suffit, vers le haut quand elle manque en dessous — la place étant mesurée dans le viewport défilable et l'overlay, pour que le menu ne recouvre ni la saisie ni l'ancre. Quand aucun côté ne suffit, le plus vaste l'emporte. `ZChatArtifactMenuAnchor.below` rend l'ancrage historique à l'octet ; `above` l'inverse. Relayé par la vue et l'écran notebook.

### Ajouté
- **Élévation de la carte de message** : `ZChatTileShell.elevation` et `shadowColor`, `null` ⇒ arbre identique nœud pour nœud — l'ombre vit dans la même décoration, aucune surface n'est intercalée. Ombres calibrées sur la table Material, référence dans le fichier audité.

### Corrigé
- Le suiveur du menu ne couvrait qu'une hauteur d'overlay : les taps sous le glyphe étaient refusés par le test de frappe. Attrapé par sept gardes de lots antérieurs.

## 3.26.0 — 2026-08-28

### Ajouté (mode d'activation)
- **Le geste d'un artefact à verbe unique se règle PAR ITEM** : `menu` (défaut — le menu à option unique, comportement historique inchangé), `direct` (exécution au clic), ou `confirm` (exécution précédée d'un dialogue de confirmation au message personnalisable, avec repli localisé). Le mode `confirm` passe par le **portail de confirmation existant** — jamais deux questions : un verbe destructeur est routé vers sa question destructrice.
- Les specs-verbes d'un hôte (modifier, régénérer, supprimer) posées dans la grille déclarent `direct` : exécution immédiate, sans menu.

### Ajouté
- **Position déclarable du créneau hôte** de la rangée d'artefacts : au-dessus (défaut inchangé), en dessous, ou **dans la même grille** — soumise alors au même repli responsive que les artefacts.

### Retiré
- 🔴 **Le drapeau de teinte permanente** (spec, rendu, relais) — cf. le noyau. La règle restaurée est gardée par un tripwire : la teinte dit l'état, et rien d'autre.

## 3.25.0 — 2026-08-27

### Ajouté
- **Gestes d'entrée, en ports et créneaux** : port de collage, zone de dépôt, rappel du dernier message sur flèche haut, compteur adossé au port de mesure. Le socle **reçoit et transmet** — il ne lit pas le presse-papier, n'ouvre aucun fichier, ne compte aucun jeton.
- **Déclencheurs de contexte** (`@` et `/`) : reconnaissance dans la saisie et présentation des candidats fournis par l'hôte, appuyées sur le vocabulaire du noyau. Le socle **ne filtre pas, ne trie pas, ne tronque pas** et n'exécute aucune commande ; un plafond de candidats est **transporté, jamais appliqué**.
- **Session vocale continue** : la boucle écouter → soumettre → énoncer → réécouter, qui manquait entre deux ports déjà présents. Elle **appelle** la dictée ponctuelle existante au lieu de la dupliquer, et **refuse d'envoyer sans surface de relecture montée**.
- **Porteur de créneaux pour les écrans assemblés** : styliser une pièce du composer sans remonter un composer entier — et **sans perdre** les cinq câblages que l'écran fait pour l'hôte (contrôleur de réglages, feuille projetée, badge et son arbitrage, sélecteur de routeur, jetons).

### Attention
- 🔴 **Déclarer à la fois le remplacement total du composer et le porteur de créneaux lève en debug** : deux intentions contradictoires. Le remplacement total reste l'échappatoire et prime. Migrer en **un seul** changement.
- 🔴 **Hôte ayant câblé sa propre boucle dictée ↔ énoncé** : la **retirer** avant d'adopter le créneau vocal, sous peine de **deux micros ouverts**.
- **Hôte ayant compensé** par un composer complet pour styliser une pièce : il retire ce composer, passe le porteur, et **récupère** le câblage — s'il avait recopié l'arbitrage du badge, il doit le retirer, sinon double comptage.
- Le créneau de modèle **prime** sur le sélecteur de routeur quand une session de routage est déclarée.
- La flèche haut ne rappelle le dernier message que dans un champ **vide** : dès qu'il contient du texte, la touche garde son sens de navigation.

## 3.24.0 — 2026-08-27

### Ajouté
- **Neuf rangs déclarés dans le composer** — annonces (état, bandeau d'édition, progression), propositions (suggestions, pièces jointes, capture), l'ancre (champ et envoi), accessoires (outils, compteur). C'est le **rang** qui fait qu'une vignette ajoutée pousse le champ sans sortir du cadre. Créneau non fourni ⇒ **aucun nœud** dans l'arbre.
- **Le cadre du composer** consomme les quatre jetons de thème — précédence paramètre > jeton > rien.
- **Bande d'état** et **états d'envoi** : le socle **rend** ce que l'hôte lui donne ; il ne sonde pas le réseau et n'applique aucune politique de quota.
- **Pièces jointes de bout en bout** : aperçu monté au rang des propositions, progression au rang des annonces, tranche d'état de téléversement (un **compteur** de transferts, deux envois simultanés étant nominaux), trois causes de rejet distinguées, geste de relecture sur une vignette.
- **Suggestions** agrégées **par conversation** et rendues au rang des propositions — montées seulement si l'hôte déclare quoi faire d'une suggestion, le socle n'arbitrant pas entre « semer le texte » et « exécuter l'action ».
- **Brouillon** sauvegardé et restauré par le port du noyau. Le socle **ne persiste rien lui-même** ; port absent ⇒ inerte, rien ne lève.
- **Puce d'outil** et **puce à paliers**, pilotées par ce que le noyau porte déjà ; **description** et **badge** sur une option de modèle.
- **Teinte permanente d'artefact** (`alwaysAccented`) : la couleur peut dire la **nature** de l'artefact, là où le défaut la réserve à son **existence**. Opt-in strict.

### Attention
- 🔴 **Le bandeau d'édition change de place** chez un hôte utilisant le composer par défaut : il passe de juste au-dessus du champ au haut du cadre. Qui compensait cette position par une marge ou un séparateur doit la **retirer**.
- **Une saisie en cours l'emporte sur un brouillon restauré** — vérifié à l'entrée **et** après l'attente asynchrone, puisque c'est pendant celle-ci que l'utilisateur peut s'être mis à écrire.
- **Hôte ayant compensé le cadre** par sa propre boîte : la retirer **au moment où il pose un jeton**, sinon double contour et double rayon.
- Les bascules existantes **n'ont pas été migrées** vers la puce commune : mesure faite, les pixels sont identiques mais les deux familles n'ont pas la même source d'état — migrer aurait imposé de **fabriquer** une donnée que la source ne possède pas.

## 3.11.0 — 2026-08-23

### Ajouté
- **`ZChatTranscriptBinding`** : la mécanique « flux → messages, envoi → persistance » écrite une fois — abonnement unique à `transcript.messages(id)`, `attach` au premier instantané seulement, `append` d'un message nouveau / `update` d'un message connu quand un tour se règle, `Left` publiés, `dispose` qui annule. `ZChatNotebookController` la **compose** (plus de copie).
- **`ZChatConversationController`** : symétrique du contrôleur de Notebook — `ZChatController` + transcript ; sans `transcript`, comportement identique sur `initialMessages`.
- **`ZChatConversationScreen(transcript:)`** : fourni, le fil vient du dépôt et chaque tour y est écrit ; absent, `initialMessages` reste la source (arbre identique).

## 3.9.0 — 2026-08-23

### Changé
- La résolution et le port routé d'artefact transportent le fournisseur par `ZChatArtifactGenerationRequest.providerId` ; `extra['provider_id']` n'est plus ni écrit ni lu.

### Retiré
- `kZChatArtifactProviderIdKey` (un seul canal par donnée). Rupture compilée pour un hôte qui l'importait — lire `request.providerId`.

## 3.8.0 — 2026-08-23

### Ajouté
- **`ZChatRouteSession`** : le routeur courant et ses routes en tranches granulaires (`routerId`, `router`, `routeOf(k)` stable, `overrideOf(k)`, `catalogFailure`), `selectRouter`/`refresh`/`setModelOverride`, et des résolveurs **purs** `resolve`/`resolveArtifact` — aucun membre n'envoie. Sans catalogue, rien ne change ; avec un catalogue **sans gate, toute route est refusée**.
- **Seams partagés Chat et Notebook** : `ZChatController(routeResolver:)` appliqué dans le cycle unique d'envoi **avant** l'état, le message optimiste et tout appel de port (un refus publie `lastFailure` typé et laisse la saisie intacte) ; `ZChatNotebookController(routeResolver:, artifactRouteResolver:)` avant le marquage d'occupation.
- **Ports routés** `ZChatRoutedStreamPort` / `ZChatRoutedArtifactGenerationPort` : répartition `handlerId → providerId → routeName → fallback`, un inconnu rend un seul `Left` ; ils ne résolvent ni ne gatent.
- `zChatRouteSettingsEntries` : le choix du modèle de repli par tâche dans la feuille de réglages, libellés hôte obligatoires.
- **`ZChatConversationScreen`** : l'écran de conversation assemblé (couche mince, même assembleur que l'écran Notebook : session → sélecteur de routeur du composer partagé + entrées de feuille) ; `ZChatNotebookScreen(routeSession:, routerOptions:, modelLabelOf:, taskLabelKeyOf:)`.

## 3.6.0 — 2026-08-23

### Ajouté
- **Composer** : politique de soumission déclarable `ZChatComposerSubmitPolicy` — défaut **Entrée = envoyer, Maj+Entrée et Ctrl+Entrée = nouvelle ligne, bureau et Web uniquement** (sur tactile, Entrée insère une ligne) ; `ZChatComposerCountBadge` et badge `activeCount` sur le déclencheur d'outils (`showToolsBadge`, défaut `true`) ; en compact, le badge **remplace** le libellé.
- **Feuille d'outils** : `ZChatToolController` (tranches granulaires : structure, bande, une par entrée, actifs, recherche), adaptateur `zChatToolSettingsEntries` vers les neuf créneaux existants de `ZChatSettingsSheet` (intacts), `ZChatToolSheetReference`.
- **`ZChatController`** : contrat d'annulation **écrit et gardé** (partiel conservé et marqué `isInterrupted`, phase `cancelled`, port notifié par `whenCancelled`) ; `lifecycle` optionnel (`trimAfter`) rendant l'édition et la régénération natives derrière `runAction` — réponse remplacée à sa place, rollback ; `previewEditImpact` ; `messageById`/`replyToOf`/`contentOf` ; `ZChatLiveLabels` (annonces à repli **silencieux**).
- **`ZChatNotebookController`** : compose `ZChatController` ; occupation tenue ici ; une `ValueListenable<ZChatArtifactStatus>` par (message, artefact) ; verbes via le registre (aucun pour `role == user`, `readOnly`) ; confirmation dérivée ; échecs de génération **publiés** par tranche ; abonnement unique au transcript, `attach` au premier instantané. `ZChatArtifactResolvers`/`zChatArtifactSpecOf` (jeton non résolu ⇒ rien d'inventé), `zChatNotebookArtifactsSlot`.
- **`ZChatNotebookScreen`** : couche mince au-dessus des briques (contrôleur créé dans `initState`), composer et feuille branchés, deux régions live, créneaux d'échec, créneau d'action globale, `readOnly`, échappatoire garantie vers `ZChatNotebookView` (inchangée).

### Corrigé
- Le chemin d'envoi au clavier était **mort** : `onSubmitted` n'est jamais atteint sous `maxLines > 1`.
- Cibles de retrait de pièce jointe et de sortie du mode édition portées à 48 dp, positionnement directionnel — la référence les documentait sous le plancher au lieu de les corriger.
- La question optimiste et la réponse partielle partageaient un identifiant ; la réponse sans identité serveur porte `<requestId>/reply`.

### Changements de défaut (hôte passif)
Badge d'outils visible ; Entrée envoie sur bureau/Web ; identifiant du partiel ; 4 dp devant la cible de retrait. Un hôte qui **compensait** (raccourci clavier maison, comptage à côté, recherche du partiel par `requestId`) doit retirer sa compensation — voir `docs/handoff-v3.6.0.md`.

## 3.5.0 — 2026-08-22

### ⚠️ Corrigé — le libellé d'une pastille n'est plus la couleur de surface

Le premier plan d'une pastille de compte dérivait de la **surface ambiante**,
corrigée au contraste contre le fond. En thème sombre, une surface quasi noire
tenant déjà le plancher contre un rouge saturé était donc peinte **telle quelle**
— du noir sur une pastille d'alerte. Correct au sens de la mesure, faux au sens
de l'usage.

Le libellé dérive désormais du rôle **premier plan d'erreur**, avec l'ancienne
chaîne appariée en repli et le plancher 4,5:1 conservé en **garde-fou** — il
corrige un couple illisible, il ne choisit plus la couleur.

🔴 **Le rendu par défaut change**, dans le sens de la lisibilité, mesuré sur le
schéma du SDK : en clair `#D6D6D6` → `#FFFFFF`, en sombre `#535353` → `#601410`.
⚠️ Un hôte qui surcharge la couleur d'erreur **sans** surcharger son premier plan
obtient un couple désaccordé, rattrapé par le plancher : pour le rendu exact
attendu, surcharger **les deux rôles ensemble**.

### Ajouté — la présentation d'un menu d'artefact devient injectable

`menuBuilder` sur la barre d'artefacts, **relayé par la vue notebook** — sans ce
relais, la couture serait inatteignable depuis la surface que les hôtes montent.

Le rappel reçoit **exactement les verbes visibles** et un sélecteur qui passe par
le **même chemin** que le rendu par défaut : une présentation injectée ne peut ni
contourner la confirmation d'un verbe destructeur, ni faire réapparaître un verbe
écarté. Un rappel qui **lève** est relayé et le menu du socle prend la suite
(AD-10).

C'est ce qui permet de peindre ces menus avec la bibliothèque de menus qu'une
application emploie déjà ailleurs.

### ⚠️ Modifié — le menu d'artefact par défaut est une GRILLE

Trois colonnes, réglables ; **1** retrouve la disposition en colonne rendue
auparavant. Même nombre de colonnes par défaut que l'autre menu du dépôt : deux
défauts différents pour deux menus du même écran seraient un piège. Cibles
≥ 48 dp et ordre déclaré préservés.

### Ajouté — un accent d'état actif pour les bascules du composer

Chaîne `paramètre > jeton > rien`, portée au plancher de contraste des
composants.

🔴 **La teinte s'AJOUTE, elle ne remplace pas.** Le libellé emphasé et l'état
annoncé subsistent : en mode compact, l'état reste **écrit et annoncé**, jamais
porté par la seule couleur (AD-13). Sans déclaration, l'arbre est inchangé.

## 3.4.0 — 2026-08-22

### ⚠️ Modifié — le filet borne le CONTENU, plus les commandes

**Changement de rendu pour tout hôte déclarant une coquille de tuile.** Le filet
englobait la tuile entière : identité, coiffe, contenu **et** la barre d'actions
par message. Il cessait donc de délimiter *la réponse* pour délimiter *la réponse
et ses commandes*.

Le filet borne désormais le **contenu** — identité, coiffe, blocs et bouton de
dépli — et la barre d'actions est rendue **sous** la carte.

Mesuré sur un message court avec une barre de 96 dp : la hauteur du filet passe
de **132 dp à moins de 44 dp**.

Un hôte **sans** coquille déclarée rend un arbre strictement inchangé.

### Ajouté — `topicTrailing`, la place des commandes de la carte

Un créneau rendu **en fin de coiffe**, à la suite du sujet du tour : c'est la
place des commandes qui portent sur la carte elle-même, non des actions parmi
d'autres.

Le sujet occupe la place restante et **tronque** ; le créneau garde sa largeur
entière, une hauteur minimale de 48 dp et une densité de glyphe réduite
(20 dp contre 24 pour une action de message). Directionnel : « fin » se rend à
droite en écriture gauche-à-droite, à gauche en droite-à-gauche.

Strictement additif — sans créneau déclaré, la coiffe est inchangée. Un
constructeur qui **lève** perd le créneau, jamais la coiffe (AD-10).

⚠️ **Un écart délibéré** : un plancher tactile de 48 dp est non négociable
(AD-13). Une coiffe portant un créneau chargé fera donc au moins cette hauteur,
là où un rendu plus compact serait possible en le sacrifiant.

## 3.3.0 — 2026-08-21

### Ajouté — l'animation d'occupation, la table de capacités complète, la coquille de tuile

**Occupation.** Le glyphe d'un artefact en cours de génération s'anime sur la
palette du socle — **par artefact**, jamais globalement. L'animation consomme
`busyPalette`, qui n'avait jusqu'ici **aucun lecteur**. Sous « Réduire les
animations », aucun contrôleur n'est créé et le glyphe se fige sur la première
teinte : l'occupation reste perceptible par la teinte **et** par l'annonce.

Le mécanisme lui-même vit dans `zcrud_core` (`ZColorCycle`) : il ne connaît ni le
chat, ni les artefacts, et sert donc tous les modules.

**Capacités : 5 → 9 entrées** de référence (`summary`, `elaboration`, `examples`,
`poem`), avec leurs clés publiques. Ce sont des **défauts** surchargeables, pas
une liste fermée : une clé inventée par l'hôte reste servie par sa propre
déclaration.

**Coquille de tuile** — `ZChatTileShell`, déclarée par le skin : carte, filet,
coiffe par le sujet du tour (`topic`), style du bouton de dépli (alignement
directionnel, forme, remplissage par rôle de `ColorScheme`), et format
d'horodatage par résolveur d'hôte avec repli défensif.

⚠️ **`null` ⇒ arbre strictement inchangé.** Le rendu de référence est le défaut
**de la référence**, servi quand la coquille est déclarée — jamais le défaut du
paquet : plusieurs applications consomment `zcrud_chat` et aucune n'a demandé ce
rendu.

### Mesuré — le débordement à neuf artefacts : rien à ajouter

La rangée est un `Wrap`, qui répartit déjà neuf cibles sur plusieurs lignes
(6 + 3 sur 360 dp, 5 + 4 sur 320, 4 + 4 + 1 sur 240). Toutes restent à
48 × 48 dp, dans le viewport, disjointes, et répondent au tap — en LTR comme en
RTL. **Aucun mécanisme n'est ajouté** : en ajouter un déplacerait des cibles déjà
atteignables derrière une affordance de plus.

## 3.2.0 — 2026-08-21

### Ajouté — les artefacts d'un message se DÉCLARENT au lieu de se porter

`ZChatArtifactSpec` (clé **opaque**, glyphe, libellé, trois lectures d'état —
présence, compte, occupation — et une liste de verbes) et `ZChatArtifactAction`,
montés par `ZChatNotebookView(artifacts:)`.

Le socle **ne connaît ni `mindmap` ni `flashcards`** : il connaît une clé. Les
identités et le stockage restent à l'hôte.

**Ce qui est rendu** : le glyphe **teinté quand l'artefact existe**, à la couleur
ambiante sinon — *c'est un ÉTAT, pas un style* ; la pastille de compte ; le menu
au tap, ne contenant que les verbes dont la condition tient ; la confirmation
avant un verbe destructeur.

**Ce qui reste exprimable, et qui compte pour la parité** : l'**ordre** des verbes
est celui déclaré, et leur teinte est déclarable **par artefact** — un mécanisme
qui imposerait un ordre unique forcerait un hôte à choisir entre le socle et sa
parité.

**Consommation de l'existant** : `capabilityAccents` avait été livré **sans aucun
consommateur**. La chaîne `spec > skin > jeton > référence` en fait enfin son
premier lecteur, **par clé** — donc une clé inventée par l'hôte est servie aussi.

**Contraste** : la teinte respecte le plancher **même si l'hôte en déclare une qui
ne le respecte pas**. Sans surface mesurable, **aucune teinte n'est peinte**
(repli fermant) — l'état reste porté par l'annonce et la pastille.

Additif strict : sans déclaration, le rendu est identique (contre-témoin à
comptes absolus).

## 3.0.0 — 2026-08-18

### Ajouté — un créneau d'action par groupe de conversations

`ZChatConversationList` groupe les conversations par contenant, mais n'offrait
aucun endroit où poser une action **à l'échelle du groupe**. Le bouton « créer
dans CE dossier » était donc perdu au portage : restait le bouton global, qui ne
présélectionne rien — l'utilisateur devait rattacher après coup, ou découvrir sa
conversation au mauvais endroit.

`groupActionsBuilder` reçoit le **groupe exact** et rend des actions déclarées
par l'hôte. **Le socle ne fabrique aucune action** : la création — quel dossier,
quel titre, quelle persistance — reste métier, comme l'hôte le demandait.

Défaut : **aucune action**, rendu identique au pixel (contre-témoin à comptes
absolus). Un constructeur qui **lève** laisse la liste intacte (AD-10), sans
action de repli. Cible ≥ 48 dp, sémantique de bouton, activation au clavier.

**Non livré, délibérément** : le repli en accordéon, l'icône de groupe colorée et
la troncature du titre — l'hôte les qualifie de cosmétiques et ne les demande pas.

## [0.85.0] — Chantier documentation

### Ajouté

- `README.md` du paquet (gabarit de la charte documentaire) : aperçu, patron
  kernel/satellite, installation, démarrage rapide, concepts clés, API
  principale, cas limites et invariants.
- Fiche `docs/site/paquets/zcrud_chat.md` (rôle, quand l'utiliser, types
  clés).
- `public_member_api_docs` activé dans `analysis_options.yaml` : l'exhaustivité
  de la documentation de l'API publique devient un invariant vérifié par
  l'analyse statique.
- `CHANGELOG.md` (ce fichier).

### Modifié

- Normalisation de la dartdoc de l'ensemble de l'API publique exportée par le
  barrel : première phrase autonome, exemples compilables sur les entités
  principales, invariants d'architecture cités par leur nom stable
  (`docs/site/concepts/invariants.md`). Purge des références de story et
  d'epic, des emoji de journal et des historiques de correctifs — conservation
  des invariants, cas limites et avertissements de contrat. Aucun changement
  de code — la revue ne porte que sur des commentaires.

Historique antérieur : voir `git log` sur `packages/zcrud_chat/`.
