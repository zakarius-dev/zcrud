// Gardes du TRI D'EN-TÊTE côté écran assemblé, et de la sémantique de
// `ZCrudScreenActions.sortBy` dont il emprunte le chemin.
//
// Ce que ces gardes tiennent :
//   * `sortBy([])` (donc un `onSortChanged([])` venu d'un en-tête) REND le tri
//     par défaut de la politique — sur la voie dépôt comme sur la voie
//     `items`. Avant correctif, la voie dépôt poussait `setSort([])` au
//     contrôleur, qui ne garde pas son tri de naissance : le listing repartait
//     SANS tri (rouge constaté, extrait au rapport du lot) ;
//   * la règle d'offre du tri (`ZHeaderSortMode`) : en `auto`, le rappel
//     n'est transmis que là où le socle ordonne lui-même en mémoire (voie
//     `items`, contrôleur `ordersInMemory`) ; `always` l'offre partout,
//     `never` nulle part ;
//   * le rappel suit exactement le chemin de `sortBy` : l'ordre peint change,
//     et l'état transmis à l'en-tête (`interaction.sorts`) est le tri DEMANDÉ ;
//   * le tri suit l'onglet devenu actif, comme la recherche.
//
// Aucune grille réelle ici (ce paquet ne dépend pas de `zcrud_list`) : un
// renderer capteur relève la requête et l'interaction que l'écran transmet.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

import 'support/fixtures.dart';

/// Dépôt enregistreur : la trace de chaque `ZDataRequest` reçue.
class _RecordingRepo extends FakeItemRepo {
  _RecordingRepo(super.seed);

  final List<ZDataRequest> requests = <ZDataRequest>[];

  ZDataRequest get last => requests.last;

  @override
  Future<ZResult<List<Item>>> getAll({ZDataRequest? request}) {
    requests.add(request ?? const ZDataRequest());
    return super.getAll(request: request);
  }
}

/// Renderer capteur : relève la dernière requête et la dernière interaction.
class _CapturingRenderer extends ZListRenderer {
  ZListRenderRequest? request;
  ZListInteraction? interaction;
  int builds = 0;

  /// Noms des lignes, dans l'ordre peint.
  List<String> get names => <String>[
    for (final row in request!.rows) row.cells['name']! as String,
  ];

  @override
  Widget build(
    BuildContext context,
    ZListRenderRequest request, {
    ZListInteraction? interaction,
  }) {
    builds++;
    this.request = request;
    this.interaction = interaction;
    return Text('grille:${request.rows.length}');
  }
}

/// Sonde posée dans l'écran : capte ses gestes.
class _ActionsProbe extends StatelessWidget {
  const _ActionsProbe(this.sink);

  final List<ZCrudScreenActions?> sink;

  @override
  Widget build(BuildContext context) {
    sink
      ..clear()
      ..add(ZCrudScreenScope.maybeOf(context));
    return const SizedBox.shrink();
  }
}

const List<Item> _seed = <Item>[
  Item(id: 'b', name: 'bravo', qty: 1),
  Item(id: 'c', name: 'charlie', qty: 2),
  Item(id: 'a', name: 'alpha', qty: 3),
];

bool _garde(Item item) => item.qty < 3;

List<String> _tileNames(WidgetTester tester) => <String>[
  for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
    (tile.title! as Text).data!,
];

void main() {
  group('sortBy([]) rend le tri par défaut', () {
    testWidgets('voie dépôt : la requête porte de nouveau le tri par défaut', (
      tester,
    ) async {
      final repo = _RecordingRepo(_seed);
      addTearDown(repo.dispose);
      final probe = <ZCrudScreenActions?>[];
      await pumpScreen(
        tester,
        ZCrudScreen<Item>(
          title: 'Items',
          source: ZCrudSource<Item>.repository(repo),
          registry: buildItemRegistry(),
          query: ZListQueryPolicy.sortedBy('name'),
          header: _ActionsProbe(probe),
        ),
      );
      expect(_tileNames(tester), <String>['alpha', 'bravo', 'charlie']);

      probe.single!.sortBy(<ZSort>[const ZSort('qty', ZSortDirection.desc)]);
      await tester.pumpAndSettle();
      expect(_tileNames(tester), <String>['alpha', 'charlie', 'bravo']);

      probe.single!.sortBy(const <ZSort>[]);
      await tester.pumpAndSettle();
      expect(
        repo.last.sorts,
        <ZSort>[const ZSort('name')],
        reason:
            'une demande vide rend la main au tri PAR DÉFAUT, elle ne '
            'laisse pas le listing sans tri',
      );
      expect(_tileNames(tester), <String>['alpha', 'bravo', 'charlie']);
    });

    testWidgets('voie items : l\'ordre rendu redevient celui du défaut', (
      tester,
    ) async {
      final probe = <ZCrudScreenActions?>[];
      await pumpScreen(
        tester,
        ZCrudScreen<Item>(
          title: 'Items',
          source: const ZCrudSource<Item>.items(_seed),
          registry: buildItemRegistry(),
          query: ZListQueryPolicy.sortedBy('name'),
          header: _ActionsProbe(probe),
        ),
      );
      probe.single!.sortBy(<ZSort>[const ZSort('qty', ZSortDirection.desc)]);
      await tester.pumpAndSettle();
      expect(_tileNames(tester), <String>['alpha', 'charlie', 'bravo']);
      probe.single!.sortBy(const <ZSort>[]);
      await tester.pumpAndSettle();
      expect(_tileNames(tester), <String>['alpha', 'bravo', 'charlie']);
    });
  });

  /// Monte l'écran en grille de données sur un renderer capteur.
  Future<_CapturingRenderer> pumpGrid(
    WidgetTester tester, {
    required ZCrudSource<Item> source,
    ZHeaderSortMode headerSort = ZHeaderSortMode.auto,
    ZListQueryPolicy query = const ZListQueryPolicy(),
    List<ZCrudScreenActions?>? probe,
    List<ZListTab>? tabs,
  }) async {
    final renderer = _CapturingRenderer();
    await pumpScreen(
      tester,
      ZcrudScope(
        acl: const ZAllowAllAcl(),
        listRenderer: renderer,
        child: ZCrudScreen<Item>(
          title: 'Items',
          source: source,
          registry: buildItemRegistry(),
          layout: const ZListDataGridLayout(),
          headerSort: headerSort,
          query: query,
          tabs: tabs,
          header: probe == null ? null : _ActionsProbe(probe),
        ),
      ),
      acl: null,
    );
    expect(renderer.builds, greaterThan(0));
    return renderer;
  }

  group('Offre du tri d\'en-tête (ZHeaderSortMode)', () {
    testWidgets('auto, voie items : le rappel est transmis', (tester) async {
      final renderer = await pumpGrid(
        tester,
        source: const ZCrudSource<Item>.items(_seed),
      );
      expect(renderer.interaction?.onSortChanged, isNotNull);
      expect(
        renderer.interaction?.sorts,
        isEmpty,
        reason: 'aucun tri demandé : aucun indicateur, même avec un ordre',
      );
    });

    testWidgets('auto, dépôt servi par la source : aucun rappel', (
      tester,
    ) async {
      final repo = _RecordingRepo(_seed);
      addTearDown(repo.dispose);
      final renderer = await pumpGrid(
        tester,
        source: ZCrudSource<Item>.repository(repo),
      );
      expect(
        renderer.interaction?.onSortChanged,
        isNull,
        reason: 'un tri y deviendrait une requête ordonnée par la source',
      );
    });

    testWidgets(
      'auto, dépôt ordonné en mémoire par le socle : rappel transmis',
      (tester) async {
        final repo = _RecordingRepo(_seed);
        addTearDown(repo.dispose);
        final renderer = await pumpGrid(
          tester,
          source: ZCrudSource<Item>.repository(repo),
          query: const ZListQueryPolicy(
            paginationMode: ZListPaginationMode.inMemory,
          ),
        );
        expect(renderer.interaction?.onSortChanged, isNotNull);
      },
    );

    testWidgets('auto : tout périmètre qui fait ordonner par le socle offre le '
        'tri — post-filtre, disjonction, prédicat d\'onglet', (tester) async {
      const groupe = ZFilterGroup.any(<ZFilter>[
        ZFilter('qty', ZFilterOp.eq, 1),
        ZFilter('qty', ZFilterOp.eq, 2),
      ]);
      final perimetres = <String, (ZListQueryPolicy, ZListTab)>{
        'itemFilter': (
          ZListQueryPolicy(itemFilter: ZItemFilter.of(_garde)),
          const ZListTab(labelKey: 'Tous'),
        ),
        'baseFilterGroups': (
          const ZListQueryPolicy(baseFilterGroups: <ZFilterGroup>[groupe]),
          const ZListTab(labelKey: 'Tous'),
        ),
        'itemFilter d\'onglet': (
          const ZListQueryPolicy(),
          ZListTab(labelKey: 'Tous', itemFilter: ZItemFilter.of(_garde)),
        ),
        'baseFilterGroups d\'onglet': (
          const ZListQueryPolicy(),
          const ZListTab(
            labelKey: 'Tous',
            baseFilterGroups: <ZFilterGroup>[groupe],
          ),
        ),
        'aucun': (const ZListQueryPolicy(), const ZListTab(labelKey: 'Tous')),
      };
      for (final MapEntry(key: nom, value: (query, tab))
          in perimetres.entries) {
        final repo = _RecordingRepo(_seed);
        addTearDown(repo.dispose);
        final renderer = await pumpGrid(
          tester,
          source: ZCrudSource<Item>.repository(repo),
          query: query,
          tabs: <ZListTab>[tab],
        );
        expect(
          renderer.interaction?.onSortChanged,
          nom == 'aucun' ? isNull : isNotNull,
          reason: nom,
        );
        if (nom != 'aucun') {
          final reads = repo.requests.length;
          renderer.interaction!.onSortChanged!(<ZSort>[const ZSort('name')]);
          await tester.pumpAndSettle();
          expect(renderer.names, isNotEmpty, reason: nom);
          expect(
            renderer.names,
            orderedEquals(List<String>.of(renderer.names)..sort()),
            reason: nom,
          );
          expect(
            repo.requests,
            hasLength(reads),
            reason: '$nom : le tri est rendu sur le jeu déjà lu',
          );
        }
        await tester.pumpWidget(const SizedBox.shrink());
      }
    });

    testWidgets('always, dépôt servi par la source : rappel transmis', (
      tester,
    ) async {
      final repo = _RecordingRepo(_seed);
      addTearDown(repo.dispose);
      final renderer = await pumpGrid(
        tester,
        source: ZCrudSource<Item>.repository(repo),
        headerSort: ZHeaderSortMode.always,
      );
      expect(renderer.interaction?.onSortChanged, isNotNull);
    });

    testWidgets('never, voie items : aucun rappel', (tester) async {
      final renderer = await pumpGrid(
        tester,
        source: const ZCrudSource<Item>.items(_seed),
        headerSort: ZHeaderSortMode.never,
      );
      expect(renderer.interaction?.onSortChanged, isNull);
    });
  });

  group('Le rappel d\'en-tête suit le chemin de sortBy', () {
    testWidgets(
      'voie items : la demande trie le listing, l\'état transmis suit, et '
      'une demande vide rend le tri par défaut',
      (tester) async {
        final probe = <ZCrudScreenActions?>[];
        final renderer = await pumpGrid(
          tester,
          source: const ZCrudSource<Item>.items(_seed),
          query: ZListQueryPolicy.sortedBy('name'),
          probe: probe,
        );
        expect(renderer.names, <String>['alpha', 'bravo', 'charlie']);

        expect(renderer.interaction?.onSortChanged, isNotNull);
        renderer.interaction!.onSortChanged!(<ZSort>[
          const ZSort('qty', ZSortDirection.desc),
        ]);
        await tester.pumpAndSettle();
        expect(renderer.names, <String>['alpha', 'charlie', 'bravo']);
        expect(renderer.interaction!.sorts, <ZSort>[
          const ZSort('qty', ZSortDirection.desc),
        ]);
        expect(
          <String>[
            for (final e in probe.single!.entitiesInView) (e as Item).name,
          ],
          <String>['alpha', 'charlie', 'bravo'],
          reason: 'la lecture du listing suit l\'ordre peint',
        );

        renderer.interaction!.onSortChanged!(const <ZSort>[]);
        await tester.pumpAndSettle();
        expect(renderer.names, <String>['alpha', 'bravo', 'charlie']);
        expect(renderer.interaction!.sorts, isEmpty);
      },
    );

    testWidgets(
      'dépôt en mémoire : la demande trie le listing, une demande vide rend '
      'le tri par défaut',
      (tester) async {
        final repo = _RecordingRepo(_seed);
        addTearDown(repo.dispose);
        final renderer = await pumpGrid(
          tester,
          source: ZCrudSource<Item>.repository(repo),
          query: const ZListQueryPolicy(
            sort: <ZSort>[ZSort('name')],
            paginationMode: ZListPaginationMode.inMemory,
          ),
        );
        expect(renderer.names, <String>['alpha', 'bravo', 'charlie']);
        expect(renderer.interaction?.onSortChanged, isNotNull);
        renderer.interaction!.onSortChanged!(<ZSort>[
          const ZSort('qty', ZSortDirection.desc),
        ]);
        await tester.pumpAndSettle();
        expect(renderer.names, <String>['alpha', 'charlie', 'bravo']);
        expect(renderer.interaction!.sorts, <ZSort>[
          const ZSort('qty', ZSortDirection.desc),
        ]);
        renderer.interaction!.onSortChanged!(const <ZSort>[]);
        await tester.pumpAndSettle();
        expect(renderer.names, <String>['alpha', 'bravo', 'charlie']);
      },
    );

    testWidgets(
      'dépôt servi par la source (always) : une demande vide repart avec le '
      'tri par défaut',
      (tester) async {
        final repo = _RecordingRepo(_seed);
        addTearDown(repo.dispose);
        final renderer = await pumpGrid(
          tester,
          source: ZCrudSource<Item>.repository(repo),
          query: ZListQueryPolicy.sortedBy('name'),
          headerSort: ZHeaderSortMode.always,
        );
        expect(renderer.interaction?.onSortChanged, isNotNull);
        renderer.interaction!.onSortChanged!(<ZSort>[
          const ZSort('qty', ZSortDirection.desc),
        ]);
        await tester.pumpAndSettle();
        expect(repo.last.sorts, <ZSort>[
          const ZSort('qty', ZSortDirection.desc),
        ]);
        expect(renderer.names, <String>['alpha', 'charlie', 'bravo']);
        renderer.interaction!.onSortChanged!(const <ZSort>[]);
        await tester.pumpAndSettle();
        expect(repo.last.sorts, <ZSort>[const ZSort('name')]);
        expect(renderer.names, <String>['alpha', 'bravo', 'charlie']);
      },
    );
  });

  testWidgets(
    'onglets : le tri demandé suit l\'onglet rejoint, déjà construit',
    (tester) async {
      const un = ZFilter('qty', ZFilterOp.eq, 1);
      const deux = ZFilter('qty', ZFilterOp.eq, 2);
      final repo = _RecordingRepo(const <Item>[
        Item(id: 'a', name: 'alpha', qty: 1),
        Item(id: 'b', name: 'bravo', qty: 1),
        Item(id: 'c', name: 'charlie', qty: 2),
        Item(id: 'd', name: 'delta', qty: 2),
      ]);
      addTearDown(repo.dispose);
      final probe = <ZCrudScreenActions?>[];
      await pumpScreen(
        tester,
        ZCrudScreen<Item>(
          title: 'Items',
          source: ZCrudSource<Item>.repository(repo),
          registry: buildItemRegistry(),
          header: _ActionsProbe(probe),
          tabs: <ZListTab>[
            ZListTab(labelKey: 'Un', baseFilters: const <ZFilter>[un]),
            ZListTab(labelKey: 'Deux', baseFilters: const <ZFilter>[deux]),
          ],
        ),
      );
      Future<void> tapTab(String label) async {
        await tester.tap(find.widgetWithText(Tab, label));
        await tester.pumpAndSettle();
      }

      // L'onglet Deux est construit une première fois, puis quitté.
      await tapTab('Deux');
      await tapTab('Un');
      const desc = ZSort('name', ZSortDirection.desc);
      probe.single!.sortBy(const <ZSort>[desc]);
      await tester.pumpAndSettle();
      bool sortedDeux(ZDataRequest r) =>
          r.filters.contains(deux) &&
          r.sorts.length == 1 &&
          r.sorts.single == desc;
      expect(
        repo.requests.where(sortedDeux),
        isEmpty,
        reason:
            'l\'onglet quitté n\'est pas relu tant qu\'on ne le regarde pas',
      );

      await tapTab('Deux');
      expect(
        repo.requests.where(sortedDeux),
        isNotEmpty,
        reason: 'l\'onglet rejoint est relu avec le tri demandé',
      );
    },
  );

  testWidgets(
    'corbeille : le tri demandé dans une vue suit le retour à l\'autre vue',
    (tester) async {
      final repo = _RecordingRepo(_seed);
      addTearDown(repo.dispose);
      await repo.softDelete('a');
      final probe = <ZCrudScreenActions?>[];
      await pumpScreen(
        tester,
        ZCrudScreen<Item>(
          title: 'Items',
          source: ZCrudSource<Item>.repository(repo),
          registry: buildItemRegistry(),
          header: _ActionsProbe(probe),
        ),
      );
      await openTrashView(tester);
      const desc = ZSort('name', ZSortDirection.desc);
      probe.single!.sortBy(const <ZSort>[desc]);
      await tester.pumpAndSettle();
      bool sortedAlive(ZDataRequest r) =>
          r.deletedScope == ZDeletedScope.aliveOnly &&
          r.sorts.length == 1 &&
          r.sorts.single == desc;
      expect(
        repo.requests.where(sortedAlive),
        isEmpty,
        reason: 'la vue quittée n\'est pas relue tant qu\'on ne la regarde pas',
      );

      // Retour aux vivants par le bouton de sortie de la corbeille.
      await tester.tap(find.byKey(const ValueKey<String>('zCrudTrashBack')));
      await tester.pumpAndSettle();
      expect(
        repo.requests.where(sortedAlive),
        isNotEmpty,
        reason: 'la vue des vivants, rejointe, est relue avec le tri demandé',
      );
      expect(_tileNames(tester), <String>['charlie', 'bravo']);
    },
  );
}
