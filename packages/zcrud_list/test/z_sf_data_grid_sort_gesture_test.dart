// Geste de tri, focus et page courante de la grille, tri DÉLÉGUÉ.
//
// Défauts tenus à distance :
// - une grille montée avec un tri demandé prenait le focus : le champ de
//   recherche le perdait à chaque frappe qui rechargeait la liste ;
// - la demande était relue de l'indicateur de Syncfusion, qui ignore les clés
//   sans colonne et ne connaît que des colonnes : clé perdue, seconde colonne
//   de même clé bloquée, rang perdu à l'inversion ;
// - le retour en page 1 suivait l'indicateur et non le tri reçu ; demandé par
//   `firstPage()` sur un pager déjà en page 1, il figerait tous les pagers de
//   l'application ;
// - l'en-tête triable n'était pas atteignable au clavier.
import 'dart:ui' show SemanticsAction;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

ZListColumn _col(
  String name,
  String header, {
  String? sortField,
  bool sortable = true,
  int order = 0,
}) =>
    ZListColumn(
      name: name,
      header: header,
      type: EditionFieldType.text,
      order: order,
      sortable: sortable,
      sortField: sortField,
      format: (value) => '${value ?? ''}',
    );

/// Deux colonnes (`day`, `hour`) partagent la clé `at`.
final List<ZListColumn> _columns = <ZListColumn>[
  _col('name', 'Nom'),
  _col('city', 'Ville', order: 1),
  _col('day', 'Jour', sortField: 'at', order: 2),
  _col('hour', 'Heure', sortField: 'at', order: 3),
  _col('state', 'Statut', sortable: false, order: 4),
];

List<ZListRow> _rows(int count) => <ZListRow>[
      for (var i = 0; i < count; i++)
        ZListRow(
          id: 'r$i',
          cells: <String, Object?>{
            'name': 'nom $i',
            'city': 'ville $i',
            'day': 'jour $i',
            'hour': 'heure $i',
            'state': 'statut $i',
          },
        ),
    ];

/// Hôte : tient le tri demandé et l'applique.
class _Host extends StatefulWidget {
  const _Host({
    this.initialSorts = const <ZSort>[],
    this.rowsPerPage,
    this.selected = const <String>{},
  });

  final List<ZSort> initialSorts;
  final int? rowsPerPage;
  final Set<String> selected;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  final List<List<ZSort>> requests = <List<ZSort>>[];
  late List<ZSort> sorts = widget.initialSorts;
  final List<ZListRow> rows = _rows(4);

  void update(VoidCallback change) => setState(change);

  @override
  Widget build(BuildContext context) {
    return ZSfDataGridRenderer(rowsPerPage: widget.rowsPerPage).build(
      context,
      ZListRenderRequest(columns: _columns, rows: rows),
      interaction: ZListInteraction(
        mode: ZListSelectionMode.multiple,
        selectedIds: widget.selected,
        onSelectionChanged: (_) {},
        sorts: sorts,
        onSortChanged: (requested) {
          requests.add(requested);
          setState(() => sorts = requested);
        },
      ),
    );
  }
}

Future<_HostState> _mount(
  WidgetTester tester,
  _Host host, {
  TargetPlatform platform = TargetPlatform.android,
  Widget Function(Widget grid)? around,
}) async {
  tester.view.physicalSize = const Size(1400, 700);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      theme: ThemeData(platform: platform),
      home: Scaffold(body: around?.call(host) ?? host),
    ),
  );
  await tester.pumpAndSettle();
  return tester.state<_HostState>(find.byType(_Host));
}

SfDataGrid _grid(WidgetTester tester) =>
    tester.widget<SfDataGrid>(find.byType(SfDataGrid));

Future<void> _tapHeader(WidgetTester tester, String header) async {
  await tester.tap(find.text(header));
  await tester.pumpAndSettle();
}

Future<void> _tapPage(WidgetTester tester, String page) async {
  await tester.tap(
    find.descendant(of: find.byType(SfDataPager), matching: find.text(page)),
  );
  await tester.pumpAndSettle();
}

/// Ce qui est PEINT entre l'en-tête [header] et le suivant : présence d'une
/// flèche, et rang éventuel.
({bool arrow, String? rank}) _indicator(WidgetTester tester, String header) {
  final headers = <String>[for (final column in _columns) column.header];
  final start = tester.getRect(find.text(header));
  final nextIndex = headers.indexOf(header) + 1;
  final end = nextIndex < headers.length
      ? tester.getRect(find.text(headers[nextIndex])).left
      : double.infinity;
  bool beside(Element element) {
    final box = element.renderObject! as RenderBox;
    final center = box.localToGlobal(box.size.center(Offset.zero));
    return center.dx > start.right - 1 &&
        center.dx < end &&
        (center.dy - start.center.dy).abs() < 24;
  }

  String? rank;
  for (final candidate in <String>['1', '2', '3']) {
    if (find.text(candidate).evaluate().any(beside)) rank = candidate;
  }
  return (
    arrow: find.byIcon(Icons.arrow_upward).evaluate().any(beside),
    rank: rank,
  );
}

/// Avance le focus au clavier jusqu'à l'en-tête [header] ; échoue s'il n'est
/// pas atteint.
Future<void> _tabToHeader(WidgetTester tester, String header) async {
  for (var i = 0; i < 12; i++) {
    if (_headerHasFocus(header)) return;
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
  }
  expect(_headerHasFocus(header), isTrue,
      reason: '« $header » doit être atteint par tabulation');
}

/// Vrai si le nœud qui a le focus est celui de l'en-tête [header] : il en
/// contient le libellé, et aucun autre.
bool _headerHasFocus(String header) {
  final context = FocusManager.instance.primaryFocus?.context;
  if (context == null) return false;
  final texts = <String?>[
    for (final element in find
        .descendant(
          of: find.byElementPredicate((e) => identical(e, context)),
          matching: find.byType(Text),
        )
        .evaluate())
      (element.widget as Text).data,
  ];
  return texts.length == 1 && texts.single == header;
}

const ZSort _nameAsc = ZSort('name');
const ZSort _nameDesc = ZSort('name', ZSortDirection.desc);
const ZSort _cityAsc = ZSort('city');
const ZSort _hidden = ZSort('tenant');

void main() {
  group('focus au montage', () {
    testWidgets('un champ en cours de saisie garde le focus quand la grille '
        'triée se démonte et se remonte', (tester) async {
      final loading = ValueNotifier<bool>(false);
      addTearDown(loading.dispose);
      await _mount(
        tester,
        const _Host(initialSorts: <ZSort>[_nameAsc]),
        around: (grid) => Column(
          children: <Widget>[
            const TextField(),
            Expanded(
              child: ValueListenableBuilder<bool>(
                valueListenable: loading,
                builder: (context, value, _) =>
                    value ? const SizedBox.shrink() : grid,
              ),
            ),
          ],
        ),
      );
      await tester.showKeyboard(find.byType(TextField));
      final editable = tester.state<EditableTextState>(
        find.byType(EditableText),
      );
      expect(editable.widget.focusNode.hasFocus, isTrue);

      // La recherche recharge la liste : la grille disparaît puis revient.
      for (var i = 0; i < 2; i++) {
        loading.value = true;
        await tester.pump();
        expect(find.byType(SfDataGrid), findsNothing);
        loading.value = false;
        await tester.pumpAndSettle();
        expect(editable.widget.focusNode.hasFocus, isTrue,
            reason: 'la grille ne prend pas le focus en se remontant');
      }
      expect(_indicator(tester, 'Nom').arrow, isTrue,
          reason: 'la grille remontée indique le tri déjà demandé');

      // Le cadre ne bloque le focus qu'au montage.
      await _tapHeader(tester, 'Nom');
      expect(editable.widget.focusNode.hasFocus, isFalse,
          reason: 'un geste sur la grille lui donne le focus');
    });
  });

  group('traduction du geste depuis le tri REÇU', () {
    testWidgets('une clé sans colonne affichée est conservée à son rang',
        (tester) async {
      final host = await _mount(
        tester,
        const _Host(initialSorts: <ZSort>[_nameAsc, _hidden, _cityAsc]),
      );

      await _tapHeader(tester, 'Nom');
      await _tapHeader(tester, 'Nom');
      await _tapHeader(tester, 'Nom');

      expect(host.requests, <List<ZSort>>[
        <ZSort>[_nameDesc, _hidden, _cityAsc],
        <ZSort>[_hidden, _cityAsc],
        <ZSort>[_hidden, _cityAsc, _nameAsc],
      ]);
    });

    testWidgets('bureau : un clic simple remplace les clés affichées, pas la '
        'clé que l\'usager ne voit pas', (tester) async {
      final host = await _mount(
        tester,
        const _Host(initialSorts: <ZSort>[_hidden, _cityAsc]),
        platform: TargetPlatform.linux,
      );

      await _tapHeader(tester, 'Nom');

      expect(host.requests.single, <ZSort>[_hidden, _nameAsc]);
    });

    testWidgets('l\'inversion d\'un sens ne change pas le rang de la clé, et '
        'le retrait d\'une clé garde les autres', (tester) async {
      final host = await _mount(
        tester,
        const _Host(initialSorts: <ZSort>[_nameAsc, _cityAsc]),
      );
      expect(_indicator(tester, 'Nom').rank, '1');
      expect(_indicator(tester, 'Ville').rank, '2');

      await _tapHeader(tester, 'Nom');
      expect(host.requests.last, <ZSort>[_nameDesc, _cityAsc]);
      expect(_indicator(tester, 'Nom').rank, '1');

      await _tapHeader(tester, 'Nom');
      expect(host.requests.last, <ZSort>[_cityAsc],
          reason: 'troisième état : la clé part, les autres restent');
      expect(_indicator(tester, 'Nom'), (arrow: false, rank: null));
      expect(_indicator(tester, 'Ville'), (arrow: true, rank: null));
    });

    testWidgets('deux colonnes de même clé : toutes deux indiquées au même '
        'rang, et chacune mène le cycle complet', (tester) async {
      final host = await _mount(tester, const _Host());

      await _tapHeader(tester, 'Heure');
      expect(host.requests.last, <ZSort>[const ZSort('at')]);
      expect(_indicator(tester, 'Jour'), (arrow: true, rank: null));
      expect(_indicator(tester, 'Heure'), (arrow: true, rank: null));

      // La seconde colonne n'est pas bloquée en croissant.
      await _tapHeader(tester, 'Heure');
      expect(
        host.requests.last,
        <ZSort>[const ZSort('at', ZSortDirection.desc)],
      );
      await _tapHeader(tester, 'Nom');
      expect(_indicator(tester, 'Jour'), (arrow: true, rank: '1'));
      expect(_indicator(tester, 'Heure'), (arrow: true, rank: '1'));
      expect(_indicator(tester, 'Nom'), (arrow: true, rank: '2'),
          reason: 'le rang compte les clés, pas les colonnes');

      await _tapHeader(tester, 'Heure');
      expect(host.requests.last, <ZSort>[_nameAsc]);
      expect(_indicator(tester, 'Jour').arrow, isFalse);
      expect(_indicator(tester, 'Heure').arrow, isFalse);
    });

    testWidgets('bureau : Ctrl+clic ajoute une clé, un clic simple remplace — '
        'même quand la grille n\'a pas le focus', (tester) async {
      final host = await _mount(
        tester,
        const _Host(initialSorts: <ZSort>[_nameAsc]),
        platform: TargetPlatform.linux,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await _tapHeader(tester, 'Ville');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      expect(host.requests.last, <ZSort>[_nameAsc, _cityAsc]);

      await _tapHeader(tester, 'Ville');
      expect(
        host.requests.last,
        <ZSort>[const ZSort('city', ZSortDirection.desc)],
      );
    });

    testWidgets('macOS : la touche d\'ajout est Cmd', (tester) async {
      final host = await _mount(
        tester,
        const _Host(initialSorts: <ZSort>[_nameAsc]),
        platform: TargetPlatform.macOS,
      );

      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await _tapHeader(tester, 'Ville');
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);

      expect(host.requests.last, <ZSort>[_nameAsc, _cityAsc]);
    });

    testWidgets('une colonne non triable que l\'hôte trie annonce la flèche '
        'qu\'elle montre', (tester) async {
      final semantics = tester.ensureSemantics();
      final host = await _mount(
        tester,
        const _Host(
          initialSorts: <ZSort>[ZSort('state', ZSortDirection.desc)],
        ),
      );
      expect(_indicator(tester, 'Statut').arrow, isTrue);
      final node = tester.getSemantics(find.text('Statut'));
      expect(node.value, 'Sorted descending');
      expect(node.getSemanticsData().flagsCollection.isButton, isFalse);

      await _tapHeader(tester, 'Statut');
      expect(host.requests, isEmpty);
      semantics.dispose();
    });
  });

  group('page courante et tri reçu', () {
    testWidgets('un tri reçu que la grille ne sait PAS indiquer ramène aussi '
        'à la première page', (tester) async {
      final host = await _mount(tester, const _Host(rowsPerPage: 2));
      await _tapPage(tester, '2');
      expect(find.text('nom 2'), findsOneWidget);

      host.update(() => host.sorts = const <ZSort>[_hidden]);
      await tester.pumpAndSettle();

      expect(find.text('nom 0'), findsOneWidget);
      expect(find.text('nom 2'), findsNothing);
    });

    testWidgets('une reconstruction qui porte le même tri laisse la '
        'page en place', (tester) async {
      final host = await _mount(
        tester,
        const _Host(rowsPerPage: 2, initialSorts: <ZSort>[_nameAsc]),
      );
      await _tapPage(tester, '2');

      host.update(() => host.sorts = List<ZSort>.of(host.sorts));
      await tester.pumpAndSettle();

      expect(find.text('nom 2'), findsOneWidget);
    });

    testWidgets('la sélection se réapplique aux lignes de la page retrouvée',
        (tester) async {
      final host = await _mount(
        tester,
        const _Host(rowsPerPage: 2, selected: <String>{'r1'}),
      );
      List<Object?> selectedNames() => <Object?>[
            for (final row in _grid(tester).controller!.selectedRows)
              row.getCells().first.value,
          ];
      expect(selectedNames(), <String>['nom 1']);
      await _tapPage(tester, '2');
      expect(selectedNames(), isEmpty);

      await _tapHeader(tester, 'Nom');

      expect(host.sorts, <ZSort>[_nameAsc]);
      expect(find.text('nom 1'), findsOneWidget);
      expect(selectedNames(), <String>['nom 1'],
          reason: 'la ligne sélectionnée de la page 1 est de nouveau à '
              'l\'écran : la grille doit la montrer sélectionnée');
    });
  });

  group('en-tête triable au clavier', () {
    testWidgets('Tab l\'atteint depuis un champ voisin, Entrée et Espace '
        'demandent le tri UNE fois, le focus y reste', (tester) async {
      final host = await _mount(
        tester,
        const _Host(),
        around: (grid) => Column(
          children: <Widget>[
            const TextField(),
            Expanded(child: grid),
          ],
        ),
      );
      await tester.showKeyboard(find.byType(TextField));

      await _tabToHeader(tester, 'Nom');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(host.requests, <List<ZSort>>[
        <ZSort>[_nameAsc],
      ]);
      expect(_headerHasFocus('Nom'), isTrue,
          reason: 'le focus reste sur l\'en-tête pour poursuivre le cycle');

      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(host.requests.last, <ZSort>[_nameDesc]);
      expect(host.requests, hasLength(2));

      await _tabToHeader(tester, 'Ville');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(host.requests.last, <ZSort>[_nameDesc, _cityAsc]);
    });

    testWidgets('une touche maintenue ne fait pas défiler les états',
        (tester) async {
      final host = await _mount(tester, const _Host());
      await _tabToHeader(tester, 'Nom');

      await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();

      expect(host.requests, hasLength(1));
    });

    testWidgets('le focus est visible, aux couleurs du thème', (tester) async {
      await _mount(tester, const _Host());
      List<Color> outlines() {
        final scheme = Theme.of(tester.element(find.byType(_Host))).colorScheme;
        return <Color>[
          for (final box in tester.widgetList<DecoratedBox>(
            find.ancestor(
              of: find.text('Nom'),
              matching: find.byType(DecoratedBox),
            ),
          ))
            if (box.decoration case BoxDecoration(border: final Border border))
              if (border.top.color == scheme.primary && border.top.width >= 2)
                border.top.color,
        ];
      }

      expect(outlines(), isEmpty);
      await _tabToHeader(tester, 'Nom');
      expect(outlines(), hasLength(1));
      await _tabToHeader(tester, 'Ville');
      expect(outlines(), isEmpty);
    });

    testWidgets('sans doublon sémantique : un seul nœud porte le libellé, le '
        'rôle et le focus', (tester) async {
      final semantics = tester.ensureSemantics();
      await _mount(tester, const _Host());
      await _tabToHeader(tester, 'Nom');

      expect(find.semantics.byLabel('Nom'), findsOneWidget);
      final data =
          tester.getSemantics(find.text('Nom')).getSemanticsData();
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      semantics.dispose();
    });

    testWidgets('une colonne non triable n\'est pas un arrêt de tabulation',
        (tester) async {
      await _mount(tester, const _Host());
      for (var i = 0; i < 12; i++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        expect(_headerHasFocus('Statut'), isFalse);
      }
    });
  });

  // Dernier du fichier À DESSEIN : le défaut qu'il tient à distance laisse levé
  // un drapeau GLOBAL de Syncfusion, qui figerait les pagers des tests suivants.
  group('le retour en page 1 ne fige pas les pagers', () {
    testWidgets('un tri reçu alors que la page 1 est déjà affichée laisse le '
        'pager naviguer', (tester) async {
      await _mount(tester, const _Host(rowsPerPage: 2));

      await _tapHeader(tester, 'Nom');
      expect(find.text('nom 0'), findsOneWidget);

      await _tapPage(tester, '2');
      expect(find.text('nom 2'), findsOneWidget,
          reason: 'le pager doit encore naviguer');
    });
  });
}
