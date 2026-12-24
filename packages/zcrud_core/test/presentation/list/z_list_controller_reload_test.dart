// Relecture d'une liste DÉJÀ affichée par `ZListController`.
//
// Ce que ces gardes mesurent :
//   (a) l'état affiché (lignes, vide, aucun résultat) reste en place pendant
//       toute relecture ; `ZListLoading` n'existe qu'au premier chargement et
//       après une erreur ; `refreshing` dit l'activité, relance comprise ;
//   (b) `DynamicList` ne démonte donc plus le renderer entre deux états prêts ;
//   (c) une réponse aux cellules identiques notifie quand même : une tuile
//       typée peint des champs que la ligne ne porte pas ;
//   (d) un tri ordonné en mémoire réordonne le jeu déjà lu, sans `getAll` — et
//       relit dès qu'un doute existe ;
//   (e) un dépôt, un `toRow` ou un `itemFilter` qui LÈVE mène à `ZListError`,
//       sans exception asynchrone non interceptée, et le signal suivant relit ;
//   (f) `await refresh()` attend la relance.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _schema = <ZFieldSpec>[
  ZFieldSpec(name: 'name', type: EditionFieldType.text, searchable: true),
];

class _Item implements ZEntity {
  const _Item(this._id, this.name, {this.note = ''});
  final String _id;
  final String name;

  /// Champ que la ligne NE porte PAS.
  final String note;
  @override
  String? get id => _id;
  @override
  bool get isEphemeral => false;
}

ZListRow _toRow(_Item it) =>
    ZListRow(id: it.id!, cells: <String, Object?>{'name': it.name});

const _asc = ZSort('name');
const _desc = ZSort('name', ZSortDirection.desc);

/// Dépôt conforme au port (sème à l'abonnement), dont chaque lecture peut être
/// retenue ([hold]) ou lever ([onRead]).
class _Repo implements ZRepository<_Item> {
  List<_Item> items = const <_Item>[
    _Item('1', 'Bravo'),
    _Item('2', 'Alpha'),
    _Item('3', 'Charlie'),
  ];
  final StreamController<List<_Item>> _changes =
      StreamController<List<_Item>>.broadcast();
  final List<ZDataRequest> reads = <ZDataRequest>[];
  final List<Completer<void>> _gates = <Completer<void>>[];
  bool hold = false;
  ZResult<List<_Item>> Function()? onRead;

  void mutate() => _changes.add(items);

  /// Laisse aboutir la plus ancienne lecture retenue.
  void releaseOne() => _gates.removeAt(0).complete();

  @override
  Future<ZResult<List<_Item>>> getAll({ZDataRequest? request}) {
    final req = request ?? const ZDataRequest();
    reads.add(req);
    final override = onRead;
    // Hors de tout `async` : une levée est SYNCHRONE, le cas le plus dur.
    if (override != null) return Future.value(override());
    if (!hold) return Future.value(Right(_answer(req)));
    final gate = Completer<void>();
    _gates.add(gate);
    return gate.future.then((_) => Right(_answer(req)));
  }

  List<_Item> _answer(ZDataRequest req) {
    final byId = <String, _Item>{for (final it in items) it.id!: it};
    final page = zApplyListRequest(
      <ZListRow>[for (final it in items) _toRow(it)],
      req,
      schema: _schema,
    );
    return <_Item>[for (final row in page.rows) byId[row.id]!];
  }

  @override
  Stream<List<_Item>> watchAll() => Stream<List<_Item>>.multi((out) {
        out.add(items);
        final sub = _changes.stream.listen(out.add, onError: out.addError);
        out.onCancel = sub.cancel;
      });
  @override
  Stream<List<_Item>> watch(ZDataRequest request) => watchAll();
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
  void dispose() => unawaited(_changes.close());
}

ZListController<_Item> _controller(
  _Repo repo, {
  ZListPaginationMode mode = ZListPaginationMode.backendCursor,
  int? pageSize,
  ZListRow Function(_Item)? toRow,
  bool Function(_Item)? itemFilter,
  ZListMutationScope scope = ZListMutationScope.query,
}) {
  final controller = ZListController<_Item>(
    repository: repo,
    toRow: toRow ?? _toRow,
    schema: _schema,
    mode: mode,
    pageSize: pageSize,
    itemFilter: itemFilter,
    mutationScope: scope,
  );
  addTearDown(controller.dispose);
  addTearDown(repo.dispose);
  return controller;
}

List<String> _names(ZListController<_Item> controller) => <String>[
      for (final row in (controller.state.value as ZListReady).rows)
        '${row.cells['name']}',
    ];

void main() {
  group('(a) l\'état affiché reste en place pendant une relecture', () {
    final gestures = <String, void Function(ZListController<_Item>, _Repo)>{
      'setSort': (c, _) => c.setSort(const <ZSort>[_desc]),
      'setFilters': (c, _) => c.setFilters(
            const <ZFilter>[ZFilter('name', ZFilterOp.neq, 'x')],
          ),
      'setSearch': (c, _) => c.setSearch('a'),
      'refresh': (c, _) => unawaited(c.refresh()),
      'mutation': (_, repo) => repo.mutate(),
    };
    gestures.forEach((label, gesture) {
      test('$label : jamais d\'état de chargement ; refreshing vrai le temps '
          'de la lecture', () async {
        final repo = _Repo();
        final controller = _controller(repo);
        expect(controller.state.value, isA<ZListLoading>());
        expect(controller.refreshing.value, isFalse,
            reason: 'le premier chargement se dit par l\'état');
        await pumpEventQueue();
        final shown = controller.state.value;
        expect(shown, isA<ZListReady>());

        final states = <ZListViewState>[];
        controller.state.addListener(() => states.add(controller.state.value));
        repo.hold = true;
        gesture(controller, repo);
        await pumpEventQueue();

        expect(repo.reads, hasLength(2), reason: 'la relecture est en vol');
        expect(controller.state.value, same(shown));
        expect(controller.refreshing.value, isTrue);

        repo.releaseOne();
        await pumpEventQueue();
        expect(controller.refreshing.value, isFalse);
        expect(states, hasLength(1), reason: 'la réponse, et rien d\'autre');
        expect(states.single, isA<ZListReady>());
      });
    });

    test('« aucun résultat » et « liste vide » restent aussi en place',
        () async {
      final repo = _Repo();
      final controller = _controller(repo);
      await pumpEventQueue();
      controller.setSearch('zzz');
      await pumpEventQueue();
      expect(controller.state.value, isA<ZListNoResults>());

      repo.hold = true;
      controller.setSearch('zz');
      await pumpEventQueue();
      expect(controller.state.value, isA<ZListNoResults>());
      expect(controller.refreshing.value, isTrue);
      repo
        ..releaseOne()
        ..hold = false
        ..items = const <_Item>[];
      controller.setSearch(null);
      await pumpEventQueue();
      expect(controller.state.value, isA<ZListEmpty>());

      repo.hold = true;
      unawaited(controller.refresh());
      await pumpEventQueue();
      expect(controller.state.value, isA<ZListEmpty>());
      repo.releaseOne();
      await pumpEventQueue();
    });

    test('une relecture qui échoue mène à l\'erreur ; relire APRÈS une erreur '
        'repasse par le chargement', () async {
      final repo = _Repo();
      final controller = _controller(repo);
      await pumpEventQueue();
      repo.onRead = () => const Left(ZServerFailure('panne'));
      await controller.refresh();
      expect(controller.state.value, const ZListError(ZServerFailure('panne')));
      expect(controller.refreshing.value, isFalse);

      repo
        ..onRead = null
        ..hold = true;
      unawaited(controller.refresh());
      expect(controller.state.value, isA<ZListLoading>());
      expect(controller.refreshing.value, isFalse);
      repo.releaseOne();
      await pumpEventQueue();
      expect(controller.state.value, isA<ZListReady>());
    });

    test('un signal pendant la relecture : refreshing ne retombe pas entre '
        'la lecture et sa relance', () async {
      final repo = _Repo();
      final controller = _controller(repo);
      await pumpEventQueue();
      final activity = <bool>[];
      controller.refreshing
          .addListener(() => activity.add(controller.refreshing.value));
      repo.hold = true;
      unawaited(controller.refresh());
      repo.mutate();
      await pumpEventQueue();
      repo.releaseOne();
      await pumpEventQueue();
      expect(repo.reads, hasLength(3), reason: 'la relance est en vol');
      repo.releaseOne();
      await pumpEventQueue();
      expect(activity, <bool>[true, false]);
    });

    test('une page suivante n\'est pas une relecture', () async {
      final repo = _Repo();
      final controller = _controller(repo, pageSize: 2);
      await pumpEventQueue();
      final activity = <bool>[];
      controller.refreshing
          .addListener(() => activity.add(controller.refreshing.value));
      await controller.loadMore();
      expect(_names(controller), hasLength(3));
      expect(activity, isEmpty);
    });
  });

  testWidgets(
      '(b) DynamicList garde le MÊME état de renderer d\'un état prêt à '
      'l\'autre', (tester) async {
    final repo = _Repo();
    final controller = _controller(repo);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<ZListViewState>(
            valueListenable: controller.state,
            builder: (context, state, _) => DynamicList(
              fields: _schema,
              state: state,
              renderer: const _StatefulRenderer(),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final before = tester.state<_ProbeState>(find.byType(_Probe));
    expect(find.text('Bravo,Alpha,Charlie'), findsOneWidget);

    repo.hold = true;
    controller.setSort(const <ZSort>[_desc]);
    await tester.pump();
    expect(find.text('Bravo,Alpha,Charlie'), findsOneWidget,
        reason: 'les lignes restent à l\'écran pendant la relecture');
    repo.releaseOne();
    await tester.pumpAndSettle();

    expect(find.text('Charlie,Bravo,Alpha'), findsOneWidget);
    expect(tester.state<_ProbeState>(find.byType(_Probe)), same(before),
        reason: 'le renderer n\'a pas été démonté : défilement et focus vivent');
  });

  test('(c) une réponse aux cellules identiques notifie quand même', () async {
    final repo = _Repo();
    final controller = _controller(repo);
    await pumpEventQueue();
    var notified = 0;
    controller.state.addListener(() => notified++);
    repo.items = const <_Item>[
      _Item('1', 'Bravo', note: 'modifiée'),
      _Item('2', 'Alpha'),
      _Item('3', 'Charlie'),
    ];
    repo.mutate();
    await pumpEventQueue();
    expect(notified, 1,
        reason: 'la note n\'est pas dans la ligne : sans notification, une '
            'tuile typée garderait l\'ancienne entité');
  });

  group('(d) tri rendu sur le jeu déjà lu', () {
    test('voie mémoire : réordonné aussitôt, sans getAll ni relecture',
        () async {
      final repo = _Repo();
      final controller = _controller(
        repo,
        mode: ZListPaginationMode.inMemory,
        pageSize: 2,
      );
      await pumpEventQueue();
      final activity = <bool>[];
      controller.refreshing
          .addListener(() => activity.add(controller.refreshing.value));

      controller.setSort(const <ZSort>[_desc]);
      expect(_names(controller), <String>['Charlie', 'Bravo'],
          reason: 'le tri porte sur le jeu ENTIER, pas sur la page affichée');
      controller.setSort(const <ZSort>[_asc]);
      expect(_names(controller), <String>['Alpha', 'Bravo']);
      controller.setSort(const <ZSort>[]);
      expect(_names(controller), <String>['Bravo', 'Alpha'],
          reason: 'sans tri : l\'ordre de la source');
      await pumpEventQueue();
      expect(repo.reads, hasLength(1));
      expect(activity, isEmpty);

      controller.setSort(const <ZSort>[_asc]);
      await controller.loadMore();
      expect(_names(controller), <String>['Alpha', 'Bravo', 'Charlie'],
          reason: 'la page suivante reprend dans le nouvel ordre');
    });

    test('post-filtre et recherche en cours : le jeu gardé les respecte',
        () async {
      final repo = _Repo();
      final controller =
          _controller(repo, itemFilter: (item) => item.name != 'Alpha');
      await pumpEventQueue();
      controller.setSearch('r');
      await pumpEventQueue();
      final reads = repo.reads.length;
      controller.setSort(const <ZSort>[_desc]);
      expect(_names(controller), <String>['Charlie', 'Bravo']);
      expect(repo.reads, hasLength(reads));
    });

    test('voie curseur : un tri part toujours à la source', () async {
      final repo = _Repo();
      final controller = _controller(repo);
      await pumpEventQueue();
      controller.setSort(const <ZSort>[_desc]);
      await pumpEventQueue();
      expect(repo.reads, hasLength(2));
      expect(repo.reads.last.sorts, const <ZSort>[_desc]);
    });

    test('un tri pendant une page suivante en vol relit : la page de l\'ancien '
        'ordre n\'est jamais ajoutée au nouveau', () async {
      final repo = _Repo();
      final controller = _controller(
        repo,
        mode: ZListPaginationMode.inMemory,
        pageSize: 2,
      );
      await pumpEventQueue();
      repo.hold = true;
      unawaited(controller.loadMore());
      controller.setSort(const <ZSort>[_desc]);
      expect(repo.reads, hasLength(3), reason: 'jeu, page suivante, relecture');
      repo
        ..releaseOne()
        ..releaseOne();
      await pumpEventQueue();
      expect(_names(controller), <String>['Charlie', 'Bravo']);
    });

    test('un doute fait relire : lecture en vol, écoute perdue, échec',
        () async {
      final repo = _Repo();
      final controller =
          _controller(repo, mode: ZListPaginationMode.inMemory);
      await pumpEventQueue();

      // Lecture en vol (elle suit une mutation).
      repo.hold = true;
      repo.mutate();
      await pumpEventQueue();
      expect(repo.reads, hasLength(2));
      controller.setSort(const <ZSort>[_desc]);
      expect(repo.reads, hasLength(3));
      repo
        ..releaseOne()
        ..releaseOne()
        ..hold = false;
      await pumpEventQueue();
      expect(_names(controller), <String>['Charlie', 'Bravo', 'Alpha']);

      // Écoute perdue.
      repo._changes.addError(StateError('flux en panne'));
      await pumpEventQueue();
      controller.setSort(const <ZSort>[_asc]);
      await pumpEventQueue();
      expect(repo.reads, hasLength(4));

      // Dernière lecture en échec.
      repo.onRead = () => const Left(ZServerFailure('panne'));
      await controller.refresh();
      repo.onRead = null;
      controller.setSort(const <ZSort>[_desc]);
      await pumpEventQueue();
      expect(repo.reads, hasLength(6));
      expect(_names(controller), <String>['Charlie', 'Bravo', 'Alpha']);
    });
  });

  group('(e) lecture qui LÈVE', () {
    Future<List<Object>> uncaughtDuring(Future<void> Function() body) async {
      final uncaught = <Object>[];
      await runZonedGuarded(body, (error, _) => uncaught.add(error));
      return uncaught;
    }

    for (final mode in ZListPaginationMode.values) {
      test('getAll (${mode.name}) → ZListError, puis le signal relit',
          () async {
        final repo = _Repo()..onRead = () => throw StateError('hors contrat');
        late ZListController<_Item> controller;
        final uncaught = await uncaughtDuring(() async {
          controller = _controller(repo, mode: mode);
          await pumpEventQueue();
        });
        expect(uncaught, isEmpty);
        final state = controller.state.value;
        expect(state, isA<ZListError>());
        expect((state as ZListError).failure, isA<ZServerFailure>());
        expect(state.failure.message, contains('hors contrat'));

        repo.onRead = null;
        repo.mutate();
        await pumpEventQueue();
        expect(controller.state.value, isA<ZListReady>());
      });
    }

    test('toRow puis itemFilter → ZListError, puis le signal relit', () async {
      for (final viaFilter in <bool>[false, true]) {
        final repo = _Repo();
        var broken = true;
        late ZListController<_Item> controller;
        final uncaught = await uncaughtDuring(() async {
          controller = _controller(
            repo,
            toRow: (item) =>
                broken && !viaFilter ? throw StateError('toRow') : _toRow(item),
            itemFilter: viaFilter
                ? (_) => broken ? throw StateError('itemFilter') : true
                : null,
          );
          await pumpEventQueue();
        });
        expect(uncaught, isEmpty);
        expect(controller.state.value, isA<ZListError>());
        expect((controller.state.value as ZListError).failure,
            isA<ZDomainFailure>(),
            reason: 'la source a répondu : l\'échec est celui de l\'hôte');

        broken = false;
        repo.mutate();
        await pumpEventQueue();
        expect(controller.state.value, isA<ZListReady>());
      }
    });

    test('un dépôt qui lève sur un CURSEUR est replié en mémoire', () async {
      final repo = _Repo();
      final controller = _controller(repo, pageSize: 2);
      await pumpEventQueue();
      var first = true;
      repo.onRead = () {
        if (first) {
          first = false;
          throw UnsupportedError('startAfter');
        }
        return Right(repo.items);
      };
      await controller.loadMore();
      expect(_names(controller), <String>['Bravo', 'Alpha', 'Charlie']);
    });
  });

  group('(f) await refresh()', () {
    test('attend la relance d\'un signal reçu pendant la lecture', () async {
      final repo = _Repo();
      final controller = _controller(repo);
      await pumpEventQueue();
      repo.hold = true;
      var done = false;
      unawaited(controller.refresh().then((_) => done = true));
      repo.items = const <_Item>[_Item('9', 'Zoulou')];
      repo.mutate();
      await pumpEventQueue();
      repo.releaseOne();
      await pumpEventQueue();
      expect(repo.reads, hasLength(3));
      expect(done, isFalse, reason: 'la relance est encore en vol');
      repo.releaseOne();
      await pumpEventQueue();
      expect(done, isTrue);
      expect(_names(controller), <String>['Zoulou']);
    });

    test('attend la requête qui remplace la sienne', () async {
      final repo = _Repo();
      final controller = _controller(repo);
      await pumpEventQueue();
      repo.hold = true;
      var done = false;
      unawaited(controller.refresh().then((_) => done = true));
      controller.setSearch('Alpha');
      repo.releaseOne();
      await pumpEventQueue();
      expect(done, isFalse);
      repo.releaseOne();
      await pumpEventQueue();
      expect(done, isTrue);
      expect(_names(controller), <String>['Alpha']);
    });
  });
}

/// Renderer à ÉTAT : ce qu'une grille porte (défilement, focus) vit dans un
/// `State` que seul un démontage perd.
class _StatefulRenderer implements ZListRenderer {
  const _StatefulRenderer();
  @override
  Widget build(
    BuildContext context,
    ZListRenderRequest request, {
    ZListInteraction? interaction,
  }) =>
      _Probe(request);
}

class _Probe extends StatefulWidget {
  const _Probe(this.request);
  final ZListRenderRequest request;
  @override
  State<_Probe> createState() => _ProbeState();
}

class _ProbeState extends State<_Probe> {
  @override
  Widget build(BuildContext context) => Text(
        <String>[
          for (final row in widget.request.rows) '${row.cells['name']}',
        ].join(','),
      );
}
