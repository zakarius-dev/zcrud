// Contrat NEUTRE entre `DynamicList` et un `ZListRenderer` : tri d'en-tête,
// déclencheur replié des actions de ligne, teinte de ligne.
//
// Ce que ces gardes mesurent :
//
// (a) DÉFAUTS NEUTRES — une interaction qui ne renseigne pas ces membres
//     décrit le rendu d'avant : aucun tri, aucun déclencheur, aucune teinte.
//     Un `DynamicList` qui ne les reçoit pas n'ouvre toujours aucune
//     interaction hors sélection et actions ;
// (b) TRANSMISSION — chaque nouveau paramètre de `DynamicList` arrive TEL QUEL
//     (même identité pour les fonctions) dans l'interaction du renderer ;
// (c) OUVERTURE — un rappel de tri seul, ou une teinte seule, suffisent à
//     construire l'interaction (sans eux, le renderer ne les recevrait
//     jamais) ; un `sorts` sans rappel, ou un déclencheur sans actions, n'en
//     ouvrent pas (ils sont ignorés par contrat) ;
// (d) NON-RÉGRESSION des vues du cœur — un tri ou une teinte seuls ne font pas
//     basculer une vue `builder` sur sa variante actionnable (cases, boutons).
//
// Le renderer est un CAPTEUR défini ici : aucun `zcrud_list`, aucun Syncfusion.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

/// Renderer capteur : retient la dernière interaction reçue et le nombre
/// d'appels (pour distinguer « appelé sans interaction » de « jamais appelé »).
class _CapturingRenderer extends ZListRenderer {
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
    return const SizedBox(key: ValueKey('rendered'));
  }
}

const _fields = <ZFieldSpec>[
  ZFieldSpec(name: 'name', type: EditionFieldType.text),
];

const _rows = <ZListRow>[
  ZListRow(id: '1', cells: <String, Object?>{'name': 'Alice'}),
  ZListRow(id: '2', cells: <String, Object?>{'name': 'Bob'}),
];

Widget _host(Widget child) =>
    Directionality(textDirection: TextDirection.ltr, child: child);

void main() {
  group('(a) défauts neutres', () {
    test('ZListInteraction() : aucun tri, aucun déclencheur, aucune teinte', () {
      const interaction = ZListInteraction();
      expect(interaction.sorts, isEmpty);
      expect(interaction.onSortChanged, isNull);
      expect(interaction.actionsTrigger, isNull);
      expect(interaction.actionsCollapsed, isFalse);
      expect(interaction.tintFor, isNull);
    });

    testWidgets(
        'DynamicList sans les nouveaux paramètres : interaction (ouverte par '
        'les actions) sans tri, sans déclencheur, sans teinte', (tester) async {
      final renderer = _CapturingRenderer();
      await tester.pumpWidget(_host(DynamicList<ZEntity>.rows(
        _fields,
        _rows,
        renderer: renderer,
        rowActions: const <ZRowAction<ZEntity>>[],
      )));

      final interaction = renderer.interaction;
      expect(interaction, isNotNull,
          reason: 'les actions ouvrent l\'interaction : témoin de montage');
      expect(interaction!.actionsFor, isNotNull);
      expect(interaction.sorts, isEmpty);
      expect(interaction.onSortChanged, isNull);
      expect(interaction.actionsTrigger, isNull);
      expect(interaction.actionsCollapsed, isFalse);
      expect(interaction.tintFor, isNull);
    });

    testWidgets(
        'constructeur principal : mêmes défauts neutres que `DynamicList.rows`',
        (tester) async {
      final renderer = _CapturingRenderer();
      await tester.pumpWidget(_host(DynamicList<ZEntity>(
        fields: _fields,
        state: const ZListReady(_rows),
        renderer: renderer,
        rowActions: const <ZRowAction<ZEntity>>[],
      )));

      final interaction = renderer.interaction!;
      expect(interaction.sorts, isEmpty);
      expect(interaction.onSortChanged, isNull);
      expect(interaction.actionsTrigger, isNull);
      expect(interaction.actionsCollapsed, isFalse);
      expect(interaction.tintFor, isNull);
    });

    testWidgets(
        'DynamicList nu : le renderer est appelé SANS interaction (rien à '
        'transmettre)', (tester) async {
      final renderer = _CapturingRenderer();
      await tester.pumpWidget(
        _host(DynamicList<ZEntity>.rows(_fields, _rows, renderer: renderer)),
      );
      expect(renderer.calls, greaterThan(0));
      expect(renderer.interaction, isNull);
    });
  });

  group('(b)(c) transmission et ouverture', () {
    testWidgets(
        'rappel de tri SEUL : l\'interaction est construite et porte `sorts` '
        'et le rappel, à l\'identique', (tester) async {
      final renderer = _CapturingRenderer();
      final demandes = <List<ZSort>>[];
      void onSort(List<ZSort> sorts) => demandes.add(sorts);
      const tri = <ZSort>[ZSort('name', ZSortDirection.desc)];

      await tester.pumpWidget(_host(DynamicList<ZEntity>.rows(
        _fields,
        _rows,
        renderer: renderer,
        sorts: tri,
        onSortChanged: onSort,
      )));

      final interaction = renderer.interaction;
      expect(interaction, isNotNull,
          reason: 'sans interaction, le renderer ne recevrait jamais le tri');
      expect(interaction!.sorts, tri);
      expect(interaction.onSortChanged, same(onSort));
      // Le rappel remonte bien jusqu'à l'hôte.
      interaction.onSortChanged!(const <ZSort>[ZSort('name')]);
      expect(demandes, <List<ZSort>>[
        const <ZSort>[ZSort('name')],
      ]);
      // Ni sélection ni actions n'ont été inventées.
      expect(interaction.mode, ZListSelectionMode.none);
      expect(interaction.onSelectionChanged, isNull);
      expect(interaction.actionsFor, isNull);
    });

    testWidgets('teinte SEULE : l\'interaction est construite et porte la '
        'fonction de teinte, à l\'identique', (tester) async {
      final renderer = _CapturingRenderer();
      const teinte = ZRowTint(Color(0xFF00FF00), semanticLabel: 'ok');
      ZRowTint? tintOf(ZListRow row) => row.id == '2' ? teinte : null;

      await tester.pumpWidget(_host(DynamicList<ZEntity>.rows(
        _fields,
        _rows,
        renderer: renderer,
        rowTint: tintOf,
      )));

      final interaction = renderer.interaction;
      expect(interaction, isNotNull,
          reason: 'sans interaction, le renderer ne recevrait jamais la teinte');
      expect(interaction!.tintFor, same(tintOf));
      expect(interaction.tintFor!(_rows[1]), teinte);
      expect(interaction.tintFor!(_rows[0]), isNull);
      expect(interaction.actionsFor, isNull);
      expect(interaction.onSortChanged, isNull);
    });

    testWidgets(
        'déclencheur et repli : transmis tels quels avec les actions de ligne',
        (tester) async {
      final renderer = _CapturingRenderer();
      Widget trigger(BuildContext context, List<ZResolvedRowAction> actions) =>
          const SizedBox.shrink();

      await tester.pumpWidget(_host(DynamicList<ZEntity>.rows(
        _fields,
        _rows,
        renderer: renderer,
        rowActions: const <ZRowAction<ZEntity>>[],
        rowActionsTrigger: trigger,
        rowActionsCollapsed: true,
      )));

      final interaction = renderer.interaction!;
      expect(interaction.actionsFor, isNotNull);
      expect(interaction.actionsTrigger, same(trigger));
      expect(interaction.actionsCollapsed, isTrue);
    });

    testWidgets(
        'tous les membres ensemble, avec une sélection : rien ne se perd sur '
        'la voie qui écoute la tranche de sélection', (tester) async {
      final renderer = _CapturingRenderer();
      final selection =
          ZListSelectionController(mode: ZListSelectionMode.multiple);
      addTearDown(selection.dispose);
      void onSort(List<ZSort> sorts) {}
      ZRowTint? tintOf(ZListRow row) => null;
      Widget trigger(BuildContext context, List<ZResolvedRowAction> actions) =>
          const SizedBox.shrink();
      const tri = <ZSort>[ZSort('name')];

      await tester.pumpWidget(_host(DynamicList<ZEntity>.rows(
        _fields,
        _rows,
        renderer: renderer,
        selection: selection,
        rowActions: const <ZRowAction<ZEntity>>[],
        sorts: tri,
        onSortChanged: onSort,
        rowActionsTrigger: trigger,
        rowActionsCollapsed: true,
        rowTint: tintOf,
      )));

      final interaction = renderer.interaction!;
      expect(interaction.mode, ZListSelectionMode.multiple);
      expect(interaction.sorts, tri);
      expect(interaction.onSortChanged, same(onSort));
      expect(interaction.actionsTrigger, same(trigger));
      expect(interaction.actionsCollapsed, isTrue);
      expect(interaction.tintFor, same(tintOf));
    });

    testWidgets(
        '`sorts` sans rappel, déclencheur sans actions : ignorés, aucune '
        'interaction n\'est ouverte pour eux', (tester) async {
      final renderer = _CapturingRenderer();
      await tester.pumpWidget(_host(DynamicList<ZEntity>.rows(
        _fields,
        _rows,
        renderer: renderer,
        sorts: const <ZSort>[ZSort('name')],
        rowActionsTrigger: (context, actions) => const SizedBox.shrink(),
        rowActionsCollapsed: true,
      )));
      expect(renderer.calls, greaterThan(0));
      expect(renderer.interaction, isNull);
    });
  });

  group('(d) vues rendues dans le cœur', () {
    testWidgets(
        'vue `builder` : un tri ou une teinte seuls ne la rendent pas '
        'actionnable (ni case, ni ligne d\'actions)', (tester) async {
      await tester.pumpWidget(_host(DynamicList<ZEntity>.rows(
        _fields,
        _rows,
        layout: ZListBuilderLayout(
          itemBuilder: (context, row, columns) =>
              Text('${row.cells['name']}', key: ValueKey('tile_${row.id}')),
        ),
        onSortChanged: (sorts) {},
        rowTint: (row) => const ZRowTint(Color(0xFF00FF00)),
      )));

      // Témoin : les tuiles sont rendues.
      expect(find.byKey(const ValueKey('tile_1')), findsOneWidget);
      expect(find.byKey(const ValueKey('tile_2')), findsOneWidget);
      // La variante actionnable enveloppe chaque tuile d'une rangée keyée.
      expect(find.byKey(const ValueKey('zListRow_1')), findsNothing);
      expect(find.byKey(const ValueKey('zListRow_2')), findsNothing);
    });
  });
}
