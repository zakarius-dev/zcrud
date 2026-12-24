// Copie par appui long : le texte copié est celui de la cellule AFFICHÉE sous
// le doigt, quel que soit l'ordre de la grille.
//
// Syncfusion transmet à `onCellLongPress` l'index de ligne de la grille
// ENTIÈRE : les lignes d'en-tête empilées, puis la ligne d'en-tête des
// colonnes, puis les données dans l'ordre PEINT (tri appliqué, page courante).
// Une copie qui relirait les lignes dans l'ordre d'origine de la source, ou
// qui ne retirerait que la ligne d'en-tête des colonnes, copierait la cellule
// d'une AUTRE ligne que celle appuyée.
//
// Les appuis sont de vrais gestes (`tester.longPress`) : l'index de ligne est
// donc celui que Syncfusion calcule lui-même, pas une valeur supposée par le
// test.
//
// Familles gardées, chacune prouvée rouge par mutation du site de production :
// 1. tri local descendant : chaque ligne affichée copie son propre texte ;
// 2. en-têtes empilés (avec tri) : même vérification, et un appui sur un
//    en-tête ne copie rien ;
// 3. pagination, page 2 triée : même vérification ;
// 4. tri d'en-tête délégué : la copie suit l'ordre reçu de l'hôte ;
// 5. TÉMOIN : sans tri, sans en-tête empilé ni pager, la copie suit l'ordre
//    d'origine, comme avant.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

void main() {
  const fields = <ZFieldSpec>[
    ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'Nom'),
    ZFieldSpec(name: 'city', type: EditionFieldType.text, label: 'Ville'),
  ];
  // Noms dans l'ordre alphabétique : un tri descendant inverse donc l'ordre
  // d'origine, et toute ligne autre que celle du milieu change de position.
  const rows = <ZListRow>[
    ZListRow(id: '1', cells: {'name': 'Alice', 'city': 'Lomé'}),
    ZListRow(id: '2', cells: {'name': 'Bob', 'city': 'Kara'}),
    ZListRow(id: '3', cells: {'name': 'Chloé', 'city': 'Sokodé'}),
    ZListRow(id: '4', cells: {'name': 'David', 'city': 'Atakpamé'}),
    ZListRow(id: '5', cells: {'name': 'Eve', 'city': 'Kpalimé'}),
  ];
  final request = ZListRenderRequest.fromSchema(fields, rows);

  const stackedHeaders = <List<ZSfStackedHeader>>[
    <ZSfStackedHeader>[
      ZSfStackedHeader(
        labelKey: 'Identité',
        columnNames: <String>['name', 'city'],
      ),
    ],
  ];

  Widget frameWith(ZSfDataGridRenderer renderer) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => SizedBox(
            width: 800,
            height: 600,
            child: renderer.build(context, request),
          ),
        ),
      ),
    );
  }

  SfDataGrid gridOf(WidgetTester tester) =>
      tester.widget<SfDataGrid>(find.byType(SfDataGrid));

  /// Texte d'une cellule construite par `buildRow` (le widget peint).
  String textOf(Widget widget) {
    var current = widget;
    while (true) {
      if (current is Text) return current.data ?? '';
      if (current is Container) {
        final child = current.child;
        if (child == null) return '';
        current = child;
        continue;
      }
      return '';
    }
  }

  /// Noms **dans l'ordre où la grille les peint** (`effectiveRows` : tri et
  /// page appliqués).
  List<String> paintedNames(WidgetTester tester) {
    final source = gridOf(tester).source;
    return <String>[
      for (final row in source.effectiveRows)
        textOf(source.buildRow(row)!.cells.first),
    ];
  }

  Future<void> sortByNameDescending(WidgetTester tester) async {
    final source = gridOf(tester).source;
    source.sortedColumns
      ..clear()
      ..add(
        const SortColumnDetails(
          name: 'name',
          sortDirection: DataGridSortDirection.descending,
        ),
      );
    await source.sort();
    await tester.pumpAndSettle();
  }

  late List<String> copied;

  setUp(() {
    copied = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'Clipboard.setData') {
            copied.add(
              (call.arguments as Map<Object?, Object?>)['text'] as String,
            );
          }
          return null;
        });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
  });

  /// Appui long RÉEL sur le texte [text] tel qu'il est peint dans la grille.
  Future<void> longPressText(WidgetTester tester, String text) async {
    final target = find.descendant(
      of: find.byType(SfDataGrid),
      matching: find.text(text),
    );
    expect(target, findsOneWidget, reason: '« $text » doit être peint');
    await tester.longPress(target);
    await tester.pumpAndSettle();
  }

  /// Appuie successivement sur chaque nom [names] et rend ce qui a été copié.
  Future<List<String>> copyEach(
    WidgetTester tester,
    List<String> names,
  ) async {
    copied.clear();
    for (final name in names) {
      await longPressText(tester, name);
    }
    return List<String>.of(copied);
  }

  // ─────────────────────────── 1. TRI LOCAL ───────────────────────────
  group('tri local descendant', () {
    testWidgets('la première ligne affichée copie SON texte, pas celui de la '
        'première ligne d\'origine', (tester) async {
      await tester.pumpWidget(
        frameWith(const ZSfDataGridRenderer(copyCellOnLongPress: true)),
      );
      await tester.pumpAndSettle();
      await sortByNameDescending(tester);

      final painted = paintedNames(tester);
      expect(
        painted,
        equals(<String>['Eve', 'David', 'Chloé', 'Bob', 'Alice']),
        reason: 'le tri descendant est bien appliqué à l\'écran',
      );

      await longPressText(tester, 'Eve');
      expect(
        copied,
        equals(<String>['Eve']),
        reason: 'la première ligne affichée est « Eve » : c\'est elle que '
            'l\'utilisateur a appuyée',
      );

      // Toutes les lignes, dans l'ordre affiché : chacune copie son texte.
      expect(await copyEach(tester, painted), equals(painted));
    });

    testWidgets('une autre colonne de la ligne affichée copie la cellule de '
        'CETTE ligne', (tester) async {
      await tester.pumpWidget(
        frameWith(const ZSfDataGridRenderer(copyCellOnLongPress: true)),
      );
      await tester.pumpAndSettle();
      await sortByNameDescending(tester);

      // « Kpalimé » est la ville d'Eve, première ligne affichée ; la première
      // ligne d'origine habite « Lomé ».
      await longPressText(tester, 'Kpalimé');
      expect(copied, equals(<String>['Kpalimé']));
    });
  });

  // ─────────────────────── 2. EN-TÊTES EMPILÉS ───────────────────────
  group('en-têtes empilés présents', () {
    testWidgets('la première ligne affichée (triée) copie son texte',
        (tester) async {
      await tester.pumpWidget(
        frameWith(
          const ZSfDataGridRenderer(
            copyCellOnLongPress: true,
            stackedHeaders: stackedHeaders,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(gridOf(tester).stackedHeaderRows.length, equals(1));
      await sortByNameDescending(tester);

      final painted = paintedNames(tester);
      expect(
        painted,
        equals(<String>['Eve', 'David', 'Chloé', 'Bob', 'Alice']),
      );

      await longPressText(tester, 'Eve');
      expect(
        copied,
        equals(<String>['Eve']),
        reason: 'la ligne empilée décale les données d\'une ligne de plus : '
            'l\'oublier ferait copier la ligne suivante',
      );
      expect(await copyEach(tester, painted), equals(painted));
    });

    testWidgets('sans tri, chaque ligne copie son texte', (tester) async {
      await tester.pumpWidget(
        frameWith(
          const ZSfDataGridRenderer(
            copyCellOnLongPress: true,
            stackedHeaders: stackedHeaders,
          ),
        ),
      );
      await tester.pumpAndSettle();

      const original = <String>['Alice', 'Bob', 'Chloé', 'David', 'Eve'];
      expect(paintedNames(tester), equals(original));
      expect(await copyEach(tester, original), equals(original));
    });

    testWidgets('un appui sur un en-tête (de colonne ou empilé) ne copie rien',
        (tester) async {
      await tester.pumpWidget(
        frameWith(
          const ZSfDataGridRenderer(
            copyCellOnLongPress: true,
            stackedHeaders: stackedHeaders,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await longPressText(tester, 'Nom');
      await longPressText(tester, 'Ville');
      await longPressText(tester, 'Identité');
      expect(
        copied,
        isEmpty,
        reason: 'un en-tête ne porte aucune donnée : rien ne part au '
            'presse-papiers, et surtout pas une cellule de la première ligne',
      );
      expect(find.byType(SnackBar), findsNothing);
    });
  });

  // ─────────────────────────── 3. PAGINATION ───────────────────────────
  group('pagination', () {
    testWidgets('page 2 triée : chaque ligne affichée copie son texte',
        (tester) async {
      await tester.pumpWidget(
        frameWith(
          const ZSfDataGridRenderer(copyCellOnLongPress: true, rowsPerPage: 2),
        ),
      );
      await tester.pumpAndSettle();
      await gridOf(tester).source.handlePageChange(0, 1);
      await tester.pumpAndSettle();
      await sortByNameDescending(tester);

      final painted = paintedNames(tester);
      expect(
        painted,
        equals(<String>['David', 'Chloé']),
        reason: 'la page 2 porte Chloé et David, triés à l\'envers',
      );

      await longPressText(tester, 'David');
      expect(copied, equals(<String>['David']));
      expect(await copyEach(tester, painted), equals(painted));
    });

    testWidgets('le tri reste appliqué en changeant de page', (tester) async {
      await tester.pumpWidget(
        frameWith(
          const ZSfDataGridRenderer(copyCellOnLongPress: true, rowsPerPage: 2),
        ),
      );
      await tester.pumpAndSettle();
      await sortByNameDescending(tester);
      await gridOf(tester).source.handlePageChange(0, 1);
      await tester.pumpAndSettle();

      final painted = paintedNames(tester);
      expect(painted, equals(<String>['David', 'Chloé']));
      expect(await copyEach(tester, painted), equals(painted));
    });
  });

  // ──────────────────────── 4. TRI D'EN-TÊTE DÉLÉGUÉ ────────────────────────
  group('tri d\'en-tête délégué', () {
    testWidgets('chaque ligne copie son texte, dans l\'ordre REÇU de l\'hôte',
        (tester) async {
      var sorts = const <ZSort>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) => const ZSfDataGridRenderer(
                copyCellOnLongPress: true,
              ).build(
                context,
                // L'hôte réordonne ses lignes dès qu'un tri est demandé :
                // un ordre que ni l'origine ni un tri local ne donneraient.
                sorts.isEmpty
                    ? request
                    : ZListRenderRequest.fromSchema(fields, <ZListRow>[
                        rows[2], rows[4], rows[0], rows[3], rows[1], //
                      ]),
                interaction: ZListInteraction(
                  sorts: sorts,
                  onSortChanged: (value) => setState(() => sorts = value),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Nom'));
      await tester.pumpAndSettle();

      const received = <String>['Chloé', 'Eve', 'Alice', 'David', 'Bob'];
      expect(sorts, const <ZSort>[ZSort('name')]);
      expect(paintedNames(tester), received);
      expect(await copyEach(tester, received), received);
      await longPressText(tester, 'Sokodé');
      expect(copied.last, 'Sokodé');

      // L'appui long sur l'en-tête triable ne copie rien et ne trie pas.
      copied.clear();
      await longPressText(tester, 'Nom');
      expect(copied, isEmpty);
      expect(sorts, const <ZSort>[ZSort('name')]);
    });
  });

  // ─────────────────────────────── 5. TÉMOIN ───────────────────────────────
  group('TÉMOIN : ni tri, ni en-tête empilé, ni pager', () {
    testWidgets('chaque ligne copie son texte, dans l\'ordre d\'origine',
        (tester) async {
      await tester.pumpWidget(
        frameWith(const ZSfDataGridRenderer(copyCellOnLongPress: true)),
      );
      await tester.pumpAndSettle();

      const original = <String>['Alice', 'Bob', 'Chloé', 'David', 'Eve'];
      expect(paintedNames(tester), equals(original));
      expect(await copyEach(tester, original), equals(original));

      // L'en-tête de colonne ne copie toujours rien.
      copied.clear();
      await longPressText(tester, 'Nom');
      expect(copied, isEmpty);
    });
  });
}
