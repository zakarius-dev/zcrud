// Gardes du SIGNAL DE MUTATION de `ZListController` (`ZListMutationScope`).
//
// Le contrôleur écoute un flux du dépôt pour savoir qu'il doit se relire. Ces
// gardes tiennent ce qu'il écoute, et à quel prix :
//   * portée `query` : `watch(requête de première lecture)`, JAMAIS `watchAll`
//     — la requête porte le socle de filtres, ni curseur ni terme de recherche,
//     tri et limite en voie curseur, ni l'un ni l'autre en voie mémoire ;
//   * portées `collection` et `none`, et `watchMutations: true` seul = `query` ;
//   * ré-abonnement SANS TROU au changement de filtres (le nouveau flux est
//     écouté avant que l'ancien ne soit annulé), jamais sur une recherche ;
//   * fusion SANS minuterie : cinq signaux reçus pendant une lecture en vol ne
//     produisent qu'UNE relecture, au retour de celle-ci ;
//   * une erreur du flux est absorbée, l'état affiché conservé ;
//   * `dispose()` annule l'écoute en cours.
//
// Angle mort des doubles ordinaires : ils rendent le même flux pour `watch` et
// `watchAll` et ignorent la requête — une suite entièrement verte n'y voit pas
// le bornage. Le dépôt ESPION ci-dessous compte les souscriptions, mémorise
// chaque requête et rend un flux distinct par appel.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _schema = <ZFieldSpec>[
  ZFieldSpec(name: 'name', type: EditionFieldType.text, searchable: true),
  ZFieldSpec(name: 'cat', type: EditionFieldType.text),
];

class _Item implements ZEntity {
  const _Item(this._id, this.name, this.cat);
  final String _id;
  final String name;
  final String cat;
  @override
  String? get id => _id;
  @override
  bool get isEphemeral => false;
}

ZListRow _toRow(_Item it) => ZListRow(
      id: it.id!,
      cells: <String, Object?>{'name': it.name, 'cat': it.cat},
    );

const _seed = <_Item>[
  _Item('a1', 'Alpha', 'A'),
  _Item('a2', 'Alfred', 'A'),
  _Item('a3', 'Amédée', 'A'),
  _Item('b1', 'Beta', 'B'),
];

const _catA = ZFilter('cat', ZFilterOp.eq, 'A');
const _byName = ZSort('name');

/// Dépôt ESPION : compte les souscriptions, mémorise les requêtes reçues par
/// `watch` et `getAll`, rend un flux DISTINCT par appel (comme un adaptateur
/// réel) et journalise l'ordre des ouvertures et annulations d'écoute.
///
/// [hold] retient chaque `getAll` jusqu'à [release] : c'est ce qui rend une
/// lecture « en vol » observable.
class _SpyRepo implements ZRepository<_Item> {
  _SpyRepo({this.hold = false});

  final bool hold;
  final List<_Item> items = List<_Item>.of(_seed);

  int watchAllCalls = 0;
  final List<ZDataRequest> watchRequests = <ZDataRequest>[];
  final List<ZDataRequest> getAllRequests = <ZDataRequest>[];

  /// Journal ordonné : `watch#i:listen`, `watch#i:cancel`, `watchAll#i:…`.
  final List<String> log = <String>[];

  final List<StreamController<List<_Item>>> _watch =
      <StreamController<List<_Item>>>[];
  final List<StreamController<List<_Item>>> _watchAll =
      <StreamController<List<_Item>>>[];
  final Map<int, Completer<ZResult<List<_Item>>>> _held =
      <int, Completer<ZResult<List<_Item>>>>{};

  StreamController<List<_Item>> _journaled(String name) =>
      StreamController<List<_Item>>(
        onListen: () => log.add('$name:listen'),
        onCancel: () => log.add('$name:cancel'),
      );

  @override
  Stream<List<_Item>> watch(ZDataRequest request) {
    final controller = _journaled('watch#${watchRequests.length}');
    watchRequests.add(request);
    _watch.add(controller);
    return controller.stream;
  }

  @override
  Stream<List<_Item>> watchAll() {
    final controller = _journaled('watchAll#$watchAllCalls');
    watchAllCalls++;
    _watchAll.add(controller);
    return controller.stream;
  }

  /// Pousse un signal dans le flux rendu par le i-ᵉ `watch`.
  void signal(int i) => _watch[i].add(const <_Item>[]);

  /// Pousse un signal dans le flux rendu par le i-ᵉ `watchAll`.
  void signalAll(int i) => _watchAll[i].add(const <_Item>[]);

  /// Pousse une ERREUR dans le flux rendu par le i-ᵉ `watch`.
  void fail(int i) => _watch[i].addError(StateError('flux en panne'));

  List<_Item> _answer(ZDataRequest request) {
    final rows = <ZListRow>[for (final it in items) _toRow(it)];
    final page = zApplyListRequest(rows, request, schema: _schema);
    final byId = <String, _Item>{for (final it in items) it.id!: it};
    return <_Item>[for (final r in page.rows) byId[r.id]!];
  }

  /// Libère la i-ᵉ lecture retenue.
  void release(int i) =>
      _held.remove(i)!.complete(Right(_answer(getAllRequests[i])));

  @override
  Future<ZResult<List<_Item>>> getAll({ZDataRequest? request}) {
    final req = request ?? const ZDataRequest();
    final index = getAllRequests.length;
    getAllRequests.add(req);
    if (!hold) return Future.value(Right(_answer(req)));
    final completer = Completer<ZResult<List<_Item>>>();
    _held[index] = completer;
    return completer.future;
  }

  @override
  Future<ZResult<_Item>> getById(String id) async =>
      Left(ZNotFoundFailure('n/a', id: id));
  @override
  Future<ZResult<_Item>> save(_Item item, {String? collectionId}) async =>
      Right(item);
  @override
  Future<ZResult<Unit>> softDelete(String id) async => const Right(unit);
  @override
  Future<ZResult<Unit>> restore(String id) async => const Right(unit);
  @override
  Future<ZResult<int>> count({ZDataRequest? request}) async =>
      Right(items.length);
  @override
  void dispose() {}
}

/// Le même espion, déclarant DÉLÉGUER la recherche au socle (le cas d'une
/// source documentaire) : une recherche y fait passer la LECTURE en mémoire.
class _DelegatingSpyRepo extends _SpyRepo with ZDelegatesSearch<_Item> {}

ZListController<_Item> _controller(
  _SpyRepo repo, {
  int? pageSize,
  ZListPaginationMode mode = ZListPaginationMode.backendCursor,
  List<ZFilter> baseFilters = const <ZFilter>[_catA],
  List<ZSort> initialSorts = const <ZSort>[],
  bool watchMutations = false,
  ZListMutationScope? mutationScope = ZListMutationScope.query,
}) {
  final controller = ZListController<_Item>(
    repository: repo,
    toRow: _toRow,
    schema: _schema,
    pageSize: pageSize,
    mode: mode,
    baseFilters: baseFilters,
    initialSorts: initialSorts,
    watchMutations: watchMutations,
    mutationScope: mutationScope,
  );
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  group('portée query — ce que le listing écoute', () {
    test('watch reçoit le socle de filtres ; watchAll n\'est jamais appelé',
        () async {
      final repo = _SpyRepo();
      final controller = _controller(repo);
      await pumpEventQueue();

      expect(repo.watchAllCalls, 0,
          reason: 'la portée bornée ne doit JAMAIS écouter la collection');
      expect(repo.watchRequests, hasLength(1));
      expect(repo.watchRequests.single.filters, <ZFilter>[_catA],
          reason: 'le signal doit porter le socle de filtres de la liste');
      expect(repo.watchRequests.single.deletedScope, ZDeletedScope.aliveOnly);
      expect(repo.log, <String>['watch#0:listen']);
      expect(controller.state.value, isA<ZListReady>());

      // Un filtre demandé s'ajoute au socle, dans le même ordre que la lecture.
      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();
      expect(repo.watchAllCalls, 0);
      expect(repo.watchRequests.last.filters, <ZFilter>[
        _catA,
        const ZFilter('name', ZFilterOp.eq, 'x'),
      ]);
    });

    test('voie curseur : la requête du signal EST celle de la première '
        'lecture — tri et limite compris, sans curseur ni recherche', () async {
      final repo = _SpyRepo();
      final controller = _controller(
        repo,
        pageSize: 2,
        initialSorts: const <ZSort>[_byName],
      );
      await pumpEventQueue();

      final first = repo.getAllRequests.first;
      expect(first.limit, 2);
      expect(repo.watchRequests.single, first,
          reason: 'même filtres, même tri, même limite que la première page');

      // Une page suivante et une recherche ne déplacent pas l'écoute.
      await controller.loadMore();
      await pumpEventQueue();
      controller.setSearch('Al');
      await pumpEventQueue();

      expect(repo.getAllRequests.any((r) => r.startAfter != null), isTrue,
          reason: 'la page suivante a bien été lue');
      expect(repo.getAllRequests.last.search, 'Al',
          reason: 'la recherche a bien été lue');
      expect(repo.watchRequests, hasLength(1),
          reason: 'ni le curseur ni le terme ne rouvrent une écoute');
      expect(repo.watchRequests.single.startAfter, isNull);
      expect(repo.watchRequests.single.search, isNull);
    });

    test('voie mémoire : le signal écoute les filtres, sans tri ni limite ; '
        'un tri ne déplace pas l\'écoute', () async {
      final repo = _SpyRepo();
      final controller = _controller(
        repo,
        pageSize: 2,
        mode: ZListPaginationMode.inMemory,
        initialSorts: const <ZSort>[_byName],
      );
      await pumpEventQueue();

      final watched = repo.watchRequests.single;
      expect(watched.filters, <ZFilter>[_catA]);
      expect(watched.sorts, isEmpty,
          reason: 'la voie mémoire lit le jeu sans tri : elle écoute de même');
      expect(watched.limit, isNull,
          reason: 'la voie mémoire lit le jeu entier : elle écoute de même');
      expect(watched, repo.getAllRequests.first,
          reason: 'c\'est la requête que la voie mémoire envoie à la source');

      controller.setSort(const <ZSort>[ZSort('name', ZSortDirection.desc)]);
      await pumpEventQueue();
      expect(repo.watchRequests, hasLength(1),
          reason: 'un tri ordonné en mémoire ne change rien à la source');
    });
  });

  group('résolution de la portée', () {
    test('collection écoute watchAll, une fois, et jamais watch', () async {
      final repo = _SpyRepo();
      final controller =
          _controller(repo, mutationScope: ZListMutationScope.collection);
      await pumpEventQueue();
      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();

      expect(repo.watchAllCalls, 1);
      expect(repo.watchRequests, isEmpty);

      final reads = repo.getAllRequests.length;
      repo.signalAll(0);
      await pumpEventQueue();
      expect(repo.getAllRequests.length, reads + 1,
          reason: 'un signal de la collection relance la liste');
    });

    test('none n\'écoute rien, même avec watchMutations: true', () async {
      final repo = _SpyRepo();
      _controller(
        repo,
        watchMutations: true,
        mutationScope: ZListMutationScope.none,
      );
      await pumpEventQueue();

      expect(repo.watchAllCalls, 0);
      expect(repo.watchRequests, isEmpty,
          reason: 'la portée déclarée l\'emporte sur watchMutations');
    });

    test('watchMutations: true sans portée vaut query ; rien de déclaré vaut '
        'none', () async {
      final legacy = _SpyRepo();
      _controller(legacy, watchMutations: true, mutationScope: null);
      final silent = _SpyRepo();
      _controller(silent, mutationScope: null);
      await pumpEventQueue();

      expect(legacy.watchAllCalls, 0);
      expect(legacy.watchRequests, hasLength(1));
      expect(legacy.watchRequests.single.filters, <ZFilter>[_catA]);

      expect(silent.watchAllCalls, 0);
      expect(silent.watchRequests, isEmpty);
    });
  });

  group('ré-abonnement', () {
    test('setFilters ouvre la nouvelle écoute AVANT d\'annuler l\'ancienne ; '
        'seule la nouvelle signale', () async {
      final repo = _SpyRepo();
      final controller = _controller(repo);
      await pumpEventQueue();

      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();

      expect(repo.watchRequests, hasLength(2));
      expect(repo.log, <String>[
        'watch#0:listen',
        'watch#1:listen',
        'watch#0:cancel',
      ], reason: 'aucun intervalle sans écoute pendant le ré-abonnement');

      final reads = repo.getAllRequests.length;
      repo.signal(1);
      await pumpEventQueue();
      expect(repo.getAllRequests.length, reads + 1);
      expect(repo.getAllRequests.last.filters, repo.watchRequests[1].filters,
          reason: 'la relance lit ce que la nouvelle écoute surveille');
    });

    test('les mêmes filtres redemandés ne rouvrent pas d\'écoute', () async {
      final repo = _SpyRepo();
      final controller = _controller(repo);
      await pumpEventQueue();

      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();
      // Liste NEUVE, contenu identique : l'égalité est de valeur.
      controller.setFilters(<ZFilter>[const ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();

      expect(repo.watchRequests, hasLength(2));
    });

    test('une recherche ne déplace pas l\'écoute, même quand le dépôt délègue '
        'la recherche et que la lecture passe en mémoire', () async {
      final repo = _DelegatingSpyRepo();
      final controller = _controller(
        repo,
        pageSize: 2,
        initialSorts: const <ZSort>[_byName],
      );
      await pumpEventQueue();

      controller.setSearch('Al');
      await pumpEventQueue();

      expect(repo.getAllRequests.last.limit, isNull,
          reason: 'la recherche déléguée a bien fait lire le jeu en mémoire');
      expect(repo.watchRequests, hasLength(1),
          reason: 'l\'écoute reste sur la voie déclarée du listing');
      expect(repo.watchRequests.single.limit, 2);
    });

    test('dispose annule l\'écoute en cours, y compris après un '
        'ré-abonnement', () async {
      final repo = _SpyRepo();
      final controller = ZListController<_Item>(
        repository: repo,
        toRow: _toRow,
        schema: _schema,
        baseFilters: const <ZFilter>[_catA],
        mutationScope: ZListMutationScope.query,
      );
      await pumpEventQueue();
      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();

      controller.dispose();
      await pumpEventQueue();

      expect(repo.log, contains('watch#1:cancel'),
          reason: 'un contrôleur libéré ne doit plus rien écouter');
    });
  });

  group('fusion des signaux, sans minuterie', () {
    test('cinq signaux pendant une lecture en vol : UNE seule relecture, à son '
        'retour', () async {
      final repo = _SpyRepo(hold: true);
      final controller = _controller(repo);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(1), reason: 'première lecture');

      for (var i = 0; i < 5; i++) {
        repo.signal(0);
      }
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(1),
          reason: 'aucune lecture de plus tant que la première est en vol');

      repo.release(0);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(2),
          reason: 'les cinq signaux ne valent qu\'UNE relecture');

      repo.release(1);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(2));
      expect(controller.state.value, isA<ZListReady>());
      expect((controller.state.value as ZListReady).rows, hasLength(3));

      // Au repos, un signal relance AUSSITÔT : aucune temporisation.
      repo.signal(0);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(3),
          reason: 'un signal au repos relit sans attendre une minuterie');
      repo.release(2);
      await pumpEventQueue();
      expect(controller.state.value, isA<ZListReady>());
    });
  });

  group('erreur du flux', () {
    test('absorbée : ni erreur non interceptée, ni état détruit ; l\'écoute '
        'continue', () async {
      final repo = _SpyRepo();
      final uncaught = <Object>[];
      late ZListController<_Item> controller;
      // L'abonnement est pris dans CETTE zone : une erreur que le contrôleur
      // n'intercepterait pas y serait remise, au lieu de faire échouer le test
      // hors de toute assertion.
      runZonedGuarded(() {
        controller = _controller(repo);
      }, (error, _) => uncaught.add(error));
      await pumpEventQueue();
      final shown = controller.state.value;
      expect(shown, isA<ZListReady>());
      final reads = repo.getAllRequests.length;

      repo.fail(0);
      await pumpEventQueue();

      expect(uncaught, isEmpty,
          reason: 'une erreur du flux de signal ne doit pas remonter');
      expect(controller.state.value, same(shown),
          reason: 'l\'état affiché est conservé');
      expect(repo.getAllRequests.length, reads,
          reason: 'une erreur n\'est pas un signal');

      repo.signal(0);
      await pumpEventQueue();
      expect(repo.getAllRequests.length, reads + 1,
          reason: 'le signal qui suit l\'erreur relance la liste');
    });
  });

  group('ZSubListScreen', () {
    Widget host(_SpyRepo repo, {bool watchMutations = false}) => MaterialApp(
          home: Scaffold(
            body: ZcrudScope(
              acl: const ZAllowAllAcl(),
              child: ZSubListScreen<_Item>(
                repository: repo,
                parentField: 'cat',
                parentId: 'A',
                toRow: _toRow,
                schema: _schema,
                layout: ZListBuilderLayout(
                  itemBuilder: (context, row, columns) =>
                      Text('${row.cells['name']}'),
                ),
                showSearch: false,
                watchMutations: watchMutations,
              ),
            ),
          ),
        );

    testWidgets('par défaut, la sous-liste n\'écoute rien', (tester) async {
      final repo = _SpyRepo();
      await tester.pumpWidget(host(repo));
      await tester.pumpAndSettle();

      expect(find.text('Alpha'), findsOneWidget);
      expect(repo.watchAllCalls, 0);
      expect(repo.watchRequests, isEmpty);
    });

    testWidgets('watchMutations: true écoute la seule relation', (tester) async {
      final repo = _SpyRepo();
      await tester.pumpWidget(host(repo, watchMutations: true));
      await tester.pumpAndSettle();

      expect(repo.watchAllCalls, 0);
      expect(repo.watchRequests, hasLength(1));
      expect(repo.watchRequests.single.filters, <ZFilter>[_catA]);
    });
  });
}
