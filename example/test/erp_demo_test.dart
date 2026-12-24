// Démo « Écran ERP » : ouverte depuis l'accueil de la VRAIE app, elle dérive
// tout de son schéma, et ses déclarations (onglets, gestes, teinte, montants)
// se voient à l'écran.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:syncfusion_flutter_datagrid/datagrid.dart';
import 'package:zcrud_example/app.dart';
import 'package:zcrud_example/demos/erp_demo_screen.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

import 'support/grid_probe.dart';

Future<void> _open(WidgetTester tester) async {
  tester.view.physicalSize = const Size(1600, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(const ExampleApp());
  await tester.pumpAndSettle();
  await tester.tap(find.text('Écran ERP'));
  await tester.pumpAndSettle();
  expect(find.byType(ErpDemoScreen), findsOneWidget);
  expect(find.byType(SfDataGrid), findsOneWidget);
}

Future<void> _openTab(WidgetTester tester, String label) async {
  await tester.tap(
    find.descendant(of: find.byType(TabBar), matching: find.text(label)),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('colonnes et cellules dérivées du schéma, montant groupé et '
      'localisé, tri au clic', (tester) async {
    await _open(tester);
    for (final header in <String>[
      'Référence',
      'Client',
      'État',
      'Montant',
      'En retard',
    ]) {
      expect(find.text(header), findsOneWidget);
    }
    expect(paintedTopDown(tester, 'CMD-').first, 'CMD-100');
    expect(
      find.textContaining(RegExp(r'^1\s250,50\sXOF$')),
      findsOneWidget,
      reason: 'deux décimales déclarées, zéro de fin compris',
    );

    await tester.tap(find.text('Référence'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Référence'));
    await tester.pumpAndSettle();
    expect(paintedTopDown(tester, 'CMD-').first, 'CMD-123');
  });

  testWidgets('un onglet ne liste que sa catégorie ; le geste du menu en fait '
      'sortir la ligne, sa teinte avec', (tester) async {
    await _open(tester);
    await _openTab(tester, 'Brouillon');
    // CMD-100 : brouillon, en retard.
    expect(paintedTopDown(tester, 'CMD-'), hasLength(8));
    expect(find.text('CMD-107'), findsNothing);
    final theme = Theme.of(tester.element(find.byType(SfDataGrid)));
    expect(
      await paintedBeside(tester, 'CMD-100'),
      theme.colorScheme.errorContainer,
    );

    await tester.tap(
      onRowOf(tester, 'CMD-100', find.byType(ZRowActionsTrigger)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Marquer livrée'));
    await tester.pumpAndSettle();
    expect(find.text('CMD-100'), findsNothing);

    await _openTab(tester, 'Livrée');
    expect(find.text('CMD-100'), findsOneWidget);
    expect(
      await paintedBeside(tester, 'CMD-100'),
      isNot(theme.colorScheme.errorContainer),
    );
    expect(tester.takeException(), isNull);
  });
}
