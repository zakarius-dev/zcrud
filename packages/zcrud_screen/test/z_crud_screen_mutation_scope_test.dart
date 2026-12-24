// Gardes du SIGNAL DE MUTATION de `ZCrudScreen` (`ZListQueryPolicy.mutationScope`).
//
// L'écran crée un contrôleur par vue (vivants, corbeille, onglet assemblé) et
// chacun écoute un flux du dépôt pour se relire. Ces gardes tiennent :
//   * sans rien déclarer, chaque contrôleur écoute SA requête (`watch`), jamais
//     la collection (`watchAll`) ;
//   * onglets assemblés : chacun écoute sa catégorie, et une écriture dans la
//     catégorie Un ne fait relire que Un ;
//   * corbeille : son écoute porte `deletedOnly` — elle écoute les supprimés,
//     pas les vivants ;
//   * `collection` rétablit l'écoute de la collection ; `none` ne souscrit rien,
//     et une écriture faite par l'écran relit toujours la liste.
//
// Instrument : un dépôt ESPION propre à ce fichier (les doubles partagés de
// `support/fixtures.dart` rendent le même flux pour `watch` et `watchAll` et
// ignorent la requête — ils ne voient pas le bornage). Il rend un flux par
// appel, y SÈME l'état courant à l'abonnement (contrat du port : l'écran ne le
// prend pas pour une mutation) et y pousse un signal seulement quand l'écriture
// entre dans la requête écoutée : c'est le comportement d'un flux filtré par la
// source.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

import 'support/fixtures.dart';

const _un = ZFilter('qty', ZFilterOp.eq, 1);
const _deux = ZFilter('qty', ZFilterOp.eq, 2);

const _seed = <Item>[
  Item(id: 'a1', name: 'Alpha', qty: 1),
  Item(id: 'a2', name: 'Alfred', qty: 1),
  Item(id: 'b1', name: 'Beta', qty: 2),
  Item(id: 'd1', name: 'Delta', qty: 1),
];

class _SpyItemRepo implements ZRepository<Item> {
  _SpyItemRepo({Set<String> deleted = const <String>{}})
      : _deleted = Set<String>.of(deleted);

  final List<Item> _store = List<Item>.of(_seed);
  final Set<String> _deleted;

  int watchAllCalls = 0;
  final List<ZDataRequest> watchRequests = <ZDataRequest>[];
  final List<ZDataRequest> getAllRequests = <ZDataRequest>[];

  final List<StreamController<List<Item>>> _watch =
      <StreamController<List<Item>>>[];
  final List<StreamController<List<Item>>> _watchAll =
      <StreamController<List<Item>>>[];

  bool _inScope(Item item, ZDeletedScope scope) => switch (scope) {
        ZDeletedScope.aliveOnly => !_deleted.contains(item.id),
        ZDeletedScope.deletedOnly => _deleted.contains(item.id),
        ZDeletedScope.includeDeleted => true,
      };

  ZListRow _row(Item item) => ZListRow(
        id: item.id!,
        cells: <String, Object?>{
          'id': item.id,
          'name': item.name,
          'qty': item.qty,
        },
      );

  List<Item> _select(ZDataRequest request) {
    final selected = <Item>[
      for (final item in _store)
        if (_inScope(item, request.deletedScope)) item,
    ];
    final page = zApplyListRequest(
      <ZListRow>[for (final item in selected) _row(item)],
      request,
      schema: itemSpecs,
    );
    final byId = <String, Item>{for (final item in selected) item.id!: item};
    return <Item>[for (final row in page.rows) byId[row.id]!];
  }

  /// [item] entre-t-il dans le périmètre de [request] (filtres et portée) ?
  bool _retains(ZDataRequest request, Item item) => _select(
        request.copyWith(limit: null, startAfter: null, search: null),
      ).any((kept) => kept.id == item.id);

  /// Écriture faite AILLEURS (un autre poste) : l'écoute de la collection
  /// signale toujours ; une écoute filtrée seulement si l'élément est dans
  /// son périmètre.
  void remoteWrite(Item item) {
    final index = _store.indexWhere((e) => e.id == item.id);
    if (index >= 0) {
      _store[index] = item;
    } else {
      _store.add(item);
    }
    for (final controller in _watchAll) {
      controller.add(const <Item>[]);
    }
    for (var i = 0; i < watchRequests.length; i++) {
      if (_retains(watchRequests[i], item)) _watch[i].add(const <Item>[]);
    }
  }

  /// Lectures dont les filtres contiennent [filter], dans la portée [scope].
  int readsWith(ZFilter filter, {ZDeletedScope? scope}) => getAllRequests
      .where((r) => r.filters.contains(filter))
      .where((r) => scope == null || r.deletedScope == scope)
      .length;

  /// Lectures dans la portée [scope].
  int readsIn(ZDeletedScope scope) =>
      getAllRequests.where((r) => r.deletedScope == scope).length;

  @override
  Future<ZResult<List<Item>>> getAll({ZDataRequest? request}) async {
    final req = request ?? const ZDataRequest();
    getAllRequests.add(req);
    return Right(_select(req));
  }

  StreamController<List<Item>> _seeded(List<Item> Function() current) {
    late final StreamController<List<Item>> controller;
    return controller = StreamController<List<Item>>(
      onListen: () => controller.add(current()),
    );
  }

  @override
  Stream<List<Item>> watch(ZDataRequest request) {
    watchRequests.add(request);
    final controller = _seeded(() => _select(request));
    _watch.add(controller);
    return controller.stream;
  }

  @override
  Stream<List<Item>> watchAll() {
    watchAllCalls++;
    final controller = _seeded(() => _select(const ZDataRequest()));
    _watchAll.add(controller);
    return controller.stream;
  }

  @override
  Future<ZResult<int>> count({ZDataRequest? request}) async =>
      Right(_select(request ?? const ZDataRequest()).length);

  @override
  Future<ZResult<Item>> getById(String id) async {
    for (final item in _store) {
      if (item.id == id && !_deleted.contains(id)) return Right(item);
    }
    return Left(ZNotFoundFailure('absent', id: id));
  }

  @override
  Future<ZResult<Item>> save(Item item, {String? collectionId}) async =>
      Right(item);

  @override
  Future<ZResult<Unit>> softDelete(String id) async {
    _deleted.add(id);
    return const Right(unit);
  }

  @override
  Future<ZResult<Unit>> restore(String id) async {
    _deleted.remove(id);
    return const Right(unit);
  }

  @override
  void dispose() {}
}

Widget _screen(
  _SpyItemRepo repo, {
  List<ZListTab>? tabs,
  ZListQueryPolicy query = const ZListQueryPolicy(),
}) =>
    ZCrudScreen<Item>(
      title: 'Items',
      source: ZCrudSource<Item>.repository(repo),
      registry: buildItemRegistry(),
      canDuplicate: false,
      tabs: tabs,
      query: query,
    );

void main() {
  testWidgets(
      'onglets assemblés : chacun écoute SA catégorie ; une écriture dans la '
      'catégorie Un ne fait relire que Un', (tester) async {
    final repo = _SpyItemRepo();
    await pumpScreen(
      tester,
      _screen(
        repo,
        tabs: const <ZListTab>[
          ZListTab(labelKey: 'Un', baseFilters: <ZFilter>[_un]),
          ZListTab(labelKey: 'Deux', baseFilters: <ZFilter>[_deux]),
        ],
      ),
    );
    // Visiter l'onglet Deux fait naître son contrôleur ; revenir sur Un.
    await tester.tap(find.widgetWithText(Tab, 'Deux'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(Tab, 'Un'));
    await tester.pumpAndSettle();

    expect(repo.watchAllCalls, 0,
        reason: 'aucun onglet ne doit écouter la collection entière');
    expect(
      repo.watchRequests.map((r) => r.filters),
      unorderedEquals(<List<ZFilter>>[
        <ZFilter>[_un],
        <ZFilter>[_deux],
      ]),
      reason: 'chaque onglet écoute sa propre catégorie',
    );

    final readsUn = repo.readsWith(_un);
    final readsDeux = repo.readsWith(_deux);
    repo.remoteWrite(const Item(id: 'a1', name: 'Alpha modifiée', qty: 1));
    await tester.pumpAndSettle();

    expect(repo.readsWith(_un), readsUn + 1,
        reason: 'l\'onglet de la catégorie écrite se relit');
    expect(repo.readsWith(_deux), readsDeux,
        reason: 'l\'autre onglet ne doit rien relire');
    expect(find.text('Alpha modifiée'), findsOneWidget);
  });

  testWidgets(
      'corbeille : son écoute porte deletedOnly — une écriture sur un vivant '
      'ne la relit pas, une écriture sur un supprimé la relit', (tester) async {
    final repo = _SpyItemRepo(deleted: const <String>{'d1'});
    await pumpScreen(tester, _screen(repo));
    await openTrashView(tester);

    expect(repo.watchAllCalls, 0);
    expect(
      repo.watchRequests.map((r) => r.deletedScope),
      <ZDeletedScope>[ZDeletedScope.aliveOnly, ZDeletedScope.deletedOnly],
      reason: 'la corbeille écoute les supprimés, pas les vivants',
    );

    final trashReads = repo.readsIn(ZDeletedScope.deletedOnly);
    repo.remoteWrite(const Item(id: 'b1', name: 'Beta modifiée', qty: 2));
    await tester.pumpAndSettle();
    expect(repo.readsIn(ZDeletedScope.deletedOnly), trashReads,
        reason: 'un vivant modifié ailleurs ne concerne pas la corbeille');

    repo.remoteWrite(const Item(id: 'd1', name: 'Delta modifiée', qty: 1));
    await tester.pumpAndSettle();
    expect(repo.readsIn(ZDeletedScope.deletedOnly), trashReads + 1,
        reason: 'un supprimé modifié ailleurs relit la corbeille');
    expect(find.text('Delta modifiée'), findsOneWidget);
  });

  testWidgets('sans rien déclarer, l\'écran écoute sa requête et jamais la '
      'collection', (tester) async {
    expect(const ZListQueryPolicy().mutationScope, ZListMutationScope.query);
    expect(const ZListQueryPolicy().declaresNothing, isTrue);

    final repo = _SpyItemRepo();
    await pumpScreen(tester, _screen(repo));

    expect(repo.watchAllCalls, 0);
    expect(repo.watchRequests, hasLength(1));
    expect(repo.watchRequests.single, repo.getAllRequests.first,
        reason: 'le listing écoute exactement la requête qu\'il lit');
    expect(repo.getAllRequests, hasLength(1),
        reason: 'l\'état courant remis à l\'abonnement ne fait rien relire');
  });

  testWidgets('mutationScope: collection rétablit l\'écoute de la collection',
      (tester) async {
    final repo = _SpyItemRepo();
    await pumpScreen(
      tester,
      _screen(
        repo,
        query: const ZListQueryPolicy(
          mutationScope: ZListMutationScope.collection,
        ),
      ),
    );

    expect(repo.watchAllCalls, 1);
    expect(repo.watchRequests, isEmpty);
  });

  test('mutationScope entre dans ==, hashCode, declaresNothing et copyWith', () {
    const defaut = ZListQueryPolicy();
    for (final scope in <ZListMutationScope>[
      ZListMutationScope.collection,
      ZListMutationScope.none,
    ]) {
      final policy = ZListQueryPolicy(mutationScope: scope);
      expect(policy, isNot(equals(defaut)), reason: '$scope');
      expect(policy.hashCode, isNot(defaut.hashCode), reason: '$scope');
      expect(policy.declaresNothing, isFalse, reason: '$scope');
      expect(defaut.copyWith(mutationScope: scope), policy);
      expect(
        policy.copyWith(pageSize: 20).mutationScope,
        scope,
        reason: 'copyWith garde la portée qu\'on ne touche pas',
      );
    }
  });

  testWidgets('onglets et corbeille : la portée déclarée vaut pour CHAQUE '
      'listing — collection partout, ou rien nulle part', (tester) async {
    for (final (scope, listenings) in <(ZListMutationScope, List<int>)>[
      // Écoutes de la collection après : Un, Deux, puis la corbeille des deux
      // pages déjà montées.
      (ZListMutationScope.collection, <int>[1, 2, 4]),
      (ZListMutationScope.none, <int>[0, 0, 0]),
    ]) {
      final repo = _SpyItemRepo(deleted: const <String>{'d1'});
      await tester.pumpWidget(const SizedBox.shrink());
      await pumpScreen(
        tester,
        _screen(
          repo,
          query: ZListQueryPolicy(mutationScope: scope),
          tabs: const <ZListTab>[
            ZListTab(labelKey: 'Un', baseFilters: <ZFilter>[_un]),
            ZListTab(labelKey: 'Deux', baseFilters: <ZFilter>[_deux]),
          ],
        ),
      );
      expect(repo.watchAllCalls, listenings[0], reason: '$scope');
      await tester.tap(find.widgetWithText(Tab, 'Deux'));
      await tester.pumpAndSettle();
      expect(repo.watchAllCalls, listenings[1], reason: '$scope');
      await tester.tap(find.widgetWithText(Tab, 'Un'));
      await tester.pumpAndSettle();
      await openTrashView(tester);
      expect(find.text('Delta'), findsOneWidget);
      expect(repo.watchAllCalls, listenings[2], reason: '$scope');
      expect(repo.watchRequests, isEmpty, reason: '$scope');

      // Une écriture faite ailleurs, dans la catégorie de l'autre onglet.
      final reads = repo.getAllRequests.length;
      repo.remoteWrite(const Item(id: 'b1', name: 'Beta modifiée', qty: 2));
      await tester.pumpAndSettle();
      expect(
        repo.getAllRequests.length - reads,
        scope == ZListMutationScope.collection ? 4 : 0,
        reason: '$scope : tous les listings se relisent, ou aucun',
      );
    }
  });

  testWidgets('mutationScope: none — restaurer en corbeille, puis revenir aux '
      'vivants : l\'élément restauré y est', (tester) async {
    final repo = _SpyItemRepo(deleted: const <String>{'d1'});
    await pumpScreen(
      tester,
      _screen(
        repo,
        query: const ZListQueryPolicy(mutationScope: ZListMutationScope.none),
      ),
    );
    expect(find.text('Delta'), findsNothing);
    await openTrashView(tester);
    expect(find.text('Delta'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.restore_from_trash));
    await tester.pumpAndSettle();
    expect(find.text('Delta'), findsNothing, reason: 'il a quitté la corbeille');
    await tester.tap(find.byKey(const ValueKey<String>('zCrudTrashBack')));
    await tester.pumpAndSettle();
    expect(find.text('Delta'), findsOneWidget);
    expect(repo.watchAllCalls, 0);
    expect(repo.watchRequests, isEmpty);
  });

  testWidgets(
      'mutationScope: none ne souscrit rien, et une écriture faite par l\'écran '
      'relit toujours la liste', (tester) async {
    final repo = _SpyItemRepo();
    await pumpScreen(
      tester,
      _screen(
        repo,
        query: const ZListQueryPolicy(mutationScope: ZListMutationScope.none),
      ),
    );
    expect(repo.watchAllCalls, 0);
    expect(repo.watchRequests, isEmpty);
    expect(find.text('Alpha'), findsOneWidget);

    final reads = repo.readsIn(ZDeletedScope.aliveOnly);
    await softDeleteFirstRow(tester);

    expect(repo.readsIn(ZDeletedScope.aliveOnly), greaterThan(reads),
        reason: 'la mise en corbeille faite par l\'écran relit la liste');
    expect(find.text('Alpha'), findsNothing,
        reason: 'la première ligne mise en corbeille a quitté la liste');
  });
}
