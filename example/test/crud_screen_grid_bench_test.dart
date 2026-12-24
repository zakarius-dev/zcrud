// Banc INTÉGRÉ : l'écran assemblé (`ZCrudScreen`) avec la VRAIE grille
// (`ZSfDataGridRenderer`). Aucun paquet ne peut le monter — `zcrud_screen` ne
// dépend pas de `zcrud_list` —, et leurs suites respectives emploient un
// renderer capteur d'un côté, un hôte de test de l'autre. L'app d'exemple est
// le seul endroit où les deux se rencontrent.
//
// Chaque comportement est joué par de vrais gestes, sur chaque voie de
// données, et mesuré sur ce qui est à l'écran : position des textes, champ qui
// a le focus, pixel peint.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_example/demos/erp_demo_data.dart';
import 'package:zcrud_list/zcrud_list.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

import 'support/grid_probe.dart';

/// Colonnes LARGES (client) : à 800 dp comme à 360 dp, la grille défile.
const String _long = 'société anonyme de transport et de manutention';

/// Ordre d'origine ni alphabétique ni par client : tout ordre se voit.
const List<DemoOrder> _seed = <DemoOrder>[
  DemoOrder(
    id: 'b',
    reference: 'CMD-2',
    client: 'Atlas $_long',
    status: 'confirmed',
    amount: 30,
  ),
  DemoOrder(
    id: 'c',
    reference: 'CMD-3',
    client: 'Cèdre $_long',
    status: 'confirmed',
    amount: 10,
    late: true,
  ),
  DemoOrder(
    id: 'a',
    reference: 'CMD-1',
    client: 'Boréal $_long',
    status: 'confirmed',
    amount: 20,
  ),
];

/// Cent commandes : cinq pages de vingt. Une sur deux est d'« Atlas ».
final List<DemoOrder> _hundred = <DemoOrder>[
  for (var i = 0; i < 100; i++)
    DemoOrder(
      id: 'o$i',
      reference: 'CMD-${i.toString().padLeft(3, '0')}',
      client: '${i.isEven ? 'Atlas' : 'Boréal'} $_long',
      status: 'confirmed',
      amount: i,
    ),
];

const Color _tint = Color(0xFF204060);

/// Voie de données de l'écran.
enum _Lane {
  /// Données déjà chargées par l'hôte.
  items,

  /// Dépôt lu en entier, ordonné en mémoire par le socle.
  repository,

  /// Dépôt qui sert lui-même tri et filtres : chaque tri est une RELECTURE.
  source,
}

/// Temps de réponse de la source de test.
const Duration _latency = Duration(milliseconds: 50);

/// Dépôt dont la lecture prend du temps, comme une vraie source : l'attente
/// est peinte, et ce qu'elle démonterait se verrait.
class _SlowRepository extends DemoOrderRepository {
  _SlowRepository(super.seed);

  @override
  Future<ZResult<List<DemoOrder>>> getAll({ZDataRequest? request}) =>
      Future<ZResult<List<DemoOrder>>>.delayed(
        _latency,
        () => super.getAll(request: request),
      );
}

/// Monte l'écran sur une voie, et sait y provoquer une mutation.
class _Bench {
  _Bench(this.lane, {this.seed = _seed});

  final _Lane lane;
  final List<DemoOrder> seed;
  late final DemoOrderRepository repository = _SlowRepository(seed);
  late final ValueNotifier<List<DemoOrder>> items =
      ValueNotifier<List<DemoOrder>>(seed);
  final ZcrudRegistry _registry = buildDemoOrderRegistry();

  /// Références des lignes atteintes par le geste « ping ».
  final List<String> touched = <String>[];

  /// Enregistre [order] à la source, hors de l'écran.
  Future<void> mutate(WidgetTester tester, DemoOrder order) async {
    switch (lane) {
      case _Lane.items:
        items.value = <DemoOrder>[
          for (final o in items.value) o.id == order.id ? order : o,
        ];
      case _Lane.repository || _Lane.source:
        await repository.save(order);
    }
    await _settle(tester);
  }

  Future<void> pump(
    WidgetTester tester, {
    Size size = const Size(800, 600),
    ZRowActionsPresentation presentation = ZRowActionsPresentation.inline,
    ZListQueryPolicy query = const ZListQueryPolicy(
      sort: <ZSort>[ZSort('reference')],
    ),
    ZRowTintBuilder<DemoOrder>? rowColor,
    List<ZListTab>? tabs,
    ZListRenderer renderer = const ZSfDataGridRenderer(),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    addTearDown(repository.dispose);
    addTearDown(items.dispose);

    Widget screen(ZCrudSource<DemoOrder> source) => ZCrudScreen<DemoOrder>(
          title: 'Commandes',
          source: source,
          registry: _registry,
          layout: const ZListDataGridLayout(),
          query: query.copyWith(
            paginationMode: lane == _Lane.source
                ? ZListPaginationMode.backendCursor
                : ZListPaginationMode.inMemory,
          ),
          headerSort: lane == _Lane.source
              ? ZHeaderSortMode.always
              : ZHeaderSortMode.auto,
          rowActionsPresentation: presentation,
          rowColor: rowColor,
          tabs: tabs,
          rowActions: <ZRowAction<DemoOrder>>[
            ZRowAction<DemoOrder>(
              id: 'ping',
              labelKey: 'Relancer',
              icon: Icons.bolt,
              onInvoke: (context, order) => touched.add(order.reference),
            ),
          ],
        );

    await tester.pumpWidget(
      MaterialApp(
        locale: const Locale('fr'),
        localizationsDelegates: const <LocalizationsDelegate<Object?>>[
          ZcrudLocalizationsDelegate(),
          GlobalMaterialLocalizations.delegate,
          GlobalWidgetsLocalizations.delegate,
          GlobalCupertinoLocalizations.delegate,
        ],
        supportedLocales: ZcrudLocalizationsDelegate.supportedLocales,
        builder: (context, child) => ZcrudScope(
          acl: const ZAllowAllAcl(),
          listRenderer: renderer,
          child: child!,
        ),
        home: switch (lane) {
          _Lane.items => ValueListenableBuilder<List<DemoOrder>>(
              valueListenable: items,
              builder: (context, rows, _) =>
                  screen(ZCrudSource<DemoOrder>.items(rows)),
            ),
          _Lane.repository || _Lane.source =>
            screen(ZCrudSource<DemoOrder>.repository(repository)),
        },
      ),
    );
    await _settle(tester);
    expect(find.byType(SfDataGrid), findsOneWidget);
  }
}

/// Peint l'image qui SUIT le geste, puis laisse la source répondre.
///
/// `pumpAndSettle` seul avance l'horloge avant de peindre : la réponse
/// arriverait avant la première image, et un indicateur de chargement qui
/// démonterait la grille passerait inaperçu.
Future<void> _settle(WidgetTester tester) async {
  // Deux images sans avancer l'horloge : le signal d'une mutation n'atteint
  // l'écran qu'au tour suivant.
  await tester.pump();
  await tester.pump();
  await tester.pump(_latency * 2);
  await tester.pumpAndSettle();
}

List<String> _references(WidgetTester tester) =>
    paintedTopDown(tester, 'CMD-');

Future<void> _tapHeader(WidgetTester tester, String header) async {
  await tester.tap(find.text(header));
  await _settle(tester);
}

/// Ouvre la recherche de l'écran et lui donne le focus, UNE fois.
Future<void> _openSearch(WidgetTester tester) async {
  await tester.tap(
    find.descendant(
      of: find.byType(AppBar),
      matching: find.byIcon(Icons.search),
    ),
  );
  await _settle(tester);
  await tester.showKeyboard(_searchField);
  await _settle(tester);
}

final Finder _searchField = find.descendant(
  of: find.byType(AppBar),
  matching: find.byType(EditableText),
);

/// Frappe [text] lettre à lettre, par le clavier déjà ouvert.
///
/// Jamais `tester.enterText` : il REDONNE le focus au champ avant chaque
/// saisie, et masquerait donc un focus perdu.
Future<void> _type(WidgetTester tester, String text) async {
  for (var i = 1; i <= text.length; i++) {
    tester.testTextInput.enterText(text.substring(0, i));
    await _settle(tester);
    final field = tester.widget<EditableText>(_searchField);
    expect(field.focusNode.hasFocus, isTrue,
        reason: 'focus perdu après « ${text.substring(0, i)} »');
    expect(field.controller.text, text.substring(0, i));
  }
}

/// Fait défiler la grille de [distance] vers la fin, en vérifiant qu'elle a
/// réellement défilé : sans cela, le test ne mesurerait rien.
Future<void> _scrollBy(WidgetTester tester, double distance) async {
  final reference = find.text('Référence');
  final before = tester.getTopLeft(reference).dx;
  await tester.drag(find.byType(SfDataGrid), Offset(-distance, 0));
  await _settle(tester);
  if (reference.evaluate().isNotEmpty) {
    expect(tester.getTopLeft(reference).dx, lessThan(before));
  }
}

Future<void> _tapPage(WidgetTester tester, String page) async {
  await tester.tap(
    find.descendant(of: find.byType(SfDataPager), matching: find.text(page)),
  );
  await _settle(tester);
}

/// Position de défilement de la grille dans le sens [direction].
double _gridOffset(WidgetTester tester, AxisDirection direction) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: find.byType(SfDataGrid),
        matching: find.byType(Scrollable),
      ),
    )
    .firstWhere((s) => s.axisDirection == direction)
    .position
    .pixels;

void main() {
  for (final lane in _Lane.values) {
    group('voie ${lane.name}', () {
      testWidgets('clic d\'en-tête : lignes réordonnées, flèche, tri par défaut '
          'au troisième clic', (tester) async {
        await _Bench(lane).pump(tester);
        const byDefault = <String>['CMD-1', 'CMD-2', 'CMD-3'];
        expect(_references(tester), byDefault);
        expect(find.byIcon(Icons.arrow_upward), findsNothing);

        // Par client : Atlas (2), Boréal (1), Cèdre (3).
        await _tapHeader(tester, 'Client');
        expect(_references(tester), <String>['CMD-2', 'CMD-1', 'CMD-3']);
        final arrow = tester.getCenter(find.byIcon(Icons.arrow_upward));
        final header = tester.getRect(find.text('Client'));
        expect((arrow.dy - header.center.dy).abs(), lessThan(24));
        expect(arrow.dx, greaterThan(header.right - 1));

        await _tapHeader(tester, 'Client');
        expect(_references(tester), <String>['CMD-3', 'CMD-1', 'CMD-2']);
        expect(find.byIcon(Icons.arrow_upward), findsOneWidget);

        await _tapHeader(tester, 'Client');
        expect(_references(tester), byDefault);
        expect(find.byIcon(Icons.arrow_upward), findsNothing);
      });

      testWidgets('clic sur la colonne DÉJÀ ordonnée par défaut : la flèche '
          'paraît, l\'ordre ne bouge pas', (tester) async {
        await _Bench(lane).pump(tester);
        await _tapHeader(tester, 'Référence');
        expect(_references(tester), <String>['CMD-1', 'CMD-2', 'CMD-3']);
        expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
      });

      // La voie `items` reconstruit l'onglet rejoint ; une voie dépôt garde le
      // listing d'un onglet déjà ouvert, dont le tri EFFECTIF n'a pas changé.
      testWidgets('un onglet DÉJÀ ouvert montre la flèche du tri demandé '
          'ailleurs, même égal au tri par défaut', (tester) async {
        await _Bench(lane).pump(
          tester,
          tabs: const <ZListTab>[
            ZListTab(labelKey: 'Toutes'),
            ZListTab(
              labelKey: 'Retards',
              baseFilters: <ZFilter>[ZFilter('late', ZFilterOp.eq, true)],
            ),
          ],
        );
        Future<void> openTab(String label) async {
          await tester.tap(find.text(label));
          await _settle(tester);
        }

        await openTab('Retards');
        expect(_references(tester), <String>['CMD-3']);
        await openTab('Toutes');
        await _tapHeader(tester, 'Référence');
        expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
        await openTab('Retards');
        expect(_references(tester), <String>['CMD-3']);
        expect(find.byIcon(Icons.arrow_upward), findsOneWidget);
      });

      testWidgets('après un tri, la recherche garde le focus et reçoit chaque '
          'lettre', (tester) async {
        await _Bench(lane).pump(tester);
        await _tapHeader(tester, 'Client');
        expect(_references(tester), <String>['CMD-2', 'CMD-1', 'CMD-3']);

        await _openSearch(tester);
        await _type(tester, 'boréal');
        expect(_references(tester), <String>['CMD-1']);
      });

      testWidgets('une recherche SANS résultat puis de nouveau fructueuse ne '
          'prend pas le focus', (tester) async {
        await _Bench(lane).pump(tester);
        await _tapHeader(tester, 'Client');
        await _openSearch(tester);
        // « x » démonte la grille (aucun résultat) ; l'effacement la remonte,
        // toujours triée.
        await _type(tester, 'x');
        expect(find.byType(SfDataGrid), findsNothing);
        tester.testTextInput.enterText('');
        await _settle(tester);
        expect(find.byType(SfDataGrid), findsOneWidget);
        await _type(tester, 'atlas');
        expect(_references(tester), <String>['CMD-2']);
      });

      testWidgets('le défilement horizontal survit à un tri et à une mutation',
          (tester) async {
        final bench = _Bench(lane);
        await bench.pump(tester);
        await _scrollBy(tester, 900);
        expect(find.text('Référence'), findsNothing);
        final scrolled = tester.getTopLeft(find.text('Montant')).dx;

        // Par montant : 10 (3), 20 (1), 30 (2).
        await _tapHeader(tester, 'Montant');
        expect(paintedTopDown(tester, '10'), hasLength(1));
        expect(
          tester.getTopLeft(find.text('10')).dy,
          lessThan(tester.getTopLeft(find.text('20')).dy),
        );
        expect(tester.getTopLeft(find.text('Montant')).dx, scrolled);

        await bench.mutate(
          tester,
          const DemoOrder(
            id: 'a',
            reference: 'CMD-1',
            client: 'Boréal $_long',
            status: 'confirmed',
            amount: 99,
          ),
        );
        expect(find.text('99'), findsOneWidget, reason: 'mutation affichée');
        expect(find.text('20'), findsNothing);
        expect(tester.getTopLeft(find.text('Montant')).dx, scrolled);
      });

      testWidgets('recherche depuis la page 3 : première page des résultats, en '
          'haut, défilement horizontal conservé ; une mutation ne déplace rien',
          (tester) async {
        final bench = _Bench(lane, seed: _hundred);
        await bench.pump(
          tester,
          renderer: const ZSfDataGridRenderer(rowsPerPage: 20),
        );
        await _tapPage(tester, '3');
        expect(_references(tester).first, 'CMD-040');
        await tester.drag(find.byType(SfDataGrid), const Offset(0, -300));
        await _settle(tester);
        await _scrollBy(tester, 60);
        final horizontal = _gridOffset(tester, AxisDirection.right);
        final vertical = _gridOffset(tester, AxisDirection.down);
        expect(horizontal, greaterThan(0));
        expect(vertical, greaterThan(100));

        await bench.mutate(
          tester,
          const DemoOrder(
            id: 'o50',
            reference: 'CMD-050 bis',
            client: 'Atlas $_long',
            status: 'confirmed',
            amount: 50,
          ),
        );
        expect(find.text('CMD-050 bis'), findsOneWidget,
            reason: 'mutation affichée, toujours en page 3');
        expect(_gridOffset(tester, AxisDirection.right), horizontal);
        expect(_gridOffset(tester, AxisDirection.down), vertical);

        // Cinquante résultats : la page 3 existe encore, rien d'autre que la
        // demande ne ramène à la première.
        await _openSearch(tester);
        expect(_gridOffset(tester, AxisDirection.down), vertical,
            reason: 'ouvrir la recherche ne demande rien');
        await _type(tester, 'atlas');
        expect(_references(tester).take(2), <String>['CMD-000', 'CMD-002']);
        expect(_gridOffset(tester, AxisDirection.down), 0);
        expect(_gridOffset(tester, AxisDirection.right), horizontal);

        await _tapPage(tester, '2');
        expect(_references(tester).first, 'CMD-040',
            reason: 'le pager repart de la première page');
      });

      testWidgets('inline : le bouton de la ligne exécute le geste sur ELLE',
          (tester) async {
        final bench = _Bench(lane);
        await bench.pump(tester, size: const Size(1600, 600));
        await tester.tap(onRowOf(tester, 'CMD-3', find.byIcon(Icons.bolt)));
        await _settle(tester);
        expect(bench.touched, <String>['CMD-3']);
      });

      testWidgets('menu : le déclencheur ouvre le menu de SA ligne, le geste '
          's\'exécute', (tester) async {
        final bench = _Bench(lane);
        await bench.pump(
          tester,
          size: const Size(1600, 600),
          presentation: ZRowActionsPresentation.menu,
        );
        expect(find.byIcon(Icons.bolt), findsNothing);
        await tester.tap(
          onRowOf(tester, 'CMD-3', find.byType(ZRowActionsTrigger)),
        );
        await _settle(tester);
        await tester.tap(find.text('Relancer'));
        await _settle(tester);
        expect(bench.touched, <String>['CMD-3']);
      });

      testWidgets('à 360 dp, le déclencheur reste à l\'écran quand les '
          'colonnes larges défilent', (tester) async {
        final bench = _Bench(lane);
        await bench.pump(
          tester,
          size: const Size(360, 700),
          presentation: ZRowActionsPresentation.menu,
        );
        void expectTriggersOnScreen() {
          final triggers = find.byType(ZRowActionsTrigger);
          expect(triggers, findsNWidgets(3));
          for (var i = 0; i < 3; i++) {
            final rect = tester.getRect(triggers.at(i));
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(360));
            expect(triggers.at(i).hitTestable(), findsOneWidget);
          }
        }

        expectTriggersOnScreen();
        await _scrollBy(tester, 250);
        expectTriggersOnScreen();
        await tester.tap(find.byType(ZRowActionsTrigger).first);
        await _settle(tester);
        await tester.tap(find.text('Relancer'));
        await _settle(tester);
        expect(bench.touched, <String>['CMD-1']);
      });

      testWidgets('rowColor : le fond de la ligne visée est peint, lui seul',
          (tester) async {
        await _Bench(lane).pump(
          tester,
          size: const Size(1600, 600),
          rowColor: (context, order) =>
              order.late ? const ZRowTint(_tint) : null,
        );
        expect(await paintedBeside(tester, 'CMD-3'), _tint);
        expect(await paintedBeside(tester, 'CMD-1'), isNot(_tint));
      });

      testWidgets('booléen « Oui » / « Non », et « oui » le trouve sous '
          'legacySearch()', (tester) async {
        await _Bench(lane).pump(
          tester,
          size: const Size(1600, 600),
          query: const ZListQueryPolicy.legacySearch(
            sort: <ZSort>[ZSort('reference')],
          ),
        );
        expect(find.text('Oui'), findsOneWidget);
        expect(find.text('Non'), findsNWidgets(2));
        expect(find.text('true'), findsNothing);

        await _openSearch(tester);
        await _type(tester, 'oui');
        expect(_references(tester), <String>['CMD-3']);
      });
    });
  }
}
