// Texte des cellules de la grille : celui de `ZListColumn.formatRow`, le même
// que celui des exports.
//
// Le format monétaire (`ZColumnOverride.currency`) et le format « avec la
// ligne » (`ZColumnOverride.formatWithRow`) n'ont d'effet qu'à travers
// `formatRow`, seul à recevoir la ligne entière. Une grille qui peindrait
// `format` les rendrait inertes à l'écran, alors que les exports les honorent.
//
// Familles gardées, chacune prouvée rouge par mutation du site de production :
// 1. la PEINTURE d'une colonne monétaire et d'une colonne « avec la ligne » ;
// 2. la VALEUR de cellule Syncfusion, sur laquelle portent son tri local et
//    l'ajustement des largeurs au contenu, est ce même texte ;
// 3. la COPIE d'une cellule rend le texte peint ;
// 4. CONTRE-TÉMOIN : une colonne sans aucun de ces formats est peinte comme
//    avant, par `format`.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

void main() {
  const fields = <ZFieldSpec>[
    ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'Nom'),
    ZFieldSpec(name: 'amount', type: EditionFieldType.number, label: 'Montant'),
    ZFieldSpec(name: 'qty', type: EditionFieldType.number, label: 'Quantité'),
  ];
  // Montants inférieurs à 1 000 : aucun séparateur de milliers n'entre en
  // jeu, la garde ne dépend que de la règle de précédence de `formatRow`.
  // La devise et l'unité vivent dans des champs de la ligne qui ne sont PAS
  // des colonnes : seule une voie qui reçoit la ligne entière peut les lire.
  const rows = <ZListRow>[
    ZListRow(
      id: '1',
      cells: {
        'name': 'Alice',
        'amount': 950,
        'currency': 'EUR',
        'qty': 3,
        'unit': 'kg',
      },
    ),
    // Ligne SANS devise : le repli déclaré (`XOF`) doit s'appliquer, jamais
    // la devise de la ligne précédente.
    ZListRow(
      id: '2',
      cells: {'name': 'Bob', 'amount': 420, 'qty': 7, 'unit': 't'},
    ),
  ];

  String withUnit(Object? raw, Map<String, Object?> row) =>
      '$raw ${row['unit']}';

  final request = ZListRenderRequest.fromSchema(
    fields,
    rows,
    policy: ZColumnPolicy(
      overrides: <String, ZColumnOverride>{
        'amount': const ZColumnOverride(
          currency: ZCurrencyFormat(codeField: 'currency', fallbackCode: 'XOF'),
        ),
        'qty': ZColumnOverride(formatWithRow: withUnit),
      },
    ),
  );

  Widget frameWith(ZSfDataGridRenderer renderer, ZListRenderRequest req) {
    return MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) => SizedBox(
            width: 800,
            height: 600,
            child: renderer.build(context, req),
          ),
        ),
      ),
    );
  }

  SfDataGrid gridOf(WidgetTester tester) =>
      tester.widget<SfDataGrid>(find.byType(SfDataGrid));

  GridColumn columnNamed(WidgetTester tester, String name) =>
      gridOf(tester).columns.firstWhere((c) => c.columnName == name);

  /// Texte porté par une cellule construite par `buildRow` (le widget que
  /// Syncfusion peint réellement).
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

  /// Cellules de données **dans l'ordre où la grille les peint**
  /// (`effectiveRows` : tri appliqué).
  List<List<String>> paintedRows(WidgetTester tester) {
    final source = gridOf(tester).source;
    return <List<String>>[
      for (final row in source.effectiveRows)
        <String>[for (final cell in source.buildRow(row)!.cells) textOf(cell)],
    ];
  }

  /// Valeur que Syncfusion range dans la cellule [columnName] de [row] : celle
  /// que son tri compare et que son ajustement au contenu mesure.
  Object? cellValueOf(DataGridRow row, String columnName) =>
      row.getCells().firstWhere((cell) => cell.columnName == columnName).value;

  // ──────────────────────────── 1. PEINTURE ────────────────────────────
  group('peinture : le format complet de la colonne', () {
    testWidgets(
      'une colonne monétaire et une colonne « avec la ligne » sont peintes '
      'selon leur format',
      (tester) async {
        await tester.pumpWidget(
          frameWith(const ZSfDataGridRenderer(), request),
        );
        await tester.pumpAndSettle();

        expect(
          paintedRows(tester),
          equals(<List<String>>[
            <String>['Alice', '950 EUR', '3 kg'],
            <String>['Bob', '420 XOF', '7 t'],
          ]),
          reason:
              'la monnaie vient de la ligne (repli déclaré sans devise) et '
              'l\'unité d\'un champ qui n\'est pas une colonne',
        );
        // Ce que l'utilisateur voit réellement à l'écran.
        expect(find.text('950 EUR'), findsOneWidget);
        expect(find.text('420 XOF'), findsOneWidget);
        expect(find.text('3 kg'), findsOneWidget);
        expect(find.text('7 t'), findsOneWidget);
        // Le format ordinaire, aveugle à la ligne, n'est plus peint.
        expect(find.text('950'), findsNothing);
        expect(find.text('3'), findsNothing);
      },
    );
  });

  // ─────────────────────── 2. VALEUR DE CELLULE ───────────────────────
  group('valeur de cellule Syncfusion : le texte affiché', () {
    testWidgets(
      'chaque cellule de données porte exactement formatRow de la même '
      'requête',
      (tester) async {
        await tester.pumpWidget(
          frameWith(const ZSfDataGridRenderer(), request),
        );
        await tester.pumpAndSettle();

        final dataRows = gridOf(tester).source.rows;
        expect(dataRows.length, equals(rows.length));
        for (var i = 0; i < rows.length; i++) {
          for (final col in request.columns) {
            expect(
              cellValueOf(dataRows[i], col.name),
              equals(col.formatRow(rows[i].cells[col.name], rows[i].cells)),
              reason:
                  'ligne ${rows[i].id}, colonne ${col.name} : la grille et '
                  'les exports doivent rendre le même texte',
            );
          }
        }
      },
    );

    testWidgets('le tri local de la grille ordonne le texte AFFICHÉ', (
      tester,
    ) async {
      // Le libellé affiché vient d'un autre champ de la ligne : son ordre
      // (Abeille < Mouton < Zebre) est l'INVERSE de celui des valeurs brutes
      // (A1 < B2 < C3). Un tri sur une autre valeur que le texte peint
      // rangerait donc les lignes à l'envers de ce que l'utilisateur lit.
      const codeFields = <ZFieldSpec>[
        ZFieldSpec(name: 'code', type: EditionFieldType.text, label: 'Code'),
      ];
      const codeRows = <ZListRow>[
        ZListRow(id: '1', cells: {'code': 'A1', 'label': 'Zebre'}),
        ZListRow(id: '2', cells: {'code': 'B2', 'label': 'Mouton'}),
        ZListRow(id: '3', cells: {'code': 'C3', 'label': 'Abeille'}),
      ];
      final codeRequest = ZListRenderRequest.fromSchema(
        codeFields,
        codeRows,
        policy: ZColumnPolicy(
          overrides: <String, ZColumnOverride>{
            'code': ZColumnOverride(
              formatWithRow: (raw, row) => '${row['label']}',
            ),
          },
        ),
      );
      await tester.pumpWidget(
        frameWith(const ZSfDataGridRenderer(), codeRequest),
      );
      await tester.pumpAndSettle();

      final source = gridOf(tester).source;
      source.sortedColumns
        ..clear()
        ..add(
          const SortColumnDetails(
            name: 'code',
            sortDirection: DataGridSortDirection.ascending,
          ),
        );
      await source.sort();
      await tester.pumpAndSettle();

      expect(
        paintedRows(tester).map((cells) => cells.single).toList(),
        equals(<String>['Abeille', 'Mouton', 'Zebre']),
      );
    });
  });

  // ─────────────────────────────── 3. COPIE ───────────────────────────────
  group('copie de cellule : le texte peint', () {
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

    Future<void> longPress(
      WidgetTester tester, {
      required int rowIndex,
      required int columnIndex,
      required String columnName,
    }) async {
      gridOf(tester).onCellLongPress!(
        DataGridCellLongPressDetails(
          // rowIndex 0 = en-tête ⇒ la 1re ligne de données est à l'index 1.
          rowColumnIndex: RowColumnIndex(rowIndex, columnIndex),
          column: columnNamed(tester, columnName),
          globalPosition: Offset.zero,
          localPosition: Offset.zero,
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets(
      'une cellule monétaire ou « avec la ligne » copie le texte peint, '
      'pas le format ordinaire',
      (tester) async {
        await tester.pumpWidget(
          frameWith(
            const ZSfDataGridRenderer(copyCellOnLongPress: true),
            request,
          ),
        );
        await tester.pumpAndSettle();

        await longPress(
          tester,
          rowIndex: 1,
          columnIndex: 1,
          columnName: 'amount',
        );
        await longPress(
          tester,
          rowIndex: 2,
          columnIndex: 1,
          columnName: 'amount',
        );
        await longPress(tester, rowIndex: 1, columnIndex: 2, columnName: 'qty');

        expect(copied, equals(<String>['950 EUR', '420 XOF', '3 kg']));
        // Chaque texte copié est bien celui qu'affiche la grille.
        final painted = paintedRows(tester).expand((cells) => cells).toSet();
        for (final text in copied) {
          expect(painted, contains(text), reason: '« $text » doit être peint');
        }
      },
    );
  });

  // ─────────────────────────── 4. CONTRE-TÉMOIN ───────────────────────────
  group('CONTRE-TÉMOIN : colonnes sans format monétaire ni composé', () {
    testWidgets('chaque cellule est peinte par le format ordinaire de sa '
        'colonne, comme avant', (tester) async {
      const plainFields = <ZFieldSpec>[
        ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'Nom'),
        ZFieldSpec(
          name: 'status',
          type: EditionFieldType.select,
          label: 'Statut',
          choices: <ZFieldChoice>[
            ZFieldChoice(value: 'DRAFT', label: 'Brouillon'),
            ZFieldChoice(value: 'DONE', label: 'Terminé'),
          ],
        ),
        ZFieldSpec(name: 'age', type: EditionFieldType.number),
      ];
      const plainRows = <ZListRow>[
        ZListRow(
          id: '1',
          cells: {'name': 'Alice', 'status': 'DRAFT', 'age': 30},
        ),
        ZListRow(id: '2', cells: {'name': 'Bob', 'status': 'DONE', 'age': 25}),
      ];
      final plainRequest = ZListRenderRequest.fromSchema(
        plainFields,
        plainRows,
      );
      await tester.pumpWidget(
        frameWith(const ZSfDataGridRenderer(), plainRequest),
      );
      await tester.pumpAndSettle();

      expect(
        paintedRows(tester),
        equals(<List<String>>[
          for (final row in plainRows)
            <String>[
              for (final col in plainRequest.columns)
                col.format(row.cells[col.name]),
            ],
        ]),
        reason: 'sans format déclaré, la grille peint `format`',
      );
      // Le contre-témoin n'est pas vide : `format` d'un `select` rend le
      // LIBELLÉ du choix, pas sa clé.
      expect(find.text('Alice'), findsOneWidget);
      expect(find.text('Brouillon'), findsOneWidget);
      expect(find.text('DRAFT'), findsNothing);
    });
  });
}
