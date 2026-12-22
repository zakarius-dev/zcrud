# Handoff v3.63.0 — menus et panneaux du chat, stockage local par compte, fenêtre d'analyzer

Release du 2026-12-22, tag `v3.63.0`.

Origine : Lex CR-154 à CR-161 (registre `lex_douane/docs/zcrud-change-requests.md`), mesurées par Lex au tag `v3.59.0` et restées ouvertes. Les huit constats ont été revérifiés sur le disque zcrud au commit `6e11be89b` : tous tenaient encore. Aucun document déjà persisté n'est invalidé.

Les compensations des handoffs précédents qui n'ont pas encore été retirées le restent. CR-119 (export PDF non latin) reste ouverte.

## État par CR

| CR | État | Livré |
|---|---|---|
| 154 | livré | `threadOverlayBuilder` : surcouche posée sur le fil seul |
| 155 | livré | focus explicite du menu du sélecteur de modèle ; même focus pour un menu d'hôte |
| 156 | livré | icône et libellé dans le menu d'actions ; verbe destructif à la couleur d'erreur |
| 157 | livré | panneau des sources : liste défilante en hauteur au contenu, `sourceItemBuilder`, créneaux d'état |
| 158 | livré | palette : anneau de focus par défaut, `entryStateBuilder` |
| 159 | livré | `ZNonOwningLocalStore`, `ZDeferredScopedLocalStore.deleteScope` |
| 160 | livré | doublon dépassé retiré, `adoptUnscopedReport` |
| 161 | livré | `analyzer >=13.0.0 <15.0.0` |

## Hôte passif

Un hôte qui n'appelle aucun paramètre nouveau compile encore. Cinq comportements changent sans rien demander, tous des corrections :

- **Verbe destructif d'une conversation** (`ZChatConversationAction.isDestructive`, dont la suppression fournie par le socle) : son icône et son libellé prennent la couleur d'erreur, dans le menu replié comme dans la rangée large : `ZcrudTheme.errorColor`, sinon le `ColorScheme.error` du thème Material. Un glyphe d'hôte qui fixe sa propre couleur la garde.
- **Menu d'actions replié** d'une conversation : chaque verbe y montre son icône **et** son libellé. Il ne montrait que l'icône dès qu'un `iconBuilder` existait. Le menu est donc plus large.
- **Menu du sélecteur de modèle** : il prend le focus à l'ouverture, y compris quand le champ de saisie l'avait. Échap le referme ; le focus revient au champ.
- **Barre de transformations** : une entrée focalisée au clavier porte un anneau à la couleur de focus des champs (`ZcrudTheme.fieldFocusedBorderColor`, sinon le `ColorScheme.primary` du thème Material), peint au premier plan : aucune taille ne change.
- **`ZNotebookSourcesPanel(shrinkWrap: true)`** : la liste défile au plafond du parent. Elle était figée et débordait.

Côté stockage :

- **`HiveZLocalStore.adoptUnscoped`** retire désormais de la box sans scope une entrée du compte que sa box porte déjà à une date au moins aussi récente. Elle n'était ni déplacée ni retirée. La valeur rendue reste le nombre d'entrées déplacées.
- **`zcrud_generator`** : un hôte resté sous analyzer 12 est maintenant refusé par le solveur de `pub get`. Avant, il résolvait puis échouait à la génération (`NamedArgument` n'existe pas dans analyzer 12). La fenêtre réellement compilable est **13 et 14**.

## Hôte qui compensait

Retirer la compensation, sinon elle s'additionne au comportement natif.

| Compensation locale (Lex) | Retrait |
|---|---|
| Écran monté en `readOnly: true` dans un `Stack`, saisie posée sous lui, pour un bouton « défiler vers le bas » | `threadOverlayBuilder` sur `ZChatConversationScreen`, et retour au créneau de saisie de l'écran (`composerBuilder`). |
| `LexChatMenu` qui demande le focus à l'ouverture et le rend à la fermeture (`EffortChips`, menu des pièces jointes) | Le socle donne le focus au menu d'hôte et le rend au champ. **La demande de focus de `LexChatMenu` devient un doublon** : sans danger (le focus reste dans le menu), à retirer avec le reste. |
| `actionsMenuBuilder` → `LexChatMenu` (icône et libellé sur une ligne, entrée destructive teintée) | Retirable : le menu par défaut rend les deux et teinte le verbe destructif. À garder seulement si la teinte de Lex diffère de `errorColor`. |
| Panneau `folder_notebook_sources_panel.dart` | `ZNotebookSourcesPanel(shrinkWrap: true, sourceItemBuilder:, importingBuilder:, emptyBuilder:, loadingBuilder:)`. La ligne d'hôte appelle `onRemove` : confirmation, port et relecture restent ceux du panneau. |
| Feuille `showLexTransformSheet` (lignes `ListTile`, focus visible) | `ZTransformPaletteBar`, avec l'anneau par défaut ou `entryStateBuilder` pour peindre focus, survol et appui. |
| `lex_account_scoped_local_store.dart` : `dispose` sans effet, `release` par le provider | Donner à chaque dépôt `ZNonOwningLocalStore(store)` ; le provider libère le store différé une fois. Pas de recâblage des sept seams. |
| `LexAccountBoxes` : compteur d'usages, file par box, `deleteFromDisk` | `ZDeferredScopedLocalStore.deleteScope(kind:, scope:)`. Voir « Écarts » : il échoue si la box est encore tenue. |
| `lexAdoptLegacyEntries` : retrait du doublon `superseded`, compte de ce qui reste | `HiveZLocalStore.adoptUnscopedReport` rend `moved`, `superseded`, `left`. **Le retrait du doublon par Lex devient sans objet** : le socle l'a déjà fait. La purge à 90 jours se décide sur `left`. |
| Montée forcée vers analyzer 13 | Rien à retirer : elle est désormais exigée par la contrainte. |

### Tripwire recommandé

Sur chaque compensation gardée, un test qui affirme la perte du côté hôte. Les sondes « CARACTÉRISATION — CR-155 » à « CR-160 » de Lex en sont : elles doivent rougir à ce tag et désigner les doublons.

## Ce qui est livré, par paquet

### `zcrud_core`

- `ZcrudTheme.focusColorOf(context)` et `ZcrudTheme.errorColorOf(context)` : le jeton déclaré, sinon la couleur du thème Material ambiant. Le chat n'importe pas Material ; c'est par elles qu'il obtient ces deux couleurs.

### `zcrud_chat`

- `threadOverlayBuilder` sur `ZChatConversationView` et `ZChatConversationScreen`. Le widget rendu reçoit toute la surface du fil ; là où il ne pose rien, les gestes atteignent la liste. Sans surcouche, aucune pile n'est ajoutée.
- `ZChatComposerModelSelector` et `ZChatComposerPickerTrigger` : un même nœud de focus entoure le menu du socle et celui de l'hôte, et le focus est demandé à l'ouverture.
- `ZNotebookSourcesPanel` : `sourceItemBuilder(context, source, {onRemove})` (il l'emporte sur `sourceBuilder`, inchangé), `importingBuilder(context, names)`, `emptyBuilder`, `loadingBuilder`.
- `ZTransformPaletteBar.entryStateBuilder(context, entry, state)` et `ZTransformPaletteEntryState` (`locked`, `busy`, `focused`, `hovered`, `pressed`). `entryBuilder` est inchangé et gagne l'anneau par défaut.

### `zcrud_firestore`

- `ZNonOwningLocalStore<T>` : relaie chaque opération, `dispose` sans effet.
- `ZDeferredScopedLocalStore.deleteScope({kind, scope, timeout})`.
- `HiveZLocalStore.adoptUnscopedReport` et `ZAdoptUnscopedReport`. `left` compte ce qui reste dans la box sans scope : entrées d'un autre propriétaire, sans propriétaire établi, ou pour lesquelles le prédicat a levé.

### `zcrud_generator`

- `analyzer: ">=13.0.0 <15.0.0"`. Vérifié dans le cache de paquets : `NamedArgument` est absent d'analyzer 12.1.0, présent en 13.3.0, 14.6.0 et 14.7.0.

## Écarts à la demande

- **CR-156 et CR-158 — un jeton absent ne rend pas le correctif inerte.** `fieldFocusedBorderColor` n'a pas de valeur dans le repli du thème : un anneau lu sur ce seul jeton ne se serait pas vu chez un hôte qui ne le déclare pas. Trouvé en relisant le handoff, corrigé avant le tag, et couvert par un test monté **sans** jeton.
- **CR-156 — pas d'`actionBuilder`.** La demande proposait un rendu **ou** un builder ; le rendu est livré, `actionsMenuBuilder` reste la porte d'un menu entièrement d'hôte.
- **CR-157 — signature neuve plutôt que modifiée.** `sourceBuilder(context, source)` garde sa signature (la changer casserait tout hôte qui l'emploie) ; `sourceItemBuilder` porte `onRemove`.
- **CR-158 — même raison** : `entryBuilder` garde sa signature, `entryStateBuilder` porte les états.
- **CR-159 (a) — une vue, pas un paramètre de fabrique.** `disposeLocal: false` sur les fabriques de dépôt n'est pas ajouté : la vue non propriétaire sert tous les dépôts sans toucher leurs signatures.
- **CR-159 (b) — `deleteScope` n'efface pas une box encore tenue.** Tant qu'un store différé a ce scope, l'effacement attend (`timeout`, 2 s par défaut), puis rend un échec sans rien effacer. Quitter le scope (le remettre à `null`) avant d'appeler. Une box absente est un succès.
- **CR-161 — la fenêtre est désormais dite ici** : analyzer 13 et 14. Elle le sera à chaque changement.

## Vérification

Rejouée au repos le 2026-12-22, après la montée de version :

- `melos run generate` : RC=0, aucun fichier généré modifié. Le générateur est compilé là sous analyzer 13.3.0.
- `melos run analyze` : RC=0 sur tout le dépôt, sans erreur ni avertissement.
- `melos run verify` : RC=0 (tous les gates, dont `consumption-recipe`, `web`, `codegen-distribution`, `compat`).
- `flutter test --no-pub` depuis le dossier de **chacun** des 42 paquets : 41 verts, 14 975 tests. Paquets modifiés : `zcrud_chat` 1251 tests (1224 avant), `zcrud_firestore` 857 (848), `zcrud_core` 2748 (2746).
- `zcrud_generator` : rouge **environnemental** connu, 75 échecs de même cause (`Unsupported operation: Isolate.packageConfig`, via `build_test`). Son `lib/` et son `test/` sont identiques à l'octet au tag `v3.61.0` ; seule sa contrainte d'`analyzer` change.

Gardes jouées par mutation (rouge par assertion, fichier restauré par copie, empreinte identique, aucun marqueur restant) : focus du sélecteur et du menu d'hôte du « + », icône et libellé du menu d'actions, teinte destructive et son repli, liste figée, retrait sans confirmation, anneau de focus et son repli, doublon dépassé, vue non propriétaire, effacement d'une box tenue, effacement devant une ouverture en cours. La mutation de la surcouche de fil n'a pas pu être jouée telle qu'écrite (elle ne compilait pas) : la garde de CR-154 repose sur ses trois tests de position et de gestes.

CR-155 à CR-158 n'ont pas eu de test rouge **avant** correction : les tests ont été écrits après, et c'est la mutation qui prouve qu'ils mordent.

## Versions

Les 42 versions de paquets et leurs dépendances internes sont alignées sur `3.63.0`. La recette `docs/private-git-consumption.md` épingle `v3.63.0`. Les outils `tool/binding_conformance` et `tool/reserved_keys_gate` restent en `0.0.1`. Pas de publication pub.dev, pas de dépôt hôte, pas de site.
