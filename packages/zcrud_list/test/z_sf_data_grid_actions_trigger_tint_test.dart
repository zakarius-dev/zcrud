// Présentation des actions de ligne par un DÉCLENCHEUR unique
// (`ZListInteraction.actionsTrigger` / `actionsCollapsed`), TEINTE de ligne
// (`ZListInteraction.tintFor`) et motif d'une action inerte.
//
// Défauts tenus à distance :
// - une présentation « menu » perdait tous ses gestes en grille, et des boutons
//   trop nombreux débordaient de leur cellule ou quittaient l'écran ;
// - une teinte déclarée n'atteignait pas la grille, ou ne suivait pas un
//   changement d'état quand les données ne changeaient pas ;
// - le bouton de grille n'annonçait pas pourquoi une action est inerte, quand
//   la tuile le fait.
//
// Les gardes relèvent ce qui est RÉELLEMENT construit à l'écran (finders qui
// ignorent l'arrière-plan), les taps réellement reçus et l'arbre sémantique.
import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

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
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Builder(
          builder: (context) =>
              renderer.build(context, _request, interaction: interaction),
        ),
      ),
    ),
  );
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
      // La cellule d'actions adaptative qui l'héberge (type privé du paquet).
      final cell = tester.getRect(
        find.ancestor(
          of: triggerFinder,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget.runtimeType.toString() == '_ZActionsFitOrTrigger',
          ),
        ),
      );
      expect(cell.width, greaterThan(100));
      expect(trigger.width, 48);
      expect(
        trigger.left,
        closeTo(cell.left, 0.5),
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

  group('teinte de ligne', () {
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
