## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `ZcrudTheme` étend la `ThemeExtension` de `material_ui`, et elle seule : elle ne se pose plus dans un `ThemeData` de `package:flutter/material.dart`.
- Un vrai `bool` s'affiche « Oui » / « Non » dans une liste (« Yes » / « No » en anglais) au lieu de `true` / `false`, à l'écran comme dans un export lancé depuis l'écran. Libellés : clés `yes` et `no`, ou `ZBooleanConfig` pour un seul champ. Une chaîne n'est jamais retraduite.
- `ZListController.state` ne repasse plus par `ZListLoading` pendant une relecture : les lignes affichées restent en place. `ZListLoading` ne paraît qu'au premier chargement et après une erreur. Pour montrer une activité, écouter `refreshing`.
- `ZRepository.watch` et `watchAll` : la première émission de **chaque** abonnement est l'état courant, chaque émission suivante une mutation, et un état inconnu se dit par une erreur du flux. Un dépôt qui n'émet rien à l'abonnement perd sa première mutation.
- `watchMutations: true` (`ZListController`, `ZSubListScreen`) écoute `repository.watch` sur la requête de la liste, et non plus `watchAll`. `mutationScope: ZListMutationScope.collection` rétablit l'écoute de toute la collection.
- `ZCurrencyFormat.textFor` accepte `numberFormatter` et `localeTag` : une sous-classe qui le redéfinit doit les ajouter.

### Ajouté

- Tri d'en-tête, côté contrat : `ZListColumn.sortable`, `sortField` et `sortKey`, `ZColumnOverride.sortable` et `sortField`, `ZListInteraction.sorts` et `onSortChanged`. Le rendu affiche le tri reçu et remonte la demande ; il n'ordonne rien. Libellés `list.sort.*` en français et en anglais.
- `ZListMutationScope` (`none`, `query`, `collection`), et `mutationScope` sur `ZListController` et `ZSubListScreen`.
- `ZListController` : `refreshing`, `displayedRequest`, `sorts`, `ordersInMemory`, `autoStart`, et `setQuery`, qui change ensemble recherche, filtres et tri en une lecture au plus.
- `ZListInteraction.queryKey` et `DynamicList.queryKey` : quand la demande change, la liste revient en haut ; une mutation ne déplace rien. `ZSubListScreen` la fournit.
- `ZSearchSubject` et `zListDisplayText` : la recherche peut comparer le texte affiché. Elle s'évalue alors en mémoire, sans envoyer le terme à la source, et tout blanc y vaut une espace.
- `ZListFormat.numberFormatter`, `trueLabel` et `falseLabel`. Les colonnes `number`, `integer` et `float`, et le montant de `ZCurrencyFormat`, passent par `ZcrudScope.numberDisplayFormatter` s'il est déclaré.
- `ZFixedNumberDisplayFormatter` et `zFixedNumberDisplayTextOf` : un formateur de nombres peut recevoir le nombre de décimales déclaré.
- `ZListActionsColumn.columnName`, `ZRowActionsTriggerBuilder`, `ZListInteraction.actionsTrigger`, `actionsCollapsed` et `tintFor`, avec les paramètres correspondants de `DynamicList`.
- `ZRowTint` est défini ici ; `zcrud_screen` le réexporte.
- `ZPendingInput` et `ZFormController.setPendingInput` : un champ signale une saisie affichée et pas encore écrite. `hasUnsavedChanges`, `hasPendingInput`, `isInputPending` et `pendingInputNames` la montrent, `commitPendingInputs` l'écrit. `isDirty` ne change pas.
- `ZPendingInput.invalid` : une saisie qui ne peut pas être écrite (incomplète, illisible) porte son message et retient l'enregistrement. `commitPendingInputs` rend alors `false`, et `ZFormController.pendingInputErrors` donne le message de chaque champ.
- `ZFieldWidgetContext.setPendingInput` : le même signal pour un widget de l'application.
- `zDecimalCommaFormatters` : la virgule décimale dans un champ de l'application.
- `zRunOutsideBuild` : écrire dans un formulaire depuis `dispose` sans casser l'arbre.
- `ZFormController.snapshot()` et `markPristine(saved:)` : ce qui a réellement été envoyé devient la référence, et ce qui a changé depuis reste à enregistrer. La réponse du serveur s'écrit par `reseed`, dans `onSubmit`.
- `ZFormController.normalizeValue` et `ZFieldWidgetContext.normalizeValue` : réécrire la même valeur dans un autre format sans rendre le formulaire modifié.

### Modifié

- Un tri changé sur un jeu déjà lu en entier le réordonne sur place, sans relire la source.
- En mémoire, les booléens se trient (`false` avant `true`), et une liste paginée départage les ex æquo par `id` : aucune ligne n'est perdue ni répétée d'une page à l'autre.
- Une colonne dont le socle ne sait pas ordonner la valeur (liste, fichier, position, `custom`, `widget`…) naît non triable. `ZColumnOverride(sortable: true)` l'impose.
- `setFilters` et `setSort` copient la liste reçue.
- `ZFormController.values`, et donc ce que reçoit `onSubmit`, ne contient plus les clés internes d'un champ dérivé (`ZDerivationChannels`).
- `ZDiscardGuard` écoute `hasUnsavedChanges` : une saisie affichée et pas encore écrite retient aussi la fermeture.
- Enregistrer, changer d'étape et replier une section écrivent d'abord les saisies affichées. Une étiquette tapée sans appuyer sur « Ajouter » est donc ajoutée.
- Un nombre illisible (« 1.2.3 ») arrête l'enregistrement et « Suivant », et sa section ne se replie plus : le champ garde son texte et montre « Nombre invalide » (clé `invalidNumber`). Il partait vide, sans rien dire. « Précédent » reste libre et l'abandonne.

### Corrigé

- La liste n'est plus lue deux fois à l'ouverture ni à chaque changement de filtre.
- Une écoute en erreur ou terminée se rouvre à la relecture suivante. Un dépôt, un `toRow` ou un `itemFilter` qui lève mène à `ZListError` au lieu d'un chargement sans fin.
- Les signaux reçus pendant une lecture ne la relancent qu'une fois, et `await refresh()` attend cette relance.
- Les décimales déclarées par `ZCurrencyFormat` ne se perdent plus derrière un formateur moins précis.
- Ce que l'utilisateur change pendant un enregistrement reste à enregistrer : le formulaire ne se croit plus enregistré en entier.
- Un message d'erreur qui paraît ou disparaît ne recrée plus le champ, et un champ dont la saisie n'est pas écrite reste monté au défilement : le texte affiché n'est plus perdu.
- Des options, des bornes ou une lecture seule dérivées d'un autre champ ne rendent plus le formulaire modifié à l'ouverture, et survivent à `reset()`.
- Un nombre illisible n'est plus effacé quand le focus part vers un dialogue.
- Glisser une ligne de sous-liste ne vide plus ce qui y est tapé.
- Champ nombre : la virgule vaut le point décimal, sauf dans les langues où elle groupe les milliers. « 12,5 » donnait `125`.
- Un menu déroulant en lecture seule (`relation`, `select`) garde la couleur du champ modifiable.
- Un menu `relation` dont une option porte un sous-titre s'agrandit pour le montrer ; il débordait.
