// Présentation des actions de ligne par un DÉCLENCHEUR unique
// (`ZListInteraction.actionsTrigger` / `actionsCollapsed`), TEINTE de ligne
// (`ZListInteraction.tintFor`) et motif d'une action inerte.
//
// Défauts tenus à distance :
// - une présentation « menu » perdait tous ses gestes en grille, et des boutons
//   trop nombreux débordaient de leur cellule ou quittaient l'écran ;
// - une teinte déclarée n'atteignait pas la grille, ou ne suivait pas un
//   changement d'état quand les données ne changeaient pas ;
// - la présentation non retenue (boutons ou déclencheur) restait activable au
//   clavier : « Supprimer » s'exécutait sans être à l'écran ;
// - le libellé d'une teinte se taisait dès que la première colonne sortait de
//   l'écran ;
// - le bouton de grille n'annonçait pas pourquoi une action est inerte, quand
//   la tuile le fait.
//
// Les gardes relèvent ce qui est RÉELLEMENT construit à l'écran (finders qui
// ignorent l'arrière-plan), les taps réellement reçus et l'arbre sémantique.
import 'dart:ui' show Tristate;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

import 'support/z_pixels.dart';

const List<IconData> _icons = <IconData>[
  Icons.visibility,
  Icons.edit,
  Icons.copy,
  Icons.history,
  Icons.delete,
  Icons.archive,
  Icons.share,
];

const List<ZFieldSpec> _fields = <ZFieldSpec>[
  ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'Nom'),
  ZFieldSpec(name: 'status', type: EditionFieldType.text, label: 'Statut'),
];

const List<ZListRow> _rows = <ZListRow>[
  ZListRow(id: 'r0', cells: <String, Object?>{'name': 'Alice', 'status': 'a'}),
  ZListRow(id: 'r1', cells: <String, Object?>{'name': 'Bob', 'status': 'b'}),
  ZListRow(id: 'r2', cells: <String, Object?>{'name': 'Chloé', 'status': 'a'}),
];

final ZListRenderRequest _request = ZListRenderRequest.fromSchema(
  _fields,
  _rows,
);

/// [count] actions à icône par ligne (ou [countFor]) ; l'`id` de chaque
/// action porte sa ligne, de sorte qu'un déclencheur prouve recevoir les
/// actions de SA ligne.
List<ZResolvedRowAction> Function(ZListRow row) _actionsFor(
  int count, {
  int Function(ZListRow row)? countFor,
  bool withIcons = true,
}) {
  return (row) => <ZResolvedRowAction>[
        for (var i = 0; i < (countFor?.call(row) ?? count); i++)
          ZResolvedRowAction(
            id: 'a$i-${row.id}',
            labelKey: 'Action $i',
            enabled: true,
            icon: withIcons ? _icons[i] : null,
            onInvoke: () {},
          ),
      ];
}

/// Déclencheur de test : un bouton de 48 dp qui consigne, au tap, les `id`
/// des actions reçues ; [built] consigne chaque construction.
ZRowActionsTriggerBuilder _trigger(
  List<List<String>> tapped, {
  List<List<String>>? built,
}) {
  return (context, actions) {
    final ids = <String>[for (final action in actions) action.id];
    built?.add(ids);
    return IconButton(
      key: ValueKey<String>(
        'trigger-${ids.isEmpty ? '' : ids.first.split('-').last}',
      ),
      icon: const Icon(Icons.more_vert),
      tooltip: 'Plus d\'actions',
      onPressed: () => tapped.add(ids),
    );
  };
}

Future<void> _mount(
  WidgetTester tester, {
  required ZListInteraction interaction,
  ZSfDataGridRenderer renderer = const ZSfDataGridRenderer(),
  Size surface = const Size(1400, 600),
  TextDirection direction = TextDirection.ltr,
  ZListRenderRequest? request,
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
            builder: (context) => renderer.build(
              context,
              request ?? _request,
              interaction: interaction,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// 12 colonnes larges : les données débordent de tout écran de test.
final ZListRenderRequest _wideRequest = ZListRenderRequest.fromSchema(
  <ZFieldSpec>[
    for (var c = 0; c < 12; c++)
      ZFieldSpec(name: 'c$c', type: EditionFieldType.text, label: 'Colonne $c'),
  ],
  <ZListRow>[
    for (var r = 0; r < 3; r++)
      ZListRow(
        id: 'r$r',
        cells: <String, Object?>{
          for (var c = 0; c < 12; c++) 'c$c': 'valeur assez longue $r-$c',
        },
      ),
  ],
);

/// Actions qui consignent leur invocation dans [log].
List<ZResolvedRowAction> Function(ZListRow row) _loggedActions(
  int count,
  List<String> log, {
  bool withIcons = true,
}) =>
    (row) => <ZResolvedRowAction>[
          for (var i = 0; i < count; i++)
            ZResolvedRowAction(
              id: 'a$i-${row.id}',
              labelKey: 'Action $i',
              enabled: true,
              icon: withIcons ? _icons[i] : null,
              onInvoke: () => log.add('a$i-${row.id}'),
            ),
        ];

/// Parcourt la grille au clavier : Tab puis Entrée, assez de fois pour passer
/// par tout ce qui s'y atteint.
Future<void> _activateEverythingByKeyboard(WidgetTester tester) async {
  for (var i = 0; i < 30; i++) {
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

SfDataGrid _grid(WidgetTester tester) =>
    tester.widget<SfDataGrid>(find.byType(SfDataGrid));

double _actionsColumnWidth(WidgetTester tester) => _grid(tester)
    .columns
    .firstWhere((c) => c.columnName == ZListActionsColumn.columnName)
    .width;

/// Boutons d'action réellement à l'écran (déclencheurs exclus).
int _actionButtons(WidgetTester tester) => find
    .byWidgetPredicate(
      (widget) =>
          widget is IconButton &&
          widget.icon is Icon &&
          _icons.contains((widget.icon as Icon).icon),
    )
    .evaluate()
    .length;

Finder get _triggers => find.byIcon(Icons.more_vert);

void main() {
  group('actionsCollapsed : un déclencheur par ligne', () {
    testWidgets('chaque déclencheur reçoit les actions de SA ligne, aucun '
        'bouton n\'est affiché', (tester) async {
      final tapped = <List<String>>[];
      await _mount(
        tester,
        interaction: ZListInteraction(
          actionsFor: _actionsFor(3),
          actionsTrigger: _trigger(tapped),
          actionsCollapsed: true,
        ),
      );

      expect(_actionButtons(tester), 0);
      expect(_triggers, findsNWidgets(3));
      for (final row in _rows) {
        // Le déclencheur de la ligne est sur la MÊME hauteur que ses données.
        final rowY = tester.getCenter(find.text(row.cells['name']! as String));
        final trigger = find.byKey(ValueKey<String>('trigger-${row.id}'));
        expect(tester.getCenter(trigger).dy, closeTo(rowY.dy, 1));
        await tester.tap(trigger);
      }
      expect(tapped, <List<String>>[
        <String>['a0-r0', 'a1-r0', 'a2-r0'],
        <String>['a0-r1', 'a1-r1', 'a2-r1'],
        <String>['a0-r2', 'a1-r2', 'a2-r2'],
      ]);
      expect(
        _actionsColumnWidth(tester),
        48 + 16,
        reason: 'la colonne prend la largeur du seul déclencheur',
      );
    });

    testWidgets('une ligne sans action n\'a pas de déclencheur, qui n\'est '
        'pas appelé pour elle', (tester) async {
      final built = <List<String>>[];
      await _mount(
        tester,
        interaction: ZListInteraction(
          actionsFor: _actionsFor(2, countFor: (r) => r.id == 'r1' ? 0 : 2),
          actionsTrigger: _trigger(<List<String>>[], built: built),
          actionsCollapsed: true,
        ),
      );

      expect(_triggers, findsNWidgets(2));
      expect(find.byKey(const ValueKey<String>('trigger-r1')), findsNothing);
      expect(
        built.every((ids) => ids.every((id) => !id.endsWith('-r1'))),
        isTrue,
      );
    });

    testWidgets('repli demandé : déclencheur même quand les boutons '
        'tiendraient', (tester) async {
      await _mount(
        tester,
        interaction: ZListInteraction(
          actionsFor: _actionsFor(2),
          actionsTrigger: _trigger(<List<String>>[]),
          actionsCollapsed: true,
        ),
        renderer: const ZSfDataGridRenderer(
          columnSizing: <String, ZSfColumnSizing>{
            ZListActionsColumn.columnName: ZSfColumnSizing(width: 400),
          },
        ),
      );

      expect(_actionButtons(tester), 0);
      expect(_triggers, findsNWidgets(3));
    });

    testWidgets('basculer le repli sans changer les données repeint les '
        'cellules', (tester) async {
      final collapsed = ValueNotifier<bool>(false);
      addTearDown(collapsed.dispose);
      tester.view.physicalSize = const Size(1400, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final actionsFor = _actionsFor(2);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: collapsed,
              builder: (context, value, _) => const ZSfDataGridRenderer(
                columnSizing: <String, ZSfColumnSizing>{
                  ZListActionsColumn.columnName: ZSfColumnSizing(width: 400),
                },
              ).build(
                context,
                _request,
                interaction: ZListInteraction(
                  actionsFor: actionsFor,
                  actionsTrigger: _trigger(<List<String>>[]),
                  actionsCollapsed: value,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_actionButtons(tester), 6);

      collapsed.value = true;
      await tester.pumpAndSettle();

      expect(_actionButtons(tester), 0);
      expect(_triggers, findsNWidgets(3));
    });

    testWidgets('sans déclencheur fourni, actionsCollapsed est sans effet : '
        'les boutons restent', (tester) async {
      await _mount(
        tester,
        interaction: ZListInteraction(
          actionsFor: _actionsFor(3),
          actionsCollapsed: true,
        ),
      );

      expect(_actionButtons(tester), 9);
      expect(_triggers, findsNothing);
      expect(_actionsColumnWidth(tester), 3 * 48 + 16);
    });
  });

  group('repli automatique quand les boutons ne tiennent pas', () {
    testWidgets('7 boutons (352 dp) dans une grille de 600 dp : déclencheur ; '
        'dans 1 400 dp : boutons', (tester) async {
      final tapped = <List<String>>[];
      final interaction = ZListInteraction(
        actionsFor: _actionsFor(7),
        actionsTrigger: _trigger(tapped),
      );

      await _mount(
        tester,
        interaction: interaction,
        surface: const Size(600, 600),
      );
      expect(_actionButtons(tester), 0);
      expect(_triggers, findsNWidgets(3));
      expect(_actionsColumnWidth(tester), 48 + 16);
      await tester.tap(find.byKey(const ValueKey<String>('trigger-r1')));
      expect(tapped.single, hasLength(7));

      await _mount(
        tester,
        interaction: interaction,
        surface: const Size(1400, 600),
      );
      expect(_actionButtons(tester), 21);
      expect(_triggers, findsNothing);
      expect(_actionsColumnWidth(tester), 7 * 48 + 16);
    });

    testWidgets('largeur imposée trop étroite : la cellule montre le '
        'déclencheur, sans débordement', (tester) async {
      final semantics = tester.ensureSemantics();
      await _mount(
        tester,
        interaction: ZListInteraction(
          actionsFor: _actionsFor(5),
          actionsTrigger: _trigger(<List<String>>[]),
        ),
        renderer: const ZSfDataGridRenderer(
          columnSizing: <String, ZSfColumnSizing>{
            ZListActionsColumn.columnName: ZSfColumnSizing(width: 120),
          },
        ),
      );

      expect(tester.takeException(), isNull);
      expect(_actionButtons(tester), 0);
      expect(_triggers, findsNWidgets(3));
      // Les boutons écartés ne sont exposés ni aux lecteurs d'écran ni au
      // toucher.
      // (Parcours de l'arbre SÉMANTIQUE lui-même, pas des widgets.)
      expect(find.semantics.byLabel('Action 0'), findsNothing);
      expect(
        find.semantics.byPredicate((node) => node.tooltip == 'Plus d\'actions'),
        findsNWidgets(3),
        reason: 'témoin : les déclencheurs, eux, sont bien exposés',
      );
      semantics.dispose();
    });

    testWidgets('droite-à-gauche : le déclencheur se place en FIN de cellule, '
        'donc à gauche', (tester) async {
      tester.view.physicalSize = const Size(1400, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Builder(
                builder: (context) => const ZSfDataGridRenderer(
                  columnSizing: <String, ZSfColumnSizing>{
                    ZListActionsColumn.columnName: ZSfColumnSizing(width: 120),
                  },
                ).build(
                  context,
                  _request,
                  interaction: ZListInteraction(
                    actionsFor: _actionsFor(5),
                    actionsTrigger: _trigger(<List<String>>[]),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final triggerFinder = find.byKey(const ValueKey<String>('trigger-r0'));
      final trigger = tester.getRect(triggerFinder);
      // Bornes de la colonne d'actions, relevées sur la grille : dernière
      // colonne, donc au bord de FIN (gauche), après toutes les autres.
      final columns = _grid(tester).columns;
      final cellLeft = 1400 -
          columns.fold<double>(0, (sum, column) => sum + column.actualWidth);
      expect(columns.last.actualWidth, greaterThan(100));
      expect(trigger.width, 48);
      expect(
        trigger.left,
        closeTo(cellLeft, 1.5), // filet de bordure extérieure compris
        reason: 'en lecture droite-à-gauche, la fin de la cellule est à gauche',
      );
    });

    testWidgets('actions sans icône qui ne tiennent pas : déclencheur ; qui '
        'tiennent : boutons', (tester) async {
      Future<void> mountWith(double width) => _mount(
            tester,
            interaction: ZListInteraction(
              actionsFor: _actionsFor(2, withIcons: false),
              actionsTrigger: _trigger(<List<String>>[]),
            ),
            renderer: ZSfDataGridRenderer(
              columnSizing: <String, ZSfColumnSizing>{
                ZListActionsColumn.columnName: ZSfColumnSizing(width: width),
              },
            ),
          );

      await mountWith(90);
      expect(tester.takeException(), isNull);
      expect(find.byType(TextButton), findsNothing);
      expect(_triggers, findsNWidgets(3));

      await mountWith(400);
      expect(find.byType(TextButton), findsNWidgets(6));
      expect(_triggers, findsNothing);
    });

    testWidgets('sans déclencheur : boutons, comme sans ce réglage',
        (tester) async {
      await _mount(
        tester,
        interaction: ZListInteraction(actionsFor: _actionsFor(7)),
        surface: const Size(600, 600),
      );

      expect(_actionButtons(tester), 21);
      expect(_triggers, findsNothing);
      expect(_actionsColumnWidth(tester), 7 * 48 + 16);
    });
  });

  group('la présentation non retenue est inerte au clavier', () {
    for (final withIcons in <bool>[true, false]) {
      testWidgets(
          'déclencheur affiché : aucun bouton ${withIcons ? 'à icône' : 'texte'}'
          ' caché ne s\'active', (tester) async {
        final log = <String>[];
        final tapped = <List<String>>[];
        await _mount(
          tester,
          interaction: ZListInteraction(
            actionsFor: _loggedActions(5, log, withIcons: withIcons),
            actionsTrigger: _trigger(tapped),
          ),
          renderer: const ZSfDataGridRenderer(
            columnSizing: <String, ZSfColumnSizing>{
              ZListActionsColumn.columnName: ZSfColumnSizing(width: 120),
            },
          ),
        );
        expect(_triggers, findsNWidgets(3));

        await _activateEverythingByKeyboard(tester);

        expect(log, isEmpty,
            reason: 'un geste qui n\'est pas à l\'écran ne s\'exécute pas');
        expect(
          <String>{for (final ids in tapped) ids.first},
          <String>{'a0-r0', 'a0-r1', 'a0-r2'},
          reason: 'le déclencheur affiché, lui, s\'atteint au clavier',
        );
      });
    }

    testWidgets('boutons affichés : ils s\'activent, le déclencheur caché non',
        (tester) async {
      final log = <String>[];
      final tapped = <List<String>>[];
      await _mount(
        tester,
        interaction: ZListInteraction(
          actionsFor: _loggedActions(2, log),
          actionsTrigger: _trigger(tapped),
        ),
      );
      expect(_actionButtons(tester), 6);

      await _activateEverythingByKeyboard(tester);

      expect(tapped, isEmpty);
      expect(log.toSet(), <String>{
        for (final row in _rows) ...<String>['a0-${row.id}', 'a1-${row.id}'],
      });
    });

    testWidgets('une colonne rétrécie bascule aussi le focus', (tester) async {
      final log = <String>[];
      final tapped = <List<String>>[];
      await _mount(
        tester,
        interaction: ZListInteraction(
          actionsFor: _loggedActions(3, log),
          actionsTrigger: _trigger(tapped),
        ),
        renderer: const ZSfDataGridRenderer(allowColumnResizing: true),
      );
      expect(_actionButtons(tester), 9);

      _grid(tester).onColumnResizeUpdate!(
        ColumnResizeUpdateDetails(
          column: _grid(tester).columns.last,
          columnIndex: 2,
          width: 100,
        ),
      );
      await tester.pumpAndSettle();
      expect(_actionButtons(tester), 0);

      await _activateEverythingByKeyboard(tester);
      expect(log, isEmpty);
      expect(tapped, isNotEmpty);
    });
  });

  group('boutons en ligne alors qu\'un déclencheur est fourni', () {
    for (final direction in TextDirection.values) {
      testWidgets(
          '${direction.name} : chaque bouton est annoncé, à sa place, et tape '
          'le geste de SA ligne', (tester) async {
        final semantics = tester.ensureSemantics();
        final log = <String>[];
        await _mount(
          tester,
          direction: direction,
          interaction: ZListInteraction(
            actionsFor: _loggedActions(3, log),
            actionsTrigger: _trigger(<List<String>>[]),
          ),
        );
        expect(_triggers, findsNothing);
        for (var i = 0; i < 3; i++) {
          expect(find.semantics.byLabel('Action $i'), findsNWidgets(3));
        }
        expect(
          find.semantics.byPredicate((n) => n.tooltip == 'Plus d\'actions'),
          findsNothing,
        );

        for (final row in _rows) {
          final name =
              tester.getCenter(find.text(row.cells['name']! as String));
          final rowY = name.dy;
          final centers = <Offset>[
            for (var i = 0; i < 3; i++)
              for (final element in find.byIcon(_icons[i]).evaluate())
                if ((tester.getCenter(find.byWidget(element.widget)).dy - rowY)
                        .abs() <
                    1)
                  tester.getCenter(find.byWidget(element.widget)),
          ];
          expect(centers, hasLength(3));
          // Colonne en FIN de grille : à droite des données, ou à leur gauche
          // en lecture droite-à-gauche, où l'ordre des boutons s'inverse
          // aussi.
          final ltr = direction == TextDirection.ltr;
          expect(centers.every((c) => (c.dx > name.dx) == ltr), isTrue);
          expect(centers[0].dx < centers[1].dx, ltr);
          for (final center in centers) {
            await tester.tapAt(center);
          }
        }
        await tester.pump();
        expect(log, <String>[
          for (final row in _rows)
            for (var i = 0; i < 3; i++) 'a$i-${row.id}',
        ]);
        semantics.dispose();
      });
    }
  });

  group('colonne repliée', () {
    for (final collapsed in <bool>[true, false]) {
      testWidgets(
          '360 dp, 12 colonnes larges, repli '
          '${collapsed ? 'demandé' : 'd\'office'} : figée, déclencheur à '
          'l\'écran avant et après défilement', (tester) async {
        final tapped = <List<String>>[];
        await _mount(
          tester,
          surface: const Size(360, 800),
          request: _wideRequest,
          interaction: ZListInteraction(
            actionsFor: _actionsFor(7),
            actionsTrigger: _trigger(tapped),
            actionsCollapsed: collapsed,
          ),
        );
        expect(tester.takeException(), isNull);
        expect(_grid(tester).footerFrozenColumnsCount, 1);
        expect(_actionsColumnWidth(tester), 48 + 16);

        void expectTriggersOnScreen() {
          expect(_triggers, findsNWidgets(3));
          for (var r = 0; r < 3; r++) {
            final rect =
                tester.getRect(find.byKey(ValueKey<String>('trigger-r$r')));
            expect(rect.left, greaterThanOrEqualTo(360 - 64));
            expect(rect.right, lessThanOrEqualTo(360));
          }
        }

        expectTriggersOnScreen();
        await tester.drag(
          find.text('valeur assez longue 1-0'),
          const Offset(-900, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('valeur assez longue 1-0'), findsNothing);
        expectTriggersOnScreen();
        await tester.tap(find.byKey(const ValueKey<String>('trigger-r1')));
        expect(tapped.single, hasLength(7));
      });
    }

    testWidgets('freezeActionsColumn: false : le repli d\'office a lieu, sans '
        'colonne figée', (tester) async {
      await _mount(
        tester,
        surface: const Size(600, 600),
        renderer: const ZSfDataGridRenderer(freezeActionsColumn: false),
        interaction: ZListInteraction(
          actionsFor: _actionsFor(7),
          actionsTrigger: _trigger(<List<String>>[]),
        ),
      );

      expect(_actionButtons(tester), 0);
      expect(_triggers, findsNWidgets(3));
      expect(_actionsColumnWidth(tester), 48 + 16);
      expect(_grid(tester).footerFrozenColumnsCount, 0);
    });
  });

  group('teinte de ligne', () {
    for (final direction in TextDirection.values) {
      testWidgets(
          '${direction.name} : le libellé reste annoncé, une fois par ligne, '
          'quand la première colonne sort de l\'écran', (tester) async {
        final semantics = tester.ensureSemantics();
        await _mount(
          tester,
          surface: const Size(800, 600),
          request: _wideRequest,
          direction: direction,
          interaction: ZListInteraction(
            tintFor: (row) => row.id == 'r2'
                ? null
                : const ZRowTint(Color(0xFF112233), semanticLabel: 'Relancée'),
          ),
        );
        final labelled = find.semantics.byLabel(RegExp('Relancée'));
        expect(labelled, findsNWidgets(2));

        final towardsEnd = direction == TextDirection.ltr ? -1.0 : 1.0;
        for (final distance in <double>[500, 900, 100000]) {
          await tester.dragFrom(
            const Offset(400, 72),
            Offset(towardsEnd * distance, 0),
          );
          await tester.pumpAndSettle();
          expect(find.text('valeur assez longue 0-0'), findsNothing);
          expect(labelled, findsNWidgets(2));
        }

        // Retour au début : la première colonne le porte de nouveau.
        await tester.dragFrom(
          const Offset(400, 72),
          Offset(-towardsEnd * 100000, 0),
        );
        await tester.pumpAndSettle();
        expect(find.text('valeur assez longue 0-0'), findsOneWidget);
        expect(labelled, findsNWidgets(2));
        semantics.dispose();
      });
    }

    testWidgets('sur une ligne sélectionnée, la couleur de sélection remplace '
        'la teinte ; la désélection la rend', (tester) async {
      const tint = Color(0xFF112233);
      Future<void> mountWith(Set<String> selected) => _mount(
            tester,
            interaction: ZListInteraction(
              mode: ZListSelectionMode.multiple,
              selectedIds: selected,
              onSelectionChanged: (_) {},
              tintFor: (row) => const ZRowTint(tint),
            ),
          );

      await mountWith(const <String>{'r0'});
      expect(await paintedBeside(tester, 'Alice'), isNot(tint),
          reason: 'la sélection doit se voir sur une ligne teintée');
      expect(await paintedBeside(tester, 'Bob'), tint);

      await mountWith(const <String>{});
      expect(await paintedBeside(tester, 'Alice'), tint);
    });

    testWidgets('couleur de ligne native et libellé annoncé', (tester) async {
      final semantics = tester.ensureSemantics();
      await _mount(
        tester,
        interaction: ZListInteraction(
          tintFor: (row) => row.cells['status'] == 'a'
              ? const ZRowTint(Color(0xFF112233), semanticLabel: 'Relancée')
              : null,
        ),
      );

      final source = _grid(tester).source;
      expect(
        <Color?>[for (final r in source.effectiveRows) source.buildRow(r)!.color],
        <Color?>[const Color(0xFF112233), null, const Color(0xFF112233)],
      );
      expect(find.bySemanticsLabel(RegExp('Relancée')), findsNWidgets(2));
      semantics.dispose();
    });

    testWidgets('la teinte suit l\'état de l\'application sans changement de '
        'données', (tester) async {
      final semantics = tester.ensureSemantics();
      final relance = ValueNotifier<bool>(true);
      addTearDown(relance.dispose);
      tester.view.physicalSize = const Size(1400, 600);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<bool>(
              valueListenable: relance,
              builder: (context, value, _) => const ZSfDataGridRenderer().build(
                context,
                _request, // MÊME requête : les données ne changent pas.
                interaction: ZListInteraction(
                  tintFor: (row) => row.id != 'r0'
                      ? null
                      : value
                          ? const ZRowTint(
                              Color(0xFF112233),
                              semanticLabel: 'Relancée',
                            )
                          : const ZRowTint(
                              Color(0xFF445566),
                              semanticLabel: 'Répondue',
                            ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel(RegExp('Relancée')), findsOneWidget);

      relance.value = false;
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsLabel(RegExp('Répondue')),
        findsOneWidget,
        reason: 'la ligne déjà peinte doit être repeinte avec sa nouvelle '
            'teinte',
      );
      expect(find.bySemanticsLabel(RegExp('Relancée')), findsNothing);
      semantics.dispose();
    });

    testWidgets('sans teinte : aucune couleur de ligne', (tester) async {
      await _mount(
        tester,
        interaction: ZListInteraction(actionsFor: _actionsFor(1)),
      );
      final source = _grid(tester).source;
      for (final row in source.effectiveRows) {
        expect(source.buildRow(row)!.color, isNull);
      }
    });
  });

  group('action inerte', () {
    testWidgets('le bouton de grille annonce le motif d\'inertie',
        (tester) async {
      final semantics = tester.ensureSemantics();
      await _mount(
        tester,
        interaction: ZListInteraction(
          actionsFor: (row) => <ZResolvedRowAction>[
            ZResolvedRowAction(
              id: 'delete',
              labelKey: 'Supprimer',
              enabled: false,
              icon: Icons.delete,
              disabledReasonKey: 'Dossier clos',
              onInvoke: () {},
            ),
            ZResolvedRowAction(
              id: 'edit',
              labelKey: 'Modifier',
              enabled: true,
              icon: Icons.edit,
              disabledReasonKey: 'Jamais annoncé',
              onInvoke: () {},
            ),
          ],
        ),
      );

      // Nœud du bouton de ligne (conteneur nommé par son libellé).
      final inert = tester.getSemantics(find.bySemanticsLabel('Supprimer').first);
      expect(inert.hint, 'Dossier clos');
      final flags = inert.getSemanticsData().flagsCollection;
      expect(flags.isButton, isTrue);
      expect(flags.isEnabled, Tristate.isFalse);
      expect(
        tester.getSemantics(find.bySemanticsLabel('Modifier').first).hint,
        isEmpty,
        reason: 'une action offerte n\'annonce aucun motif',
      );
      semantics.dispose();
    });
  });
}
