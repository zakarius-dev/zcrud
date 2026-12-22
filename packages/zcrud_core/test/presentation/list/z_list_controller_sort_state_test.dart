// État de tri LISIBLE du contrôleur de liste : `sorts` (le tri que porte la
// requête courante) et `ordersInMemory` (qui ordonne le listing : le moteur du
// socle, ou la source).
//
// Ce que ces gardes mesurent :
//
// (a) `sorts` reflète `initialSorts`, puis le tri passé à `setSort` — qui le
//     REMPLACE —, et c'est bien le tri des requêtes réellement émises ;
// (b) `sorts` est une lecture seule : la modifier lève, et la liste passée à
//     `setSort` ne la change pas après coup ;
// (c) `ordersInMemory` suit la voie DÉCLARÉE du listing (mode mémoire,
//     post-filtre, disjonction non inerte) ; un listing servi par la source,
//     un groupe de disjonction vide, ou une recherche que le dépôt délègue au
//     socle le laissent à `false`.
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _schema = <ZFieldSpec>[
  ZFieldSpec(name: 'name', type: EditionFieldType.text, searchable: true),
];

class _Item implements ZEntity {
  const _Item(this._id);
  final String _id;
  @override
  String? get id => _id;
  @override
  bool get isEphemeral => false;
}

ZListRow _toRow(_Item it) =>
    ZListRow(id: it.id!, cells: <String, Object?>{'name': it.id});

/// Dépôt qui sert la recherche (défaut : aucun mixin `ZDelegatesSearch`) et
/// enregistre les requêtes reçues.
class _RecordingRepo implements ZRepository<_Item> {
  final List<ZDataRequest> requests = <ZDataRequest>[];

  @override
  Future<ZResult<List<_Item>>> getAll({ZDataRequest? request}) async {
    requests.add(request ?? const ZDataRequest());
    return const Right(<_Item>[_Item('a'), _Item('b')]);
  }

  @override
  Stream<List<_Item>> watchAll() => const Stream<List<_Item>>.empty();
  @override
  Stream<List<_Item>> watch(ZDataRequest request) =>
      const Stream<List<_Item>>.empty();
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
  Future<ZResult<int>> count({ZDataRequest? request}) async => const Right(2);
  @override
  void dispose() {}
}

/// Le même dépôt, qui DÉCLARE ne pas savoir chercher.
class _BlindSearchRepo extends _RecordingRepo with ZDelegatesSearch<_Item> {}

const _byName = ZSort('name');
const _byNameDesc = ZSort('name', ZSortDirection.desc);

ZListController<_Item> _controller(
  ZRepository<_Item> repo, {
  ZListPaginationMode mode = ZListPaginationMode.backendCursor,
  List<ZSort> initialSorts = const <ZSort>[],
  bool Function(_Item)? itemFilter,
  List<ZFilterGroup> baseFilterGroups = const <ZFilterGroup>[],
}) =>
    ZListController<_Item>(
      repository: repo,
      toRow: _toRow,
      schema: _schema,
      mode: mode,
      initialSorts: initialSorts,
      itemFilter: itemFilter,
      baseFilterGroups: baseFilterGroups,
    );

void main() {
  group('(a)(b) sorts', () {
    test('sans déclaration : aucun tri', () async {
      final ctrl = _controller(_RecordingRepo());
      addTearDown(ctrl.dispose);
      expect(ctrl.sorts, isEmpty);
    });

    test('reflète initialSorts, puis le tri de setSort, qui le REMPLACE',
        () async {
      final repo = _RecordingRepo();
      final ctrl = _controller(repo, initialSorts: const <ZSort>[_byName]);
      addTearDown(ctrl.dispose);
      await pumpEventQueue();

      expect(ctrl.sorts, const <ZSort>[_byName]);
      expect(repo.requests.last.sorts, ctrl.sorts,
          reason: 'c\'est le tri que la requête émise porte');

      ctrl.setSort(const <ZSort>[_byNameDesc]);
      await pumpEventQueue();
      expect(ctrl.sorts, const <ZSort>[_byNameDesc]);
      expect(repo.requests.last.sorts, ctrl.sorts);

      ctrl.setSort(const <ZSort>[]);
      await pumpEventQueue();
      expect(ctrl.sorts, isEmpty,
          reason: 'setSort remplace : une liste vide ne garde pas le tri initial');
    });

    test('lecture seule : la modifier lève, la liste de l\'appelant ne la '
        'change pas après coup', () async {
      final ctrl = _controller(_RecordingRepo());
      addTearDown(ctrl.dispose);
      final demande = <ZSort>[_byName];
      ctrl.setSort(demande);
      await pumpEventQueue();

      expect(() => ctrl.sorts.add(_byNameDesc), throwsUnsupportedError);
      demande.add(_byNameDesc);
      expect(ctrl.sorts, const <ZSort>[_byName],
          reason: 'l\'état lu est une copie, pas la liste de l\'appelant');
    });
  });

  group('(c) ordersInMemory', () {
    test('listing servi par la source : false', () async {
      final ctrl = _controller(_RecordingRepo());
      addTearDown(ctrl.dispose);
      expect(ctrl.ordersInMemory, isFalse);
    });

    test('mode mémoire déclaré : true', () async {
      final ctrl =
          _controller(_RecordingRepo(), mode: ZListPaginationMode.inMemory);
      addTearDown(ctrl.dispose);
      expect(ctrl.ordersInMemory, isTrue);
    });

    test('post-filtre déclaré : true', () async {
      final ctrl = _controller(_RecordingRepo(), itemFilter: (item) => true);
      addTearDown(ctrl.dispose);
      expect(ctrl.ordersInMemory, isTrue);
    });

    test('disjonction non inerte : true ; groupe vide : false', () async {
      final avec = _controller(
        _RecordingRepo(),
        baseFilterGroups: const <ZFilterGroup>[
          ZFilterGroup.any(<ZFilter>[
            ZFilter('name', ZFilterOp.eq, 'a'),
            ZFilter('name', ZFilterOp.isNull),
          ]),
        ],
      );
      addTearDown(avec.dispose);
      expect(avec.ordersInMemory, isTrue);

      final vide = _controller(
        _RecordingRepo(),
        baseFilterGroups: const <ZFilterGroup>[ZFilterGroup.any(<ZFilter>[])],
      );
      addTearDown(vide.dispose);
      expect(vide.ordersInMemory, isFalse);
    });

    test('une recherche déléguée au socle ne change pas la voie déclarée',
        () async {
      final repo = _BlindSearchRepo();
      final ctrl = _controller(repo, initialSorts: const <ZSort>[_byName]);
      addTearDown(ctrl.dispose);
      await pumpEventQueue();
      // Témoin de voie source : le tri part à la source.
      expect(repo.requests.last.sorts, const <ZSort>[_byName]);
      expect(ctrl.ordersInMemory, isFalse);

      ctrl.setSearch('a');
      await pumpEventQueue();
      // Témoin : le temps de la recherche, la lecture passe en mémoire (la
      // source reçoit la requête sans tri)…
      expect(repo.requests.last.sorts, isEmpty);
      // …mais la voie du listing, elle, reste celle de la source.
      expect(ctrl.ordersInMemory, isFalse);
      expect(ctrl.sorts, const <ZSort>[_byName],
          reason: 'le tri demandé ne dépend pas de la voie de lecture');
    });
  });
}
