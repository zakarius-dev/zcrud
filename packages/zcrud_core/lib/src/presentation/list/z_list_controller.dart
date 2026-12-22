/// Contrôleur de liste **Flutter-natif** du cœur `zcrud_core`.
///
/// Recherche/filtre/tri/pagination (AD-2/AD-11/AD-15/AD-16). Pendant
/// `DynamicList` de `ZFormController` : réactivité **Flutter-native** exposant
/// une **unique tranche** `ValueListenable<ZListViewState>` — AUCUN
/// gestionnaire d'état (ni `zcrud_list`/Syncfusion). Le code manager-spécifique
/// vit dans les bindings (`zcrud_riverpod`/`zcrud_get`), jamais ici.
///
/// Le contrôleur détient le `ZDataRequest` courant (filtres/tri/recherche),
/// pousse la requête au [ZRepository] (chemin backend curseur) OU pagine
/// **entièrement en mémoire** (repli AD-16), projette `T → ZListRow` via le seam
/// [toRow], et mappe le résultat en `ZListViewState` (dont la décision `empty`
/// vs `noResults` est tranchée ici).
///
/// **Recherche que la source ne sait pas servir** : un dépôt qui applique le
/// mixin `ZDelegatesSearch` déclare qu'il ignore `ZDataRequest.search` (ni
/// `LIKE`, ni plein-texte, ni pliage diacritique — le cas de Firestore). Tant
/// qu'aucun terme n'est saisi, rien ne change ; dès qu'une recherche est
/// active, le contrôleur emprunte le chemin mémoire — celui-là même qu'il
/// emprunte déjà quand un curseur n'est pas honoré — et le filtrage devient
/// exact. Le coût, assumé et borné à la durée de la recherche, est une lecture
/// **non paginée** du jeu.
///
/// **Périmètre que la requête ne sait pas dire** : un listing peut déclarer un
/// **post-filtre** (`itemFilter`, prédicat écrit sur l'entité) et des
/// **disjonctions** (`baseFilterGroups`, « cette valeur ou ce champ absent »).
/// Ni l'un ni l'autre n'est traduisible en clause par toutes les sources : les
/// déclarer fait donc emprunter au listing le même chemin mémoire, pour toute
/// sa vie. C'est délibéré — une déclaration de périmètre silencieusement
/// ignorée par la pagination curseur montrerait à l'usager plus que ce que
/// l'écran a autorisé.
///
/// **Ce que la voie mémoire demande à la source** : le jeu, entier, et rien
/// d'autre. Ni page, ni **tri** : le jeu est lu avant d'être ordonné, et c'est
/// le moteur du socle qui rend l'ordre demandé — en **classant** les valeurs
/// absentes, là où l'ordre d'un backend documentaire les **exclut**. Un
/// listing trié sur une date facultative garde donc ses éléments non datés.
///
/// **Ce que le socle ne ré-applique pas** : une clause déclarée
/// `ZFilter.servedBySource`. Elle part dans la requête et n'est jamais rejouée
/// sur les lignes projetées — la voie d'une règle que seule la base sait
/// trancher (valeur calculée, colonne non projetée), et qui, ré-appliquée,
/// viderait le listing faute de cellule correspondante.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../domain/contracts/z_entity.dart';
import '../../domain/data/z_cursor.dart';
import '../../domain/data/z_data_request.dart';
import '../../domain/data/z_search_text.dart';
import '../../domain/edition/z_field_spec.dart';
import '../../domain/failures/z_failure.dart';
import '../../domain/ports/z_repository.dart';
import '../../domain/ports/z_search_capability.dart';
import 'z_list_query.dart';
import 'z_list_render_request.dart';
import 'z_list_view_state.dart';

/// Stratégie de pagination du [ZListController].
///
/// - [backendCursor] : la pagination curseur native du backend est utilisée
///   (`ZDataRequest.limit`/`startAfter` poussés au repository). Un échec **lié au
///   curseur** bascule automatiquement sur le repli in-memory (AD-16).
/// - [inMemory] : le backend ne supporte PAS le curseur (ou on force le repli) —
///   le jeu non paginé est récupéré puis paginé **en mémoire** via
///   [zApplyListRequest]. C'est aussi le mode à déclarer quand le listing tient
///   en mémoire et doit offrir recherche, tri et filtres complets quelle que
///   soit la source ; son coût est une lecture non paginée du jeu à chaque
///   requête.
enum ZListPaginationMode {
  /// Pagination curseur native (avec repli in-memory sur échec curseur).
  backendCursor,

  /// Repli in-memory total (backend sans support curseur).
  inMemory,
}

/// Ce qu'un listing **écoute** pour savoir qu'il doit se relire.
///
/// Une liste affichée vieillit dès qu'une écriture a lieu ailleurs : un autre
/// poste, une action de l'application, une synchronisation. L'écoute est le
/// **signal** qui la fait se relire depuis sa première page. Elle ne lui
/// fournit jamais ses données : ce que le flux émet est ignoré, seule compte
/// l'émission. Ce réglage en fixe le **périmètre** — donc le coût, sur une
/// source facturée à la lecture.
enum ZListMutationScope {
  /// Aucune écoute : le listing se relit quand sa requête change (recherche,
  /// filtres, tri) et sur [ZListController.refresh]. Une écriture faite
  /// ailleurs n'y apparaît qu'alors.
  none,

  /// Écoute **bornée à la requête du listing** : ses filtres permanents et
  /// demandés, sa portée de suppression et, quand il est paginé par la source,
  /// sa première page. Une mutation hors de ce périmètre ne relance rien.
  ///
  /// Le listing écoute `ZRepository.watch` avec cette requête : le bornage
  /// vaut donc ce que la source en fait. Une source dont le flux ignore la
  /// requête (un store local, par exemple) signale toute mutation, sans
  /// fausser l'affichage — le flux n'est qu'un signal.
  ///
  /// Ce que la source ne sait pas traduire ne borne rien : un périmètre écrit
  /// en prédicat (`itemFilter`), ou en disjonction (`baseFilterGroups`) devant
  /// une source qui ne la sert pas, laisse l'écoute aussi large que les seuls
  /// filtres en clauses.
  query,

  /// Écoute de la **collection entière** ([ZRepository.watchAll]). À réserver
  /// au listing dont l'affichage dépend d'éléments que sa requête ne ramène
  /// pas : sur une source facturée à la lecture, le coût est celui de la
  /// collection.
  collection,
}

/// Contrôleur réactif d'une liste dérivée du schéma, exposant une tranche
/// `ValueListenable<ZListViewState>`.
///
/// Réactivité **Flutter-native** (AD-2/AD-15) : `ChangeNotifier` + `ValueNotifier`
/// interne, aucune dépendance à un gestionnaire d'état. Un widget d'app écoute la
/// SEULE tranche [state] via `ValueListenableBuilder` et rend `DynamicList(state:
/// value)` (réutilise les vues d'états `ZListViewState`).
class ZListController<T extends ZEntity> extends ChangeNotifier {
  /// Construit le contrôleur et **lance immédiatement** la première requête
  /// (état initial `ZListLoading`).
  ///
  /// [repository] source des données (port neutre) ; [toRow] projette une entité
  /// `T` en `ZListRow` neutre ; [schema] porte les champs `searchable` (recherche)
  /// et sert le moteur in-memory ; [pageSize] fixe la taille de page (curseur ;
  /// `null` = non paginé) ; [mode] choisit la stratégie de pagination.
  ///
  /// [mutationScope] choisit **ce que le listing écoute** pour se relire quand
  /// une écriture a lieu ailleurs (voir [ZListMutationScope]). Omis, il vaut
  /// [ZListMutationScope.query] si [watchMutations] est `true`, et
  /// [ZListMutationScope.none] sinon ; déclaré, il l'emporte sur
  /// [watchMutations].
  ///
  /// En portée [ZListMutationScope.query], le contrôleur s'abonne à
  /// `repository.watch(r)`, où `r` est la requête de sa **première page** :
  /// [baseFilters] puis filtres demandés, [baseFilterGroups] et, quand le
  /// listing est servi par la source, son tri et [pageSize] — jamais le
  /// curseur d'une page suivante, jamais le terme de recherche. Un listing
  /// servi en mémoire ([ZListPaginationMode.inMemory], [itemFilter],
  /// [baseFilterGroups]) lit le jeu entier : il écoute donc ses filtres, sans
  /// tri ni limite. L'écoute **suit la requête** : changer les filtres (ou le
  /// tri d'un listing servi par la source) la déplace sur la nouvelle requête,
  /// sans intervalle où une mutation passerait inaperçue ; une recherche ou
  /// une page suivante ne la déplacent pas.
  ///
  /// Dans les deux portées d'écoute, chaque signal relance la requête courante
  /// depuis la première page. Les signaux reçus pendant qu'une lecture est en
  /// cours sont **fusionnés** : une seule relance suit cette lecture, quel que
  /// soit leur nombre. Ce que le flux émet n'est jamais lu comme donnée — un
  /// dépôt dont `watch` ignore la requête reste donc correct, il signale
  /// seulement plus large. Une erreur du flux est ignorée : l'état affiché est
  /// conservé, et le contrôleur reste abonné — un signal que la source émet
  /// après l'erreur relance la liste comme les autres.
  ///
  /// [baseFilters] est un **socle de filtres PERSISTANT** (défaut `const []`,
  /// **additif et rétro-compatible**) : ces filtres sont **toujours ANDés
  /// EN TÊTE** des filtres utilisateur dans CHAQUE requête émise (première page,
  /// `loadMore`, chemin backend ET repli in-memory). Ils expriment une **relation
  /// parent→enfants** (`ZSubListScreen`, `ZFilter(parentField, eq, parentId)`) ou
  /// un **filtre de catégorie d'onglet** (`ZTabbedList`) : `setFilters`/`setSearch`
  /// /`setSort` **ne peuvent JAMAIS** les écraser (là où `setFilters` remplace les
  /// SEULS filtres utilisateur). `baseFilters` vide ⇒ comportement strictement
  /// inchangé (mêmes `ZDataRequest`, mêmes tests).
  ///
  /// [searchScope] et [searchFolding] portent la **sémantique de recherche**
  /// dans chaque requête émise : domaine de colonnes interrogé et profondeur de
  /// normalisation. Leurs défauts
  /// ([ZSearchScope.searchableFields] / [ZSearchFolding.diacritics])
  /// reproduisent le comportement historique **à l'identique**.
  ///
  /// [searchSubject] choisit le texte comparé au terme ; [displayText] fournit
  /// le texte affiché de chaque champ (`zListDisplayText`). Avec
  /// [ZSearchSubject.displayedText] et un [displayText], une recherche active
  /// est évaluée **en mémoire** par le socle, quelle que soit la capacité du
  /// dépôt : la source reçoit la requête **sans terme** et rend le jeu filtré
  /// non paginé, que le socle cherche ensuite sur le texte affiché. Un dépôt
  /// qui sert la recherche ne voit donc jamais le terme — il pré-filtrerait sur
  /// la valeur brute et retirerait les lignes que seul le texte affiché
  /// retient. Sans terme, la voie déclarée reste celle du listing. Sans
  /// [displayText], la recherche compare la valeur brute, comme par défaut.
  ///
  /// [initialSorts] fait **naître le contrôleur trié** : ces clés de tri sont
  /// portées par la **toute première** requête, celle que la construction émet.
  /// Sans ce paramètre, la seule voie était `setSort` — appelé après coup, il
  /// laissait partir une première requête non triée puis en émettait une
  /// seconde, soit une lecture de la source pour rien, et un premier rendu dans
  /// le mauvais ordre. Un `setSort` ultérieur **remplace** ce tri initial
  /// (même règle que pour les filtres utilisateur : un tri demandé remplace le
  /// tri par défaut). Défaut `const []` ⇒ comportement strictement inchangé.
  ///
  /// [baseFilterGroups] est le pendant **disjonctif** de [baseFilters] : chaque
  /// [ZFilterGroup] est ANDé au reste, mais ses clauses sont en OR (« cette
  /// valeur **ou** ce champ absent »). [itemFilter] est le **post-filtre**
  /// d'écran : un prédicat écrit sur l'entité, appliqué aux entités lues avant
  /// qu'elles ne deviennent des lignes. Tous deux sont `null`/vides par défaut
  /// ⇒ comportement strictement inchangé.
  ///
  /// **Les déclarer impose la voie mémoire** : ni l'un ni l'autre ne se traduit
  /// en requête — le socle ne peut les appliquer que sur un jeu déjà lu. Le
  /// contrôleur lit alors le jeu **non paginé** à chaque requête, exactement
  /// comme le mode [ZListPaginationMode.inMemory], plutôt que de laisser une
  /// déclaration être silencieusement ignorée par la pagination curseur.
  ZListController({
    required this.repository,
    required this.toRow,
    required this.schema,
    this.pageSize,
    this.mode = ZListPaginationMode.backendCursor,
    this.baseFilters = const <ZFilter>[],
    this.baseFilterGroups = const <ZFilterGroup>[],
    this.itemFilter,
    this.searchScope = ZSearchScope.searchableFields,
    this.searchFolding = ZSearchFolding.diacritics,
    this.searchSubject = ZSearchSubject.rawValue,
    this.displayText,
    List<ZSort> initialSorts = const <ZSort>[],
    bool watchMutations = false,
    ZListMutationScope? mutationScope,
  })  : _sorts = List<ZSort>.unmodifiable(initialSorts),
        _mutationScope = mutationScope ??
            (watchMutations
                ? ZListMutationScope.query
                : ZListMutationScope.none) {
    // Écoute D'ABORD, première lecture ENSUITE : devant un dépôt qui ne sème
    // pas l'état courant à l'abonnement, une mutation survenue entre une
    // lecture et une écoute ouverte après elle ne serait jamais signalée.
    _syncMutationSubscription();
    unawaited(_runQuery());
  }

  /// Source des données (port neutre, backend-agnostique).
  final ZRepository<T> repository;

  /// Projection `T → ZListRow` fournie par l'appelant (via `toMap`/`ZFieldSpec`).
  final ZListRow Function(T) toRow;

  /// Schéma des champs (source de `searchable` + moteur in-memory).
  final List<ZFieldSpec> schema;

  /// Taille de page (curseur), ou `null` (non paginé).
  final int? pageSize;

  /// Stratégie de pagination.
  final ZListPaginationMode mode;

  /// Socle de filtres **persistant** (relation parent / catégorie d'onglet),
  /// **toujours ANDé en tête** des filtres utilisateur dans chaque requête ; jamais
  /// écrasé par `setFilters`. Défaut `const []` ⇒ rétro-compatible.
  ///
  /// Une clause déclarée `ZFilter.servedBySource` y a sa place : elle voyage
  /// dans chaque requête, et le socle ne la rejoue pas sur les lignes — la
  /// voie d'un périmètre que seule la base sait trancher.
  final List<ZFilter> baseFilters;

  /// Socle de **disjonctions** persistantes, ANDées au reste dans chaque
  /// requête émise, chacune résolue en OR de ses clauses. Défaut `const []`
  /// ⇒ rétro-compatible.
  ///
  /// Sert la règle que la conjonction ne sait pas dire — « cette valeur **ou**
  /// ce champ absent », l'état initial d'un workflow. Un groupe **non inerte**
  /// impose la voie mémoire (voir le constructeur).
  final List<ZFilterGroup> baseFilterGroups;

  /// **Post-filtre** d'écran : dernier mot sur ce qui est listé, écrit sur
  /// l'entité `T` (`null` = aucun, défaut).
  ///
  /// Appliqué aux entités **lues**, après la lecture de la source et **avant**
  /// la projection en lignes, donc avant la recherche, le tri et la
  /// pagination : une page pleine reste pleine. Il ne peut que **restreindre**
  /// — une entité que la requête n'a pas ramenée ne peut pas réapparaître.
  ///
  /// Le déclarer impose la voie mémoire (voir le constructeur) : un prédicat
  /// Dart ne se traduit dans aucun langage de requête.
  final bool Function(T item)? itemFilter;

  /// **Domaine de colonnes** de la recherche, porté par chaque requête émise.
  /// Défaut [ZSearchScope.searchableFields] ⇒ rétro-compatible.
  final ZSearchScope searchScope;

  /// **Profondeur de normalisation** de la recherche, portée par chaque requête
  /// émise. Défaut [ZSearchFolding.diacritics] ⇒ rétro-compatible.
  final ZSearchFolding searchFolding;

  /// **Texte comparé** par la recherche. Défaut [ZSearchSubject.rawValue] ⇒
  /// rétro-compatible. [ZSearchSubject.displayedText] n'a d'effet qu'avec un
  /// [displayText] (voir le constructeur).
  final ZSearchSubject searchSubject;

  /// Texte affiché de chaque champ, lu par une recherche
  /// [ZSearchSubject.displayedText] (`null` = aucun : la recherche compare la
  /// valeur brute).
  ///
  /// Appelé à chaque requête servie en mémoire, pour chaque ligne et chaque
  /// champ interrogé : il doit être bon marché et ne jamais lever (une cellule
  /// dont il lève est comparée sur sa valeur brute).
  final ZListDisplayText? displayText;

  final ValueNotifier<ZListViewState> _state =
      ValueNotifier<ZListViewState>(const ZListLoading());

  /// Tranche réactive de l'état de vue (unique surface observée par l'UI).
  ValueListenable<ZListViewState> get state => _state;

  /// Clés de tri que porte la requête courante, en lecture seule.
  ///
  /// [initialSorts] tant qu'aucun [setSort] n'a eu lieu, puis le dernier tri
  /// passé à [setSort] — qui le **remplace** entièrement. La liste rendue est
  /// non modifiable (la modifier lève), et c'est une copie : modifier après
  /// coup la liste passée à [setSort] ou à [initialSorts] ne la change pas.
  ///
  /// C'est le tri que le contrôleur **demande**, quelle que soit la voie qui le
  /// rend (la source, ou le moteur en mémoire du socle, cf. [ordersInMemory]).
  /// Une liste vide signifie qu'aucun tri n'est demandé : la source rend alors
  /// son propre ordre.
  List<ZSort> get sorts => _sorts;

  /// Le listing est-il **ordonné par le moteur en mémoire du socle**, et non
  /// par la source ?
  ///
  /// Vrai quand la voie **déclarée** du listing lit son jeu entier avant de
  /// l'ordonner lui-même : mode [ZListPaginationMode.inMemory], post-filtre
  /// [itemFilter], ou disjonction [baseFilterGroups] non inerte. Un tri y est
  /// alors rendu par `zApplyListRequest`, sans index ni exclusion côté source
  /// (une valeur absente y est classée, jamais retranchée).
  ///
  /// Faux pour un listing servi par la source : un tri y part dans la requête
  /// (un `orderBy` sur un backend documentaire, qui peut exiger un index et
  /// exclut les éléments dépourvus du champ).
  ///
  /// **Stable sur toute la vie du contrôleur** : une recherche que le dépôt ne
  /// sait pas servir, ou le repli sur un curseur non honoré, font passer une
  /// lecture en mémoire le temps qu'ils durent, sans changer cette valeur — elle
  /// décrit la voie du listing, pas celle de la requête en vol.
  bool get ordersInMemory =>
      mode == ZListPaginationMode.inMemory || _postFilterNeedsMemory;

  List<ZFilter> _filters = const <ZFilter>[];
  List<ZSort> _sorts;
  String? _search;

  final List<ZListRow> _accumulated = <ZListRow>[];
  ZCursor? _nextCursor;
  bool _hasMore = false;
  bool _isLoading = false;
  bool _disposed = false;

  /// Portée d'écoute effective, résolue une fois à la construction.
  final ZListMutationScope _mutationScope;

  /// Abonnement au flux de signal en cours (`null` en portée `none`, ou une
  /// fois le contrôleur libéré).
  StreamSubscription<List<T>>? _subscription;

  /// Requête actuellement écoutée en portée `query` (`null` tant qu'aucune
  /// écoute bornée n'est ouverte). Comparée par valeur à la requête de signal
  /// courante : c'est elle qui décide d'un ré-abonnement.
  ZDataRequest? _watchedRequest;

  /// Une requête de la génération courante est-elle encore en vol ?
  ///
  /// Distinct de [_isLoading], qui reste levé après une lecture qui LÈVE (un
  /// dépôt hors contrat : le port promet un `Either`, jamais une exception).
  /// La fusion des signaux ne peut pas reposer sur un drapeau qui peut rester
  /// coincé : plus aucun signal ne relancerait rien. Celui-ci est baissé par
  /// un `finally`, quelle que soit l'issue de la lecture.
  bool _queryInFlight = false;

  /// Un signal de mutation est-il arrivé pendant la requête en vol ?
  ///
  /// C'est la fusion : cinq signaux reçus pendant une lecture ne lèvent que ce
  /// drapeau, et une SEULE relance suit le retour de cette lecture. Aucune
  /// minuterie — une temporisation retarderait la relance d'une liste au
  /// repos, et ne s'écoulerait pas sous un `pumpAndSettle` sans trame
  /// planifiée.
  bool _mutationPending = false;

  /// Compteur de génération de requête (garde anti-réponse-obsolète).
  ///
  /// Incrémenté à CHAQUE (re)lancement d'une requête (`setSearch`/`setFilters`/
  /// `setSort`/`refresh`/`loadMore`/mutation observée). Une requête capture la
  /// génération courante AVANT son `await` ; au retour, tout commit/émission est
  /// **rejeté** si la génération a changé entre-temps — une réponse en retard
  /// (search-as-you-type, réponses hors-ordre) n'écrase JAMAIS un état plus
  /// récent, et un `setX` survenu pendant un `loadMore` en vol ne laisse ni
  /// doublon ni trou dans l'accumulé (AD-16).
  int _generation = 0;

  /// `true` si une recherche est **réellement** active (terme non vide une
  /// fois les blancs retirés).
  bool get _hasActiveSearch => _search != null && _search!.trim().isNotEmpty;

  /// `true` si une recherche OU un filtre est actif (discriminant `empty` vs
  /// `noResults`) — signal **local et déterministe** (pas de comptage du
  /// jeu total).
  bool get _hasActiveQuery => _hasActiveSearch || _filters.isNotEmpty;

  /// Le dépôt **délègue-t-il** la recherche au moteur du socle ?
  ///
  /// Capacité **déclarée** par le dépôt lui-même ([ZDelegatesSearch]), jamais
  /// devinée d'après son type : le cœur ne connaît aucun de ses adaptateurs
  /// (AD-1). Lue une seule fois — la capacité d'un dépôt ne change pas en
  /// cours de vie.
  late final bool _delegatesSearch = !zRepositoryServesSearch(repository);

  /// La requête courante doit-elle être servie **en mémoire** faute d'un dépôt
  /// sachant chercher ?
  ///
  /// Vrai **seulement** quand une recherche est réellement active : sans
  /// terme, un dépôt qui ne sait pas chercher n'a rien à déléguer, et la
  /// pagination curseur reste le chemin nominal. C'est ce qui borne le coût de
  /// la bascule à la durée d'une recherche.
  ///
  /// Une recherche sur le texte affiché y va aussi, quel que soit le dépôt :
  /// les formateurs vivent dans la présentation, aucune source ne la sert.
  bool get _searchNeedsMemory =>
      (_delegatesSearch || _searchesDisplayedText) && _hasActiveSearch;

  /// La recherche compare-t-elle le **texte affiché** ? Il faut le sujet ET le
  /// moyen de produire ce texte : sans [displayText], repli sur la valeur
  /// brute, donc sur le comportement par défaut, voie de lecture comprise.
  bool get _searchesDisplayedText =>
      searchSubject == ZSearchSubject.displayedText && displayText != null;

  /// Le périmètre déclaré est-il **hors de portée d'une requête** ?
  ///
  /// Vrai dès qu'un post-filtre est déclaré ou qu'une disjonction non inerte
  /// est posée : ni l'un ni l'autre n'est garanti servi par la source. Le
  /// listing part alors en mémoire — pour toutes ses requêtes, celles-là mêmes
  /// que la pagination curseur aurait tronquées avant que la règle ne
  /// s'applique. C'est la seule façon qu'une déclaration ne soit jamais
  /// silencieusement ignorée.
  late final bool _postFilterNeedsMemory = itemFilter != null ||
      baseFilterGroups.any((group) => group.isNotEmpty);

  /// Remplace le terme de recherche, réinitialise la pagination et re-interroge.
  void setSearch(String? term) {
    _search = term;
    _restart();
  }

  /// Remplace les filtres, réinitialise la pagination et re-interroge.
  void setFilters(List<ZFilter> filters) {
    _filters = filters;
    _restart();
  }

  /// Remplace les clés de tri, réinitialise la pagination et re-interroge.
  void setSort(List<ZSort> sorts) {
    // Copie figée : l'état lu par [sorts] et porté par les requêtes ne doit
    // pas suivre une modification ultérieure de la liste de l'appelant.
    _sorts = List<ZSort>.unmodifiable(sorts);
    _restart();
  }

  /// Relance depuis la première page après un changement de la requête
  /// (recherche, filtres, tri).
  ///
  /// Point de passage UNIQUE des trois mutateurs : l'écoute y est réalignée
  /// AVANT la relance, pour qu'aucun mutateur — présent ou à venir — ne puisse
  /// laisser le contrôleur écouter une requête qu'il ne lit plus.
  void _restart() {
    _syncMutationSubscription();
    _resetPagination();
    unawaited(_runQuery());
  }

  /// Charge la page suivante (si [state] indique `hasMore`), en **accumulant**
  /// les lignes. No-op s'il n'y a pas de page suivante ou si une requête est en
  /// cours.
  Future<void> loadMore() async {
    if (!_hasMore || _nextCursor == null || _isLoading) return;
    await _runQuery(startAfter: _nextCursor, append: true);
  }

  /// Relance la requête courante depuis la première page.
  Future<void> refresh() async {
    _resetPagination();
    await _runQuery();
  }

  void _resetPagination() {
    _accumulated.clear();
    _nextCursor = null;
    _hasMore = false;
  }

  /// La requête qu'écoute le listing en portée `query` : celle de sa
  /// **première page**, sans curseur ni terme de recherche.
  ZDataRequest _signalRequest() {
    // Voie DÉCLARÉE du listing, et non voie de la requête en cours : une
    // recherche qu'un dépôt délègue fait passer la LECTURE en mémoire le temps
    // du terme, mais ne doit pas déplacer l'écoute — se réabonner à chaque
    // frappe rouvrirait un flux, donc refacturerait le périmètre.
    final servedInMemory = ordersInMemory;
    final first = _buildRequest();
    return ZDataRequest(
      // Copies figées : `setFilters` garde la liste de l'appelant par
      // référence (`setSort` la copie déjà ; la copie ci-dessous du tri reste
      // sans coût notable). Comparer la requête écoutée à une liste que
      // l'appelant aurait modifiée en place la trouverait égale à elle-même,
      // et l'écoute resterait sur l'ancien périmètre.
      filters: List<ZFilter>.unmodifiable(first.filters),
      filterGroups: first.filterGroups,
      // Tri et limite : ceux de la lecture, donc AUCUN en voie mémoire (le
      // jeu y est lu entier, sans tri — voir `_runInMemory`).
      //
      // En voie curseur la limite de page est CONSERVÉE, délibérément :
      //  * c'est exactement la requête de la première lecture. Devant une
      //    source qui traduit lecture et écoute par le même constructeur de
      //    requête, l'écoute n'exige ni index ni règle de plus que la liste,
      //    et la relance retombe sur une cible déjà ouverte ;
      //  * sans elle, une liste paginée écouterait tout son jeu filtré : la
      //    pagination cesserait d'être une borne, et c'est le coût que ce
      //    réglage existe pour éviter.
      // Contrepartie assumée : une mutation au-delà de la première page ne
      // signale rien tant qu'elle ne fait pas entrer ou sortir un élément de
      // cette fenêtre. Un signal ramenant de toute façon le listing à sa
      // première page, c'est bien elle qu'il faut écouter.
      sorts: servedInMemory
          ? const <ZSort>[]
          : List<ZSort>.unmodifiable(first.sorts),
      limit: servedInMemory ? null : first.limit,
      // Ni `search` ni `startAfter` : un terme saisi ou une page suivante ne
      // changent pas ce qui doit faire relire la liste.
      searchScope: first.searchScope,
      searchFolding: first.searchFolding,
    );
  }

  /// Aligne l'écoute sur la portée déclarée et, en portée `query`, sur la
  /// requête courante. Sans effet quand rien n'a changé.
  void _syncMutationSubscription() {
    // Un contrôleur libéré n'écoute plus rien : un mutateur appelé après
    // `dispose()` ne doit pas rouvrir un flux que personne n'annulerait.
    if (_disposed) return;
    switch (_mutationScope) {
      case ZListMutationScope.none:
        return;
      case ZListMutationScope.collection:
        // Une écoute pour la vie du contrôleur : la collection ne dépend pas
        // de la requête.
        _subscription ??= _listenToMutations(repository.watchAll());
      case ZListMutationScope.query:
        final request = _signalRequest();
        if (request == _watchedRequest) return;
        final previous = _subscription;
        // Ré-abonnement SANS TROU : le nouveau flux est ouvert AVANT que
        // l'ancien ne soit annulé (et avant la relance, voir `_restart`).
        // Annuler d'abord laisserait un intervalle sans écoute, pendant lequel
        // une mutation serait perdue devant un dépôt qui ne sème pas.
        _subscription = _listenToMutations(repository.watch(request));
        _watchedRequest = request;
        unawaited(previous?.cancel());
    }
  }

  StreamSubscription<List<T>> _listenToMutations(Stream<List<T>> stream) =>
      stream.listen(
        // La charge utile est ignorée : le flux n'est qu'un SIGNAL. C'est ce
        // qui rend sans danger un dépôt dont `watch` ignore la requête (store
        // local, double de test) — il signale plus large, il ne fausse rien.
        (_) => _onMutationSignal(),
        // Une erreur du flux de signal est ABSORBÉE. Sans ce rappel elle
        // deviendrait une erreur asynchrone non interceptée ; et il n'y a rien
        // à en faire ici : la lecture porte la même requête, donc une source
        // en panne rend déjà son échec par `ZListError`. L'état affiché n'est
        // pas touché.
        onError: (Object error, StackTrace stackTrace) {},
        // Une erreur ne clôt pas l'écoute : le signal suivant est attendu.
        cancelOnError: false,
      );

  /// Réception d'un signal de mutation.
  void _onMutationSignal() {
    if (_disposed) return;
    if (_queryInFlight) {
      // Fusion : la requête en vol a peut-être lu AVANT la mutation, il faut
      // donc relire — mais une fois, à son retour (voir `_settle`).
      _mutationPending = true;
      return;
    }
    _resetPagination();
    unawaited(_runQuery());
  }

  ZDataRequest _buildRequest({ZCursor? startAfter}) => ZDataRequest(
        // Socle PERSISTANT en tête, filtres utilisateur ensuite : la
        // relation parent / catégorie d'onglet ne peut JAMAIS être écrasée par un
        // `setFilters` utilisateur. Point d'émission UNIQUE de toutes les requêtes
        // (première page + `loadMore`, chemin backend ET repli in-memory, qui
        // reçoit ce même `request`) ⇒ la composition est honorée partout.
        filters: baseFilters.isEmpty
            ? _filters
            : <ZFilter>[...baseFilters, ..._filters],
        // Les disjonctions déclarées voyagent dans la requête : un dépôt qui
        // sait les traduire y gagne, un dépôt qui les ignore ne perd rien —
        // le moteur du socle les applique de toute façon en mémoire.
        filterGroups: baseFilterGroups,
        sorts: _sorts,
        search: _search,
        limit: pageSize,
        startAfter: startAfter,
        searchScope: searchScope,
        searchFolding: searchFolding,
      );

  Future<void> _runQuery({ZCursor? startAfter, bool append = false}) async {
    // Estampille cette requête : toute réponse en retard sera rejetée si une
    // requête plus récente a été lancée entre-temps (garde anti-réponse-obsolète).
    final gen = ++_generation;
    _isLoading = true;
    _queryInFlight = true;
    if (!append) {
      // Une première page lancée APRÈS un signal le sert déjà : elle lira un
      // état au moins aussi frais que lui. Le signal en attente est donc
      // soldé ici, sans relance de plus. (Une page SUIVANTE ne le solde pas :
      // elle ne relit pas les pages déjà accumulées.)
      _mutationPending = false;
      _emit(const ZListLoading());
    }
    try {
      await _fetch(gen, startAfter: startAfter, append: append);
    } finally {
      _settle(gen);
    }
  }

  /// La réponse de la requête [gen] est-elle à écarter ?
  ///
  /// Trois raisons, une seule conduite (ne rien committer, ne rien émettre) :
  /// le contrôleur est libéré, une requête plus récente a été lancée, ou un
  /// signal de mutation est arrivé pendant le vol — la relance qui suit
  /// ([_settle]) rendra un état plus frais que cette réponse, qu'il serait
  /// vain d'afficher pour la remplacer aussitôt par l'état de chargement.
  bool _isStale(int gen) =>
      _disposed || gen != _generation || _mutationPending;

  /// Solde la requête [gen] à son retour, quelle qu'en soit l'issue.
  void _settle(int gen) {
    // Une requête dépassée ne solde rien : la plus récente, encore en vol,
    // s'en chargera.
    if (gen != _generation) return;
    _queryInFlight = false;
    if (_disposed || !_mutationPending) return;
    // L'UNIQUE relance des signaux reçus pendant le vol.
    _mutationPending = false;
    _resetPagination();
    unawaited(_runQuery());
  }

  /// Lit la source pour la requête [gen] et committe sa page.
  Future<void> _fetch(
    int gen, {
    required ZCursor? startAfter,
    required bool append,
  }) async {
    final request = _buildRequest(startAfter: startAfter);

    // Trois raisons d'aller en mémoire, et une seule mécanique : le mode
    // déclaré, une recherche active que le dépôt ne sait pas servir, ou un
    // périmètre déclaré hors de portée d'une requête (post-filtre,
    // disjonction). Dans le deuxième cas la bascule dure ce que dure la
    // recherche — le terme effacé ramène la voie curseur ; dans le troisième
    // elle dure ce que dure le listing, puisque la déclaration, elle, ne
    // s'efface pas.
    if (mode == ZListPaginationMode.inMemory ||
        _searchNeedsMemory ||
        _postFilterNeedsMemory) {
      await _runInMemory(request, gen, append: append);
      return;
    }

    final result = await repository.getAll(request: request);
    // Réponse obsolète (nouvelle requête lancée pendant l'await), disposé, OU
    // signal de mutation reçu pendant le vol → ne rien committer/émettre
    // (n'écrase pas un état plus récent).
    if (_isStale(gen)) return;
    if (result.isLeft()) {
      final failure =
          result.swap().getOrElse(() => const ZServerFailure('échec inconnu'));
      // Un échec sur une requête PORTANT un curseur est interprété comme un
      // curseur non honoré → repli in-memory (AD-16), pas d'erreur fatale. Un
      // échec sur la première page (sans curseur) est une vraie erreur.
      if (request.startAfter != null) {
        await _runInMemory(request, gen, append: append);
        return;
      }
      _isLoading = false;
      _emit(ZListError(failure));
      return;
    }
    final items = result.getOrElse(() => const <Never>[]);
    final rows = <ZListRow>[for (final item in items) toRow(item)];
    _commitBackendPage(rows, request, append: append);
  }

  /// Repli in-memory (AD-16) : récupère le jeu **non paginé et non trié** puis
  /// ordonne et pagine via [zApplyListRequest]. Sert le mode
  /// [ZListPaginationMode.inMemory] ET le repli sur échec curseur du mode
  /// [ZListPaginationMode.backendCursor].
  ///
  /// **Ce que la lecture ne demande pas** : ni page (`limit`/`startAfter`), ni
  /// **tri**. Le jeu est lu entier avant d'être ordonné — un tri servi par la
  /// source n'apporterait donc aucun ordre au rendu, puisque le moteur du
  /// socle ré-ordonne de toute façon. Il ne resterait de lui que ses effets de
  /// bord : sur un backend documentaire, un ordre serveur **exclut** les
  /// documents dépourvus du champ trié, et un listing trié sur une date
  /// facultative perdait ainsi, en silence, tous ses éléments non datés. La
  /// requête part donc sans tri, et l'ordre demandé est rendu par
  /// [zApplyListRequest], qui **classe** les valeurs absentes au lieu de les
  /// retrancher.
  Future<void> _runInMemory(
    ZDataRequest request,
    int gen, {
    required bool append,
  }) async {
    final unpaged = request.copyWith(
      limit: null,
      startAfter: null,
      sorts: const <ZSort>[],
      // Recherche sur le texte affiché : le terme NE PART PAS à la source. Un
      // dépôt qui sert la recherche l'appliquerait à la valeur brute et
      // retirerait du jeu les lignes que seul le texte affiché retient (une
      // cellule `true` cherchée par « oui »). Le terme reste dans `request`,
      // que le moteur du socle applique ci-dessous.
      search: _searchesDisplayedText ? null : request.search,
    );
    final result = await repository.getAll(request: unpaged);
    // Réponse obsolète, disposé OU dépassée par un signal → aucun
    // commit/émission.
    if (_isStale(gen)) return;
    if (result.isLeft()) {
      final failure =
          result.swap().getOrElse(() => const ZServerFailure('échec inconnu'));
      _isLoading = false;
      _emit(ZListError(failure));
      return;
    }
    final items = result.getOrElse(() => const <Never>[]);
    // Post-filtre AVANT la projection : la règle est écrite sur l'entité, et
    // ce qu'elle écarte ne devient jamais une ligne (donc n'entre ni dans la
    // recherche, ni dans le tri, ni dans le comptage d'une page).
    final filter = itemFilter;
    final kept = filter == null
        ? items
        : <T>[
            for (final item in items)
              if (filter(item)) item,
          ];
    final allRows = <ZListRow>[for (final item in kept) toRow(item)];
    // Le moteur applique filtres/recherche/tri/curseur/limit de façon
    // idempotente (une re-application sur un jeu déjà filtré donne le même
    // résultat) ; startAfter reprend le curseur accumulé sur un loadMore.
    final page = zApplyListRequest(
      allRows,
      request.copyWith(startAfter: append ? _nextCursor : null),
      schema: schema,
      subject: searchSubject,
      displayText: displayText,
    );
    _commitPage(page.rows, page.nextCursor, page.hasMore, append: append);
  }

  /// Commit d'une page **backend** : dérive `nextCursor`/`hasMore` de la page
  /// reçue (heuristique : `rows.length >= pageSize` ⇒ page pleine ⇒ suivante
  /// probable).
  ///
  /// Limite bénigne, documentée : quand la taille totale du jeu est un **multiple
  /// exact** de `pageSize`, la dernière page pleine laisse `hasMore == true`, si
  /// bien qu'un `loadMore` supplémentaire ramène une page **vide** qui remet
  /// `hasMore` à `false` sans doublon ni trou (accumulé inchangé). Ce coût — une
  /// seule requête backend « à blanc » — est **inhérent** à la pagination
  /// curseur sans `count()` : trancher `hasMore` avec certitude exigerait un
  /// surcoût backend (sonde `limit + 1` ou `count()`), laissé à l'adaptateur
  /// backend. Ici : correction gracieuse, jamais de dé-synchronisation.
  void _commitBackendPage(
    List<ZListRow> rows,
    ZDataRequest request, {
    required bool append,
  }) {
    final limit = request.limit;
    final hasMore = limit != null && rows.isNotEmpty && rows.length >= limit;
    final next = hasMore ? zDeriveCursor(rows.last, request.sorts) : null;
    _commitPage(rows, next, hasMore, append: append);
  }

  void _commitPage(
    List<ZListRow> rows,
    ZCursor? nextCursor,
    bool hasMore, {
    required bool append,
  }) {
    if (append) {
      _accumulated.addAll(rows);
    } else {
      _accumulated
        ..clear()
        ..addAll(rows);
    }
    _nextCursor = nextCursor;
    _hasMore = hasMore;
    _isLoading = false;
    _emit(_mapState());
  }

  /// Mappe l'état accumulé → `ZListViewState` : non vide → `ZListReady` ;
  /// vide + requête active → `ZListNoResults` ; vide sans requête → `ZListEmpty`.
  ZListViewState _mapState() {
    if (_accumulated.isNotEmpty) {
      return ZListReady(List<ZListRow>.unmodifiable(_accumulated));
    }
    return _hasActiveQuery ? const ZListNoResults() : const ZListEmpty();
  }

  void _emit(ZListViewState next) {
    if (_disposed) return;
    _state.value = next;
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_subscription?.cancel());
    _subscription = null;
    _state.dispose();
    super.dispose();
  }
}
