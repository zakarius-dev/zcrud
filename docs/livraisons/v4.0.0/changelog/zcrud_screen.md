## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- En tableau, les en-têtes deviennent triables là où le socle ordonne lui-même la liste : voie `items`, `paginationMode: inMemory`, `itemFilter`, `baseFilterGroups`. `headerSort: ZHeaderSortMode.never` les retire.
- `rowColor` devient visible en tableau.
- `ZListQueryPolicy.legacySearch()` compare le texte affiché. Sur la voie dépôt, le jeu filtré entier est lu tant qu'un terme est saisi.
- Chaque liste n'écoute plus que sa propre requête, et non la collection entière. `mutationScope: ZListMutationScope.collection` rétablit l'écoute large.

### Ajouté

- `ZCrudScreen.headerSort` et `ZHeaderSortMode` (`auto`, `always`, `never`).
- `ZListQueryPolicy.mutationScope` et `searchSubject`.
- `ZRowActionsTrigger` : le bouton « plus d'actions » partagé par les tuiles et le tableau.
- `ZFormOnlyController.hasUnsavedChanges` : une valeur modifiée, ou une saisie affichée et pas encore écrite.

### Modifié

- `sortBy` et `filterBy` suivent l'onglet et la corbeille rejoints, en une lecture au plus. Un tri demandé par un en-tête ne suit que là où l'en-tête l'offre.
- `ZRowTint` vient de `zcrud_core` et reste exporté ici.
- `presentFormEdition` en feuille : si l'application fournit une confirmation d'abandon, glisser une feuille modifiée pose la question. Le geste était coupé ; sans confirmation, il le reste.
- `ZFormOnlyController.submit()` et le formulaire dérivé de `ZCrudScreen` écrivent les saisies en attente avant d'enregistrer. S'il en reste une impossible à écrire (nombre illisible, coordonnée incomplète), son message s'affiche et rien n'est enregistré.

### Corrigé

- En présentation `menu`, `contextMenu` ou `auto` repliée, le tableau montre ses actions : il n'en montrait aucune.
- `sortBy([])` rend le tri par défaut sur la voie dépôt, au lieu de laisser la liste sans tri.
- La tuile par défaut applique `ZCurrencyFormat` et `formatWithRow`.
- La recherche survit à un changement de `query`, et ne reste plus appliquée aux vivants quand elle a été effacée depuis la corbeille.
- Un `rowColor` qui lève laisse sa ligne sans teinte et l'erreur est signalée ; en tableau, il reçoit un contexte situé sous les droits de l'écran.
