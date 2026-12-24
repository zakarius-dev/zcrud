// Gardes de la DEMANDE EN COURS (recherche, tri, filtres) quand le listing actif
// change : onglet rejoint, bascule en corbeille, politique remplacée.
//
// Ce que ces gardes tiennent :
//   * un tri demandé par un EN-TÊTE ne suit que vers les listings où l'en-tête
//     offre le tri ; ailleurs le tri par défaut s'applique, que le contrôleur
//     existe déjà ou naisse ensuite. Un tri demandé par `sortBy` suit partout ;
//   * l'onglet rejoint INDIQUE le tri demandé, même égal au tri par défaut ; en
//     voie servie par la source, l'indication paraît dès la demande, avant la
//     réponse ;
//   * rejoindre un listing avec recherche, tri et filtres en cours y lance UNE
//     lecture, et aucune s'il porte déjà la demande ;
//   * les filtres de `filterBy` suivent, et la recherche survit à un changement
//     de politique.
//
// Assertions sur les requêtes RÉELLEMENT reçues par le dépôt et sur ce que le
// renderer reçoit, jamais sur l'état interne de l'écran.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

import 'support/fixtures.dart';

/// Dépôt enregistreur, dont les réponses peuvent être RETENUES.
class _Repo extends FakeItemRepo {
  _Repo(super.seed);

  final List<ZDataRequest> requests = <ZDataRequest>[];

  /// Non `null` : les lectures attendent ce verrou avant de répondre.
  Completer<void>? hold;

  Iterable<ZDataRequest> of(ZFilter category) =>
      requests.where((r) => r.filters.contains(category));

  /// Requêtes ÉCOUTÉES, dans l'ordre d'ouverture : sur une source facturée à la
  /// lecture, chacune coûte autant qu'une lecture.
  final List<ZDataRequest> listened = <ZDataRequest>[];

  Iterable<ZDataRequest> listenedOf(ZFilter category) =>
      listened.where((r) => r.filters.contains(category));

  @override
  Stream<List<Item>> watch(ZDataRequest request) {
    listened.add(request);
    return super.watch(request);
  }

  @override
  Future<ZResult<List<Item>>> getAll({ZDataRequest? request}) async {
    requests.add(request ?? const ZDataRequest());
    await hold?.future;
    return super.getAll(request: request);
  }
}

/// Le même dépôt, qui DÉLÈGUE la recherche.
class _DelegatingRepo extends _Repo with ZDelegatesSearch<Item> {
  _DelegatingRepo(super.seed);
}

/// Renderer capteur : dernière interaction reçue PAR LISTING (clé : première
/// valeur `qty` rendue, qui identifie l'onglet).
class _Grid extends ZListRenderer {
  final Map<Object?, ZListInteraction> byQty = <Object?, ZListInteraction>{};
  final Map<Object?, List<String>> names = <Object?, List<String>>{};

  @override
  Widget build(
    BuildContext context,
    ZListRenderRequest request, {
    ZListInteraction? interaction,
  }) {
    final qty = request.rows.first.cells['qty'];
    byQty[qty] = interaction!;
    names[qty] = <String>[
      for (final row in request.rows) row.cells['name']! as String,
    ];
    return Text('grille:$qty');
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

const _un = ZFilter('qty', ZFilterOp.eq, 1);
const _deux = ZFilter('qty', ZFilterOp.eq, 2);
const _parNom = ZSort('name');
const _parNomDesc = ZSort('name', ZSortDirection.desc);

const _seed = <Item>[
  Item(id: 'b', name: 'bravo a', qty: 1),
  Item(id: 'a', name: 'alpha', qty: 1),
  Item(id: 'd', name: 'delta', qty: 2),
  Item(id: 'c', name: 'charlie', qty: 2),
];

bool _garde(Item item) => item.name.isNotEmpty;

/// Un onglet ordonné en mémoire (post-filtre), un onglet servi par la source.
final List<ZListTab> _mixtes = <ZListTab>[
  ZListTab(
    labelKey: 'Un',
    baseFilters: const <ZFilter>[_un],
    itemFilter: ZItemFilter.of(_garde),
  ),
  const ZListTab(labelKey: 'Deux', baseFilters: <ZFilter>[_deux]),
];

/// Deux onglets servis par la source.
const List<ZListTab> _servis = <ZListTab>[
  ZListTab(labelKey: 'Un', baseFilters: <ZFilter>[_un]),
  ZListTab(labelKey: 'Deux', baseFilters: <ZFilter>[_deux]),
];

ZCrudScreen<Item> _screen(
  _Repo repo, {
  List<ZListTab>? tabs,
  ZListQueryPolicy query = const ZListQueryPolicy(sort: <ZSort>[_parNom]),
  ZHeaderSortMode headerSort = ZHeaderSortMode.auto,
  List<ZCrudScreenActions?>? probe,
  bool grid = true,
}) => ZCrudScreen<Item>(
  title: 'Items',
  source: ZCrudSource<Item>.repository(repo),
  registry: buildItemRegistry(),
  layout: grid ? const ZListDataGridLayout() : null,
  headerSort: headerSort,
  query: query,
  tabs: tabs,
  header: probe == null ? null : _Probe(probe),
);

Future<void> _pump(WidgetTester tester, _Grid grid, Widget screen) =>
    pumpScreen(
      tester,
      ZcrudScope(acl: const ZAllowAllAcl(), listRenderer: grid, child: screen),
      acl: null,
    );

/// Ferme la recherche (ce qui efface le terme), puis quitte la corbeille : tant
/// que la recherche est ouverte, l'app-bar offre sa fermeture à la place du
/// retour.
Future<void> _quitterCorbeille(WidgetTester tester) async {
  final close = find.descendant(
    of: find.byType(AppBar),
    matching: find.byIcon(Icons.close),
  );
  if (close.evaluate().isNotEmpty) {
    await tester.tap(close.first);
    await tester.pumpAndSettle();
  }
  await tester.tap(find.byKey(const ValueKey<String>('zCrudTrashBack')));
  await tester.pumpAndSettle();
}

Future<void> _tapTab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(Tab, label));
  await tester.pumpAndSettle();
}

void main() {
  group('tri demandé par un en-tête', () {
    testWidgets('ne part pas vers un onglet servi par la source : contrôleur '
        'existant, le tri par défaut reste', (tester) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      final grid = _Grid();
      await _pump(tester, grid, _screen(repo, tabs: _mixtes));
      await _tapTab(tester, 'Deux');
      await _tapTab(tester, 'Un');
      expect(grid.byQty[2]!.onSortChanged, isNull, reason: 'pas offert là');

      grid.byQty[1]!.onSortChanged!(const <ZSort>[_parNomDesc]);
      await tester.pumpAndSettle();
      expect(grid.names[1], <String>['bravo a', 'alpha']);

      final before = repo.requests.length;
      await _tapTab(tester, 'Deux');
      expect(
        repo.of(_deux).map((r) => r.sorts),
        everyElement(<ZSort>[_parNom]),
        reason: 'le tri d\'en-tête n\'atteint jamais la source',
      );
      expect(repo.requests, hasLength(before), reason: 'rien à relire');
      expect(grid.names[2], <String>['charlie', 'delta']);
      expect(grid.byQty[2]!.sorts, isEmpty);

      await _tapTab(tester, 'Un');
      expect(grid.names[1], <String>['bravo a', 'alpha'], reason: 'gardé ici');
      expect(grid.byQty[1]!.sorts, <ZSort>[_parNomDesc]);
    });

    testWidgets('ne part pas vers un onglet servi par la source : contrôleur '
        'créé APRÈS la demande', (tester) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      final grid = _Grid();
      await _pump(tester, grid, _screen(repo, tabs: _mixtes));
      grid.byQty[1]!.onSortChanged!(const <ZSort>[_parNomDesc]);
      await tester.pumpAndSettle();
      await _tapTab(tester, 'Deux');
      expect(repo.of(_deux), hasLength(1));
      expect(repo.of(_deux).single.sorts, <ZSort>[_parNom]);
      expect(grid.names[2], <String>['charlie', 'delta']);
    });

    testWidgets('CONTRE-TÉMOIN : `sortBy` suit partout, contrôleur existant '
        'comme contrôleur neuf', (tester) async {
      for (final visited in <bool>[true, false]) {
        final repo = _Repo(_seed);
        addTearDown(repo.dispose);
        final grid = _Grid();
        final probe = <ZCrudScreenActions?>[];
        await tester.pumpWidget(const SizedBox.shrink());
        await _pump(tester, grid, _screen(repo, tabs: _mixtes, probe: probe));
        if (visited) {
          await _tapTab(tester, 'Deux');
          await _tapTab(tester, 'Un');
        }
        probe.single!.sortBy(const <ZSort>[_parNomDesc]);
        await tester.pumpAndSettle();
        await _tapTab(tester, 'Deux');
        expect(repo.of(_deux).last.sorts, <ZSort>[
          _parNomDesc,
        ], reason: 'visited: $visited');
        expect(grid.names[2], <String>['delta', 'charlie']);
      }
    });

    testWidgets('le tri retiré de l\'offre (`headerSort: never`) rend le tri '
        'par défaut : il n\'aurait plus aucun geste pour l\'annuler', (
      tester,
    ) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      final grid = _Grid();
      await _pump(
        tester,
        grid,
        _screen(
          repo,
          tabs: _servis,
          headerSort: ZHeaderSortMode.always,
        ),
      );
      grid.byQty[1]!.onSortChanged!(const <ZSort>[_parNomDesc]);
      await tester.pumpAndSettle();
      expect(repo.requests.last.sorts, <ZSort>[_parNomDesc]);
      await _pump(
        tester,
        grid,
        _screen(repo, tabs: _servis, headerSort: ZHeaderSortMode.never),
      );
      expect(repo.requests.last.sorts, <ZSort>[_parNom]);
      expect(grid.names[1], <String>['alpha', 'bravo a']);
    });
  });

  group('indication du tri demandé', () {
    testWidgets('l\'onglet rejoint l\'indique, même ÉGAL au tri par défaut, '
        'sans rien relire', (tester) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      final grid = _Grid();
      await _pump(
        tester,
        grid,
        _screen(repo, tabs: _servis, headerSort: ZHeaderSortMode.always),
      );
      await _tapTab(tester, 'Deux');
      await _tapTab(tester, 'Un');
      expect(grid.byQty[2]!.sorts, isEmpty);

      grid.byQty[1]!.onSortChanged!(const <ZSort>[_parNom]);
      await tester.pumpAndSettle();
      final before = repo.requests.length;
      await _tapTab(tester, 'Deux');
      expect(grid.byQty[2]!.sorts, <ZSort>[_parNom]);
      expect(
        repo.requests,
        hasLength(before),
        reason: 'le listing porte déjà cet ordre : seule la flèche manquait',
      );
    });

    testWidgets('voie servie par la source : la flèche paraît dès la demande, '
        'avant la réponse', (tester) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      final grid = _Grid();
      await _pump(
        tester,
        grid,
        _screen(repo, tabs: _servis, headerSort: ZHeaderSortMode.always),
      );
      repo.hold = Completer<void>();
      grid.byQty[1]!.onSortChanged!(const <ZSort>[_parNomDesc]);
      await tester.pump();
      expect(grid.byQty[1]!.sorts, <ZSort>[_parNomDesc]);
      expect(
        grid.names[1],
        <String>['alpha', 'bravo a'],
        reason: 'la source n\'a pas répondu : les lignes d\'avant restent',
      );
      repo.hold!.complete();
      await tester.pumpAndSettle();
      expect(grid.names[1], <String>['bravo a', 'alpha']);
    });
  });

  group('une seule lecture', () {
    Future<void> demander(
      WidgetTester tester,
      List<ZCrudScreenActions?> probe,
    ) async {
      await searchInAppBar(tester, 'a');
      probe.single!.sortBy(const <ZSort>[_parNomDesc]);
      probe.single!.filterBy(const <ZFilter>[
        ZFilter('name', ZFilterOp.neq, 'zoulou'),
      ]);
      await tester.pumpAndSettle();
    }

    void attendreDemande(ZDataRequest request) {
      expect(request.search, 'a');
      expect(request.sorts, <ZSort>[_parNomDesc]);
      expect(request.filters.last.value, 'zoulou');
    }

    testWidgets('onglet DÉJÀ construit, recherche + tri + filtres en cours', (
      tester,
    ) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      final probe = <ZCrudScreenActions?>[];
      await _pump(
        tester,
        _Grid(),
        _screen(repo, tabs: _servis, probe: probe, grid: false),
      );
      await _tapTab(tester, 'Deux');
      await _tapTab(tester, 'Un');
      await demander(tester, probe);

      final before = repo.of(_deux).length;
      await _tapTab(tester, 'Deux');
      expect(repo.of(_deux), hasLength(before + 1));
      attendreDemande(repo.of(_deux).last);
      expect(find.text('delta'), findsOneWidget);
      expect(find.text('charlie'), findsOneWidget);
    });

    // Paginé par la source : recherche et filtres déplacent chacun l'écoute.
    testWidgets('une seule ÉCOUTE aussi : onglet déjà construit, et onglet '
        'construit en le rejoignant', (tester) async {
      const paged = ZListQueryPolicy(sort: <ZSort>[_parNom], pageSize: 5);
      for (final alreadyBuilt in <bool>[true, false]) {
        final repo = _Repo(_seed);
        addTearDown(repo.dispose);
        final probe = <ZCrudScreenActions?>[];
        await tester.pumpWidget(const SizedBox());
        await _pump(
          tester,
          _Grid(),
          _screen(
            repo,
            tabs: _servis,
            probe: probe,
            grid: false,
            query: paged,
          ),
        );
        if (alreadyBuilt) {
          await _tapTab(tester, 'Deux');
          await _tapTab(tester, 'Un');
        }
        await demander(tester, probe);

        final reads = repo.of(_deux).length;
        final listenings = repo.listenedOf(_deux).length;
        expect((reads, listenings), alreadyBuilt ? (1, 1) : (0, 0));
        await _tapTab(tester, 'Deux');
        expect(
          (repo.of(_deux).length - reads, repo.listenedOf(_deux).length - listenings),
          (1, 1),
          reason: 'déjà construit : $alreadyBuilt',
        );
        attendreDemande(repo.of(_deux).last);
        expect(
          repo.listenedOf(_deux).last.filters.last.value,
          'zoulou',
          reason: 'l\'écoute porte les filtres demandés',
        );
      }
    });

    testWidgets('à l\'ouverture, sans demande en cours : une lecture, une '
        'écoute, triées par défaut', (tester) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      await _pump(tester, _Grid(), _screen(repo, grid: false));
      expect((repo.requests.length, repo.listened.length), (1, 1));
      expect(repo.requests.single.sorts, <ZSort>[_parNom]);
      expect(repo.requests.single.search, isNull);
      expect(find.text('alpha'), findsOneWidget);
    });

    testWidgets('onglet construit EN LE REJOIGNANT', (tester) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      final probe = <ZCrudScreenActions?>[];
      await _pump(
        tester,
        _Grid(),
        _screen(repo, tabs: _servis, probe: probe, grid: false),
      );
      await demander(tester, probe);
      await _tapTab(tester, 'Deux');
      expect(repo.of(_deux), hasLength(1));
      attendreDemande(repo.of(_deux).single);
    });

    testWidgets('corbeille ouverte pour la première fois, puis retour aux '
        'vivants : seul le terme effacé les relit', (tester) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      await repo.softDelete('d');
      final probe = <ZCrudScreenActions?>[];
      await _pump(tester, _Grid(), _screen(repo, probe: probe, grid: false));
      await demander(tester, probe);

      final before = repo.requests.length;
      await openTrashView(tester);
      final trashed = repo.requests.skip(before).toList();
      expect(trashed, hasLength(1));
      expect(trashed.single.deletedScope, ZDeletedScope.deletedOnly);
      attendreDemande(trashed.single);

      final trashOpened = repo.requests.length;
      await _quitterCorbeille(tester);
      final back = repo.requests.skip(trashOpened).toList();
      expect(
        back.map((r) => (r.deletedScope, r.search)),
        <(ZDeletedScope, String?)>[
          (ZDeletedScope.deletedOnly, ''),
          (ZDeletedScope.aliveOnly, ''),
        ],
        reason: 'le terme effacé en corbeille, puis UNE lecture des vivants',
      );
      expect(back.last.sorts, <ZSort>[_parNomDesc]);
      expect(find.text('charlie'), findsOneWidget);
    });

    testWidgets('corbeille ouverte puis quittée sans rien changer : le retour '
        'ne relit rien', (tester) async {
      final repo = _Repo(_seed);
      addTearDown(repo.dispose);
      await repo.softDelete('d');
      final probe = <ZCrudScreenActions?>[];
      await _pump(tester, _Grid(), _screen(repo, probe: probe, grid: false));
      probe.single!.sortBy(const <ZSort>[_parNomDesc]);
      await tester.pumpAndSettle();
      await openTrashView(tester);
      final before = repo.requests.length;
      await _quitterCorbeille(tester);
      expect(repo.requests, hasLength(before));
      expect(find.text('charlie'), findsOneWidget);
    });

    testWidgets('dépôt qui délègue la recherche : le groupement garde la '
        'capacité, la recherche reste exacte', (tester) async {
      final repo = _DelegatingRepo(_seed);
      addTearDown(repo.dispose);
      final probe = <ZCrudScreenActions?>[];
      await _pump(
        tester,
        _Grid(),
        _screen(
          repo,
          tabs: _servis,
          probe: probe,
          grid: false,
          query: const ZListQueryPolicy(pageSize: 1),
        ),
      );
      await searchInAppBar(tester, 'charlie');
      await _tapTab(tester, 'Deux');
      expect(repo.of(_deux), hasLength(1));
      expect(
        repo.of(_deux).single.limit,
        isNull,
        reason: 'recherche déléguée : le jeu est lu entier, sans page',
      );
      expect(find.text('charlie'), findsNWidgets(2), reason: 'saisie + ligne');
      expect(find.text('delta'), findsNothing);
    });
  });

  testWidgets('la recherche effacée en corbeille ne filtre plus les vivants au '
      'retour', (tester) async {
    final repo = _Repo(_seed);
    addTearDown(repo.dispose);
    await _pump(tester, _Grid(), _screen(repo, grid: false));
    await searchInAppBar(tester, 'alpha');
    expect(find.text('delta'), findsNothing);
    await openTrashView(tester);
    await _quitterCorbeille(tester);
    expect(find.text('delta'), findsOneWidget);
  });

  testWidgets('les filtres de `filterBy` suivent l\'onglet rejoint, déjà '
      'construit, et y sont levés de même', (tester) async {
    final repo = _Repo(_seed);
    addTearDown(repo.dispose);
    final probe = <ZCrudScreenActions?>[];
    await _pump(
      tester,
      _Grid(),
      _screen(repo, tabs: _servis, probe: probe, grid: false),
    );
    await _tapTab(tester, 'Deux');
    expect(find.text('delta'), findsOneWidget);
    await _tapTab(tester, 'Un');
    probe.single!.filterBy(const <ZFilter>[
      ZFilter('name', ZFilterOp.eq, 'charlie'),
    ]);
    await tester.pumpAndSettle();
    await _tapTab(tester, 'Deux');
    expect(find.text('charlie'), findsOneWidget);
    expect(find.text('delta'), findsNothing);

    await _tapTab(tester, 'Un');
    probe.single!.filterBy(const <ZFilter>[]);
    await tester.pumpAndSettle();
    await _tapTab(tester, 'Deux');
    expect(find.text('delta'), findsOneWidget);
  });

  testWidgets('changer de politique pendant une recherche : le listing recréé '
      'la porte, en une lecture', (tester) async {
    final repo = _Repo(_seed);
    addTearDown(repo.dispose);
    final grid = _Grid();
    await _pump(tester, grid, _screen(repo, grid: false));
    await searchInAppBar(tester, 'alpha');
    final before = repo.requests.length;
    await _pump(
      tester,
      grid,
      _screen(
        repo,
        grid: false,
        query: const ZListQueryPolicy(sort: <ZSort>[_parNomDesc]),
      ),
    );
    expect(repo.requests, hasLength(before + 1));
    expect(repo.requests.last.search, 'alpha');
    expect(repo.requests.last.sorts, <ZSort>[_parNomDesc]);
    expect(find.text('delta'), findsNothing);
  });

  testWidgets('une lecture qui LÈVE au changement de listing mène à l\'état '
      'd\'erreur, sans exception perdue', (tester) async {
    final repo = _ThrowingInTrashRepo(_seed);
    addTearDown(repo.dispose);
    await _pump(tester, _Grid(), _screen(repo, grid: false));
    await searchInAppBar(tester, 'a');
    await openTrashView(tester);
    expect(find.byKey(const ValueKey<String>('zListError')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

/// Dépôt hors contrat : il LÈVE au lieu de rendre un échec, en corbeille.
class _ThrowingInTrashRepo extends _Repo {
  _ThrowingInTrashRepo(super.seed);

  @override
  // Volontairement non `async` : la levée est SYNCHRONE.
  // ignore: discarded_futures
  Future<ZResult<List<Item>>> getAll({ZDataRequest? request}) {
    if (request?.deletedScope == ZDeletedScope.deletedOnly) {
      throw StateError('hors contrat');
    }
    return super.getAll(request: request);
  }
}
