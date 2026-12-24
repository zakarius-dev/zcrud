// Une demande NOUVELLE (`ZListInteraction.queryKey`, ou tri reçu) ramène la
// grille au début ; une mutation, un rafraîchissement, une page suivante ne
// déplacent rien.
//
// Défaut tenu à distance : les lignes restant en place pendant une relecture,
// la grille n'est plus démontée entre deux demandes. Une recherche lancée
// depuis la page 3 montrait donc la page 3 de ses résultats — ou la dernière —,
// défilée là où l'usager avait laissé la précédente.
//
// Mesuré sur les textes à l'écran et les positions de défilement, jamais sur
// l'état de la source.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

final List<ZListColumn> _columns = <ZListColumn>[
  for (var i = 0; i < 8; i++)
    ZListColumn(
      name: 'c$i',
      header: 'Colonne $i',
      type: EditionFieldType.text,
      order: i,
      width: 300,
      format: (value) => '$value',
    ),
];

List<ZListRow> _rows(int count, String prefix) => <ZListRow>[
      for (var i = 0; i < count; i++)
        ZListRow(
          id: 'r$i',
          cells: <String, Object?>{
            for (var c = 0; c < 8; c++) 'c$c': '$prefix$i/$c',
          },
        ),
    ];

class _Host extends StatefulWidget {
  const _Host({this.rowsPerPage});

  final int? rowsPerPage;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Object? queryKey = const ZDataRequest();
  List<ZSort> sorts = const <ZSort>[];
  List<ZListRow> rows = _rows(100, 'v');
  Set<String> selected = const <String>{};

  void update(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) =>
      ZSfDataGridRenderer(rowsPerPage: widget.rowsPerPage).build(
        context,
        ZListRenderRequest(columns: _columns, rows: rows),
        interaction: ZListInteraction(
          mode: ZListSelectionMode.multiple,
          selectedIds: selected,
          onSelectionChanged: (_) {},
          sorts: sorts,
          onSortChanged: (_) {},
          queryKey: queryKey,
        ),
      );
}

Future<_HostState> _mount(WidgetTester tester, {int? rowsPerPage}) async {
  tester.view.physicalSize = const Size(900, 600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: TargetPlatform.android),
      home: Scaffold(body: _Host(rowsPerPage: rowsPerPage)),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state<_HostState>(find.byType(_Host));
}

Future<void> _tapPage(WidgetTester tester, String page) async {
  await tester.tap(
    find.descendant(of: find.byType(SfDataPager), matching: find.text(page)),
  );
  await tester.pumpAndSettle();
}

double _offset(WidgetTester tester, AxisDirection direction) => tester
    .stateList<ScrollableState>(
      find.descendant(
        of: find.byType(SfDataGrid),
        matching: find.byType(Scrollable),
      ),
    )
    .firstWhere((s) => s.axisDirection == direction)
    .position
    .pixels;

double _vertical(WidgetTester tester) => _offset(tester, AxisDirection.down);
double _horizontal(WidgetTester tester) => _offset(tester, AxisDirection.right);

/// Fait défiler la grille par gestes, dans les deux sens.
Future<void> _scroll(WidgetTester tester) async {
  await tester.drag(find.byType(SfDataGrid), const Offset(0, -260));
  await tester.pumpAndSettle();
  await tester.drag(find.byType(SfDataGrid), const Offset(-120, 0));
  await tester.pumpAndSettle();
  expect(_vertical(tester), greaterThan(100), reason: 'réellement défilée');
  expect(_horizontal(tester), greaterThan(50), reason: 'réellement défilée');
}

const _search = ZDataRequest(search: 'v');

void main() {
  group('avec pager', () {
    for (final (label, count) in <(String, int)>[
      ('autant de pages', 100),
      ('moins de pages que la page courante', 40),
      ('une seule page', 5),
    ]) {
      testWidgets('demande nouvelle depuis la page 3, $label : page 1 dès la '
          'première image, haut, défilement horizontal conservé',
          (tester) async {
        final host = await _mount(tester, rowsPerPage: 20);
        await _tapPage(tester, '3');
        await _scroll(tester);
        final horizontal = _horizontal(tester);
        expect(find.text('v0/1'), findsNothing);

        host.update(() {
          host.queryKey = _search;
          host.rows = _rows(count, 'n');
        });
        await tester.pump();
        for (final page in <int>[1, 2, 3, 4]) {
          for (var i = page * 20; i < (page + 1) * 20; i++) {
            expect(find.text('n$i/1'), findsNothing,
                reason: 'jamais une image d\'une autre page');
          }
        }
        await tester.pumpAndSettle();

        expect(find.text('n0/1'), findsOneWidget);
        expect(_vertical(tester), 0);
        expect(_horizontal(tester), horizontal);

        // Le pager est bien revenu lui aussi : il sait repartir.
        if (count > 20) {
          await _tapPage(tester, '2');
          expect(find.text('n20/1'), findsOneWidget);
          await _tapPage(tester, '1');
          expect(find.text('n0/1'), findsOneWidget);
        }
      });
    }

    testWidgets('mutation ou rafraîchissement — clé ÉGALE, lignes changées : '
        'ni la page ni les défilements ne bougent', (tester) async {
      final host = await _mount(tester, rowsPerPage: 20);
      await _tapPage(tester, '3');
      await _scroll(tester);
      final before = (_vertical(tester), _horizontal(tester));

      host.update(() {
        host.queryKey = ZDataRequest(sorts: List<ZSort>.empty());
        host.rows = _rows(101, 'm');
      });
      await tester.pumpAndSettle();

      expect((_vertical(tester), _horizontal(tester)), before);
      expect(find.text('m50/1'), findsOneWidget, reason: 'page 3, relue');
    });

    testWidgets('clé non déclarée : la grille ne devine pas une demande à ses '
        'lignes', (tester) async {
      final host = await _mount(tester, rowsPerPage: 20);
      host.update(() => host.queryKey = null);
      await tester.pumpAndSettle();
      await _tapPage(tester, '3');
      host.update(() => host.rows = _rows(100, 'm'));
      await tester.pumpAndSettle();
      expect(find.text('m40/1'), findsOneWidget);
    });

    testWidgets('la sélection se réapplique aux lignes de la page retrouvée',
        (tester) async {
      final host = await _mount(tester, rowsPerPage: 20);
      host.update(() => host.selected = const <String>{'r1'});
      await _tapPage(tester, '3');
      host.update(() => host.queryKey = _search);
      await tester.pumpAndSettle();
      final controller =
          tester.widget<SfDataGrid>(find.byType(SfDataGrid)).controller!;
      expect(
        <Object?>[for (final r in controller.selectedRows) r.getCells().first.value],
        <String>['v1/0'],
      );
    });
  });

  group('sans pager', () {
    testWidgets('une demande nouvelle remonte en haut, le défilement '
        'horizontal est conservé', (tester) async {
      final host = await _mount(tester);
      await _scroll(tester);
      final horizontal = _horizontal(tester);
      host.update(() {
        host.queryKey = _search;
        host.rows = _rows(60, 'n');
      });
      await tester.pumpAndSettle();
      expect(_vertical(tester), 0);
      expect(find.text('n0/1'), findsOneWidget);
      expect(_horizontal(tester), horizontal);
    });

    testWidgets('un tri reçu aussi, même sans clé', (tester) async {
      final host = await _mount(tester);
      host.update(() => host.queryKey = null);
      await _scroll(tester);
      host.update(() => host.sorts = const <ZSort>[ZSort('c1')]);
      await tester.pumpAndSettle();
      expect(_vertical(tester), 0);
    });

    testWidgets('une page suivante ajoutée sous la même clé laisse l\'usager où '
        'il est', (tester) async {
      final host = await _mount(tester);
      await _scroll(tester);
      final vertical = _vertical(tester);
      host.update(() => host.rows = _rows(140, 'v'));
      await tester.pumpAndSettle();
      expect(_vertical(tester), vertical);
    });
  });

  // Dernier du fichier À DESSEIN : le défaut qu'il tient à distance laisse levé
  // un drapeau GLOBAL de Syncfusion, qui figerait les pagers des tests suivants.
  testWidgets('demande nouvelle alors que la page 1 est affichée : le pager '
      'navigue encore', (tester) async {
    final host = await _mount(tester, rowsPerPage: 20);
    host.update(() => host.queryKey = _search);
    await tester.pumpAndSettle();
    await _tapPage(tester, '2');
    expect(find.text('v20/1'), findsOneWidget);
  });
}
