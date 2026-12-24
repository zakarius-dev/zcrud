// Gardes des GESTES DE LIGNE et de la TEINTE quand l'écran ne possède pas la
// tuile — grille de données en tête.
//
// Ce que ces gardes tiennent :
//   * en grille, les gestes de ligne descendent TOUJOURS dans la liste, quelle
//     que soit la présentation : en `menu` (et `contextMenu`, `auto` au-delà du
//     seuil), la grille reçoit les actions, un déclencheur et
//     `actionsCollapsed: true` — avant correctif, elle ne recevait AUCUN geste
//     dès que la présentation n'était pas en ligne ;
//   * le déclencheur fourni ouvre le MÊME menu que la voie tuiles, avec les
//     gestes de SA ligne (l'invocation atteint l'entité visée) ;
//   * en `inline`, gestes transmis, `actionsCollapsed: false`, déclencheur
//     fourni comme repli ;
//   * un layout à tuile PROPRE garde ses boutons en `menu` ; la tuile de
//     l'écran garde sa voie (menu dans la tuile, rien de plus à la liste) ;
//   * en grille, un geste refusé par les droits est absent du menu, et la
//     corbeille offre ses propres gestes ;
//   * `rowColor` y lit l'ACL de l'écran, et une levée n'y coûte que la teinte ;
//   * la teinte décidée sur l'entité atteint la grille : `tintFor` d'une ligne
//     rend la teinte de l'entité correspondante, libellé compris.
//
// Aucune grille réelle ici (ce paquet ne dépend pas de `zcrud_list`) : un
// renderer capteur héberge le déclencheur reçu dans la « cellule » de chaque
// ligne, comme le ferait le backend.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_menu/zcrud_menu.dart' show ZActionMenu;
import 'package:zcrud_screen/zcrud_screen.dart';

import 'support/fixtures.dart';

/// Renderer capteur : relève l'interaction, et héberge le déclencheur reçu
/// dans une cellule par ligne.
class _CellRenderer extends ZListRenderer {
  ZListInteraction? interaction;
  ZListRenderRequest? request;

  @override
  Widget build(
    BuildContext context,
    ZListRenderRequest request, {
    ZListInteraction? interaction,
  }) {
    this.request = request;
    this.interaction = interaction;
    final actionsFor = interaction?.actionsFor;
    final trigger = interaction?.actionsTrigger;
    return Column(
      children: <Widget>[
        for (final row in request.rows)
          Row(
            key: ValueKey<String>('cell-${row.id}'),
            children: <Widget>[
              Text('ligne-${row.cells['name']}'),
              if (actionsFor != null && trigger != null)
                Builder(
                  builder: (context) {
                    final actions = actionsFor(row);
                    return actions.isEmpty
                        ? const SizedBox.shrink()
                        : trigger(context, actions);
                  },
                ),
            ],
          ),
      ],
    );
  }

  ZListRow row(String id) =>
      request!.rows.firstWhere((candidate) => candidate.id == id);
}

const List<Item> _seed = <Item>[
  Item(id: 'i1', name: 'Alpha', qty: 1),
  Item(id: 'i2', name: 'Beta', qty: 2),
];

/// Action de l'application qui enregistre l'entité atteinte.
ZRowAction<Item> _ping(List<String> touched) => ZRowAction<Item>(
  id: 'ping',
  labelKey: 'ping',
  icon: Icons.bolt,
  onInvoke: (context, entity) => touched.add(entity.name),
);

Future<_CellRenderer> _pumpGrid(
  WidgetTester tester, {
  required FakeItemRepo repo,
  required List<String> touched,
  required ZRowActionsPresentation presentation,
  int inlineActionLimit = 2,
  ZListLayout layout = const ZListDataGridLayout(),
  ZRowTintBuilder<Item>? rowColor,
  ZAcl? screenAcl,
}) async {
  final renderer = _CellRenderer();
  await pumpScreen(
    tester,
    ZcrudScope(
      acl: const ZAllowAllAcl(),
      listRenderer: renderer,
      child: ZCrudScreen<Item>(
        title: 'Items',
        source: ZCrudSource<Item>.repository(repo),
        registry: buildItemRegistry(),
        layout: layout,
        rowActionsPresentation: presentation,
        inlineActionLimit: inlineActionLimit,
        rowActions: <ZRowAction<Item>>[_ping(touched)],
        rowColor: rowColor,
        acl: screenAcl,
      ),
    ),
    acl: null,
  );
  return renderer;
}

void main() {
  group('Gestes de ligne en grille de données', () {
    testWidgets('menu : la grille reçoit les gestes, un déclencheur et '
        'actionsCollapsed ; le déclencheur ouvre le menu de SA ligne', (
      tester,
    ) async {
      final repo = FakeItemRepo(_seed);
      addTearDown(repo.dispose);
      final touched = <String>[];
      final renderer = await _pumpGrid(
        tester,
        repo: repo,
        touched: touched,
        presentation: ZRowActionsPresentation.menu,
      );
      final interaction = renderer.interaction;
      expect(
        interaction?.actionsFor,
        isNotNull,
        reason: 'les gestes ne disparaissent pas en présentation menu',
      );
      expect(interaction?.actionsTrigger, isNotNull);
      expect(interaction?.actionsCollapsed, isTrue);
      expect(<String>[
        for (final a in interaction!.actionsFor!(renderer.row('i2'))) a.id,
      ], contains('ping'));

      // Un déclencheur par ligne, celui de la voie tuiles.
      expect(find.byType(ZRowActionsTrigger), findsNWidgets(2));
      expect(find.byType(ZActionMenu), findsNWidgets(2));
      await tester.tap(
        find.descendant(
          of: find.byKey(const ValueKey<String>('cell-i2')),
          matching: find.byType(ZRowActionsTrigger),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('ping'), findsOneWidget);
      await tester.tap(find.text('ping'));
      await tester.pumpAndSettle();
      expect(touched, <String>[
        'Beta',
      ], reason: 'l\'invocation atteint l\'entité de la ligne visée');
    });

    testWidgets('contextMenu, et auto au-delà du seuil : repliés aussi', (
      tester,
    ) async {
      final repo = FakeItemRepo(_seed);
      addTearDown(repo.dispose);
      for (final presentation in <ZRowActionsPresentation>[
        ZRowActionsPresentation.contextMenu,
        ZRowActionsPresentation.auto,
      ]) {
        final renderer = await _pumpGrid(
          tester,
          repo: repo,
          touched: <String>[],
          presentation: presentation,
        );
        final interaction = renderer.interaction;
        expect(interaction?.actionsFor, isNotNull, reason: '$presentation');
        expect(interaction?.actionsTrigger, isNotNull, reason: '$presentation');
        expect(interaction?.actionsCollapsed, isTrue, reason: '$presentation');
      }
      // Contre-témoin : `auto` sous le seuil garde les boutons.
      final renderer = await _pumpGrid(
        tester,
        repo: repo,
        touched: <String>[],
        presentation: ZRowActionsPresentation.auto,
        inlineActionLimit: 10,
      );
      expect(renderer.interaction?.actionsCollapsed, isFalse);
      expect(renderer.interaction?.actionsTrigger, isNotNull);
    });

    testWidgets(
      'inline : gestes transmis, non repliés, déclencheur fourni en repli',
      (tester) async {
        final repo = FakeItemRepo(_seed);
        addTearDown(repo.dispose);
        final renderer = await _pumpGrid(
          tester,
          repo: repo,
          touched: <String>[],
          presentation: ZRowActionsPresentation.inline,
        );
        final interaction = renderer.interaction;
        expect(interaction?.actionsFor, isNotNull);
        expect(interaction?.actionsCollapsed, isFalse);
        expect(interaction?.actionsTrigger, isNotNull);
      },
    );

    testWidgets('layout à tuile propre + menu : les boutons restent', (
      tester,
    ) async {
      final repo = FakeItemRepo(_seed);
      addTearDown(repo.dispose);
      await _pumpGrid(
        tester,
        repo: repo,
        touched: <String>[],
        presentation: ZRowActionsPresentation.menu,
        layout: ZListBuilderLayout(
          itemBuilder: (context, row, columns) =>
              Text('tuile-${row.cells['name']}'),
        ),
      );
      final list = tester.widget<DynamicList<Item>>(
        find.byType(DynamicList<Item>),
      );
      expect(
        list.rowActions,
        isNotNull,
        reason: 'l\'écran ne possède pas cette tuile : les gestes descendent',
      );
      expect(find.byIcon(Icons.bolt), findsNWidgets(2));
    });

    testWidgets(
      'tuile de l\'écran + menu : voie tuiles inchangée (menu dans la '
      'tuile, rien de replié à la liste)',
      (tester) async {
        final repo = FakeItemRepo(_seed);
        addTearDown(repo.dispose);
        await pumpScreen(
          tester,
          ZCrudScreen<Item>(
            title: 'Items',
            source: ZCrudSource<Item>.repository(repo),
            registry: buildItemRegistry(),
            rowActionsPresentation: ZRowActionsPresentation.menu,
            rowActions: <ZRowAction<Item>>[_ping(<String>[])],
          ),
        );
        final list = tester.widget<DynamicList<Item>>(
          find.byType(DynamicList<Item>),
        );
        expect(list.rowActions, isNull);
        expect(list.rowActionsTrigger, isNull);
        expect(list.rowActionsCollapsed, isFalse);
        expect(find.byType(ZRowActionsMenu), findsNWidgets(2));
        expect(find.byType(ZRowActionsTrigger), findsNWidgets(2));
      },
    );
  });

  group('Droits et corbeille en grille de données', () {
    /// Ouvre le menu de la ligne [id].
    Future<void> openMenu(WidgetTester tester, String id) async {
      await tester.tap(
        find.descendant(
          of: find.byKey(ValueKey<String>('cell-$id')),
          matching: find.byType(ZRowActionsTrigger),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('un geste refusé par les droits est ABSENT du menu', (
      tester,
    ) async {
      final repo = FakeItemRepo(_seed);
      addTearDown(repo.dispose);
      await _pumpGrid(
        tester,
        repo: repo,
        touched: <String>[],
        presentation: ZRowActionsPresentation.menu,
        screenAcl: const DenyAcl(<ZCrudAction>{ZCrudAction.delete}),
      );
      await openMenu(tester, 'i2');
      expect(find.byIcon(Icons.delete_outline), findsNothing);
      expect(find.byIcon(Icons.edit_outlined), findsOneWidget);
      expect(find.text('ping'), findsOneWidget);
    });

    testWidgets('corbeille : la grille reçoit restauration et purge, et la '
        'restauration atteint sa ligne', (tester) async {
      final repo = FakePurgeableItemRepo(_seed);
      addTearDown(repo.dispose);
      await repo.softDelete('i1');
      await repo.softDelete('i2');
      final renderer = await _pumpGrid(
        tester,
        repo: repo,
        touched: <String>[],
        presentation: ZRowActionsPresentation.menu,
      );
      await openTrashView(tester);
      expect(
        <String>[
          for (final a in renderer.interaction!.actionsFor!(renderer.row('i2')))
            a.id,
        ],
        <String>['restore', 'purge'],
        reason: 'les gestes de la corbeille, et eux seuls',
      );
      expect(renderer.interaction!.actionsCollapsed, isTrue);
      await openMenu(tester, 'i2');
      await tester.tap(find.byIcon(Icons.restore_from_trash));
      await tester.pumpAndSettle();
      expect(repo.restored, <String>['i2']);
    });

    testWidgets('`ZRowActionsTrigger` sans action ne rend rien', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const Scaffold(
          body: ZRowActionsTrigger(actions: <ZResolvedRowAction>[]),
        ),
      );
      expect(find.byType(ZActionMenu), findsNothing);
      expect(find.byIcon(Icons.more_vert), findsNothing);
      expect(tester.getSize(find.byType(ZRowActionsTrigger)), Size.zero);
    });
  });

  group('Teinte de ligne en grille de données', () {
    testWidgets('le contexte reçu lit l\'ACL de l\'ÉCRAN, comme les tuiles', (
      tester,
    ) async {
      final repo = FakeItemRepo(_seed);
      addTearDown(repo.dispose);
      const ecran = DenyAcl(<ZCrudAction>{ZCrudAction.delete});
      for (final layout in <ZListLayout>[
        const ZListDataGridLayout(),
        const ZListBuilderLayout(),
      ]) {
        final lues = <ZAcl?>[];
        final renderer = await _pumpGrid(
          tester,
          repo: repo,
          touched: <String>[],
          presentation: ZRowActionsPresentation.inline,
          layout: layout,
          screenAcl: ecran,
          rowColor: (context, item) {
            lues.add(ZcrudScope.maybeOf(context)?.acl);
            return null;
          },
        );
        if (layout is ZListDataGridLayout) {
          renderer.interaction!.tintFor!(renderer.row('i2'));
          expect(lues, isNotEmpty);
        }
        expect(lues, everyElement(same(ecran)), reason: '$layout');
      }
    });

    testWidgets('un `rowColor` qui LÈVE : pas de teinte, l\'erreur est '
        'signalée, les autres lignes gardent la leur', (tester) async {
      final repo = FakeItemRepo(_seed);
      addTearDown(repo.dispose);
      const teinte = ZRowTint(Color(0xFF123456));
      final renderer = await _pumpGrid(
        tester,
        repo: repo,
        touched: <String>[],
        presentation: ZRowActionsPresentation.inline,
        rowColor: (context, item) =>
            item.qty == 1 ? throw StateError('teinte') : teinte,
      );
      final tintFor = renderer.interaction!.tintFor!;
      expect(tintFor(renderer.row('i2')), teinte);
      expect(tester.takeException(), isNull);
      ZRowTint? rendue = teinte;
      expect(() => rendue = tintFor(renderer.row('i1')), returnsNormally);
      expect(rendue, isNull);
      expect(tester.takeException(), isStateError);
    });

    testWidgets(
      'tintFor d\'une ligne rend la teinte de son entité, libellé compris',
      (tester) async {
        final repo = FakeItemRepo(_seed);
        addTearDown(repo.dispose);
        Color? painted;
        final renderer = await _pumpGrid(
          tester,
          repo: repo,
          touched: <String>[],
          presentation: ZRowActionsPresentation.inline,
          rowColor: (context, item) {
            if (item.qty < 2) return null;
            painted = Theme.of(context).colorScheme.errorContainer;
            return ZRowTint(painted!, semanticLabel: 'relance-${item.name}');
          },
        );
        final tintFor = renderer.interaction?.tintFor;
        expect(tintFor, isNotNull);
        final tint = tintFor!(renderer.row('i2'));
        expect(tint, isNotNull);
        expect(tint!.color, painted);
        expect(tint.semanticLabel, 'relance-Beta');
        expect(
          tintFor(renderer.row('i1')),
          isNull,
          reason: 'une entité non teintée rend une ligne non teintée',
        );
        expect(
          tintFor(const ZListRow(id: 'inconnue', cells: <String, Object?>{})),
          isNull,
          reason: 'une ligne sans entité résolue n\'est pas teintée',
        );
      },
    );

    testWidgets('sans rowColor : aucune teinte transmise', (tester) async {
      final repo = FakeItemRepo(_seed);
      addTearDown(repo.dispose);
      final renderer = await _pumpGrid(
        tester,
        repo: repo,
        touched: <String>[],
        presentation: ZRowActionsPresentation.inline,
      );
      expect(renderer.interaction?.tintFor, isNull);
    });
  });
}
