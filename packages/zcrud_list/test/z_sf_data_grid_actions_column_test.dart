// Colonne d'ACTIONS DE LIGNE de la grille : largeur DÉRIVÉE du nombre d'actions
// et FIGEAGE en fin de grille.
//
// Le défaut que ces gardes tiennent à distance : créée sans largeur, la colonne
// était dimensionnée par Syncfusion — en largeur automatique, sur la mesure de
// son NOM TECHNIQUE (`__zActions`), sans rapport avec ses boutons de 48 dp — et
// rien ne la figeait, si bien que les actions quittaient l'écran dès que les
// données dépassaient la largeur disponible. Les hôtes compensaient par une
// largeur codée en dur (`'__zActions': ZSfColumnSizing(width: 340, …)`).
//
// Les gardes de géométrie mesurent des RECTANGLES réellement peints et des taps
// réellement reçus, pas la seule configuration passée à `SfDataGrid` : une
// colonne déclarée figée mais hors écran les ferait rougir.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

/// Nom réservé de la colonne d'actions, tel que les hôtes l'écrivent dans
/// `columnSizing`.
const String _actionsColumn = '__zActions';

/// Règle publiée : 48 dp par action, plus 16 dp de marge.
const double _actionExtent = 48;
const double _actionsMargin = 16;

double _derivedWidth(int actionCount) =>
    actionCount * _actionExtent + _actionsMargin;

/// Une icône DISTINCTE par action : un bouton se retrouve par son icône.
const List<IconData> _icons = <IconData>[
  Icons.visibility,
  Icons.edit,
  Icons.copy,
  Icons.history,
  Icons.delete,
  Icons.archive,
  Icons.share,
];

List<ZFieldSpec> _fields(int count) => <ZFieldSpec>[
      for (var c = 0; c < count; c++)
        ZFieldSpec(
          name: 'c$c',
          type: EditionFieldType.text,
          label: 'Colonne $c',
        ),
    ];

String _cellText(int row, int column) => 'valeur assez longue $row-$column';

List<ZListRow> _rows(int columnCount, int rowCount) => <ZListRow>[
      for (var r = 0; r < rowCount; r++)
        ZListRow(
          id: 'r$r',
          cells: <String, Object?>{
            for (var c = 0; c < columnCount; c++) 'c$c': _cellText(r, c),
          },
        ),
    ];

/// Requête dont les données DÉBORDENT largement tout viewport de test en
/// largeur automatique : 12 colonnes d'environ 350 dp.
ZListRenderRequest _wideRequest({int rowCount = 4}) =>
    ZListRenderRequest.fromSchema(_fields(12), _rows(12, rowCount));

/// Interaction portant [count] actions à icône par ligne (ou le nombre rendu
/// par [countFor]) ; chaque invocation est consignée dans [log] sous la forme
/// `a<index>:<id de ligne>`.
ZListInteraction _actions(
  int count,
  List<String> log, {
  int Function(ZListRow row)? countFor,
}) {
  return ZListInteraction(
    actionsFor: (row) => <ZResolvedRowAction>[
      for (var i = 0; i < (countFor?.call(row) ?? count); i++)
        ZResolvedRowAction(
          id: 'a$i',
          labelKey: 'Action $i',
          enabled: true,
          icon: _icons[i],
          onInvoke: () => log.add('a$i:${row.id}'),
        ),
    ],
  );
}

Future<void> _mount(
  WidgetTester tester, {
  required Size surface,
  required ZListRenderRequest request,
  ZSfDataGridRenderer renderer = const ZSfDataGridRenderer(),
  ZListInteraction? interaction,
  TextDirection direction = TextDirection.ltr,
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Directionality(
        textDirection: direction,
        child: Scaffold(
          body: Builder(
            builder: (context) =>
                renderer.build(context, request, interaction: interaction),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

SfDataGrid _grid(WidgetTester tester) =>
    tester.widget<SfDataGrid>(find.byType(SfDataGrid));

GridColumn _column(WidgetTester tester, String name) =>
    _grid(tester).columns.firstWhere((c) => c.columnName == name);

/// Rectangles de TOUS les boutons d'action actuellement construits.
List<Rect> _buttonRects(WidgetTester tester) => <Rect>[
      for (final element in find.byType(IconButton).evaluate())
        tester.getRect(find.byWidget(element.widget)),
    ];

/// Bouton de l'action [actionIndex] sur la ligne [row], retrouvée par sa
/// position VERTICALE (celle d'une cellule de données de la même ligne) : la
/// garde vérifie ainsi que le tap atteint le geste de SA ligne.
Finder _buttonOf(WidgetTester tester, int actionIndex, int row) {
  final rowY = tester
      .getCenter(find.textContaining('valeur assez longue $row-').first)
      .dy;
  for (final element in find.byIcon(_icons[actionIndex]).evaluate()) {
    final icon = find.byWidget(element.widget);
    if ((tester.getCenter(icon).dy - rowY).abs() < 1) {
      return find.ancestor(of: icon, matching: find.byType(IconButton));
    }
  }
  return find.byKey(ValueKey<String>('aucun bouton a$actionIndex ligne $row'));
}

/// Nombre de `LayoutBuilder` au-dessus de la grille : sert à vérifier que le
/// renderer n'en interpose un QUE lorsque le figeage est envisageable.
int _layoutBuildersAbove(WidgetTester tester) => find
    .ancestor(
      of: find.byType(SfDataGrid),
      matching: find.byType(LayoutBuilder),
    )
    .evaluate()
    .length;

void main() {
  // ─────────────────── 1. GÉOMÉTRIE : gestes dans le viewport ───────────────
  group('géométrie : les gestes restent dans le viewport et se tapent', () {
    for (final direction in TextDirection.values) {
      for (final width in <double>[1400, 800]) {
        testWidgets(
            '$width dp, ${direction.name} : chaque bouton est à l\'écran côté '
            'fin, avant et après défilement horizontal', (tester) async {
          const actionCount = 5;
          const rowCount = 4;
          final log = <String>[];
          await _mount(
            tester,
            surface: Size(width, 900),
            request: _wideRequest(rowCount: rowCount),
            interaction: _actions(actionCount, log),
            direction: direction,
          );
          expect(tester.takeException(), isNull);

          // Précondition : les données débordent réellement — sans figeage,
          // la dernière colonne serait hors écran.
          final contentWidth = _grid(tester)
              .columns
              .fold<double>(0, (sum, c) => sum + c.actualWidth);
          expect(contentWidth, greaterThan(width * 2));

          final paneWidth = _derivedWidth(actionCount);
          void expectButtonsPinned() {
            final rects = _buttonRects(tester);
            expect(rects, hasLength(rowCount * actionCount),
                reason: 'un bouton hors viewport n\'est pas construit');
            for (final rect in rects) {
              expect(rect.width, _actionExtent);
              if (direction == TextDirection.ltr) {
                expect(rect.left, greaterThanOrEqualTo(width - paneWidth));
                expect(rect.right, lessThanOrEqualTo(width));
              } else {
                expect(rect.left, greaterThanOrEqualTo(0));
                expect(rect.right, lessThanOrEqualTo(paneWidth));
              }
            }
          }

          expectButtonsPinned();

          // Un tap atteint le geste de SA ligne.
          for (var i = 0; i < actionCount; i++) {
            await tester.tap(_buttonOf(tester, i, 1));
          }
          await tester.pump();
          expect(log, <String>[
            for (var i = 0; i < actionCount; i++) 'a$i:r1',
          ]);

          // Défilement horizontal vers la fin : la première colonne sort de
          // l'écran, les gestes n'ont pas bougé et se tapent toujours.
          expect(find.text(_cellText(1, 0)), findsOneWidget);
          await tester.drag(
            find.text(_cellText(1, 0)),
            Offset(direction == TextDirection.ltr ? -900 : 900, 0),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expect(find.text(_cellText(1, 0)), findsNothing,
              reason: 'le défilement doit avoir réellement eu lieu');
          expectButtonsPinned();

          log.clear();
          await tester.tap(_buttonOf(tester, actionCount - 1, 2));
          await tester.pump();
          expect(log, <String>['a${actionCount - 1}:r2']);

          expect(_grid(tester).footerFrozenColumnsCount, 1);
          expect(_grid(tester).frozenColumnsCount, 0,
              reason: 'le figeage vise le côté FIN dans les deux sens de '
                  'lecture, jamais le côté début');
        });
      }
    }
  });

  // ───────────── 2. ÉCRAN ÉTROIT : volet borné à la moitié ─────────────────
  group('écran étroit : le volet figé ne prend jamais plus de la moitié', () {
    testWidgets(
        '360 dp, 3 gestes : figée, volet ≤ moitié, données encore visibles',
        (tester) async {
      const width = 360.0;
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(width, 800),
        request: _wideRequest(),
        interaction: _actions(3, log),
      );
      expect(tester.takeException(), isNull);

      final rects = _buttonRects(tester);
      expect(rects, hasLength(4 * 3));
      final paneStart =
          rects.map((r) => r.left).reduce((a, b) => a < b ? a : b);
      expect(paneStart, greaterThanOrEqualTo(width / 2),
          reason: 'les gestes tiennent dans la moitié de fin');
      for (final rect in rects) {
        expect(rect.right, lessThanOrEqualTo(width));
      }
      expect(_column(tester, _actionsColumn).actualWidth,
          lessThanOrEqualTo(width / 2));

      // Une colonne de données reste lisible dans la moitié de début.
      final dataRect = tester.getRect(find.text(_cellText(1, 0)));
      expect(dataRect.left, greaterThanOrEqualTo(0));
      expect(dataRect.left, lessThan(width / 2));

      await tester.tap(_buttonOf(tester, 2, 1));
      await tester.pump();
      expect(log, <String>['a2:r1']);
      expect(_grid(tester).footerFrozenColumnsCount, 1);
    });

    testWidgets(
        '360 dp, 4 gestes : ils ne tiennent pas dans la moitié ⇒ non figée, '
        'la colonne défile avec les données', (tester) async {
      const width = 360.0;
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(width, 800),
        request: _wideRequest(),
        interaction: _actions(4, log),
      );
      expect(tester.takeException(), isNull);
      expect(_derivedWidth(4), greaterThan(width / 2));

      expect(_grid(tester).footerFrozenColumnsCount, 0);
      expect(find.byType(IconButton), findsNothing,
          reason: 'non figée, la colonne est en bout de défilement');
      // Toute la largeur revient aux données.
      expect(tester.getRect(find.text(_cellText(1, 0))).left, lessThan(width));

      // En bout de défilement, les gestes sont là, entiers et tapables.
      await tester.drag(find.text(_cellText(1, 0)), const Offset(-100000, 0));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final rects = _buttonRects(tester);
      expect(rects, hasLength(4 * 4));
      for (final rect in rects) {
        expect(rect.left, greaterThanOrEqualTo(0));
        expect(rect.right, lessThanOrEqualTo(width));
      }
      await tester.tap(_buttonOf(tester, 3, 1));
      await tester.pump();
      expect(log, <String>['a3:r1']);
    });

    testWidgets('la borne est INCLUSE : exactement la moitié fige, un dp de '
        'moins ne fige plus', (tester) async {
      final log = <String>[];
      // 3 gestes ⇒ 160 dp : la moitié exacte de 320 dp.
      await _mount(
        tester,
        surface: const Size(320, 800),
        request: _wideRequest(),
        interaction: _actions(3, log),
      );
      expect(_grid(tester).footerFrozenColumnsCount, 1);

      await _mount(
        tester,
        surface: const Size(318, 800),
        request: _wideRequest(),
        interaction: _actions(3, log),
      );
      expect(_grid(tester).footerFrozenColumnsCount, 0);
      expect(tester.takeException(), isNull);
    });
  });

  // ─────────────────── 3. LARGEUR DÉRIVÉE : n × 48 + marge ─────────────────
  group('largeur dérivée du nombre de gestes', () {
    for (final mode in <ColumnWidthMode>[
      ColumnWidthMode.auto,
      ColumnWidthMode.fill,
      ColumnWidthMode.none,
    ]) {
      for (final actionCount in <int>[1, 3, 7]) {
        testWidgets(
            '$actionCount geste(s), mode ${mode.name} : '
            '$actionCount × 48 + 16, sans débordement', (tester) async {
          final log = <String>[];
          await _mount(
            tester,
            surface: const Size(1400, 900),
            renderer: ZSfDataGridRenderer(columnWidthMode: mode),
            request: ZListRenderRequest.fromSchema(_fields(2), _rows(2, 3)),
            interaction: _actions(actionCount, log),
          );
          expect(tester.takeException(), isNull,
              reason: 'aucun débordement de rendu dans la cellule d\'actions');

          final column = _column(tester, _actionsColumn);
          expect(column.width, _derivedWidth(actionCount));
          expect(column.actualWidth, _derivedWidth(actionCount),
              reason: 'la largeur réellement mise en page est la largeur '
                  'dérivée — ni la mesure du nom technique (mode auto), ni '
                  'une part égale de la largeur (mode fill)');

          // Les boutons de chaque ligne sont entiers et côte à côte.
          final rects = _buttonRects(tester);
          expect(rects, hasLength(3 * actionCount));
          for (final rect in rects) {
            expect(rect.width, _actionExtent);
          }
          final rowRects = <Rect>[
            for (var i = 0; i < actionCount; i++)
              tester.getRect(_buttonOf(tester, i, 0)),
          ];
          final span = rowRects.last.right - rowRects.first.left;
          expect(span, actionCount * _actionExtent);
        });
      }
    }

    testWidgets('la largeur suit les actions quand SEULES les permissions '
        'changent (mêmes données)', (tester) async {
      final log = <String>[];
      final request = ZListRenderRequest.fromSchema(_fields(2), _rows(2, 3));
      await _mount(
        tester,
        surface: const Size(1400, 900),
        request: request,
        interaction: _actions(2, log),
      );
      expect(_column(tester, _actionsColumn).width, _derivedWidth(2));

      // Même requête (valeur égale), résolveur d'actions rafraîchi : 4 gestes.
      await _mount(
        tester,
        surface: const Size(1400, 900),
        request: ZListRenderRequest.fromSchema(_fields(2), _rows(2, 3)),
        interaction: _actions(4, log),
      );
      expect(tester.takeException(), isNull);
      expect(_column(tester, _actionsColumn).width, _derivedWidth(4));
      expect(_column(tester, _actionsColumn).actualWidth, _derivedWidth(4));
      expect(_buttonRects(tester), hasLength(3 * 4));
    });

    testWidgets('aucune ligne ne porte d\'action : la colonne se réduit à sa '
        'marge et n\'est pas figée', (tester) async {
      await _mount(
        tester,
        surface: const Size(1400, 900),
        request: _wideRequest(),
        interaction: ZListInteraction(
          actionsFor: (row) => const <ZResolvedRowAction>[],
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_column(tester, _actionsColumn).width, _derivedWidth(0));
      expect(_grid(tester).footerFrozenColumnsCount, 0,
          reason: 'un volet figé vide n\'aurait rien à garder à l\'écran');
    });

    testWidgets(
        'une action SANS icône (bouton texte, large comme son libellé) : la '
        'largeur n\'est pas dérivée et la colonne n\'est pas figée',
        (tester) async {
      ZListInteraction interaction() => ZListInteraction(
            actionsFor: (row) => <ZResolvedRowAction>[
              ZResolvedRowAction(
                id: 'edit',
                labelKey: 'edit',
                enabled: true,
                icon: Icons.edit,
                onInvoke: () {},
              ),
              // Une seule ligne porte une action sans icône : cela suffit.
              if (row.id == 'r1')
                ZResolvedRowAction(
                  id: 'delete',
                  labelKey: 'delete',
                  enabled: true,
                  onInvoke: () {},
                ),
            ],
          );
      await _mount(
        tester,
        surface: const Size(1400, 900),
        request: ZListRenderRequest.fromSchema(_fields(2), _rows(2, 3)),
        interaction: interaction(),
      );
      expect(_column(tester, _actionsColumn).width.isNaN, isTrue,
          reason: '« n × 48 » sous-dimensionnerait le bouton texte');
      expect(_grid(tester).footerFrozenColumnsCount, 0);
      expect(tester.takeException(), isNull);
      expect(find.widgetWithText(TextButton, 'Delete'), findsOneWidget);

      // Déclarer une largeur reste le moyen de la fixer — et de la figer.
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(
          columnSizing: <String, ZSfColumnSizing>{
            _actionsColumn: ZSfColumnSizing(width: 420),
          },
        ),
        request: ZListRenderRequest.fromSchema(_fields(2), _rows(2, 3)),
        interaction: interaction(),
      );
      expect(tester.takeException(), isNull);
      expect(_column(tester, _actionsColumn).actualWidth, 420);
      expect(_grid(tester).footerFrozenColumnsCount, 1);
    });
  });

  // ─────────────────── 4. LE RÉGLAGE DE L'HÔTE PRIME ───────────────────────
  group('columnSizing de l\'hôte pour la colonne d\'actions', () {
    // La ligne exacte que les hôtes écrivaient pour compenser.
    const hostRenderer = ZSfDataGridRenderer(
      columnSizing: <String, ZSfColumnSizing>{
        _actionsColumn: ZSfColumnSizing(width: 340, minimumWidth: 340),
      },
    );

    testWidgets('une largeur déclarée PRIME sur la largeur dérivée',
        (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: hostRenderer,
        request: _wideRequest(),
        interaction: _actions(2, log),
      );
      expect(tester.takeException(), isNull);
      final column = _column(tester, _actionsColumn);
      expect(column.width, 340);
      expect(column.actualWidth, 340);
      expect(column.minimumWidth, 340);

      // 340 ≤ 700 : figée ; les boutons restent alignés en FIN de cellule.
      expect(_grid(tester).footerFrozenColumnsCount, 1);
      final rects = _buttonRects(tester);
      expect(rects, hasLength(4 * 2));
      for (final rect in rects) {
        expect(rect.left, greaterThanOrEqualTo(1400 - 2 * _actionExtent - 2));
        expect(rect.right, lessThanOrEqualTo(1400));
      }
    });

    testWidgets('cette largeur déclarée gouverne aussi le figeage : 340 dp '
        'sur 360 dp ne sont pas figés', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(360, 800),
        renderer: hostRenderer,
        request: _wideRequest(),
        interaction: _actions(2, log),
      );
      expect(tester.takeException(), isNull);
      expect(_column(tester, _actionsColumn).width, 340);
      expect(_grid(tester).footerFrozenColumnsCount, 0,
          reason: 'un volet figé de 340 dp ne laisserait que 20 dp aux '
              'données');
    });

    testWidgets('un MODE de largeur déclaré seul écarte la dérivation',
        (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(
          columnWidthMode: ColumnWidthMode.none,
          columnSizing: <String, ZSfColumnSizing>{
            _actionsColumn: ZSfColumnSizing(widthMode: ColumnWidthMode.fill),
          },
        ),
        request: ZListRenderRequest.fromSchema(_fields(2), _rows(2, 3)),
        interaction: _actions(2, log),
      );
      expect(tester.takeException(), isNull);
      final column = _column(tester, _actionsColumn);
      expect(column.width.isNaN, isTrue);
      expect(column.columnWidthMode, ColumnWidthMode.fill);
      expect(column.actualWidth, greaterThan(_derivedWidth(2)),
          reason: 'la colonne remplit l\'espace restant, comme demandé');
      expect(_grid(tester).footerFrozenColumnsCount, 0,
          reason: 'largeur inconnue avant la mise en page : pas de figeage');
    });

    testWidgets('un MINIMUM déclaré borne la largeur dérivée, et compte dans '
        'le budget du figeage', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(360, 800),
        renderer: const ZSfDataGridRenderer(
          columnSizing: <String, ZSfColumnSizing>{
            _actionsColumn: ZSfColumnSizing(minimumWidth: 340),
          },
        ),
        request: _wideRequest(),
        interaction: _actions(1, log),
      );
      expect(tester.takeException(), isNull);
      // 1 geste ⇒ 64 dp dérivés, relevés à 340 par le minimum de l'hôte.
      final column = _column(tester, _actionsColumn);
      expect(column.width, 340);
      expect(column.actualWidth, 340);
      expect(_grid(tester).footerFrozenColumnsCount, 0);
    });

    testWidgets('un MAXIMUM déclaré plafonne la largeur dérivée, et compte '
        'dans le budget du figeage', (tester) async {
      final log = <String>[];
      // 3 gestes ⇒ 160 dp dérivés. À 310 dp de large, la moitié vaut 155 dp :
      // 160 ne tiendrait pas, le plafond de 150 dp tient.
      await _mount(
        tester,
        surface: const Size(310, 800),
        renderer: const ZSfDataGridRenderer(
          columnSizing: <String, ZSfColumnSizing>{
            _actionsColumn: ZSfColumnSizing(maximumWidth: 150),
          },
        ),
        request: _wideRequest(),
        interaction: _actions(3, log),
      );
      expect(tester.takeException(), isNull);
      final column = _column(tester, _actionsColumn);
      expect(column.width, 150);
      expect(column.actualWidth, 150);
      expect(_grid(tester).footerFrozenColumnsCount, 1);
    });
  });

  // ────────────────────── 5. freezeActionsColumn: false ─────────────────────
  group('figeage désactivable et contre-témoins', () {
    testWidgets('freezeActionsColumn: false ⇒ aucune colonne figée, largeur '
        'toujours dérivée', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        request: _wideRequest(),
      );
      final baseline = _layoutBuildersAbove(tester);

      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(freezeActionsColumn: false),
        request: _wideRequest(),
        interaction: _actions(3, log),
      );
      expect(tester.takeException(), isNull);
      expect(_grid(tester).footerFrozenColumnsCount, 0);
      expect(_grid(tester).frozenColumnsCount, 0);
      expect(_column(tester, _actionsColumn).width, _derivedWidth(3));
      expect(find.byType(IconButton), findsNothing,
          reason: 'non figée et données larges : la colonne est hors écran');
      expect(_layoutBuildersAbove(tester), baseline,
          reason: 'aucun LayoutBuilder interposé quand rien ne peut être figé');
    });

    testWidgets('CONTRE-TÉMOIN : sans action de ligne, rien n\'est figé et '
        'l\'arbre est celui d\'une grille nue ; avec, un seul LayoutBuilder '
        's\'interpose', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        request: _wideRequest(),
      );
      expect(_grid(tester).footerFrozenColumnsCount, 0);
      expect(_grid(tester).columns, hasLength(12));
      final baseline = _layoutBuildersAbove(tester);

      await _mount(
        tester,
        surface: const Size(1400, 900),
        request: _wideRequest(),
        interaction: _actions(3, log),
      );
      expect(_grid(tester).footerFrozenColumnsCount, 1);
      expect(_layoutBuildersAbove(tester), baseline + 1);
    });

    testWidgets('une grille réduite à sa colonne d\'actions ne fige rien',
        (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        request: ZListRenderRequest.fromSchema(
          const <ZFieldSpec>[],
          _rows(0, 3),
        ),
        interaction: _actions(2, log),
      );
      expect(tester.takeException(), isNull);
      expect(_grid(tester).columns, hasLength(1));
      expect(_grid(tester).footerFrozenColumnsCount, 0);
    });

    testWidgets('grille NON bornée en largeur : pas de viewport contre lequel '
        'figer', (tester) async {
      final log = <String>[];
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(
                height: 500,
                child: Builder(
                  builder: (context) => const ZSfDataGridRenderer().build(
                    context,
                    _wideRequest(),
                    interaction: _actions(3, log),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_grid(tester).footerFrozenColumnsCount, 0);
    });
  });

  // ─────────────────────────── 6. AVEC PAGER ───────────────────────────────
  group('avec pager : largeur et figeage suivent la PAGE COURANTE', () {
    testWidgets('la largeur dérivée suit la page, même sans figeage',
        (tester) async {
      final log = <String>[];
      // Pages d'UNE ligne : la ligne r0 porte 1 geste, les autres 3.
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(
          rowsPerPage: 1,
          freezeActionsColumn: false,
        ),
        request: ZListRenderRequest.fromSchema(_fields(2), _rows(2, 3)),
        interaction: _actions(0, log, countFor: (row) => row.id == 'r0' ? 1 : 3),
      );
      expect(_column(tester, _actionsColumn).width, _derivedWidth(1));

      await _grid(tester).source.handlePageChange(0, 1);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull,
          reason: 'une largeur restée à 1 geste ferait déborder les 3 de la '
              'page 2');
      expect(_column(tester, _actionsColumn).width, _derivedWidth(3));
      expect(_column(tester, _actionsColumn).actualWidth, _derivedWidth(3));

      // Retour en arrière : la largeur REDESCEND.
      await _grid(tester).source.handlePageChange(1, 0);
      await tester.pumpAndSettle();
      expect(_column(tester, _actionsColumn).width, _derivedWidth(1));
    });

    testWidgets('le figeage suit la page, même à largeur déclarée : une page '
        'sans action ne fige rien, la suivante fige', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(
          rowsPerPage: 1,
          columnSizing: <String, ZSfColumnSizing>{
            _actionsColumn: ZSfColumnSizing(width: 200),
          },
        ),
        request: _wideRequest(rowCount: 3),
        interaction: _actions(0, log, countFor: (row) => row.id == 'r0' ? 0 : 2),
      );
      expect(_grid(tester).footerFrozenColumnsCount, 0);

      await _grid(tester).source.handlePageChange(0, 1);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_grid(tester).footerFrozenColumnsCount, 1);
      expect(_buttonRects(tester), hasLength(2));
    });

    // Le passage « rien à figer » → « figée » vient ici des DONNÉES (une page
    // sans geste, la suivante avec). Si le parent de `SfDataGrid` changeait
    // de type à ce moment (un `LayoutBuilder` qui n'apparaîtrait qu'avec des
    // gestes), la grille serait remontée : nouvel état, défilement remis à
    // zéro sous les doigts de l'utilisateur.
    testWidgets('un basculement venu des données ne remonte pas la grille : '
        'son état et son défilement horizontal survivent', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(rowsPerPage: 1),
        request: _wideRequest(rowCount: 3),
        interaction: _actions(0, log, countFor: (row) => row.id == 'r0' ? 0 : 2),
      );
      expect(_grid(tester).footerFrozenColumnsCount, 0);
      final stateBefore = tester.state(find.byType(SfDataGrid));

      await tester.drag(find.text(_cellText(0, 0)), const Offset(-900, 0));
      await tester.pumpAndSettle();
      expect(find.text(_cellText(0, 0)), findsNothing,
          reason: 'le défilement horizontal doit avoir réellement eu lieu');

      await _grid(tester).source.handlePageChange(0, 1);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_grid(tester).footerFrozenColumnsCount, 1);
      expect(_buttonRects(tester), hasLength(2));
      expect(identical(tester.state(find.byType(SfDataGrid)), stateBefore),
          isTrue,
          reason: 'la grille ne doit pas être remontée');
      expect(find.text(_cellText(1, 0)), findsNothing,
          reason: 'le défilement horizontal est conservé');
    });
  });

  // ─────────── 7. COHABITATION : glissement, redimensionnement, # ──────────
  group('le volet figé cohabite avec les autres réglages', () {
    testWidgets('glissement RÉEL d\'une ligne : mêmes actions révélées côté '
        'début, gestes figés intacts sur les autres lignes', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(swipeToRevealActions: true),
        request: _wideRequest(),
        interaction: _actions(3, log),
      );
      expect(_grid(tester).allowSwiping, isTrue);
      expect(_grid(tester).swipeMaxOffset, 3 * 56.0 + 12.0);
      expect(_buttonRects(tester), hasLength(4 * 3));

      final gesture = await tester.startGesture(
        tester.getCenter(find.text(_cellText(1, 0))),
      );
      for (var i = 0; i < 20; i++) {
        await gesture.moveBy(const Offset(10, 0));
        await tester.pump(const Duration(milliseconds: 16));
      }
      await gesture.up();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // Les actions de la ligne glissée sont révélées côté DÉBUT…
      final revealed = _buttonRects(tester)
          .where((rect) => rect.right <= 3 * 56.0 + 12.0)
          .toList();
      expect(revealed, hasLength(3));
      // … et les gestes figés des trois AUTRES lignes sont toujours à l'écran.
      final pinned = _buttonRects(tester)
          .where((rect) =>
              rect.left >= 1400 - _derivedWidth(3) && rect.right <= 1400)
          .toList();
      expect(pinned, hasLength(3 * 3));

      await tester.tapAt(revealed.first.center);
      await tester.pump();
      expect(log, hasLength(1));
      expect(log.single, endsWith(':r1'),
          reason: 'le glissement révèle les actions de SA ligne');
      expect(_grid(tester).footerFrozenColumnsCount, 1);
    });

    testWidgets('redimensionnement : la largeur choisie par l\'utilisateur '
        'gouverne le figeage, sans recréer la source', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(allowColumnResizing: true),
        request: _wideRequest(),
        interaction: _actions(3, log),
      );
      final sourceBefore = _grid(tester).source;
      expect(_grid(tester).footerFrozenColumnsCount, 1);

      // Colonne de DONNÉES redimensionnée sous le volet figé.
      expect(
        _grid(tester).onColumnResizeUpdate!(
          ColumnResizeUpdateDetails(
            column: _column(tester, 'c0'),
            columnIndex: 0,
            width: 123,
          ),
        ),
        isTrue,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_column(tester, 'c0').actualWidth, 123);
      expect(_grid(tester).footerFrozenColumnsCount, 1);
      expect(_buttonRects(tester), hasLength(4 * 3));

      // Colonne d'ACTIONS élargie au-delà de la moitié : elle n'est plus figée.
      _grid(tester).onColumnResizeUpdate!(
        ColumnResizeUpdateDetails(
          column: _column(tester, _actionsColumn),
          columnIndex: 12,
          width: 800,
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(_column(tester, _actionsColumn).width, 800);
      expect(_grid(tester).footerFrozenColumnsCount, 0);

      // Ramenée sous la moitié : figée de nouveau.
      _grid(tester).onColumnResizeUpdate!(
        ColumnResizeUpdateDetails(
          column: _column(tester, _actionsColumn),
          columnIndex: 12,
          width: 300,
        ),
      );
      await tester.pumpAndSettle();
      expect(_column(tester, _actionsColumn).width, 300);
      expect(_grid(tester).footerFrozenColumnsCount, 1);
      expect(identical(_grid(tester).source, sourceBefore), isTrue);
    });

    testWidgets('colonne d\'ordre en tête, colonne d\'actions figée en fin : '
        'la numérotation reste celle de l\'écran', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(withOrderNumber: true),
        request: _wideRequest(),
        interaction: _actions(2, log),
      );
      expect(tester.takeException(), isNull);
      final columns = _grid(tester).columns;
      expect(columns.first.columnName, ZListOrdinal.columnName);
      expect(columns.last.columnName, _actionsColumn);
      for (final number in <String>['1', '2', '3', '4']) {
        expect(find.text(number), findsOneWidget);
      }
      final rects = _buttonRects(tester);
      expect(rects, hasLength(4 * 2));
      for (final rect in rects) {
        expect(rect.left, greaterThanOrEqualTo(1400 - _derivedWidth(2)));
        expect(rect.right, lessThanOrEqualTo(1400));
      }
    });
  });

  // ───────────────────────────── 8. ACCESSIBILITÉ ──────────────────────────
  group('accessibilité des gestes dans le volet figé', () {
    testWidgets('cible tactile et libellé de bouton INCHANGÉS par le figeage '
        '(AD-13)', (tester) async {
      final log = <String>[];
      // Référence : la même grille, colonne NON figée (peu de colonnes : elle
      // est à l'écran sans défiler).
      await _mount(
        tester,
        surface: const Size(1400, 900),
        renderer: const ZSfDataGridRenderer(freezeActionsColumn: false),
        request: ZListRenderRequest.fromSchema(_fields(2), _rows(2, 4)),
        interaction: _actions(3, log),
      );
      expect(_grid(tester).footerFrozenColumnsCount, 0);
      final reference = tester.getSize(find.byType(IconButton).first);

      await _mount(
        tester,
        surface: const Size(360, 800),
        request: _wideRequest(),
        interaction: _actions(3, log),
      );
      expect(_grid(tester).footerFrozenColumnsCount, 1);
      final buttons = find.byType(IconButton);
      expect(buttons, findsNWidgets(4 * 3));
      for (final element in buttons.evaluate()) {
        final button = find.byWidget(element.widget);
        expect(tester.getSize(button), reference);
        expect(tester.getSize(button).width, 48);
        final semantics = tester.widget<Semantics>(
          find.ancestor(of: button, matching: find.byType(Semantics)).first,
        );
        expect(semantics.properties.button, isTrue);
        expect(semantics.properties.enabled, isTrue);
        expect(semantics.properties.label, startsWith('Action '));
        expect((element.widget as IconButton).tooltip, startsWith('Action '));
      }
    });
  });

  // ──────────────────────────────── 9. TRI ─────────────────────────────────
  group('tri', () {
    // Une colonne Syncfusion est triable par défaut : sans réglage explicite,
    // la colonne de gestes offrirait le geste de tri dès que l'interaction
    // porte `onSortChanged`.
    testWidgets('la colonne de gestes n\'est pas triable ; les colonnes de '
        'données le restent', (tester) async {
      final log = <String>[];
      await _mount(
        tester,
        surface: const Size(1400, 900),
        request: ZListRenderRequest.fromSchema(_fields(2), _rows(2, 3)),
        interaction: _actions(2, log),
      );
      expect(_column(tester, _actionsColumn).allowSorting, isFalse);
      expect(_column(tester, 'c0').allowSorting, isTrue,
          reason: 'contre-témoin : le réglage vise la seule colonne de gestes');
    });
  });
}
