# Handoff v4.0.0 — le tableau trie, garde ses lignes et n'écoute que ce qu'il affiche ; dépendances au plus haut

Release du 2026-12-24, tag `v4.0.0`.

Origine : `docs/analyses/dlcfti-parite-2026-12-22/` (cadrage, puis revue de code dont tous les constats retenus sont corrigés), et la décision du propriétaire de monter les dépendances au maximum. Aucun document déjà persisté n'est invalidé.

**Si vous venez d'avant `v3.63.0`** : les handoffs intermédiaires s'appliquent d'abord, et leurs compensations non retirées restent à retirer.

## Pourquoi une majeure

1. **Trois défauts visibles**, décidés par le propriétaire pour la voie tableau : en-têtes triables, booléens affichés « Oui » / « Non », colonne d'actions figée en fin de grille.
2. **Une relecture ne vide plus l'écran** : les lignes restent affichées jusqu'à la réponse. Un écran qui guettait l'état de chargement ne le voit plus passer.
3. **Un dépôt doit émettre son état courant dès l'abonnement** : la première émission n'est plus prise pour une mutation.
4. **Dépendances** : Dart 3.13 / Flutter 3.47 au minimum, Firebase génération 5, Riverpod 3.5, `printing` 6, `image_cropper` 14.

IFFD et lex_douane n'emploient ni l'écran assemblé ni le tableau : pour eux, cette version est surtout une montée de dépendances.

## Ruptures de résolution ou de compilation

| Rupture | Vous êtes concerné si… | Geste |
|---|---|---|
| **Dart `^3.13.0`**, donc Flutter 3.47 | vous consommez un paquet zcrud, quel qu'il soit | monter le SDK, poste et CI |
| **Firebase** : `firebase_core ^5.3.0`, `cloud_firestore ^7.3.0` (étaient `>=4 <6` et `>=6 <8`) | `zcrud_firestore`, `zcrud_chat_firestore` | toute la famille Firebase monte ensemble. Android minSdk 24, iOS 15, macOS 11 par paquets Swift |
| `cloud_firestore` exporte un enum `Type` | un fichier importe `cloud_firestore.dart` en entier **et** écrit le `Type` de Dart, en venant d'avant 6.3 | `hide Type` sur l'import |
| **Riverpod** : `flutter_riverpod ^3.5.0` | `zcrud_riverpod` | `riverpod_annotation` 4.0.8 et `riverpod_generator` 4.0.10 vont avec ; ce dernier exige analyzer 13 ou 14 |
| **Google Maps** : `google_maps_flutter ^2.20.1` | `zcrud_geo`, y compris tiré par `zcrud_get` | Android minSdk 24 ; iOS 15 par défaut |
| **`printing ^6.0.0`** | `zcrud_export_ui` | voir « `PdfPreview` posé par vous » ci-dessous |
| **`image_cropper ^14.1.0`** | `zcrud_media` | — |
| **Syncfusion** : `>=35.1.43 <35.1.46`, `syncfusion_flutter_core` compris | `zcrud_list`, `zcrud_export`, `zcrud_export_pdf`, `zcrud_chat_syncfusion` | mettre **toutes** vos lignes `syncfusion_*` à cette fenêtre, sinon `pub get` refuse |
| **`html` `>=0.15.6 <0.15.7`** | `zcrud_html`, ou `flutter_html` employé directement | ajouter cette ligne : `flutter_html` 3.0.0 ne compile plus contre 0.15.7 et suivantes |
| **`intl_phone_number_input ^0.7.6`** exporte un `Country` | `zcrud_intl`, et un fichier importe ce paquet en entier à côté de votre propre `Country` | `hide Country` |
| **`analyzer >=13.3.0 <15.0.0`** (était 13.0) | `zcrud_generator` | rafraîchir le verrou |
| Sous-classe de `ZCurrencyFormat` qui redéfinit `textFor` | cas rare | ajouter `numberFormatter` et `localeTag`, nommés et facultatifs |
| Classe qui **implémente** `ZListController`, `ZListColumn`, `ZColumnOverride`, `ZListFormat` ou `ZListInteraction` | cas rare | ajouter les nouveaux membres ; hériter ou construire ne casse pas |

**Pourquoi Syncfusion est borné.** À partir de 35.1.46, et encore en 36.1.30, Syncfusion lit son thème dans `package:material_ui`, un second Material qui ignore le `ThemeData` d'une application Flutter ordinaire. Mesuré sur notre grille en thème sombre : texte sombre sur fond sombre, contraste 1,08. Le `core` est borné avec le reste : borner `datagrid` seul laisse le solveur prendre un `core` plus récent, et le défaut revient. La levée est la migration du socle et des hôtes vers `material_ui`, un chantier à part. `pinput` reste en 6.x pour la même raison.

**`PdfPreview` posé par vous.** `printing` 6 se dessine lui aussi avec `material_ui`. `ZPdfPreview` lui passe les couleurs de votre thème ; un `PdfPreview` que vous montez directement perd les siennes si vous passez à `printing` 6. Donnez-lui `actionBarTheme` et `loadingWidget`. Aucun hôte n'emploie `zcrud_export_ui` aujourd'hui : rien ne vous oblige à cette montée.

**Autres versions qui ne montent pas** : `file_picker` reste en 10.x (`html_editor_enhanced` et `super_drag_and_drop`) ; `geolocator` garde le plancher 14.0.2 et accepte 14.2.0 ; le socle est construit sous analyzer 13.3, faute d'un Flutter plus récent.

## Hôte passif : ce qui change sans rien demander

« Tableau » désigne `ZCrudScreen` ou `DynamicList` avec `ZListDataGridLayout` et `ZSfDataGridRenderer`.

| Changement | Où | Pour revenir en arrière |
|---|---|---|
| **En-têtes triables** au clic et au clavier, là où le socle ordonne lui-même : voie `items`, `paginationMode: inMemory`, `itemFilter`, `baseFilterGroups` | `ZCrudScreen` en tableau | `headerSort: ZHeaderSortMode.never`, ou `ZColumnOverride(sortable: false)` par colonne |
| **Un vrai `bool`** s'affiche « Oui » / « Non » (« Yes » / « No » sans délégué de langue), à l'écran et dans l'export lancé de l'écran. Une chaîne n'est jamais retraduite | toutes les listes | clés de libellé `yes` / `no`, ou `ZBooleanConfig` par champ |
| **Colonne d'actions** : largeur déduite du nombre d'actions (48 dp chacune, plus 16), figée en fin de grille tant qu'elle tient dans la moitié de la largeur | tableau | `freezeActionsColumn: false` ; largeur dans `columnSizing` |
| **Actions repliées** en un bouton « plus d'actions » quand elles ne tiennent pas. En `menu`, `contextMenu` et `auto` replié, la grille montre ce bouton ; elle ne montrait aucune action | `ZCrudScreen` en tableau | `rowActionsPresentation` |
| **`rowColor` devient visible** : fond de ligne et libellé annoncé | `ZCrudScreen` en tableau | retirer `rowColor` |
| **Les lignes restent** pendant un tri, un filtre, une recherche ou une mutation ; l'indicateur ne paraît qu'au premier chargement et après une erreur | `ZListController`, `ZCrudScreen`, `ZSubListScreen` | — |
| **Une demande nouvelle ramène en haut**, et à la page 1. Une mutation ne déplace rien | `ZCrudScreen`, `ZSubListScreen` ; `DynamicList` si `queryKey` est fournie | — |
| **Écoute bornée** : chaque liste écoute `watch` sur sa propre requête, plus `watchAll()`. Cela vaut aussi pour `watchMutations: true` sur `ZListController` et `ZSubListScreen` | toutes les listes sur dépôt | `mutationScope: ZListMutationScope.collection` |
| `ZCurrencyFormat` et `formatWithRow`, déjà déclarés, **s'affichent** en grille et dans la tuile par défaut ; seuls les exports les appliquaient | tableau, tuile par défaut | retirer la déclaration |
| `legacySearch()` cherche dans le **texte affiché**. Sur la voie dépôt, le jeu filtré entier est lu tant qu'un terme est saisi | `ZListQueryPolicy` | `searchSubject: ZSearchSubject.rawValue` avec les deux autres réglages |
| `sortBy([])` rend le tri par défaut. `sortBy` et `filterBy` suivent l'onglet et la corbeille | `ZCrudScreen` | — |
| Pagination **en mémoire** : à égalité de tri, l'ordre suit l'`id`. Les booléens se trient, « Non » avant « Oui » | `ZListController` | — |
| Une exception dans `rowColor`, `formatWithRow`, `cellStyleBuilder`, `cellColorBuilder` ou les actions ne fait plus tomber la grille : elle est signalée une fois | tableau | — |
| Tab passe par les en-têtes triables et les actions avant la grille | tableau | — |
| **PDF à police standard** : `€` s'écrit `EUR`, `’` devient `'`, `œ` devient `oe`, tout autre caractère absent devient `?`. Ils étaient effacés, ou faisaient échouer l'export du tableau. `fontBytes` est enfin honoré par le tableau. Le gras et l'italique du Markdown s'impriment (il sortait `$1`) | `zcrud_export_pdf` : tableau, Markdown, flashcards | fournir une police (`fontBytes`, ou `fontProvider` pour les flashcards) |
| `ZDeferredScopedLocalStore.watchAll()` rend une **erreur** quand le contenu est inconnu ; il se taisait | `zcrud_firestore` | ajouter un `onError` à vos `listen` |

## Hôte qui compensait : à retirer

Vérifié ligne à ligne dans chaque dépôt le 2026-12-24. Les largeurs forcées ne s'additionnent pas au correctif : elles le **masquent**.

### DODLP

| Compensation | Où | Geste |
|---|---|---|
| Dépôt au signal borné `dodlpZDepotBorne` | `lib/src/presentation/zcrud/dodlp_z_depot_borne.dart` ; appels : `demandes_depotage_screen.dart:3650`, `rapports_depotage_screen.dart:842`, `alerts_capri_screen.dart:850`, `operateurs_economiques_screen.dart:245`, `cotations_screen.dart:228` | supprimer le fichier et passer le dépôt nu. Le décorateur est devenu inerte : rien ne rougira pour vous le dire |
| Ses tests et `dodlpZDepotSousJacent` | `test/src/zcrud/dodlp_z_depot_borne_test.dart` ; `operateurs_economiques_cablage_test.dart:56-57` et `:197` | supprimer le premier ; comparer directement `ecran.source.repository` dans le second |
| Largeur fixe de la colonne d'actions | `lib/src/config/zcrud/dodlp_zcrud_scope.dart:112-114`, et son commentaire `:73-111` | retirer. À 340 dp, la colonne prend la place d'une colonne de données (mesuré sur le pilote DLCFTI, même réglage) |
| `columnWidthMode: auto` posé parce que `fill` écrasait les données | même fichier, `:69` | facultatif : `null` rend la règle du socle |
| Surfaces d'essai de 2400 dp pour atteindre les actions | `pia_voie_depot_test.dart:467`, `agents_onglets_cablage_test.dart:466` | revenir à une largeur ordinaire : le test prouve alors le figeage |
| Garde « `inline`, seule présentation qui rende les gestes » | `demandes_depotage_cablage_test.dart:215-222` | le motif n'est plus vrai ; `menu` et `auto` sont désormais possibles en tableau |

Effets à relire chez DODLP :

- **Teintes** : elles apparaissent sur quatre écrans tableau, `demandes_depotage_screen.dart:1033`, `organigramme.dart:282`, `agents_screens.dart:1004`, `convocations_screen.dart:722`.
- **Tri** : cinq écrans tableau lisent la source sans politique et n'offrent donc pas le tri : `users_roles_screen.dart:115`, `organigramme.dart:260`, `vido/…/settings_screen.dart:105`, `capri_settings_screen.dart:97`, `convocations_screen.dart:690`. Pour l'avoir : `paginationMode: inMemory`, ou `headerSort: always` avec les index Firestore à votre charge.
- **Clé de tri** : vos colonnes sont souvent des libellés déjà mis en texte. Sans `sortField`, le tri est alphabétique. La cellule-pont existe déjà, par exemple `kCelluleTriDate` à côté de `dateString` (`agents_screens.dart:1442-1453`).
- **Montants** : ils restent affichés `1500000.0` tant que vous n'injectez pas le formateur de nombres (voir plus bas).
- **Booléens** : `organigramme.dart:300` et `agents_screens.dart:656-659` écrivent « Oui » / « Non » dans une colonne de texte. Aucun effet cumulé ; vous pouvez rendre le booléen à la colonne.

### DLCFTI (pilote)

| Compensation | Où | Geste |
|---|---|---|
| Largeur fixe de 340 dp | `lib/modules/zcrud/zcrud_bootstrap.dart:59-61`, commentaire `:47-53` | retirer. Tant qu'elle reste, le test « Date de sortie » rougit : la colonne figée évince cette colonne de données. Il repasse au vert sans elle |
| Surface d'essai de 2000 dp | `test/anciens_engins_z_screen_test.dart:73`, employée `:209` et `:234` | essayer 1400 |
| `ZCrudAction.move` non traité | `lib/modules/zcrud/acl/dlcfti_z_acl.dart:81-82`, `test/anciens_engins_z_screen_test.dart:94-97` | à trancher : un droit existant, ou un refus assumé à ajouter à `horsVocabulaire` |

La teinte « Engin sorti du parc » (`anciens_engins_z_view.dart:92`) devient visible. Le rapport `docs/migration-zcrud/rapport.md:134-137`, qui dit le tri de colonne absent, devient faux. Vos onglets sont délimités par `itemFilter` (`anciens_engins_z_view.dart:117`) : sans effet sur la voie `items`, mais à passer en `baseFilters` le jour où la source sera un dépôt, car un prédicat ne borne pas l'écoute.

### IFFD et lex_douane

Aucune compensation de ce lot : aucun des deux n'emploie `ZCrudScreen`, `ZListController`, `DynamicList` ni `zcrud_list`. IFFD garde son `IffdNumberDisplayFormatter` (`z_iffd_field_registry.dart:436`) ; le remplacer par celui du socle ajouterait le groupement des milliers aux fiches.

## Contrat d'un dépôt hôte

`watch(request)` et `watchAll()` doivent tenir deux promesses, **pour chaque abonné** :

1. **la première émission est l'état courant**, liste vide comprise, dès l'abonnement ; chaque émission suivante est une mutation ;
2. **un état inconnu se dit par une erreur du flux**, jamais par le silence.

Un dépôt qui n'émet rien à l'abonnement perd sa **première** mutation : la liste ne se rafraîchit qu'à la suivante. Les dépôts Firestore, Hive et *offline-first* du socle tiennent ce contrat. À vérifier : vos dépôts maison, vos décorateurs et vos doubles de test. Un flux de diffusion se sème ainsi :

```dart
@override
Stream<List<T>> watch(ZDataRequest request) =>
    Stream<List<T>>.multi((out) {
      out.add(_select(request)); // l'état courant, pour CET abonné
      final sub = _changes.stream.listen((_) => out.add(_select(request)));
      out.onCancel = sub.cancel;
    });
```

Pour vérifier, deux abonnements successifs, sans aucune écriture entre les deux :

```dart
test('chaque abonné reçoit l\'état courant', () async {
  for (var abonne = 0; abonne < 2; abonne++) {
    await depot
        .watch(const ZDataRequest())
        .first
        .timeout(const Duration(seconds: 2));
  }
});
```

Une liste absorbe l'erreur du flux et se réabonne à la relecture suivante. **Votre propre** `listen`, lui, a besoin d'un `onError`. `ZStudyWatchController` (`zcrud_get`) range désormais cette erreur dans `error`.

## Nouvelles API, par paquet

- **`zcrud_core`**
  - Tri : `ZListColumn.sortable`, `sortField`, `sortKey` ; `ZColumnOverride.sortable`, `sortField` ; `ZListInteraction.sorts`, `onSortChanged` ; mêmes paramètres sur `DynamicList`.
  - Contrôleur : `ZListMutationScope`, `mutationScope` (aussi sur `ZSubListScreen`), `refreshing`, `displayedRequest`, `setQuery`, `sorts`, `ordersInMemory`, `autoStart`.
  - Recherche : `ZSearchSubject`, `zListDisplayText`. Nombres : `ZListFormat.numberFormatter`, `trueLabel`, `falseLabel` ; `ZFixedNumberDisplayFormatter`.
  - Grille : `ZListActionsColumn.columnName`, `actionsTrigger`, `actionsCollapsed`, `tintFor`, `queryKey` sur `ZListInteraction`. `ZRowTint` vient du cœur ; `zcrud_screen` le réexporte.
- **`zcrud_screen`** : `ZCrudScreen.headerSort` et `ZHeaderSortMode`, `ZRowActionsTrigger`, `ZListQueryPolicy.mutationScope` et `searchSubject`.
- **`zcrud_list`** : `ZSfDataGridRenderer.freezeActionsColumn`.
- **`zcrud_intl`** : `ZIntlNumberDisplayFormatter` ; égalité de valeur sur les formateurs de dates et de nombres.
- **`zcrud_get`** : `ZStudyWatchController.error`.

Extrait de la démo « Écran ERP » (`example/lib/demos/erp_demo_screen.dart`), abrégé :

```dart
ZcrudScope.derive(
  context,
  // Nombres groupés et localisés, en grille comme en fiche.
  numberDisplayFormatter: const ZIntlNumberDisplayFormatter(),
  child: ZCrudScreen<DemoOrder>(
    layout: const ZListDataGridLayout(),
    // Recherche sur le texte affiché : « oui » trouve une case cochée.
    query: const ZListQueryPolicy.legacySearch(
      sort: <ZSort>[ZSort('reference')],
      // Le jeu tient en mémoire : le tri au clic d'en-tête est offert.
      paginationMode: ZListPaginationMode.inMemory,
    ),
    // …
  ),
)
```

Une colonne qui affiche un libellé, triée sur une autre cellule ; et une liste qui doit suivre toute la collection :

```dart
columnPolicy: const ZColumnPolicy(overrides: <String, ZColumnOverride>{
  'dateString': ZColumnOverride(sortField: kCelluleTriDate),
}),
query: const ZListQueryPolicy(mutationScope: ZListMutationScope.collection),
```

Avant d'injecter le formateur de nombres : une colonne `number`, `integer` ou `float` qui porte des codes à zéros de tête, une année ou un numéro serait groupée. Déclarez-la `text`. L'export lancé de l'écran suit l'affichage.

## Marche à suivre par hôte

Dans l'ordre : SDK, `ref: v4.0.0` partout (`dependencies` **et** `dependency_overrides`), dépendances ci-dessous, `flutter pub get` **en gardant le `pubspec.lock`**, analyse, retrait des compensations, tests. Aucun hôte n'a de nouveau paquet `zcrud_*` à ajouter à ses overrides.

### DLCFTI — `v3.21.0` → `v4.0.0`, mesuré

| Ligne | Actuel | Requis |
|---|---|---|
| 10 lignes `syncfusion_*` (`pubspec.yaml:97-106`) | `^34.1.31` | `">=35.1.43 <35.1.46"` |
| `html` | absente | `">=0.15.6 <0.15.7"` |
| Import de `intl_phone_number_input` dans `lib/modules/data_crud/models.dart:30` et `edition_screen.dart:31` | entier | `hide Country` |

Avec ces trois gestes, dans une copie isolée : résolution, analyse sans erreur et compilation de toute l'application passent. Firebase, `printing`, `image_cropper` et `intl` peuvent rester où ils sont : le pilote ne tire aucun paquet qui les exige. Ils devront monter le jour où vous ajouterez `zcrud_firestore`, `zcrud_export_ui` ou `zcrud_media`. Aucun build Android n'a été fait : `android/app/build.gradle:59` déclare minSdk 23, et la carte Google déjà présente dans votre verrou en demande 24.

### DODLP — `v2.5.0` → `v4.0.0`, non mesuré

Lire d'abord les handoffs `v3.0.0` à `v3.63.0`. Une rupture certaine en vient : `ZCrudAction.move` (`v3.26.0`). Le `switch` sans défaut de `dodlp_z_acl.dart:165` **ne compile plus**, et `dodlp_z_acl_test.dart:62` rougit.

| Ligne | Actuel | Requis |
|---|---|---|
| 11 lignes `syncfusion_*` (`:119-129`) | `^34.1.31` | `">=35.1.43 <35.1.46"` |
| `firebase_core`, `cloud_firestore` | `^4.1.1`, `^6.0.2` | `^5.3.0`, `^7.3.0` |
| `firebase_auth`, `cloud_functions`, `firebase_app_check` | `^6.1.0`, `^6.0.2`, `^0.4.1` | `^7.0.0`, `^7.0.0`, `^0.5.0` |
| `firebase_storage`, dépendance **et** override (`:310`) | `^13.0.2` | `^14.0.0` |
| `firebase_ui_auth` ; `firebase_ui_firestore`, `_oauth_google`, `_oauth_facebook`, `_localizations` | `^3.0.0` ; `^2.0.0` | `^4.0.0` ; `^3.0.0` |
| `html` (vous employez `flutter_html`) | absente | `">=0.15.6 <0.15.7"` |
| `flutter_riverpod`, `riverpod_annotation`, `riverpod_generator` | `^3.3.0`, `^4.0.0`, `^4.0.1` | contraintes suffisantes ; le verrou doit passer à 3.5.0, 4.0.8, 4.0.10 |

`firebase_ui_oauth_google` 3 impose `google_sign_in` 7, dont l'API a changé : `lib/modules/auth/services/auth.dart` est à reprendre. `flutter_cache_manager_firebase` 2.2.0, sa dernière version, refuse `firebase_storage` 14 : votre override force la résolution, mais la compilation reste à vérifier.

### lex_douane — `v3.61.0` → `v4.0.0`, non mesuré

| Ligne | Actuel | Requis |
|---|---|---|
| `firebase_core`, `cloud_firestore` | `^4.15.0`, `^6.10.0` | `^5.3.0`, `^7.3.0` |
| `firebase_auth`, `firebase_storage`, `cloud_functions`, `firebase_app_check` | `^6.7.0`, `^13.6.0`, `^6.5.0`, `^0.4.8` | `^7.0.0`, `^14.0.0`, `^7.0.0`, `^0.5.0` |
| `firebase_messaging`, `firebase_crashlytics`, `firebase_analytics` | `^16.7.0`, `^5.4.0`, `^12.6.0` | générations 17, 6 et 13 |
| `flutter_riverpod`, `riverpod_annotation`, `riverpod_generator` (épinglés) | `3.4.3`, `4.0.7`, `4.0.9` | `3.5.0`, `4.0.8`, `4.0.10` |
| `syncfusion_*` | `^35.1.37` | `">=35.1.43 <35.1.46"`, avec une ligne `syncfusion_flutter_core` |

⚠️ **Syncfusion chez lex, sans attendre la montée.** Aucun paquet zcrud de votre graphe ne le borne, `^35.1.37` accepte les versions touchées par le défaut de thème, et votre `pubspec.lock` n'est pas suivi par git : une résolution neuve peut le faire entrer. Votre verrou local est à 35.1.41, sain.

### IFFD — `v3.53.0` → `v4.0.0`, à faire avec la migration complète, non mesuré

| Ligne | Actuel | Requis |
|---|---|---|
| 9 lignes `syncfusion_*` (`:141-149`) | `^34.1.31` | `">=35.1.43 <35.1.46"` ; garder l'override `device_info_plus` |
| `firebase_core`, `cloud_firestore` | `^4.7.0`, `>=6.2.0 <6.3.0` | `^5.3.0`, `^7.3.0` |
| `cloud_firestore_platform_interface` (`:49`) | `>=7.1.0 <7.2.0` | retirer l'épingle : la 7.3.0 demande `^8.1.0` |
| `firebase_auth`, `firebase_storage`, `cloud_functions`, `firebase_app_check`, `firebase_performance` | `^6.4.0`, `^13.3.0`, `^6.2.0`, `^0.4.3`, `^0.11.3` | `^7.0.0`, `^14.0.0`, `^7.0.0`, `^0.5.0`, `^0.12.3` |
| `html` (vous employez `flutter_html`) | absente | `">=0.15.6 <0.15.7"` |
| Générateurs : verrou à analyzer 9 | `freezed ^3.2.3`, `auto_route_generator ^10.1.0` | analyzer 13.3 : `freezed` 4.0.1, `auto_route_generator` 10.6.0, `riverpod_generator` 4.0.10 |

`hide Type` est à poser sur sept fichiers de `lib/src/data/repositories/` : `firebase_crud_repository_impl.dart:3` et les six `z_backed_*` (examen, dossier, flashcard, note, document, carte mentale) qui déclarent `Type get objectType`.

**Alternative pour DODLP, IFFD et lex** : aucun des trois n'importe `zcrud_riverpod`, pourtant déclaré. Retirer ses lignes, overrides compris, lève l'obligation de Riverpod 3.5.

## Limites connues et défauts reportés

- `ZCrudScreen` ne charge pas la page suivante : avec `pageSize`, la liste s'arrête à sa première page.
- Avec `pageSize` et l'écoute par défaut, une modification au-delà de la première page ne se voit qu'à la relecture suivante.
- `refreshing` n'est pas affiché par `ZCrudScreen`, et l'écran ne l'expose pas.
- L'onglet quitté pendant une recherche se relit une fois pour retrouver sa liste entière.
- Une mutation glissée entre la lecture et un état courant livré **avant** la réponse n'est vue qu'à la suivante.
- Grille avec pager et sélection multiple : sélectionner en page 2 perd la sélection de la page 1 (lu dans le code, non testé).
- PDF Markdown : une ligne plus large que la page est coupée, et un long tableau déborde au lieu de changer de page. Le tableau PDF ignore `rightToLeft`.
- `ZSubListScreen` n'offre pas la recherche sur le texte affiché.

## Tripwires recommandés

- **DODLP, avant de monter** : un test qui affirme qu'un `ZCrudScreen` sur dépôt **nu** appelle `watchAll()`. Il rougira à `v4.0.0` et désignera `dodlpZDepotBorne`.
- **DODLP** : un test qui affirme `1500000.0` peint sur `codes_cst_screen` ; il rougira le jour où le formateur sera injecté.
- **DODLP et DLCFTI** : l'action de ligne atteinte au tap sur une surface de 1400 dp ; un clic d'en-tête et l'ordre obtenu.
- **Tous** : le test de contrat du dépôt ci-dessus ; un test de contraste d'un texte de grille sous thème sombre, qui rougira si Syncfusion sort de sa fenêtre.
- Le tripwire de DLCFTI sur la recette de consommation est vert depuis `v3.23.0` : il a fini son travail, à retirer.

## Vérification

**À compléter avant publication** : résultats rejoués au repos après la montée de version (`generate`, `analyze`, `verify`, suites des 42 paquets et de `example`).

Mesuré chez DLCFTI le 2026-12-24, dans une copie isolée : voir sa section. DODLP, lex_douane et IFFD n'ont été ni résolus ni compilés contre cette version ; leurs tableaux viennent de la lecture des `pubspec.yaml` et des contraintes publiées. Aucun build Android, iOS ou web n'a été fait.

## Versions

Les 42 paquets et leurs dépendances internes passent à `4.0.0`. La recette `docs/private-git-consumption.md` épingle `v4.0.0`.
