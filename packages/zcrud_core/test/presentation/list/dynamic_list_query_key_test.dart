// `DynamicList.queryKey` : une demande NOUVELLE ramène la liste en haut, tout
// le reste la laisse où elle est.
//
// Défaut tenu à distance : les lignes restant en place pendant une relecture,
// la vue n'est plus démontée entre deux demandes — elle gardait donc son
// défilement, et les premiers résultats d'une recherche restaient hors écran.
//
// Mesuré sur la position des tuiles à l'écran, après un défilement par geste.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

class _Capture extends ZListRenderer {
  ZListInteraction? interaction;
  int calls = 0;

  @override
  Widget build(
    BuildContext context,
    ZListRenderRequest request, {
    ZListInteraction? interaction,
  }) {
    calls++;
    this.interaction = interaction;
    return const SizedBox();
  }
}

const _fields = <ZFieldSpec>[
  ZFieldSpec(name: 'name', type: EditionFieldType.text),
];

List<ZListRow> _rows(int count, [String prefix = 'ligne']) => <ZListRow>[
      for (var i = 0; i < count; i++)
        ZListRow(id: '$i', cells: <String, Object?>{'name': '$prefix $i'}),
    ];

/// Tuile qui porte elle-même un défilement : le retour en haut vise la liste,
/// jamais l'une d'elles.
Widget _tile(BuildContext context, ZListRow row, List<ZListColumn> columns) =>
    SizedBox(
      height: 100,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(width: 2000, child: Text('${row.cells['name']}')),
      ),
    );

class _Host extends StatefulWidget {
  const _Host({required this.layout, required this.interactive});

  final ZListLayout layout;
  final bool interactive;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  Object? queryKey = 'a';
  List<ZListRow> rows = _rows(60);

  void update(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) => DynamicList<ZEntity>(
        fields: _fields,
        state: ZListReady(rows),
        layout: widget.layout,
        rowActions: widget.interactive ? const <ZRowAction<ZEntity>>[] : null,
        queryKey: queryKey,
      );
}

double _offset(WidgetTester tester) => tester
    .stateList<ScrollableState>(find.byType(Scrollable))
    .firstWhere((s) => s.axisDirection == AxisDirection.down)
    .position
    .pixels;

class _Child implements ZEntity {
  const _Child(this.id, this.name);
  @override
  final String id;
  final String name;
  @override
  bool get isEphemeral => false;
}

/// Soixante enfants d'un même parent, cherchés par la source.
class _Children implements ZRepository<_Child> {
  @override
  Future<ZResult<List<_Child>>> getAll({ZDataRequest? request}) async => Right(
        <_Child>[
          for (var i = 0; i < 60; i++)
            if ('enfant $i'.contains(request?.search ?? ''))
              _Child('$i', 'enfant $i'),
        ],
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  testWidgets('ZSubListScreen : la recherche remonte en haut', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ZSubListScreen<_Child>(
          repository: _Children(),
          schema: _fields,
          parentField: 'parent',
          parentId: 'p',
          toRow: (child) => ZListRow(
            id: child.id,
            cells: <String, Object?>{'name': child.name},
          ),
          layout: const ZListBuilderLayout(itemBuilder: _tile),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    final list = find.byKey(const ValueKey<String>('zListBuilder'));
    await tester.drag(list, const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('enfant 0'), findsNothing);

    await tester.enterText(
      find.byKey(const ValueKey<String>('zSubListSearch')),
      'enfant',
    );
    await tester.pumpAndSettle();
    expect(find.text('enfant 0'), findsOneWidget);
  });

  group('transmission au renderer', () {
    testWidgets('la clé seule ouvre l\'interaction et y arrive telle quelle',
        (tester) async {
      final renderer = _Capture();
      final key = Object();
      await tester.pumpWidget(Directionality(
        textDirection: TextDirection.ltr,
        child: DynamicList<ZEntity>.rows(
          _fields,
          _rows(1),
          renderer: renderer,
          queryKey: key,
        ),
      ));
      expect(renderer.interaction?.queryKey, same(key));
      expect(renderer.interaction!.mode, ZListSelectionMode.none);
      expect(renderer.interaction!.actionsFor, isNull);
      expect(renderer.interaction!.onSortChanged, isNull);
    });

    test('non déclarée par défaut', () {
      expect(const ZListInteraction().queryKey, isNull);
      expect(DynamicList<ZEntity>.rows(_fields, _rows(1)).queryKey, isNull);
    });
  });

  for (final (label, layout, interactive) in <(String, ZListLayout, bool)>[
    ('builder', const ZListBuilderLayout(itemBuilder: _tile), false),
    ('builder actionnable', const ZListBuilderLayout(itemBuilder: _tile), true),
    (
      'grid',
      const ZListGridLayout(maxCrossAxisExtent: 400, itemBuilder: _tile),
      false,
    ),
  ]) {
    group('vue $label', () {
      Future<_HostState> pump(WidgetTester tester) async {
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: _Host(layout: layout, interactive: interactive),
          ),
        ));
        await tester.drag(find.byType(_Host), const Offset(0, -900));
        await tester.pumpAndSettle();
        expect(_offset(tester), greaterThan(300), reason: 'réellement défilée');
        expect(find.text('ligne 0'), findsNothing);
        return tester.state<_HostState>(find.byType(_Host));
      }

      testWidgets('une demande nouvelle remonte en haut', (tester) async {
        final host = await pump(tester);
        host.update(() {
          host.queryKey = 'b';
          host.rows = _rows(50, 'trouvée');
        });
        await tester.pumpAndSettle();
        expect(_offset(tester), 0);
        expect(find.text('trouvée 0'), findsOneWidget);
      });

      testWidgets('lignes changées sous la MÊME clé, ou clé égale par valeur : '
          'rien ne bouge', (tester) async {
        final host = await pump(tester);
        host.update(() => host.queryKey = const ZDataRequest(search: 'x'));
        await tester.pumpAndSettle();
        await tester.drag(find.byType(_Host), const Offset(0, -900));
        await tester.pumpAndSettle();
        final offset = _offset(tester);
        expect(offset, greaterThan(300));

        host.update(() {
          // Égale, jamais identique.
          host.queryKey = ZDataRequest(search: <String>['x'].single);
          host.rows = _rows(80, 'relue');
        });
        await tester.pumpAndSettle();
        expect(_offset(tester), offset);
      });
    });
  }
}
