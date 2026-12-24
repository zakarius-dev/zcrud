// Rappels de l'HÔTE lus par la grille : combien de fois, et que se passe-t-il
// quand l'un d'eux lève.
//
// Défauts tenus à distance :
// - la largeur de la colonne d'actions résolvait les gestes de TOUTES les
//   lignes à chaque reconstruction : droits × gestes × lignes pour une case
//   cochée ;
// - chaque teinte déjà peinte était relue à chaque reconstruction, et une
//   ligne sortie de l'écran suffisait à notifier la grille sans fin ;
// - une fonction de l'hôte qui levait sur UNE ligne faisait tomber toute la
//   grille.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

import 'support/z_pixels.dart';

ZListRenderRequest _request(
  int rowCount, {
  String Function(Object? value, Map<String, Object?> row)? formatWithRow,
}) =>
    ZListRenderRequest(
      columns: <ZListColumn>[
        ZListColumn(
          name: 'name',
          header: 'Nom',
          type: EditionFieldType.text,
          order: 0,
          format: (value) => '$value',
        ),
        ZListColumn(
          name: 'total',
          header: 'Total',
          type: EditionFieldType.text,
          order: 1,
          format: (value) => 'simple $value',
          formatWithRow: formatWithRow,
        ),
      ],
      rows: <ZListRow>[
        for (var i = 0; i < rowCount; i++)
          ZListRow(
            id: 'r$i',
            cells: <String, Object?>{'name': 'nom $i', 'total': i},
          ),
      ],
    );

ZResolvedRowAction _action(String id, {IconData? icon = Icons.edit}) =>
    ZResolvedRowAction(
      id: id,
      labelKey: id,
      enabled: true,
      icon: icon,
      onInvoke: () {},
    );

List<ZResolvedRowAction> _actions(int count) => <ZResolvedRowAction>[
      for (var i = 0; i < count; i++) _action('a$i'),
    ];

Widget _trigger(BuildContext context, List<ZResolvedRowAction> actions) =>
    IconButton(icon: const Icon(Icons.more_vert), onPressed: () {});

/// Monte la grille sous un hôte reconstructible : chaque appel de la fonction
/// rendue reconstruit l'interaction (fonctions d'identité NEUVE), comme le
/// fait une case cochée.
Future<Future<void> Function()> _mount(
  WidgetTester tester, {
  required ZListRenderRequest request,
  required ZListInteraction Function() interaction,
  ZSfDataGridRenderer renderer = const ZSfDataGridRenderer(),
  Size surface = const Size(1400, 700),
}) async {
  tester.view.physicalSize = surface;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  late StateSetter rebuild;
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            return renderer.build(
              context,
              request,
              interaction: interaction(),
            );
          },
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return () async {
    rebuild(() {});
    await tester.pumpAndSettle();
  };
}

SfDataGrid _grid(WidgetTester tester) =>
    tester.widget<SfDataGrid>(find.byType(SfDataGrid));

double _actionsWidth(WidgetTester tester) =>
    _grid(tester).columns.last.actualWidth;

double _derived(int count) => count * 48.0 + 16;

void main() {
  const rowCount = 2000;

  group('gestes : résolus pour ce qui est à l\'écran', () {
    testWidgets('$rowCount lignes, une case cochée : le résolveur n\'est pas '
        'rappelé pour toutes les lignes', (tester) async {
      var calls = 0;
      var selected = <String>{};
      final request = _request(rowCount);
      final rebuild = await _mount(
        tester,
        request: request,
        interaction: () => ZListInteraction(
          mode: ZListSelectionMode.multiple,
          selectedIds: selected,
          onSelectionChanged: (_) {},
          // Fonction d'identité neuve à chaque reconstruction.
          actionsFor: (row) {
            calls++;
            return _actions(3);
          },
        ),
      );
      expect(_actionsWidth(tester), _derived(3));

      calls = 0;
      selected = <String>{'r1'};
      await rebuild();

      expect(_grid(tester).controller!.selectedRows, hasLength(1));
      expect(calls, greaterThan(0), reason: 'les lignes à l\'écran, elles, '
          'relisent leurs gestes');
      expect(calls, lessThan(100),
          reason: 'le coût suit l\'écran, pas la longueur de la liste');
    });

    testWidgets('actions repliées : aucun relevé, même au montage',
        (tester) async {
      var calls = 0;
      await _mount(
        tester,
        request: _request(rowCount),
        interaction: () => ZListInteraction(
          actionsFor: (row) {
            calls++;
            return _actions(7);
          },
          actionsTrigger: _trigger,
          actionsCollapsed: true,
        ),
      );

      expect(_actionsWidth(tester), 48 + 16);
      expect(_grid(tester).footerFrozenColumnsCount, 1);
      expect(calls, lessThan(200));
    });

    testWidgets('des droits élargis ou retirés redimensionnent la colonne',
        (tester) async {
      var count = 2;
      final rebuild = await _mount(
        tester,
        request: _request(rowCount),
        interaction: () {
          final current = count;
          return ZListInteraction(actionsFor: (_) => _actions(current));
        },
      );
      expect(_actionsWidth(tester), _derived(2));

      count = 5;
      await rebuild();
      expect(tester.takeException(), isNull);
      expect(_actionsWidth(tester), _derived(5));

      count = 1;
      await rebuild();
      expect(_actionsWidth(tester), _derived(1),
          reason: 'une largeur gardée de l\'ancien relevé serait fausse');
    });

    testWidgets('des droits qui changent HORS de l\'écran sont pris en compte '
        'quand leurs lignes y viennent, sans débordement', (tester) async {
      var wide = false;
      final rebuild = await _mount(
        tester,
        request: _request(rowCount),
        interaction: () => ZListInteraction(
          actionsFor: (row) =>
              _actions(wide && int.parse(row.id.substring(1)) >= 500 ? 5 : 2),
        ),
      );
      wide = true;
      await rebuild();
      expect(_actionsWidth(tester), _derived(2),
          reason: 'rien n\'a changé à l\'écran');

      final vertical = find
          .descendant(
            of: find.byType(SfDataGrid),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first;
      tester.state<ScrollableState>(vertical).position.jumpTo(600 * 48);
      await tester.pumpAndSettle();

      expect(find.text('nom 605'), findsOneWidget);
      expect(tester.takeException(), isNull,
          reason: 'la cellule ne déborde pas en attendant sa largeur');
      expect(_actionsWidth(tester), _derived(5));
    });
  });

  group('teinte : aucune notification sans changement', () {
    testWidgets('reconstruire sans rien changer, après un défilement, ne '
        'notifie pas la grille et ne relit que les lignes à l\'écran',
        (tester) async {
      var calls = 0;
      var tinted = true;
      final rebuild = await _mount(
        tester,
        request: _request(rowCount),
        interaction: () => ZListInteraction(
          tintFor: (row) {
            calls++;
            return tinted ? const ZRowTint(Color(0xFF112233)) : null;
          },
        ),
      );
      final vertical = tester.state<ScrollableState>(
        find
            .descendant(
              of: find.byType(SfDataGrid),
              matching: find.byWidgetPredicate(
                (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
              ),
            )
            .first,
      );
      // Beaucoup de lignes ont été peintes, puis ont quitté l'écran.
      for (var page = 1; page <= 20; page++) {
        vertical.position.jumpTo(page * 600);
        await tester.pump();
      }
      await tester.pumpAndSettle();

      var notifications = 0;
      void count() => notifications++;
      final source = _grid(tester).source..addListener(count);
      addTearDown(() => source.removeListener(count));

      calls = 0;
      await rebuild();
      await rebuild();
      expect(notifications, 0);
      expect(calls, lessThan(100), reason: 'deux reconstructions de l\'écran');

      // La teinte est retirée : chaque reconstruction suivante la compare à
      // une teinte peinte jadis hors écran si rien ne la purge.
      tinted = false;
      await rebuild();
      notifications = 0;
      await rebuild();
      await rebuild();
      expect(notifications, 0);
    });

    testWidgets('une teinte qui change sans changement de données est PEINTE',
        (tester) async {
      var color = const Color(0xFF112233);
      final rebuild = await _mount(
        tester,
        request: _request(3),
        interaction: () {
          // Valeur capturée : seule la NOUVELLE fonction connaît la nouvelle
          // couleur.
          final current = color;
          return ZListInteraction(
            tintFor: (row) => row.id == 'r1' ? ZRowTint(current) : null,
          );
        },
      );
      expect(await paintedBeside(tester, 'nom 1'), color);

      color = const Color(0xFF445566);
      await rebuild();

      expect(await paintedBeside(tester, 'nom 1'), color);
      expect(await paintedBeside(tester, 'nom 0'), isNot(color));
    });
  });

  group('un rappel qui lève ne fait tomber que sa ligne', () {
    testWidgets('formatWithRow : la cellule retombe sur son format simple',
        (tester) async {
      await _mount(
        tester,
        request: _request(
          4,
          formatWithRow: (value, row) => row['name'] == 'nom 1'
              ? throw StateError('devise inconnue')
              : 'composé $value',
        ),
        interaction: () => const ZListInteraction(),
      );

      expect(
        tester.takeException(),
        isA<StateError>(),
        reason: 'l\'erreur est signalée, pas avalée',
      );
      expect(find.text('simple 1'), findsOneWidget);
      expect(find.text('nom 1'), findsOneWidget);
      expect(find.text('composé 0'), findsOneWidget);
      expect(find.text('composé 3'), findsOneWidget);
    });

    testWidgets('actionsFor : la ligne n\'a aucun geste, les autres gardent '
        'les leurs', (tester) async {
      await _mount(
        tester,
        request: _request(4),
        interaction: () => ZListInteraction(
          actionsFor: (row) => row.id == 'r2'
              ? throw StateError('droits illisibles')
              : _actions(2),
        ),
      );

      expect(tester.takeException(), isA<StateError>());
      expect(find.byIcon(Icons.edit), findsNWidgets(3 * 2));
      expect(find.text('nom 2'), findsOneWidget);
    });

    testWidgets('tintFor : la ligne n\'est pas teintée, les autres le sont',
        (tester) async {
      const color = Color(0xFF112233);
      await _mount(
        tester,
        request: _request(3),
        interaction: () => ZListInteraction(
          tintFor: (row) => row.id == 'r0'
              ? throw StateError('état absent')
              : const ZRowTint(color),
        ),
      );

      expect(tester.takeException(), isA<StateError>());
      expect(await paintedBeside(tester, 'nom 0'), isNot(color));
      expect(await paintedBeside(tester, 'nom 1'), color);
    });

    testWidgets('cellColorBuilder : la cellule n\'est pas colorée, les autres le '
        'sont', (tester) async {
      const color = Color(0xFF112233);
      await _mount(
        tester,
        request: _request(3),
        interaction: () => const ZListInteraction(),
        renderer: ZSfDataGridRenderer(
          cellColorBuilder: (row, column) =>
              row.id == 'r0' && column.name == 'name'
                  ? throw StateError('seuil absent')
                  : color,
        ),
      );

      expect(tester.takeException(), isA<StateError>());
      expect(find.text('nom 0'), findsOneWidget);
      expect(await paintedBeside(tester, 'nom 0'), isNot(color));
      expect(await paintedBeside(tester, 'simple 0'), color);
      expect(await paintedBeside(tester, 'nom 1'), color);
    });

    testWidgets('cellStyleBuilder : la cellule garde son rendu par défaut — et '
        'la couleur de cellColorBuilder —, les autres leur style',
        (tester) async {
      const styled = Color(0xFF112233);
      const fallback = Color(0xFF445566);
      await _mount(
        tester,
        request: _request(3),
        interaction: () => const ZListInteraction(),
        renderer: ZSfDataGridRenderer(
          cellColorBuilder: (row, column) => fallback,
          cellStyleBuilder: (row, column) =>
              row.id == 'r0' && column.name == 'name'
                  ? throw StateError('style illisible')
                  : const ZSfCellStyle(backgroundColor: styled),
        ),
      );

      expect(tester.takeException(), isA<StateError>());
      expect(find.text('nom 0'), findsOneWidget);
      expect(await paintedBeside(tester, 'nom 0'), fallback);
      expect(await paintedBeside(tester, 'simple 0'), styled);
      expect(await paintedBeside(tester, 'nom 1'), styled);
    });

    testWidgets('un style qui lève partout est signalé une fois PAR COLONNE, '
        'reconstructions comprises', (tester) async {
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      final rebuild = await _mount(
        tester,
        request: _request(50),
        interaction: () => const ZListInteraction(),
        renderer: ZSfDataGridRenderer(
          cellStyleBuilder: (row, column) => throw StateError('toujours'),
        ),
      );
      await rebuild();
      FlutterError.onError = previous;

      expect(reported, hasLength(2));
      expect(reported.first.context.toString(), contains('cellStyleBuilder'));
      expect(reported.first.context.toString(), contains('name'));
      expect(reported.last.context.toString(), contains('total'));
      expect(find.text('nom 0'), findsOneWidget);
    });

    testWidgets('une défaillance répétée sur toutes les lignes est signalée '
        'une fois, avec la ligne et la colonne', (tester) async {
      final reported = <FlutterErrorDetails>[];
      final previous = FlutterError.onError;
      FlutterError.onError = reported.add;
      await _mount(
        tester,
        request: _request(
          50,
          formatWithRow: (value, row) => throw StateError('toujours'),
        ),
        interaction: () => const ZListInteraction(),
      );
      FlutterError.onError = previous;

      expect(reported, hasLength(1));
      expect(reported.single.library, 'zcrud_list');
      expect(reported.single.context.toString(), contains('r0'));
      expect(reported.single.context.toString(), contains('total'));
      expect(find.text('simple 0'), findsOneWidget);
    });
  });
}
