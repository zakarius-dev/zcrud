// Tri d'en-tête DÉLÉGUÉ de la grille : quand l'interaction porte un rappel de
// demande (`ZListInteraction.onSortChanged`), la grille capte le geste
// d'en-tête, indique le tri qu'elle REÇOIT (`ZListInteraction.sorts`) et
// remonte la demande — elle n'ordonne jamais les lignes elle-même.
//
// Le défaut que ces gardes tiennent à distance : laisser Syncfusion trier
// localement ne trierait que la page affichée, sur le texte formaté, et ferait
// diverger l'ordre peint de celui que l'écran, l'export et la copie relisent.
//
// Les gardes mesurent la séquence RÉELLEMENT peinte (`effectiveRows` relue par
// `buildRow`), les demandes réellement reçues par le rappel, et l'arbre
// sémantique réellement exposé — pas la seule configuration passée à
// `SfDataGrid`.
import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

const List<ZFieldSpec> _fields = <ZFieldSpec>[
  ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'Nom'),
  ZFieldSpec(name: 'qty', type: EditionFieldType.number, label: 'Quantité'),
  // Colonne à libellé composé : la valeur à ordonner vit dans une autre
  // cellule (`whenRaw`), déclarée par `sortField`.
  ZFieldSpec(name: 'when', type: EditionFieldType.text, label: 'Quand'),
  // Valeur liste : la colonne naît non triable (`deriveColumns`).
  ZFieldSpec(name: 'tags', type: EditionFieldType.tags, label: 'Étiquettes'),
];

const ZColumnPolicy _policy = ZColumnPolicy(
  overrides: <String, ZColumnOverride>{
    'when': ZColumnOverride(sortField: 'whenRaw'),
  },
);

/// Ordre d'ORIGINE volontairement ni alphabétique ni numérique : tout
/// réordonnancement local de la grille se verrait.
const List<ZListRow> _rows = <ZListRow>[
  ZListRow(id: '1', cells: <String, Object?>{
    'name': 'Chloé', 'qty': 2, 'when': 'mardi', 'whenRaw': 2, //
    'tags': <String>['a'],
  }),
  ZListRow(id: '2', cells: <String, Object?>{
    'name': 'Alice', 'qty': 3, 'when': 'lundi', 'whenRaw': 1, //
    'tags': <String>['b'],
  }),
  ZListRow(id: '3', cells: <String, Object?>{
    'name': 'Eve', 'qty': 1, 'when': 'jeudi', 'whenRaw': 4, //
    'tags': <String>['c'],
  }),
  ZListRow(id: '4', cells: <String, Object?>{
    'name': 'Bob', 'qty': 5, 'when': 'mercredi', 'whenRaw': 3, //
    'tags': <String>['d'],
  }),
];

ZListRenderRequest _request(List<ZListRow> rows, {ZListOrdinal? ordinal}) =>
    ZListRenderRequest.fromSchema(
      _fields,
      rows,
      policy: ZColumnPolicy(
        overrides: _policy.overrides,
        ordinal: ordinal ?? const ZListOrdinal(),
      ),
    );

/// Hôte de test : tient le tri DEMANDÉ et les lignes, comme le ferait un
/// écran. Quand [applies] est vrai, il applique chaque demande (lignes
/// réordonnées sur la cellule brute, `sorts` à jour) ; sinon il l'ignore.
class _Host extends StatefulWidget {
  const _Host({
    required this.requests,
    this.applies = true,
    this.initialSorts = const <ZSort>[],
    this.renderer = const ZSfDataGridRenderer(),
    this.withActions = false,
    this.ordinal,
  });

  final List<List<ZSort>> requests;
  final bool applies;
  final List<ZSort> initialSorts;
  final ZSfDataGridRenderer renderer;
  final bool withActions;
  final ZListOrdinal? ordinal;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late List<ZSort> _sorts = widget.initialSorts;
  late List<ZListRow> _shown = _ordered(widget.initialSorts);

  static List<ZListRow> _ordered(List<ZSort> sorts) {
    if (sorts.isEmpty) return _rows;
    final copy = _rows.toList();
    copy.sort((a, b) {
      for (final sort in sorts) {
        final left = a.cells[sort.field] as Comparable<Object>?;
        final right = b.cells[sort.field];
        // Une clé sans cellule n'ordonne rien (comme une source qui ne
        // connaît pas le champ).
        if (left == null || right == null) continue;
        final order = left.compareTo(right);
        if (order != 0) {
          return sort.direction == ZSortDirection.desc ? -order : order;
        }
      }
      return 0;
    });
    return copy;
  }

  void _onSortChanged(List<ZSort> sorts) {
    widget.requests.add(sorts);
    if (!widget.applies) return;
    setState(() {
      _sorts = sorts;
      _shown = _ordered(sorts);
    });
  }

  @override
  Widget build(BuildContext context) {
    return widget.renderer.build(
      context,
      _request(_shown, ordinal: widget.ordinal),
      interaction: ZListInteraction(
        sorts: _sorts,
        onSortChanged: _onSortChanged,
        actionsFor: widget.withActions
            ? (row) => <ZResolvedRowAction>[
                  ZResolvedRowAction(
                    id: 'edit',
                    labelKey: 'edit',
                    enabled: true,
                    icon: Icons.edit,
                    onInvoke: () {},
                  ),
                ]
            : null,
      ),
    );
  }
}

Future<void> _mount(
  WidgetTester tester,
  Widget child, {
  TargetPlatform platform = TargetPlatform.android,
  TextDirection direction = TextDirection.ltr,
  Size surface = const Size(1400, 900),
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: platform),
      home: Directionality(
        textDirection: direction,
        child: Scaffold(body: child),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

SfDataGrid _grid(WidgetTester tester) =>
    tester.widget<SfDataGrid>(find.byType(SfDataGrid));

GridColumn _column(WidgetTester tester, String name) =>
    _grid(tester).columns.firstWhere((c) => c.columnName == name);

String _textOf(Widget widget) {
  var current = widget;
  while (true) {
    if (current is Text) return current.data ?? '';
    if (current is Container && current.child != null) {
      current = current.child!;
      continue;
    }
    return '';
  }
}

/// Noms **dans l'ordre où la grille les peint** (`effectiveRows` est la
/// séquence que Syncfusion indexe pour peindre, tri local compris).
List<String> _paintedNames(WidgetTester tester) {
  final source = _grid(tester).source;
  final nameIndex =
      _grid(tester).columns.indexWhere((c) => c.columnName == 'name');
  return <String>[
    for (final row in source.effectiveRows)
      _textOf(source.buildRow(row)!.cells[nameIndex]),
  ];
}

/// Indication de tri que Syncfusion peint dans les en-têtes : (colonne, sens).
List<String> _indicated(WidgetTester tester) => <String>[
      for (final details in _grid(tester).source.sortedColumns)
        '${details.name}:${details.sortDirection.name}',
    ];

Future<void> _tapPage(WidgetTester tester, String page) async {
  await tester.tap(
    find.descendant(
      of: find.byType(SfDataPager),
      matching: find.text(page),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _tapHeader(WidgetTester tester, String header) async {
  await tester.tap(find.text(header));
  await tester.pumpAndSettle();
}

void main() {
  group('clic d\'en-tête : la demande remonte, l\'ordre peint ne bouge pas',
      () {
    testWidgets('un hôte qui IGNORE la demande : ordre peint et indicateur '
        'inchangés', (tester) async {
      final requests = <List<ZSort>>[];
      await _mount(tester, _Host(requests: requests, applies: false));
      expect(_paintedNames(tester), <String>['Chloé', 'Alice', 'Eve', 'Bob']);

      await _tapHeader(tester, 'Nom');

      expect(requests, <List<ZSort>>[
        <ZSort>[const ZSort('name')],
      ]);
      expect(
        _paintedNames(tester),
        <String>['Chloé', 'Alice', 'Eve', 'Bob'],
        reason: 'la grille n\'ordonne jamais elle-même : tant que l\'hôte ne '
            'renvoie pas de nouvelles lignes, l\'ordre peint est celui reçu',
      );
      expect(
        _indicated(tester),
        isEmpty,
        reason: 'l\'indicateur reflète le tri REÇU, pas le geste : un hôte '
            'qui ignore la demande laisse l\'en-tête inchangé',
      );
      expect(find.byIcon(Icons.arrow_upward), findsNothing);
    });

    testWidgets('croissant, décroissant, puis retour à vide (trois états)',
        (tester) async {
      final requests = <List<ZSort>>[];
      await _mount(tester, _Host(requests: requests));

      await _tapHeader(tester, 'Nom');
      await _tapHeader(tester, 'Nom');
      await _tapHeader(tester, 'Nom');

      expect(requests, <List<ZSort>>[
        <ZSort>[const ZSort('name')],
        <ZSort>[const ZSort('name', ZSortDirection.desc)],
        <ZSort>[],
      ]);
      expect(_indicated(tester), isEmpty);
      expect(_paintedNames(tester), <String>['Chloé', 'Alice', 'Eve', 'Bob']);
    });

    testWidgets('l\'ordre peint est celui que l\'hôte renvoie', (tester) async {
      final requests = <List<ZSort>>[];
      await _mount(tester, _Host(requests: requests));

      await _tapHeader(tester, 'Nom');
      expect(_paintedNames(tester), <String>['Alice', 'Bob', 'Chloé', 'Eve']);
      expect(_indicated(tester), <String>['name:ascending']);

      await _tapHeader(tester, 'Nom');
      expect(_paintedNames(tester), <String>['Eve', 'Chloé', 'Bob', 'Alice']);
      expect(_indicated(tester), <String>['name:descending']);
    });

    testWidgets('multi-colonnes (plateforme tactile : chaque clic ajoute une '
        'clé)', (tester) async {
      final requests = <List<ZSort>>[];
      await _mount(tester, _Host(requests: requests));

      await _tapHeader(tester, 'Nom');
      await _tapHeader(tester, 'Quantité');

      expect(requests.last, <ZSort>[
        const ZSort('name'),
        const ZSort('qty'),
      ]);
      expect(
        _indicated(tester),
        <String>['name:ascending', 'qty:ascending'],
      );
      // Rangs peints à partir de deux clés (chaque chiffre figure déjà une
      // fois dans la colonne « Quantité »).
      expect(find.text('1'), findsNWidgets(2));
      expect(find.text('2'), findsNWidgets(2));
    });

    testWidgets('bureau sans touche de modification : un clic remplace le tri',
        (tester) async {
      final requests = <List<ZSort>>[];
      await _mount(
        tester,
        _Host(requests: requests),
        platform: TargetPlatform.linux,
      );

      await _tapHeader(tester, 'Nom');
      await _tapHeader(tester, 'Quantité');

      expect(requests, <List<ZSort>>[
        <ZSort>[const ZSort('name')],
        <ZSort>[const ZSort('qty')],
      ]);
    });

    testWidgets('sortField : la demande porte la clé déclarée et l\'indicateur '
        'revient sur la colonne affichée', (tester) async {
      final requests = <List<ZSort>>[];
      await _mount(tester, _Host(requests: requests));

      await _tapHeader(tester, 'Quand');

      expect(requests, <List<ZSort>>[
        <ZSort>[const ZSort('whenRaw')],
      ]);
      expect(_indicated(tester), <String>['when:ascending']);
      expect(_paintedNames(tester), <String>['Alice', 'Chloé', 'Bob', 'Eve']);
    });
  });

  group('indicateur fidèle au tri reçu', () {
    testWidgets('dès le premier rendu, et pour un tri multi-clés reçu',
        (tester) async {
      await _mount(
        tester,
        _Host(
          requests: <List<ZSort>>[],
          initialSorts: const <ZSort>[
            ZSort('qty', ZSortDirection.desc),
            ZSort('whenRaw'),
          ],
        ),
      );

      expect(
        _indicated(tester),
        <String>['qty:descending', 'when:ascending'],
      );
    });

    testWidgets('une clé qui ne désigne aucune colonne affichée n\'est pas '
        'indiquée', (tester) async {
      await _mount(
        tester,
        _Host(
          requests: <List<ZSort>>[],
          initialSorts: const <ZSort>[ZSort('absente'), ZSort('name')],
        ),
      );

      expect(_indicated(tester), <String>['name:ascending']);
    });
  });

  group('colonnes sans geste de tri', () {
    testWidgets('colonne non triable, colonne de gestes et colonne d\'ordre',
        (tester) async {
      final requests = <List<ZSort>>[];
      await _mount(
        tester,
        _Host(
          requests: requests,
          withActions: true,
          ordinal: const ZListOrdinal(enabled: true),
        ),
      );

      await _tapHeader(tester, 'Étiquettes');
      await _tapHeader(tester, '#');

      expect(requests, isEmpty);
      expect(_indicated(tester), isEmpty);
      // La colonne de gestes n'a pas de libellé à toucher : sa capacité se
      // lit sur la colonne elle-même.
      expect(_column(tester, 'tags').allowSorting, isFalse);
      expect(
        _column(tester, ZListActionsColumn.columnName).allowSorting,
        isFalse,
      );
      expect(_column(tester, ZListOrdinal.columnName).allowSorting, isFalse);
      expect(_column(tester, 'name').allowSorting, isTrue);
    });
  });

  group('sans rappel : aucun tri offert', () {
    testWidgets('un clic d\'en-tête ne change ni l\'ordre ni l\'indicateur',
        (tester) async {
      await _mount(
        tester,
        Builder(
          builder: (context) => const ZSfDataGridRenderer().build(
            context,
            _request(_rows),
            interaction: const ZListInteraction(
              // Un tri reçu SANS rappel est ignoré.
              sorts: <ZSort>[ZSort('name')],
            ),
          ),
        ),
      );

      await _tapHeader(tester, 'Nom');

      expect(_paintedNames(tester), <String>['Chloé', 'Alice', 'Eve', 'Bob']);
      expect(_indicated(tester), isEmpty);
      expect(_grid(tester).allowSorting, isFalse);
    });
  });

  group('pager et tri délégué', () {
    testWidgets('la page 2 rend les lignes 3 et 4 de la requête, dans son '
        'ordre', (tester) async {
      await _mount(
        tester,
        _Host(
          requests: <List<ZSort>>[],
          initialSorts: const <ZSort>[ZSort('name')],
          renderer: const ZSfDataGridRenderer(rowsPerPage: 2),
        ),
      );
      expect(_paintedNames(tester), <String>['Alice', 'Bob']);

      await _tapPage(tester, '2');

      expect(_paintedNames(tester), <String>['Chloé', 'Eve']);
    });

    testWidgets('un tri reçu ramène le pager à la première page',
        (tester) async {
      await _mount(
        tester,
        _Host(
          requests: <List<ZSort>>[],
          renderer: const ZSfDataGridRenderer(rowsPerPage: 2),
        ),
      );
      await _tapPage(tester, '2');
      expect(_paintedNames(tester), <String>['Eve', 'Bob']);

      await _tapHeader(tester, 'Nom');

      expect(_paintedNames(tester), <String>['Alice', 'Bob']);
    });
  });

  group('accessibilité de l\'en-tête triable', () {
    testWidgets('bouton d\'en-tête, état de tri localisé, action de tap',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await _mount(
        tester,
        _Host(
          requests: <List<ZSort>>[],
          initialSorts: const <ZSort>[ZSort('qty', ZSortDirection.desc)],
        ),
      );

      expect(
        tester.getSemantics(find.text('Nom')),
        matchesSemantics(
          label: 'Nom',
          value: 'Not sorted',
          hint: 'Sort',
          isHeader: true,
          isButton: true,
          hasTapAction: true,
          // Atteignable au clavier : un seul nœud porte le rôle, le tap et le
          // focus.
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      expect(
        tester.getSemantics(find.text('Quantité')),
        matchesSemantics(
          label: 'Quantité',
          value: 'Sorted descending',
          hint: 'Sort',
          isHeader: true,
          isButton: true,
          hasTapAction: true,
          // Atteignable au clavier : un seul nœud porte le rôle, le tap et le
          // focus.
          isFocusable: true,
          hasFocusAction: true,
        ),
      );
      // Colonne non triable : un en-tête, pas un bouton, sans état de tri.
      final tags = tester.getSemantics(find.text('Étiquettes'));
      final flags = tags.getSemanticsData().flagsCollection;
      expect(flags.isHeader, isTrue);
      expect(flags.isButton, isFalse);
      expect(tags.value, isEmpty);
      semantics.dispose();
    });

    testWidgets('l\'action de tap sémantique déclenche la demande',
        (tester) async {
      final semantics = tester.ensureSemantics();
      final requests = <List<ZSort>>[];
      await _mount(tester, _Host(requests: requests));

      tester.semantics.tap(find.semantics.byLabel('Nom'));
      await tester.pumpAndSettle();

      expect(requests, <List<ZSort>>[
        <ZSort>[const ZSort('name')],
      ]);
      expect(
        tester.getSemantics(find.text('Nom')).value,
        'Sorted ascending',
      );
      semantics.dispose();
    });

    testWidgets('valeur localisée en français', (tester) async {
      final semantics = tester.ensureSemantics();
      tester.view.physicalSize = const Size(1400, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          locale: const Locale('fr'),
          supportedLocales: const <Locale>[Locale('fr')],
          localizationsDelegates: const <LocalizationsDelegate<Object>>[
            ZcrudLocalizationsDelegate(),
            _AnyLocale<MaterialLocalizations>(DefaultMaterialLocalizations()),
            _AnyLocale<WidgetsLocalizations>(DefaultWidgetsLocalizations()),
            _AnyLocale<CupertinoLocalizations>(
              DefaultCupertinoLocalizations(),
            ),
          ],
          home: Scaffold(
            body: _Host(
              requests: <List<ZSort>>[],
              initialSorts: const <ZSort>[ZSort('name')],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final name = tester.getSemantics(find.text('Nom'));
      expect(name.value, 'Tri croissant');
      expect(name.hint, 'Trier');
      expect(tester.getSemantics(find.text('Quantité')).value, 'Non trié');
      semantics.dispose();
    });

    testWidgets('hauteur d\'en-tête portée à 48 dp quand le tri est offert, '
        'transmise telle quelle sinon', (tester) async {
      await _mount(
        tester,
        _Host(
          requests: <List<ZSort>>[],
          renderer: const ZSfDataGridRenderer(headerRowHeight: 40),
        ),
      );
      expect(_grid(tester).headerRowHeight, 48);

      await _mount(
        tester,
        Builder(
          builder: (context) => const ZSfDataGridRenderer(headerRowHeight: 40)
              .build(context, _request(_rows)),
        ),
      );
      expect(_grid(tester).headerRowHeight, 40);
    });

    testWidgets('droite-à-gauche : le libellé s\'aligne au bord de début et '
        'l\'indicateur le suit vers la fin', (tester) async {
      await _mount(
        tester,
        _Host(
          requests: <List<ZSort>>[],
          initialSorts: const <ZSort>[ZSort('name')],
          renderer: const ZSfDataGridRenderer(
            columnWidthMode: ColumnWidthMode.fill,
          ),
        ),
        direction: TextDirection.rtl,
      );

      final text = tester.getRect(find.text('Nom'));
      final icon = tester.getRect(find.byIcon(Icons.arrow_upward));
      final cell = tester.getRect(
        find
            .ancestor(of: find.text('Nom'), matching: find.byType(Container))
            .first,
      );
      expect(
        (cell.right - text.right).abs(),
        lessThanOrEqualTo(12.5),
        reason: 'en lecture droite-à-gauche, le libellé commence à DROITE',
      );
      expect(
        icon.right,
        lessThanOrEqualTo(text.left),
        reason: 'l\'indicateur suit le libellé, donc à sa gauche',
      );
    });
  });
}

/// Délégué qui sert [value] pour toute locale (bancs de test sans
/// `flutter_localizations`).
class _AnyLocale<T> extends LocalizationsDelegate<T> {
  const _AnyLocale(this.value);

  final T value;

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<T> load(Locale locale) => SynchronousFuture<T>(value);

  @override
  bool shouldReload(covariant LocalizationsDelegate<T> old) => false;
}
