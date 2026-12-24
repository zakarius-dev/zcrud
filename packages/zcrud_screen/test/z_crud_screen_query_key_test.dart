// L'écran dit à sa liste QUAND ses lignes répondent à une demande nouvelle
// (`DynamicList.queryKey`) : recherche, filtres, tri, bascule de vue. Une
// mutation, un rafraîchissement ou une reconstruction n'en sont pas.
//
// Défaut tenu à distance : les lignes restant en place pendant une relecture,
// une recherche lancée après un défilement montrait le milieu de ses résultats.
//
// Mesuré sur la clé que reçoit le renderer, et sur la position des tuiles à
// l'écran. `zcrud_screen` ne dépend d'aucune grille : la page d'une vraie grille
// est gardée par le banc de l'application d'exemple.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

import 'support/fixtures.dart';

/// Dépôt dont les réponses peuvent être retenues.
class _Repo extends FakeItemRepo {
  _Repo(super.seed);

  Completer<void>? hold;

  @override
  Future<ZResult<List<Item>>> getAll({ZDataRequest? request}) async {
    await hold?.future;
    return super.getAll(request: request);
  }
}

/// Renderer capteur : la clé et les lignes de chaque construction.
class _Capture extends ZListRenderer {
  Object? key;
  List<String> names = const <String>[];

  @override
  Widget build(
    BuildContext context,
    ZListRenderRequest request, {
    ZListInteraction? interaction,
  }) {
    key = interaction!.queryKey;
    names = <String>[
      for (final row in request.rows) row.cells['name']! as String,
    ];
    return const Text('grille');
  }
}

class _Probe extends StatelessWidget {
  const _Probe(this.sink);

  final List<ZCrudScreenActions?> sink;

  @override
  Widget build(BuildContext context) {
    sink
      ..clear()
      ..add(ZCrudScreenScope.maybeOf(context));
    return const SizedBox.shrink();
  }
}

final List<Item> _seed = <Item>[
  for (var i = 0; i < 80; i++)
    Item(id: 'i$i', name: 'ligne ${i.toString().padLeft(2, '0')}', qty: i % 2),
];

const _asc = ZSort('name');
const _desc = ZSort('name', ZSortDirection.desc);

enum _Lane { items, repository, source }

class _Bench {
  _Bench(this.lane);

  final _Lane lane;
  final _Repo repo = _Repo(_seed);
  final ValueNotifier<List<Item>> items = ValueNotifier<List<Item>>(_seed);
  final _Capture grid = _Capture();
  final List<ZCrudScreenActions?> probe = <ZCrudScreenActions?>[];

  ZCrudScreenActions get actions => probe.single!;

  Future<void> pump(WidgetTester tester, {bool tiles = false}) async {
    addTearDown(repo.dispose);
    addTearDown(items.dispose);
    await pumpScreen(
      tester,
      ZcrudScope(
        acl: const ZAllowAllAcl(),
        listRenderer: grid,
        child: ValueListenableBuilder<List<Item>>(
          valueListenable: items,
          builder: (context, value, _) => ZCrudScreen<Item>(
            title: 'Items',
            source: lane == _Lane.items
                ? ZCrudSource<Item>.items(value)
                : ZCrudSource<Item>.repository(repo),
            registry: buildItemRegistry(),
            layout: tiles ? null : const ZListDataGridLayout(),
            query: ZListQueryPolicy(
              sort: const <ZSort>[_asc],
              paginationMode: lane == _Lane.source
                  ? ZListPaginationMode.backendCursor
                  : ZListPaginationMode.inMemory,
            ),
            header: _Probe(probe),
          ),
        ),
      ),
    );
  }

  /// Enregistre [item] à la source, hors de l'écran.
  Future<void> mutate(WidgetTester tester, Item item) async {
    if (lane == _Lane.items) {
      items.value = <Item>[
        for (final it in items.value) it.id == item.id ? item : it,
      ];
    } else {
      await repo.save(item);
    }
    await tester.pumpAndSettle();
  }
}

double _offset(WidgetTester tester) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: find.byKey(const ValueKey<String>('zListBuilder')),
        matching: find.byType(Scrollable),
      ),
    )
    .first
    .position
    .pixels;

void main() {
  for (final lane in _Lane.values) {
    group('voie ${lane.name}', () {
      testWidgets('la clé change avec la recherche, les filtres et le tri ; '
          'une mutation la laisse égale', (tester) async {
        final bench = _Bench(lane);
        await bench.pump(tester);
        final first = bench.grid.key;
        expect(first, isNotNull);

        await bench.mutate(
          tester,
          const Item(id: 'i0', name: 'ligne 00 bis', qty: 0),
        );
        expect(bench.grid.names.first, 'ligne 00 bis');
        expect(bench.grid.key, first);

        final seen = <Object?>{first};
        bench.actions.sortBy(const <ZSort>[_desc]);
        await tester.pumpAndSettle();
        expect(seen.add(bench.grid.key), isTrue, reason: 'tri');

        bench.actions.filterBy(const <ZFilter>[
          ZFilter('qty', ZFilterOp.eq, 1),
        ]);
        await tester.pumpAndSettle();
        expect(seen.add(bench.grid.key), isTrue, reason: 'filtres');

        await searchInAppBar(tester, 'ligne 1');
        expect(seen.add(bench.grid.key), isTrue, reason: 'recherche');
      });

      testWidgets('vue à tuiles : la recherche remonte en haut, une mutation '
          'non', (tester) async {
        final bench = _Bench(lane);
        await bench.pump(tester, tiles: true);
        final list = find.byKey(const ValueKey<String>('zListBuilder'));
        await tester.drag(list, const Offset(0, -1500));
        await tester.pumpAndSettle();
        final scrolled = _offset(tester);
        expect(scrolled, greaterThan(500), reason: 'réellement défilée');

        await bench.mutate(
          tester,
          const Item(id: 'i0', name: 'ligne 00 bis', qty: 0),
        );
        expect(_offset(tester), scrolled);

        await searchInAppBar(tester, 'ligne');
        expect(_offset(tester), 0);
        expect(find.text('ligne 01'), findsOneWidget);
      });
    });
  }

  testWidgets('voie servie par la source : la clé suit la RÉPONSE, jamais la '
      'saisie', (tester) async {
    final bench = _Bench(_Lane.source);
    await bench.pump(tester);
    final first = bench.grid.key;
    bench.repo.hold = Completer<void>();
    bench.actions.filterBy(const <ZFilter>[ZFilter('qty', ZFilterOp.eq, 1)]);
    // Une reconstruction pendant l'attente : l'ancienne réponse est toujours
    // à l'écran, donc l'ancienne clé aussi.
    bench.actions.sortBy(const <ZSort>[_desc]);
    await tester.pump();
    expect(bench.grid.names, hasLength(80));
    expect(bench.grid.key, first);

    bench.repo.hold!.complete();
    await tester.pumpAndSettle();
    expect(bench.grid.names, hasLength(40));
    expect(bench.grid.key, isNot(first));
  });

  testWidgets(
    'la corbeille et les vivants n\'ont jamais la même clé, même pour '
    'la même requête',
    (tester) async {
      final bench = _Bench(_Lane.repository);
      await bench.repo.softDelete('i3');
      await bench.pump(tester);
      final alive = bench.grid.key;
      await openTrashView(tester);
      expect(bench.grid.names, <String>['ligne 03']);
      expect(bench.grid.key, isNot(alive));
    },
  );
}
