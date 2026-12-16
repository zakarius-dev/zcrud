---
ticket: 5
status: "done"
type: "feature"
v6_key: "e4-5-sous-listes-relations-onglets"
v6_status: "done"
baseline_revision: "868438a73868c75a837e71f8cb443dd75ed24fa8"
---

## Métadonnées du dossier v6

```yaml
baseline_commit: 868438a73868c75a837e71f8cb443dd75ed24fa8
```

# Story 4.5 : Sous-listes / relations imbriquées (`ZSubListScreen`, mini-CRUD) & onglets de catégorisation (`ZTabbedList`) — clôture d'E4 (étend FR-6)

Status (historique v6) — review

<!-- Note: Validation is optional. Run validate-create-story for quality check before dev-story. -->

## Story

En tant que **développeur intégrant `zcrud` dans une app hôte (DODLP puis lex_douane)**,
je veux **présenter, à l'intérieur d'un écran parent, une SOUS-LISTE d'entités RELIÉES à un parent — un `ZSubListScreen<T>` plein-champ qui EST une `DynamicList` autonome (ses PROPRES recherche / tri / pagination / actions de ligne filtrées `ZAcl` / sélection / corbeille soft-delete-restore), filtrée par la RELATION parent→enfants exprimée dans le contrat NEUTRE (`ZFilter(parentField, eq, parentId)` dans `ZDataRequest`) — ET catégoriser une collection en ONGLETS (`ZTabbedList`) où chaque onglet est une `DynamicList`/`ZListController` avec son propre filtre de catégorie, dont l'ÉTAT (recherche/tri/pagination/sélection/scroll) est PRÉSERVÉ au changement d'onglet**,
afin que **le moteur de liste couvre enfin la capacité « sous-listes/relations, onglets » du §4.2 du PRD (rattachée à FR-6) SANS réécrire la machinerie de liste : `ZSubListScreen` et `ZTabbedList` RÉUTILISENT à 100 % `ZListController` (E4-3) + `DynamicList<T>` (E4-2) + le port `ZListRenderer` injecté (E4-1) + les actions/`ZAcl`/sélection/corbeille (E4-4) — le cœur restant NEUTRE (SM-5 : le chrome des onglets est pur-Flutter Material, aucune `SfDataGrid` dans `zcrud_core`, la seule arête Syncfusion demeure `ZSfDataGridRenderer` dans `zcrud_list`), la relation ne faisant fuiter AUCUN type backend (AD-16 : `ZFilter`/`ZDataRequest` neutres, honorés par l'adaptateur E5)**.

**Contexte produit.** **Cinquième et DERNIÈRE story d'E4** (moteur `DynamicList`, dépend d'E2 ; couvre FR-6..FR-8 · AD-8, AD-11, AD-13, AD-16, AD-2, AD-15). Après cette story, **E4 est complète** → `bmad-retrospective` d'E4. E4-5 assemble les briques posées par E4-1..E4-4 en deux surfaces de composition — la sous-liste reliée et les onglets — **sans nouvelle machinerie de liste** :

- **E4-1 (`done`)** — port **`ZListRenderer`** (`Widget build(BuildContext, ZListRenderRequest, {ZListInteraction? interaction})`) + backend **`ZSfDataGridRenderer`** (**SEULE** arête Syncfusion, `packages/zcrud_list/lib/src/presentation/z_sf_data_grid_renderer.dart`). `ZSubListScreen`/`ZTabbedList` **consomment** le renderer injecté via `ZcrudScope.listRenderer` — ils n'importent JAMAIS `zcrud_list`.
- **E4-2 (`done`)** — **`DynamicList<T extends ZEntity>`** (`StatelessWidget`, dispatch `ZListLayout` = `dataGrid`/`builder`/`custom` + 4 vues d'état) + `ZListRenderRequest.fromSchema`/`deriveColumns`/`ZListColumn`/`ZListRow{id,cells}`. **Réutilisé tel quel** : `ZSubListScreen` rend une `DynamicList<T>` ; chaque onglet de `ZTabbedList` rend une `DynamicList<T>`.
- **E4-3 (`done`)** — **`ZListController<T extends ZEntity>`** (`ChangeNotifier`, `ValueListenable<ZListViewState>`) : détient le `ZDataRequest` courant (filtres/tri/recherche), recherche **sans accents** (`searchable`), moteur in-memory + pagination curseur/repli, `setSearch`/`setFilters`/`setSort`/`refresh`/`loadMore`/`dispose`, `watchMutations` optionnel (`packages/zcrud_core/lib/src/presentation/list/z_list_controller.dart:54`). **Cœur réutilisé** : chaque sous-liste/onglet possède **son** `ZListController`. ⚠️ **`setFilters` REMPLACE** les filtres → la relation parent et le filtre de catégorie doivent être des **`baseFilters` PERSISTANTS** (voir Tâche 1).
- **E4-4 (`done`)** — **`ZRowAction<T>`/`ZResolvedRowAction`** (actions ligne neutres filtrées `ZAcl`, AD-16), **`ZListSelectionController`** (`ChangeNotifier`, `ValueListenable<Set<String>>` keyé par `id` **stable** — bug historique corrigé), **`ZListInteraction`** (pont neutre), corbeille **soft-delete/restore** (`ZRowAction.softDelete`/`restore` + `softDeleteSelected`). **Réutilisé tel quel** dans chaque sous-liste/onglet ; le keying par `id` stable est ce qui rend la sélection survivante au changement d'onglet.

**Ce que E4-5 matérialise :**
1. **`ZSubListScreen<T>`** — un `StatelessWidget`/`StatefulWidget` mince qui, à partir d'un **parent** (`parentField` + `parentId`) et d'un `ZRepository<T>` d'enfants, construit un `ZListController<T>` **seedé** d'un **filtre de relation PERSISTANT** (`ZFilter(parentField, ZFilterOp.eq, parentId)`) et rend une `DynamicList<T>` **complète** (recherche/tri/pagination/actions `ZAcl`/sélection/corbeille). C'est un **mini-CRUD imbriqué** : la sous-liste a **sa propre** vie (recherche/filtres/tri/pagination/actions), **filtrée en permanence** par la relation.
2. **`ZTabbedList`** — un widget d'**onglets de catégorisation** : une liste de `ZListTab` (clé de libellé l10n + filtres de catégorie + fabrique de `ZListController`) rendue en `TabBar`/`TabBarView` **pur-Flutter Material** ; **chaque onglet = une `DynamicList`/`ZListController` indépendante** avec son propre filtre. L'**état de chaque onglet est PRÉSERVÉ** (contrôleurs **non disposés** au switch, `AutomaticKeepAliveClientMixin` sur chaque page) : recherche/tri/pagination/**sélection**/scroll survivent à un aller-retour d'onglet.
3. **Relation parent→enfants NEUTRE** — exprimée **uniquement** via `ZFilter`/`ZDataRequest` (contrat neutre AD-16) ; **aucun** type `cloud_firestore`/`Filter`/`Query`. L'adaptateur backend (E5 `zcrud_firestore`) honore le filtre ; ici, prouvé via un **fake `ZRepository`** in-memory qui applique les filtres.
4. **`baseFilters` PERSISTANTS sur `ZListController`** — extension **additive et rétro-compatible** (défaut `const []`) : les `baseFilters` sont **toujours ANDés** aux filtres utilisateur dans chaque requête, si bien qu'une recherche/un filtre/un tri de la sous-liste (ou de l'onglet) **ne peut jamais** écraser la relation parent ni le filtre de catégorie.
5. **Résolution du report LOW-3 (E4-4)** — sémantique de sélection au filtre/refresh **tranchée** ici (voir *Décisions*).

**Frontière (NE PAS déborder).** E4-5 s'arrête à la **composition de listes** (sous-liste reliée + onglets) **dans `zcrud_core`**, testée avec des fakes. **HORS périmètre** : l'intégration dans l'app réelle (écrans DODLP/lex_douane, navigation) = **E7/E8** ; l'implémentation Firestore de la relation/pagination = **E5** ; le **listing de la corbeille** (voir les supprimés) reste déféré (contrat E2-2 gelé, cf. E4-4) ; l'**export** (E11b/`zcrud_export`). **Ne PAS** dupliquer **E3-3b-2** (le CHAMP d'édition sous-liste inline — voir *Distinction E3-3b-2*).

## Périmètre strict de CETTE story (anti-empiètement)

- ✅ **`baseFilters` sur `ZListController` (additif)** : nouveau paramètre nommé optionnel `List<ZFilter> baseFilters = const []` dans le constructeur de `ZListController` ; dans `_buildRequest`, les requêtes portent `filters: [...baseFilters, ..._filters]` (base d'abord, filtres utilisateur ensuite). **Rétro-compatibilité stricte** : `baseFilters` vide ⇒ comportement E4-3 **inchangé** (mêmes requêtes, mêmes tests verts). Le moteur in-memory **et** le chemin backend passent tous deux par `_buildRequest` (vérifier que les deux honorent la composition).
- ✅ **`ZSubListScreen<T extends ZEntity>`** (nouveau `packages/zcrud_core/lib/src/presentation/list/z_sub_list_screen.dart`) : paramètres `{required ZRepository<T> repository, required String parentField, required Object parentId, required ZListRow Function(T) toRow, required List<ZFieldSpec> schema, List<ZFieldSpec>? columns, ZListLayout layout, ZListRenderer? renderer, int? pageSize, List<ZRowAction<T>>? rowActions, T? Function(ZListRow)? entityFor, ZListSelectionController? selection, ZActionAclMode actionAclMode, String? collectionId, bool watchMutations}`. Construit **un** `ZListController<T>` (dans un `State`, créé/disposé proprement — AD-2) avec `baseFilters: [ZFilter(parentField, ZFilterOp.eq, parentId)]`, écoute sa **seule** tranche `state` via `ValueListenableBuilder` et rend `DynamicList<T>(state: …, rowActions:…, selection:…, entityFor:…, actionAclMode:…, collectionId:…)`. Barre de recherche optionnelle câblée à `controller.setSearch`. **Zéro** Syncfusion/backend/gestionnaire d'état. **Ne PAS** réimplémenter la pagination/recherche/mapping (délègue au contrôleur E4-3) ni les actions/ACL/sélection/corbeille (délègue à E4-4).
- ✅ **`ZTabbedList`** (nouveau `packages/zcrud_core/lib/src/presentation/list/z_tabbed_list.dart`) : `StatefulWidget` détenant un `TabController` (via `DefaultTabController` ou `TickerProviderStateMixin`) ; paramètres `{required List<ZListTab> tabs, ValueChanged<int>? onTabChanged, ...}`. Chrome **pur-Flutter Material** (`TabBar` + `TabBarView`). Chaque page est un `_KeepAliveTabPage` (`AutomaticKeepAliveClientMixin`, `wantKeepAlive => true`) qui monte **une fois** son `ZListController`/`ZSubListScreen`/`DynamicList` et **le conserve** au changement d'onglet.
- ✅ **`ZListTab`** (même fichier ou `z_list_tab.dart`) : `@immutable` `{String labelKey; IconData? icon; WidgetBuilder builder}` **OU** modèle typé `{String labelKey; List<ZFilter> categoryFilters; ...}` + fabrique. **Décision retenue** : `ZListTab` porte `labelKey` + `icon?` + un `WidgetBuilder builder` (l'onglet construit sa propre `DynamicList`/`ZSubListScreen`) — souple, neutre, testable ; la **catégorisation** se fait via `baseFilters` (filtre de catégorie) passés au contrôleur construit dans `builder`. Un helper `ZListTab.category({required labelKey, icon, required List<ZFilter> filters, required WidgetBuilder buildList})` peut être fourni pour le cas courant.
- ✅ **Préservation d'état** (AC5/AC6) : chaque page d'onglet garde son `ZListController` + `ZListSelectionController` **vivants** (non recréés/non disposés) au switch (`AutomaticKeepAliveClientMixin`) → recherche/tri/pagination/**sélection**/scroll conservés. Chaque onglet a **sa propre** `ZListSelectionController` (sélections indépendantes).
- ✅ **Relation neutre** (AC7) : le filtre parent est un **`ZFilter`** (`eq` sur `parentField` = `parentId`) dans `ZDataRequest` ; **aucun** import backend. `ZSubListScreen` n'impose PAS la forme de l'id parent (`Object`) ; le fake repo l'applique comme filtre neutre.
- ✅ **Résolution LOW-3** (AC8) : sémantique de sélection tranchée — (a) **même relation, filtre/recherche utilisateur** → sélection **persistante par `id`** (cohérent E4-4 ; documenté) ; (b) **changement de relation parent** (nouveau `parentId`) ou **onglet à relation différente** → la sélection est **une collection différente** ⇒ `ZSubListScreen` **vide la sélection** sur changement de `parentId` (`didUpdateWidget`), et chaque onglet a **sa propre** sélection isolée (pas de fuite inter-onglets). Optionnel : hook `onRelationChanged`.
- ✅ **a11y onglets** (AD-13) : `TabBar`/`Tab` avec libellés via seam l10n `label(context, tab.labelKey)` (**aucune** chaîne codée en dur), `Semantics` (rôle onglet, `selected` de l'onglet actif annoncé), cibles tactiles **≥ 48 dp** (`Tab` height), primitives **directionnelles** (`EdgeInsetsDirectional`/`TextAlign.start`). L'a11y des actions/sélection de la sous-liste est déjà fournie par E4-4.
- ✅ Exports du barrel `zcrud_core.dart` (`ZSubListScreen`, `ZTabbedList`, `ZListTab` ; ordre `directives_ordering`) + docstrings origine (§4.2 PRD / FR-6) & frontière (E5/E7/E8, distinction E3-3b-2).
- ❌ **Ne PAS** dupliquer **E3-3b-2** : `z_sub_list_field_widget.dart`/`z_dynamic_item_field_widget.dart`/`ZSubListConfig` (CHAMP d'édition inline `subItems`/`dynamicItem` dans un formulaire) restent **inchangés** ; E4-5 vit dans `presentation/list/`, PAS `presentation/edition/families/`.
- ❌ **Pas** d'intégration app réelle / navigation (écrans DODLP/lex_douane) → **E7/E8**.
- ❌ **Pas** d'implémentation Firestore de la relation/pagination/soft-delete → **E5** (`zcrud_firestore`). E4-5 appelle/consomme des ports neutres et prouve via fakes.
- ❌ **Pas** de **listing de la corbeille** (voir les supprimés) — contrat E2-2 gelé (aucun `trashOnly`), déféré (cf. E4-4).
- ❌ **Pas** de nouveau backend de liste ni de **`SfDataGrid`** dans le cœur : le chrome des onglets est pur-Flutter ; les listes passent par le renderer **injecté** (SM-5). **Ne PAS** importer/tirer `zcrud_list`/Syncfusion dans le nouveau code du cœur.
- ❌ **Ne PAS** modifier les contrats gelés `ZRepository`/`ZDataRequest`/`ZFilter`/`ZAcl` (E2). **Ne PAS** toucher `sprint-status.yaml` (orchestrateur). **Ne PAS** ajouter de dépendance à `zcrud_core` (out-degree 0, AD-1).

## Acceptance Criteria

> Tous les ACs sont **testables** : unit `flutter_test` (`baseFilters` composés) et widget `flutter_test` (`ZSubListScreen`/`ZTabbedList` avec **fake `ZRepository`** appliquant les filtres, **fake `ZAcl`**, `FakeEntity implements ZEntity`, layout **`builder`** → **SM-5 exécutable sans `zcrud_list`**). Enjeux headline : **sous-liste filtrée par la relation + mini-CRUD fonctionnel** ; **onglets préservant l'état/sélection au switch** ; **réutilisation d'E4-1..E4-4 sans duplication** ; **SM-5 maintenue** ; **a11y onglets**.

1. **AC1 — `ZSubListScreen<T>` affiche les enfants d'un parent (relation neutre).** À partir de `{repository, parentField, parentId, toRow, schema}`, `ZSubListScreen<T>` construit un `ZListController<T>` seedé de `baseFilters: [ZFilter(parentField, ZFilterOp.eq, parentId)]` et rend une `DynamicList<T>`. Seuls les enfants dont `parentField == parentId` sont affichés. Testable : fake `ZRepository<FakeEntity>` contenant des entités de **deux** parents (`p1`, `p2`) qui **applique** les filtres de `ZDataRequest` ; `ZSubListScreen(parentField:'parentId', parentId:'p1', …)` → seules les lignes de `p1` sont rendues (finder), celles de `p2` absentes.

2. **AC2 — `baseFilters` PERSISTANTS : la relation n'est jamais écrasée (additif rétro-compatible).** `ZListController` accepte `List<ZFilter> baseFilters = const []` ; chaque `ZDataRequest` émis porte `filters: [...baseFilters, ...userFilters]`. Un `setFilters([...])` **utilisateur** compose **en plus** de `baseFilters` (ne le remplace pas) ; `setSearch`/`setSort` conservent `baseFilters`. **Rétro-compatibilité** : `baseFilters` vide ⇒ requêtes **identiques** à E4-3 (tests E4-3 verts, inchangés). Testable (unit) : contrôleur avec `baseFilters:[ZFilter('parentId',eq,'p1')]` + fake repo enregistrant les `ZDataRequest` reçus → `setFilters([ZFilter('status',eq,'open')])` ⇒ requête contient **les deux** filtres ; `setSearch('x')` ⇒ `baseFilters` toujours présent ; contrôleur sans `baseFilters` ⇒ requêtes inchangées.

3. **AC3 — Mini-CRUD complet DANS la sous-liste (réutilise E4-3/E4-4, zéro duplication).** La sous-liste supporte, **en plus** du filtre de relation : (a) **recherche sans accents** (`controller.setSearch` via une barre optionnelle) ; (b) **actions de ligne filtrées `ZAcl`** (E4-4, AD-16) ; (c) **sélection multiple** stable ; (d) **corbeille soft-delete/restore** (`ZRowAction.softDelete`/`restore`). Aucune de ces mécaniques n'est **réimplémentée** — `ZSubListScreen` passe `rowActions`/`selection`/`entityFor`/`actionAclMode` à `DynamicList<T>` et `setSearch` au contrôleur. Testable : (a) taper une recherche masque les enfants non-correspondants **tout en gardant** le filtre parent ; (b) fake `ZAcl` refusant `delete` → action `delete` masquée ; (c) `softDelete` d'un enfant → exclu de la vue (parent-filtrée) après `refresh`, `restore` → réinclus ; (d) sélection de 2 enfants stable au rebuild.

4. **AC4 — `ZTabbedList` : onglets de catégorisation, chaque onglet = une liste indépendante.** `ZTabbedList(tabs: [ZListTab(labelKey, builder), …])` rend un `TabBar` (N onglets) + `TabBarView` où **chaque onglet** construit sa **propre** `DynamicList`/`ZListController` (typiquement avec un **filtre de catégorie** via `baseFilters`). Testable : 3 onglets, chacun catégorisant par un filtre distinct (`status: open|closed|archived`) sur un fake repo → l'onglet actif affiche **son** sous-ensemble ; changer d'onglet affiche le sous-ensemble suivant.

5. **AC5 — État de chaque onglet PRÉSERVÉ au changement d'onglet.** Recherche / tri / pagination (`loadMore`) / **sélection** / position de **scroll** d'un onglet **survivent** à un aller-retour (`onglet A → B → A`) : les `ZListController`/`ZListSelectionController` de chaque onglet ne sont **ni recréés ni disposés** au switch (`AutomaticKeepAliveClientMixin`). Testable (widget) : saisir une recherche dans l'onglet A, sélectionner une ligne, passer à B puis revenir à A → la recherche est **toujours** appliquée, la ligne **toujours** sélectionnée (finders), sans nouvelle requête de chargement (compteur de construction du contrôleur = 1).

6. **AC6 — Le changement d'onglet NE PERD PAS la sélection/scroll (sélections indépendantes par onglet).** Chaque onglet possède **sa propre** `ZListSelectionController` : sélectionner dans A n'affecte pas B ; revenir à A restaure la sélection de A ; la position de scroll de chaque onglet est conservée (KeepAlive). Testable : sélectionner `{a1}` dans A, aller à B (sélection B vide), sélectionner `{b1}` dans B, revenir à A → sélection A = `{a1}` (pas `{b1}`), revenir à B → `{b1}`.

7. **AC7 — Relation parent→enfants NEUTRE (aucune fuite backend, AD-16).** Le filtrage de relation est exprimé **uniquement** via `ZFilter`/`ZDataRequest` ; le nouveau code n'importe **aucun** `cloud_firestore`/`firebase`/`hive` ni `Filter`/`Query`/`Timestamp`. `parentId` est un `Object` opaque (le cœur ne présume pas de sa forme). Testable : garde de pureté (`domain_purity`/`presentation_purity`) verte sur les nouveaux fichiers ; le fake repo (neutre) applique le `ZFilter` de relation et prouve le filtrage ; grep « aucun import backend » dans `z_sub_list_screen.dart`/`z_tabbed_list.dart`.

8. **AC8 — Sémantique de sélection au filtre/relation TRANCHÉE (résout LOW-3).** (a) **Même relation, filtre/recherche utilisateur** : la sélection **persiste par `id`** (une ligne masquée par un filtre puis ré-affichée réapparaît sélectionnée — cohérent E4-4, **documenté**). (b) **Changement de relation parent** (`parentId` change) : `ZSubListScreen.didUpdateWidget` **vide** la sélection (collection différente) ; les onglets à relations différentes ont des sélections **isolées** (jamais partagées). Testable : (a) sélectionner puis filtrer/défiltrer dans la **même** sous-liste → sélection conservée ; (b) reconstruire `ZSubListScreen` avec un **nouveau** `parentId` → sélection **vidée** ; deux onglets → sélections disjointes.

9. **AC9 — a11y onglets (AD-13).** Le `TabBar` expose des `Tab` dont le libellé provient du seam l10n `label(context, tab.labelKey)` (**aucune** chaîne codée en dur) ; l'onglet actif est **annoncé** (`Semantics` sélectionné / rôle onglet) ; cibles tactiles **≥ 48 dp** ; primitives **directionnelles** (`EdgeInsetsDirectional`/`TextAlign.start`, jamais `left/right`). L'a11y des actions/sélection de la sous-liste (boutons `Semantics(button,enabled,label)`, `Semantics(selected:)`) est **préservée** (héritée d'E4-4). Testable : finder `Tab`/`Semantics` (label résolu, onglet actif `selected: true`), contrainte de hauteur ≥ 48, aucun `TextAlign.left`/`EdgeInsets.only(left:)` introduit.

10. **AC10 — SM-5 / neutralité + barrels + vérif verte + non-régression E4.** Les nouveaux fichiers (`z_sub_list_screen.dart`, `z_tabbed_list.dart`, éventuel `z_list_tab.dart`) et la modification de `z_list_controller.dart` importent **uniquement** `package:flutter/{widgets,material,foundation}.dart` + types `zcrud_core` — **zéro** `package:syncfusion`, **zéro** `cloud_firestore`/`firebase`/`hive`, **zéro** gestionnaire d'état, **zéro** dépendance ajoutée (`pubspec.yaml` inchangé, out-degree 0, AD-1). Le chrome des onglets est **pur-Flutter Material** ; les listes passent par le renderer **injecté** (`ZcrudScope.listRenderer`) → testées en layout **`builder`** (SM-5 **exécutable** sans `zcrud_list`). Le **test de graphe SM-5** reste **vert** (`ZSfDataGridRenderer` demeure la seule arête Syncfusion). `baseFilters` est **additif rétro-compatible** (suite E4-3 verte, inchangée). Barrels : `zcrud_core.dart` exporte `ZSubListScreen`/`ZTabbedList`/`ZListTab`. Gardes `presentation_purity`/`no_heavy_file_dep`/`domain_purity`/`style_purity` vertes. `melos run generate` OK → `melos run analyze` RC=0 (14 pkgs) → `flutter test` RC=0 (`zcrud_core` **et** `zcrud_list`) → `melos run verify` RC=0 (CORE OUT=0, SM-5 graphe, secrets, codegen, reflectable, compat).

## Tasks / Subtasks

- [x] **Tâche 1 — `baseFilters` PERSISTANTS sur `ZListController` (additif, AC1, AC2, AC10)**
  - [x] Éditer `packages/zcrud_core/lib/src/presentation/list/z_list_controller.dart` : ajouter `this.baseFilters = const <ZFilter>[]` au constructeur (paramètre nommé optionnel) + champ `final List<ZFilter> baseFilters;`.
  - [x] Dans `_buildRequest` : `filters: [...baseFilters, ..._filters]` (base d'abord). **Vérifié** : `_runQuery` construit le `ZDataRequest` composé UNE fois et le passe à `repository.getAll` (backend) ET à `_runInMemory` (repli/mode inMemory) — un seul point d'émission, composition honorée partout (prouvé par le test « setFilters COMPOSE aussi en mode inMemory »).
  - [x] **Rétro-compatibilité** : `baseFilters` vide ⇒ `filters: _filters` inchangé (branche `baseFilters.isEmpty`), requêtes strictement identiques à E4-3 (562 tests zcrud_core verts, aucune modification). Docstring de socle ajoutée.
- [x] **Tâche 2 — `ZSubListScreen<T>` (mini-CRUD imbriqué relié) (AC1, AC3, AC7, AC8)**
  - [x] Créé `packages/zcrud_core/lib/src/presentation/list/z_sub_list_screen.dart` : `StatefulWidget ZSubListScreen<T extends ZEntity>`. `State` : crée `ZListController<T>(…, baseFilters:[ZFilter(parentField, ZFilterOp.eq, parentId)], watchMutations)` en `initState`, `dispose()` propre (AD-2).
  - [x] `didUpdateWidget` : `parentId`/`parentField`/`repository` changent → recrée le contrôleur **et VIDE la sélection** (`selection?.clearSelection()`) — AC8.
  - [x] `build` : `ValueListenableBuilder<ZListViewState>` sur `controller.state` → `DynamicList<T>(fields: columns ?? schema, …)`. Barre de recherche **optionnelle** (`showSearch`, défaut `true`) câblée à `controller.setSearch`, libellé/placeholder via seam l10n `label(context, 'search')`. **Rien réimplémenté** (délègue E4-3 + E4-2/E4-4).
  - [x] Docstring : origine §4.2 PRD / FR-6 / FR-8 ; **distinction explicite E3-3b-2** ; frontière E5/E7.
- [x] **Tâche 3 — `ZTabbedList` + `ZListTab` (onglets de catégorisation) (AC4, AC9)**
  - [x] Créé `packages/zcrud_core/lib/src/presentation/list/z_list_tab.dart` : `@immutable class ZListTab { labelKey; icon?; WidgetBuilder builder; }` + fabrique `ZListTab.category({labelKey, filters, buildList, icon})` (les `filters` de catégorie sont fournis à `buildList` → branchés en `baseFilters`).
  - [x] Créé `packages/zcrud_core/lib/src/presentation/list/z_tabbed_list.dart` : `StatefulWidget ZTabbedList` (`TickerProviderStateMixin`, `TabController`) → `TabBar` (libellés via `label(context, tab.labelKey)`, `icon` optionnelle, `Tab(height: 48)`, `Semantics` onglet actif fourni par Material) + `TabBarView`. `onTabChanged` notifié (une fois par sélection).
  - [x] Chrome **pur-Flutter Material** uniquement ; **aucun** renderer/Syncfusion importé.
- [x] **Tâche 4 — Préservation d'état par onglet + sélections isolées (AC5, AC6, AC8)**
  - [x] Chaque page du `TabBarView` enveloppée dans `_KeepAliveTabPage` (`AutomaticKeepAliveClientMixin`, `wantKeepAlive => true`, `super.build(context)` appelé, `ValueKey` stable par onglet) → le `builder` (donc `ZListController`/`ZListSelectionController`) est monté **une fois** et **conservé** au switch (prouvé : compteur de création de contrôleur = 1 après A→B→A).
  - [x] Chaque onglet possède **sa propre** `ZListSelectionController` (sélections indépendantes, AC6) ; documenté « sélection par onglet ».
- [x] **Tâche 5 — Barrels + exports (AC10)**
  - [x] `zcrud_core.dart` : exporte `z_sub_list_screen.dart`, `z_tabbed_list.dart`, `z_list_tab.dart` (ordre `directives_ordering`). Exports existants conservés. `zcrud_list.dart` **inchangé**.
- [x] **Tâche 6 — Tests (tous ACs) — layout `builder` pour SM-5 exécutable**
  - [x] `z_list_controller_base_filters_test.dart` — 6 tests : `baseFilters` ANDés en tête (première requête, `setFilters`/`setSearch`/`setSort`/`loadMore`), composition en mode inMemory, rétro-compat (vide ⇒ requêtes identiques). Fake repo enregistrant les `ZDataRequest`.
  - [x] `z_sub_list_screen_test.dart` — 7 tests : AC1 (enfants de `p1` seulement), AC3a/AC7 (recherche+relation sans fuite p2), AC3b (`ZAcl` masque delete), AC3c (softDelete exclut / restore réinclut, parent-filtré), AC3d (sélection stable), AC8a (persistance intra-relation), AC8b (changement `parentId` vide la sélection). Fake `ZRepository` appliquant filtres + `_DenyAcl`.
  - [x] `z_tabbed_list_test.dart` — 4 tests : AC4 (3 onglets catégorisés), AC5 (recherche/sélection préservées A→B→A, contrôleur non recréé), AC6 (sélections isolées par onglet), AC9 (a11y `Tab`/`Semantics` label l10n résolu via `ZcrudLabels`, onglet actif `selected`, ≥ 48 dp).
  - [x] Tous en layout **`builder`** (SM-5 exécutable **sans** `zcrud_list`).
- [x] **Tâche 7 — Vérif verte rejouée réellement + non-régression E4 (AC10)**
  - [x] `melos run analyze` RC=0 (14 pkgs, 0 issue) → `flutter test` RC=0 (`zcrud_core` **562** + `zcrud_list` **20**) → `melos run verify` RC=0 (CORE OUT=0, ACYCLIQUE, SM-5 graphe vert, gate:secrets/codegen/reflectable/compat ; `verify:serialization` SKIP).
  - [x] Non-régression : suites E4-1/E4-2/E4-3/E4-4 **vertes** (`ZListController` élargi par param **optionnel** rétro-compatible ; `DynamicList`/renderer inchangés). `melos list` = 14 ; `git ls-files '*.g.dart'` = 0. E3-3b-2 (`edition/families/`) **intact**.

## Dev Notes

### Décisions tranchées

- **RÉUTILISATION, pas réinvention (cœur de la story).** `ZSubListScreen` et `ZTabbedList` sont des **assembleurs minces** : toute la mécanique de liste (recherche sans accents, filtres/tri, pagination curseur/repli, mapping `T→ZListRow`, 4 vues d'état) vit déjà dans **`ZListController` (E4-3)** + **`DynamicList` (E4-2)** ; les actions/`ZAcl`/sélection/corbeille dans **E4-4** ; le rendu dans le **renderer injecté (E4-1)**. E4-5 **n'ajoute aucune** de ces mécaniques — il les **compose**. Toute tentation de réécrire un moteur de liste, un mapping, une pagination = **STOP**.
- **La relation est un `baseFilters` PERSISTANT, pas un `setFilters`.** `ZListController.setFilters` **remplace** les filtres utilisateur (E4-3). Si la relation parent était poussée via `setFilters`, le premier filtre utilisateur de la sous-liste **effacerait** la relation → fuite de données inter-parents. D'où **`baseFilters`** : socle **immuable** toujours ANDé (`[...baseFilters, ..._filters]`) dans **chaque** requête. Additif, défaut `const []` ⇒ rétro-compatible E4-3. Le **filtre de catégorie** d'un onglet emprunte le **même** mécanisme (`baseFilters` = filtre de catégorie).
- **Préservation d'état des onglets via `AutomaticKeepAliveClientMixin`.** Par défaut, `TabBarView` **détruit** les pages hors écran (perte du `ZListController`/scroll/sélection au switch). Correctif : chaque page enveloppée dans un `_KeepAliveTabPage` (`wantKeepAlive => true`) → le sous-arbre (et son `State` portant les contrôleurs) est **conservé**. C'est l'équivalent « liste » du principe AD-2 (état stable, pas recréé au rebuild). **Ne PAS** stocker l'état d'onglet dans le parent qui se reconstruit ; le laisser vivre dans le `State` keep-alive de chaque page.
- **Sélection : indépendante PAR onglet, keyée par `id` (résout LOW-3).** Chaque onglet a **sa propre** `ZListSelectionController` (sélections disjointes, AC6). Pour la sous-liste seule (AC8) : la sélection **persiste par `id`** au filtre/recherche (cohérent E4-4 — l'état vit hors renderer, keyé par `id` stable), MAIS un **changement de relation parent** (`parentId`) est une **collection différente** ⇒ `didUpdateWidget` **vide** la sélection. Ceci **tranche** le report E4-4 **LOW-3** (« garder = sélection persistante par id ; ou élaguer aux id visibles au refresh ») : **on garde la persistance par id au sein d'une même relation** (pas d'élagage surprenant au simple filtre), **et** on **réinitialise sur changement de relation/onglet** (là où la persistance n'aurait aucun sens). Pas d'élagage automatique aux « lignes visibles » (comportement stable et prévisible ; l'app peut appeler `clearSelection` si elle préfère).
- **Relation neutre `ZFilter(parentField, ZFilterOp.eq, parentId)` (AD-16).** Le contrat `ZDataRequest`/`ZFilter` (E2-2 gelé, `packages/zcrud_core/lib/src/domain/data/z_data_request.dart`) exprime la relation **sans** type backend. L'adaptateur Firestore (E5) traduira `ZFilter(eq)` en `where('parent_id', isEqualTo: …)` (snake_case en persistance) ; ici, un **fake `ZRepository`** in-memory applique les filtres pour prouver le comportement. `parentId` est `Object` (opaque) — le cœur ne présume pas `String` (un id composite reste possible).
- **`ZListTab` porte un `WidgetBuilder`, pas un `ZListController` directement.** Un `ZListController` est un `ChangeNotifier` à cycle de vie (create/dispose) — le passer dans un modèle `const` violerait AD-2. `ZListTab.builder` (`WidgetBuilder`) laisse **chaque page** créer/détenir son contrôleur dans un `State` keep-alive. La catégorisation passe par les `baseFilters` fournis au contrôleur construit dans `builder`.
- **SM-5 : chrome onglets pur-Flutter, listes via renderer injecté.** `TabBar`/`TabBarView` sont Material **pur** (déjà dans `flutter/material.dart`, dépendance légitime du cœur — comme le reste de la couche présentation). Les listes ne rendent Syncfusion **que** si l'app a injecté `ZSfDataGridRenderer` via `ZcrudScope.listRenderer` — sinon layout `builder`/`custom` neutre. Les tests utilisent `builder` → **SM-5 exécutable** : `zcrud_core` reste out-degree 0, `ZSfDataGridRenderer` seule arête Syncfusion.

### Distinction E3-3b-2 (NE PAS dupliquer) — CRITIQUE

| | **E3-3b-2 (champ inline, DÉJÀ livré)** | **E4-5 (cette story)** |
|---|---|---|
| **Nature** | Un **CHAMP d'édition** (widget de famille) d'un formulaire `DynamicEdition` | Un **ÉCRAN-LISTE** relié / des **onglets** |
| **Widget** | `ZSubListField`/`z_sub_list_field_widget.dart`, `z_dynamic_item_field_widget.dart` | `ZSubListScreen`, `ZTabbedList` |
| **Emplacement** | `presentation/edition/families/` | `presentation/list/` |
| **Machinerie** | Édition imbriquée : add/remove/**reorder** de **value-objects embarqués** (`subItems`/`dynamicItem`) DANS le modèle parent ; SM-1 imbriqué ; `ZSubListConfig{itemFields, reorderable}` | **Liste** d'**entités reliées séparées** (`ZRepository` propre) : recherche/tri/**pagination**/actions/`ZAcl`/**corbeille** ; réutilise `ZListController`+`DynamicList` |
| **Données** | Sous-objets **embarqués** dans le document parent (sérialisés avec lui) | **Entités distinctes** filtrées par une **relation** (`ZFilter` sur `parentId`) |
| **Réutilise** | Le moteur d'**édition** (E3) | Le moteur de **liste** (E4-1..E4-4) |

**Règle** : E4-5 **n'importe pas, ne modifie pas, ne duplique pas** les fichiers d'édition d'E3-3b-2. Si le besoin ressemble à « éditer une liste de sous-objets embarqués dans un formulaire » → c'est **déjà fait** (E3-3b-2). E4-5 = « **naviguer/agir sur une liste d'entités reliées** ».

### Cohérence avec l'existant (patrons à réutiliser, ne pas réinventer)

- **`ZListController<T>`** (`presentation/list/z_list_controller.dart:54`) : constructeur lance la 1ʳᵉ requête ; `setSearch`/`setFilters`/`setSort`/`refresh`/`loadMore`/`dispose` ; `watchMutations`. **Élargi** d'un `baseFilters` **additif**. **Ne pas** réimplémenter recherche/pagination/mapping.
- **`DynamicList<T extends ZEntity>`** (`presentation/list/dynamic_list.dart:56`) : `DynamicList({required fields, required state, layout, renderer, columnPolicy, selection, rowActions, entityFor, actionAclMode, onSelectionChanged, collectionId})`. **Réutilisé tel quel** par `ZSubListScreen` et chaque onglet.
- **`ZRowAction<T>`/`ZResolvedRowAction`/`ZActionAclMode`** + **`ZListSelectionController`** + **`ZListInteraction`** (E4-4, `presentation/list/z_row_action.dart`, `z_list_selection.dart`, `z_list_interaction.dart`) : actions/ACL/sélection/corbeille **consommés**, non modifiés. `ZRowAction.softDelete`/`restore`/`edit`, `softDeleteSelected`.
- **`ZFilter`/`ZFilterOp`/`ZDataRequest`** (`domain/data/z_data_request.dart:58,15,123`) : `ZFilter(field, op, [value])` ; `ZFilterOp.eq` pour la relation ; `ZDataRequest{filters, sorts, search, limit, startAfter}` (égalité de valeur — **préserver**). **Gelé E2** : **consommer**, ne pas modifier.
- **`ZcrudScope`** (`presentation/zcrud_scope.dart`) : `listRenderer` (défaut) + `acl` (défaut `ZAllowAllAcl`) résolus via `of`/`maybeOf`. `ZSubListScreen`/onglets lisent le renderer/ACL **injectés** — jamais Syncfusion en dur.
- **Seam l10n `label(context, key)`** (`presentation/l10n/z_localizations.dart`) : libellés d'onglets + placeholder de recherche via clés (ajouter les clés nécessaires en/fr si besoin, ex. `search`, ou libellés d'onglets fournis par l'app). **Aucune** chaîne codée en dur.
- **`ZFormController`/`ZListController`** : patron `ChangeNotifier`/`ValueNotifier`/`dispose` — modèle de cycle de vie pour les contrôleurs détenus dans les `State`.
- **`AutomaticKeepAliveClientMixin`** (Flutter SDK) : patron standard de préservation des pages d'un `TabBarView`/`PageView`.

### Frontière E4-5 ↔ E5/E7/E8 (NE PAS déborder)

- **E4-5 (cette story)** : composition **dans `zcrud_core`** — `ZSubListScreen` (sous-liste reliée, filtre neutre) + `ZTabbedList` (onglets, état préservé), prouvés via **fakes**. **STOP** ici.
- **E5** (`zcrud_firestore`) : implémentation **réelle** de la relation/pagination curseur/soft-delete côté Firestore (traduction `ZFilter(eq)` → `where`, `startAfter` → curseur Firestore). E4-5 **ne touche pas** au backend.
- **E7/E8** : **intégration dans l'app réelle** (écrans DODLP/lex_douane, navigation vers `ZSubListScreen`, câblage des onglets métier). E4-5 **ne câble pas** d'écran applicatif.
- **Déféré (hors E4)** : **listing de la corbeille** (contrat E2-2 gelé) ; **export** (`zcrud_export`, E11b) ; **formatage locale-aware** (E4-2/E4-3) ; **ACL asynchrone/distante** (documenté sur `ZAcl`).

> Tentation d'ajouter un adaptateur Firestore, un écran métier DODLP, un `trashOnly`, un moteur de liste bis, ou de faire fuiter Syncfusion/`cloud_firestore` dans le cœur : **STOP**. E4-5 = **assemblage neutre** de sous-liste reliée + onglets, réutilisant E4-1..E4-4.

### Ambiguïtés détectées (à trancher par le dev / signalées)

1. **`baseFilters` : modifier `ZListController` (E4-3) ou composer dans `ZSubListScreen` ?** Retenu : **`baseFilters` sur `ZListController`** (additif, défaut `const []`, rétro-compatible) — c'est le seul point où **toutes** les requêtes (in-memory + backend + `loadMore`) sont émises, donc la seule garantie que la relation **ne fuit jamais**. Alternative rejetée (composer côté `ZSubListScreen` en interceptant `setFilters`) : fragile (le `loadMore`/`refresh` interne rebâtit la requête sans passer par l'intercepteur). **Vérifier** que `_runInMemory` honore aussi la composition.
2. **Résolution LOW-3 (élagage sélection).** Retenu : **persistance par `id` au sein d'une relation** (pas d'élagage au filtre — prévisible, cohérent E4-4) + **réinitialisation sur changement de relation/parent** et **isolation par onglet**. Si l'orchestrateur/PO préfère « élaguer aux id visibles au refresh », le point d'insertion est `ZSubListScreen`/le contrôleur d'onglet (documenté) — mais **non** retenu par défaut (surprise UX du « select-all puis filtre »).
3. **`ZListTab` : `WidgetBuilder` vs modèle typé `{filters, ...}` ?** Retenu : **`WidgetBuilder` + fabrique `ZListTab.category`** — souple (un onglet peut rendre `ZSubListScreen`, une `DynamicList` libre, etc.) tout en offrant le cas courant « catégorie = `baseFilters` ». Un modèle 100 % déclaratif serait moins souple pour les vues custom.
4. **Recherche de la sous-liste : intégrée à `ZSubListScreen` ou laissée à l'app ?** Retenu : **barre de recherche optionnelle** (`showSearch`, défaut à trancher au dev) câblée à `controller.setSearch` (le mini-CRUD est « complet » AC3). L'app peut la désactiver et fournir sa propre UI (le contrôleur reste pilotable).
5. **`didUpdateWidget` recrée-t-il le contrôleur sur changement de `parentId` ?** Retenu : **oui** (nouvelle relation = nouvelles données) + **vide la sélection** (AC8). Le `pageSize`/`schema`/`toRow` sont supposés stables ; si l'app les change dynamiquement, documenter le recyclage.

### Standards de test

- **`baseFilters`** : unit `flutter_test` **pur** — fake `ZRepository` enregistrant les `ZDataRequest` reçus ; asserts sur la composition `[...baseFilters, ...userFilters]` à travers `setFilters`/`setSearch`/`setSort`/`loadMore` ; rétro-compat (vide ⇒ requêtes E4-3 inchangées).
- **`ZSubListScreen`** : widget `flutter_test` avec **fake `ZRepository`** (deux parents `p1`/`p2`, applique les filtres) + `FakeEntity implements ZEntity` + `toRow`/`entityFor` + **fake `ZAcl`** (refuse `delete`) via `ZcrudScope`. Layout **`builder`** (SM-5 exécutable). Asserts : seuls les enfants de `p1` ; recherche+relation ; delete masqué par ACL ; softDelete exclut / restore réinclut (parent-filtrés) ; changement `parentId` vide la sélection.
- **`ZTabbedList`** : widget `flutter_test` — 3 onglets catégorisés (fake repo) ; état préservé A→B→A (recherche/sélection ; compteur de construction de contrôleur = 1) ; sélections isolées par onglet ; a11y `Tab`/`Semantics` (label résolu via l10n, onglet actif `selected`, ≥ 48 dp). Layout **`builder`**.
- **Pureté/graphe** : gardes `presentation_purity`/`no_heavy_file_dep`/`domain_purity`/`style_purity` vertes sur les nouveaux fichiers ; **graphe SM-5** `zcrud_list` vert (`ZSfDataGridRenderer` seule arête Syncfusion) ; grep « aucun import backend/syncfusion » dans les nouveaux fichiers.
- **Non-régression** : suites E4-1..E4-4 vertes (contrats inchangés ; `baseFilters` additif).

### Project Structure Notes

- Neuf du cœur (`presentation/list/`) : `z_sub_list_screen.dart` (`ZSubListScreen<T>` — assembleur `ZListController`+`DynamicList` seedé de la relation), `z_tabbed_list.dart` (`ZTabbedList` + `_KeepAliveTabPage`), `z_list_tab.dart` (`ZListTab` + `ZListTab.category`). Modifié : `z_list_controller.dart` (`baseFilters` additif), `zcrud_core.dart` (barrel : 3 exports). Éventuel ajout de clé l10n `search` (en/fr) si barre de recherche intégrée.
- `zcrud_list` : **inchangé** (pas de nouveau backend ; `ZSfDataGridRenderer` reste la seule arête Syncfusion). `zcrud_list.dart` inchangé.
- `pubspec.yaml` **inchangé** — out-degree 0 (AD-1) : aucune nouvelle dépendance. `melos list` = 14 ; aucun nouveau package.
- Aucun conflit de structure. `ZListController`/`DynamicList`/`ZRowAction`/`ZListSelectionController`/`ZFilter`/`ZDataRequest`/`ZcrudScope` déjà en place. **Ne PAS** toucher `presentation/edition/families/` (E3-3b-2).

### References

- [Source: _bmad-output/initiative-zcrud/archive-v6/epics/epics-zcrud-2026-07-09/epics.md#E4 — Moteur DynamicList] (Story E4-5 : « `ZSubListScreen` mini-CRUD imbriqué ; onglets de catégorisation. *(Capacité de §4.2 du PRD, rattachée à FR-6.)* » ; dernière story d'E4)
- [Source: _bmad-output/initiative-zcrud/prd-zcrud-2026-07-09/prd-zcrud-2026-07-09.md#4.2 Moteur DynamicList] (« Recherche, filtres, tri, pagination …, actions par ligne avec ACL, export, **sous-listes/relations, onglets**, corbeille » ; FR-6 rendu dérivé du schéma ; FR-7 recherche/filtres/tri/pagination curseur ; FR-8 actions/ACL/sélection/corbeille)
- [Source: architecture.md#AD-8] (liste dérivée du schéma derrière `ZListRenderer` ; **Syncfusion isolé dans `zcrud_list`** ; le cœur n'expose que l'abstraction — la composition sous-liste/onglets reste **neutre** dans le cœur)
- [Source: architecture.md#AD-16] (contrôle d'accès par port **`ZAcl` fourni par l'app** ; **pagination curseur** et filtres dans le contrat neutre `ZDataRequest`/`ZFilter` ; impl backend en `zcrud_firestore` — la **relation** parent→enfants est un `ZFilter` neutre honoré par l'adaptateur)
- [Source: architecture.md#AD-2 / AD-15] (réactivité **Flutter-native** `ChangeNotifier`/`ValueListenable` ; contrôleurs à cycle create/dispose ; **aucun** gestionnaire d'état dans le cœur ; l'état préservé des onglets suit ce principe)
- [Source: architecture.md#AD-11] (`Either<ZFailure,Unit>` sur mutations soft-delete/restore — héritées d'E4-4 ; jamais de `try-catch` nu)
- [Source: architecture.md#AD-13] (a11y/RTL : `Semantics` onglets + actions, cibles ≥ 48 dp, primitives directionnelles)
- [Source: _bmad-output/initiative-zcrud/prd-zcrud-2026-07-09/prd-zcrud-2026-07-09.md#SM-5] (isolation des dépendances : machinerie de liste **neutre** dans le cœur ; **Syncfusion cantonné à `zcrud_list`** — le chrome onglets est pur-Flutter, la seule arête Syncfusion reste `ZSfDataGridRenderer`)
- [Source: packages/zcrud_core/lib/src/presentation/list/z_list_controller.dart:54,132,172] (`ZListController<T>` : `setSearch`/`setFilters` **REMPLACE**/`setSort`/`refresh`/`loadMore` ; `_buildRequest` — point d'ajout de `baseFilters` ANDés ; `_runInMemory` à vérifier)
- [Source: packages/zcrud_core/lib/src/presentation/list/dynamic_list.dart:56,75] (`DynamicList<T extends ZEntity>({fields,state,layout,renderer,selection,rowActions,entityFor,actionAclMode,onSelectionChanged,collectionId})` — réutilisé tel quel)
- [Source: packages/zcrud_core/lib/src/domain/data/z_data_request.dart:15,58,123] (`ZFilterOp{eq,neq,lt,…,isIn,isNull}` ; `ZFilter(field,op,[value])` ; `ZDataRequest{filters,sorts,search,limit,startAfter}` — égalité de valeur à préserver ; **gelé E2**)
- [Source: packages/zcrud_core/lib/src/presentation/list/z_row_action.dart] (E4-4 : `ZRowAction<T>`/`ZResolvedRowAction`/`ZActionAclMode`/`softDelete`/`restore` — consommés)
- [Source: packages/zcrud_core/lib/src/presentation/list/z_list_selection.dart] (E4-4 : `ZListSelectionController` keyé par `id` stable ; `softDeleteSelected` — une instance PAR onglet)
- [Source: packages/zcrud_core/lib/src/presentation/list/z_list_interaction.dart] (E4-4 : pont neutre `ZListInteraction`)
- [Source: packages/zcrud_core/lib/src/presentation/zcrud_scope.dart] (seams `listRenderer` (défaut) & `acl` (`ZAllowAllAcl`) injectés ; `of`/`maybeOf`)
- [Source: packages/zcrud_core/lib/src/presentation/edition/families/z_sub_list_field_widget.dart] (**E3-3b-2 — NE PAS dupliquer/modifier** : CHAMP d'édition inline `subItems`/`dynamicItem`, distinct de l'écran-liste relié E4-5)
- [Source: packages/zcrud_core/lib/src/domain/edition/z_sub_list_config.dart] (E3-3b-2 : `ZSubListConfig{itemFields, reorderable}` — champ d'édition, hors périmètre E4-5)
- [Source: _bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/tickets/story-e4-4-actions-ligne-zacl-selection-corbeille-plan.md] (E4-4 : actions/`ZAcl`/sélection/corbeille — réutilisés ; **LOW-3** à trancher au câblage E4-5)
- [Source: _bmad-output/initiative-zcrud/revues/code-review-e4-4.md#LOW-3] (« la sélection n'est pas élaguée sur les lignes réellement visibles après filtre/refresh — à trancher : garder = sélection persistante par id ; ou élaguer » → **tranché E4-5** : persistance par id intra-relation + reset sur changement de relation/onglet)
- [Source: _bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/tickets/story-e4-3-recherche-filtres-tri-pagination-plan.md] (E4-3 : `ZListController` + recherche sans accents + pagination — réutilisé, élargi `baseFilters`)
- [Source: _bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/tickets/story-e4-2-colonnes-derivees-vues-etats-plan.md] (E4-2 : `DynamicList` + `ZListRenderRequest.fromSchema` + 4 vues d'état — réutilisé)
- [Source: _bmad-output/initiative-zcrud/tickets/epic-liste-dynamique/tickets/story-e4-1-zlistrenderer-sfdatagrid-plan.md] (E4-1 : port `ZListRenderer` + `ZSfDataGridRenderer` seule arête Syncfusion — renderer injecté)
- [Source: _bmad-output/initiative-zcrud/revues/code-review-e3-3b-2.md] (E3-3b-2 : `z_sub_list_field_widget.dart`/`z_dynamic_item_field_widget.dart`/`ZSubListConfig` — CHAMP inline, **distinction** avec E4-5)
- [Source: CLAUDE.md#Key Don'ts] (jamais Syncfusion/backend dans le cœur ; jamais de gestionnaire d'état ; `ListView.builder` ; directionnels ≥ 48 dp ; barrel `lib/<pkg>.dart`)

## Dev Agent Record

### Agent Model Used

claude-opus-4-8 (bmad-dev-story)

### Debug Log References

- `melos run analyze` RC=0 (14 pkgs, aucun problème).
- `flutter test` (zcrud_core) RC=0 — **562** tests ; `flutter test` (zcrud_list) RC=0 — **20** tests (dont le graphe SM-5, 5 assertions vertes).
- `melos run verify` RC=0 : `graph_proof` → `out-degree(zcrud_core) = 0`, `ACYCLIQUE OK`, `CORE OUT=0 OK` ; gates melos/reflectable/secrets/codegen/compat verts ; `verify:serialization` → SKIP (zcrud_list/zcrud_riverpod, aucun test compat).
- `melos list` = 14 ; `git ls-files '*.g.dart'` = 0.

### Completion Notes List

- **baseFilters PERSISTANT (Tâche 1)** : point d'ajout unique dans `_buildRequest` (`filters: baseFilters.isEmpty ? _filters : [...baseFilters, ..._filters]`). Vérifié que le chemin backend ET `_runInMemory` reçoivent le MÊME `ZDataRequest` composé construit une seule fois dans `_runQuery` → la relation/catégorie ne fuit jamais (test dédié en mode `inMemory`). `_hasActiveQuery` (discriminant empty/noResults) inchangé : il ne compte QUE `_filters` utilisateur, donc un parent sans enfant reste `empty` (pas `noResults`) — sémantique correcte.
- **ZSubListScreen (Tâche 2)** : assembleur mince, contrôleur possédé dans le `State` (create/dispose, AD-2). `didUpdateWidget` recrée le contrôleur ET vide la sélection sur changement de `parentField`/`parentId`/`repository` (AC8). `showSearch` défaut `true` (mini-CRUD « complet » AC3). Réutilise `DynamicList`/`ZRowAction`/`ZListSelectionController` sans duplication.
- **ZTabbedList/ZListTab (Tâches 3-4)** : chrome `TabBar`/`TabBarView` pur-Flutter Material ; `_KeepAliveTabPage` (`AutomaticKeepAliveClientMixin`) préserve l'état/sélection de chaque onglet ; sélection indépendante par onglet. `ZListTab.category` fournit les `filters` de catégorie à `buildList` (branchés en `baseFilters` par l'app).
- **Ambiguïtés tranchées** : (#1) `baseFilters` sur `ZListController` (retenu) ; (#2) LOW-3 → persistance par `id` intra-relation + reset sur changement de relation/parent + isolation par onglet (retenu, pas d'élagage aux lignes visibles) ; (#3) `ZListTab` = `WidgetBuilder` + `ZListTab.category` (le builder de catégorie reçoit `List<ZFilter>` pour les brancher en `baseFilters`) ; (#4) barre de recherche `showSearch` défaut `true` ; (#5) `didUpdateWidget` recrée + vide la sélection.
- **SM-5 maintenue** : nouveaux fichiers importent uniquement `package:flutter/{material,widgets}.dart` + types `zcrud_core` ; 0 Syncfusion, 0 backend, 0 gestionnaire d'état ; tests en layout `builder`. `ZSfDataGridRenderer`/`zcrud_list` INCHANGÉS ; graphe SM-5 vert ; CORE OUT=0.
- **Anti-duplication E3-3b-2** : aucun fichier de `presentation/edition/families/` ni `z_sub_list_config.dart` touché ; E4-5 vit exclusivement sous `presentation/list/`.
- **Détail test** : l'assertion « onglet actif sélectionné » utilise le patron a11y du dépôt (`SemanticsData.flagsCollection.isSelected == Tristate.isTrue`) plutôt que `containsSemantics` (déprécié après Flutter 3.40) → analyze reste 100 % propre (0 issue).

### File List

**Modifiés :**
- `packages/zcrud_core/lib/src/presentation/list/z_list_controller.dart` (paramètre + champ `baseFilters` additif ; composition dans `_buildRequest`)
- `packages/zcrud_core/lib/zcrud_core.dart` (barrel : exports `z_list_tab.dart`, `z_sub_list_screen.dart`, `z_tabbed_list.dart`)

**Créés (lib) :**
- `packages/zcrud_core/lib/src/presentation/list/z_sub_list_screen.dart`
- `packages/zcrud_core/lib/src/presentation/list/z_tabbed_list.dart`
- `packages/zcrud_core/lib/src/presentation/list/z_list_tab.dart`

**Créés (tests) :**
- `packages/zcrud_core/test/presentation/list/z_list_controller_base_filters_test.dart`
- `packages/zcrud_core/test/presentation/list/z_sub_list_screen_test.dart`
- `packages/zcrud_core/test/presentation/list/z_tabbed_list_test.dart`

## Change Log

| Date | Version | Description | Auteur |
|------|---------|-------------|--------|
| 2026-07-10 | 0.1 | Création story E4-5 (create-story) — DERNIÈRE story d'E4 : `ZSubListScreen<T>` (mini-CRUD imbriqué d'entités reliées, filtré par relation neutre `ZFilter(parentField,eq,parentId)`, réutilise `ZListController`+`DynamicList`+actions/`ZAcl`/sélection/corbeille E4-1..E4-4) ; `ZTabbedList`+`ZListTab` (onglets de catégorisation pur-Flutter, état préservé par onglet via `AutomaticKeepAliveClientMixin`, sélections isolées) ; `baseFilters` additif rétro-compatible sur `ZListController` (relation/catégorie persistantes, jamais écrasées par `setFilters`). Report E4-4 **LOW-3 tranché** (persistance sélection par id intra-relation + reset sur changement de relation/onglet). Distinction explicite E3-3b-2 (champ inline ≠ écran-liste relié). SM-5 maintenue (chrome onglets pur-Flutter, renderer injecté, tests layout `builder`). 10 ACs, 7 tâches. Frontière E5/E7/E8. Status → ready-for-dev. | create-story (claude-opus-4-8) |
| 2026-07-10 | 1.0 | Implémentation E4-5 (dev-story) — `baseFilters` PERSISTANT additif sur `ZListController` (composé dans `_buildRequest`, honoré backend + `_runInMemory`, rétro-compat vide) ; `ZSubListScreen<T>` (assembleur mince, contrôleur possédé/disposé, `didUpdateWidget` recrée+vide la sélection sur changement de parent, barre de recherche `showSearch`, réutilise E4-2/E4-3/E4-4) ; `ZListTab`+`ZListTab.category` et `ZTabbedList` (chrome `TabBar`/`TabBarView` pur-Flutter, `_KeepAliveTabPage` préservant état+sélection, sélections indépendantes par onglet) ; 3 exports au barrel. 17 tests ajoutés (6 baseFilters + 7 sous-liste + 4 onglets), tous en layout `builder`. **Vérif verte rejouée** : analyze RC=0 (14) ; flutter test RC=0 (zcrud_core 562, zcrud_list 20) ; `melos run verify` RC=0 (CORE OUT=0, ACYCLIQUE, SM-5 graphe vert) ; melos list=14 ; 0 `.g.dart`. Non-régression E1..E4 verte, E3-3b-2 intact. 10/10 ACs, 7/7 tâches. Status → review. | dev-story (claude-opus-4-8) |

## Critères issus du découpage initial

- **Story E4-5. Sous-listes/relations & onglets (étend FR-6).** AC : `ZSubListScreen` mini-CRUD imbriqué ; onglets de catégorisation. *(Capacité de §4.2 du PRD, rattachée à FR-6.)*

## Décision de suivi



Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · e4-5-sous-listes-relations-onglets

Exigences locales — R1.

## Rapports de revue

- [code-review-e4-5](../../../revues/code-review-e4-5.md)
