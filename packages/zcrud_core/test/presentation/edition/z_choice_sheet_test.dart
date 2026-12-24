import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const List<ZFieldChoice> _pays = <ZFieldChoice>[
  ZFieldChoice(value: 'fr', label: 'France'),
  ZFieldChoice(value: 'sn', label: 'Sénégal'),
];

class _Opened {
  late final Future<Object?> result;
}

Future<void> _open(
  WidgetTester tester,
  _Opened opened,
  Future<Object?> Function(BuildContext context) show,
) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (BuildContext context) => Scaffold(
          body: TextButton(
            onPressed: () => opened.result = show(context),
            child: const Text('ouvrir'),
          ),
        ),
      ),
    ),
  );
  await tester.tap(find.text('ouvrir'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

Future<void> _settle(WidgetTester tester) async {
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void main() {
  testWidgets('la feuille rend la valeur choisie et ignore la fermeture', (
    tester,
  ) async {
    final opened = _Opened();
    await _open(
      tester,
      opened,
      (BuildContext context) => showZChoiceSheet(
        context,
        choices: _pays,
        labelOf: (ZFieldChoice choice) => choice.label,
      ),
    );
    await tester.tap(find.text('Sénégal'));
    await _settle(tester);
    expect(await opened.result, 'sn');
  });

  testWidgets('fermer sans choix ne rend rien', (tester) async {
    final opened = _Opened();
    await _open(
      tester,
      opened,
      (BuildContext context) => showZChoiceSheet(
        context,
        choices: _pays,
        labelOf: (ZFieldChoice choice) => choice.label,
      ),
    );
    await tester.tap(find.text('Close'));
    await _settle(tester);
    expect(await opened.result, isNull);
  });

  testWidgets('le filtre suit le matcher, pas le libellé', (tester) async {
    await _open(
      tester,
      _Opened(),
      (BuildContext context) => showZChoiceSheet(
        context,
        choices: _pays,
        searchable: true,
        labelOf: (ZFieldChoice choice) => choice.label,
        matcher: (ZFieldChoice choice, String query) =>
            choice.value == 'fr' && query == 'hex',
      ),
    );
    await tester.enterText(find.byType(TextField), 'hex');
    await tester.pump();
    expect(find.text('France'), findsOneWidget);
    expect(find.text('Sénégal'), findsNothing);
  });

  testWidgets('les épinglées disparaissent pendant la recherche', (
    tester,
  ) async {
    await _open(
      tester,
      _Opened(),
      (BuildContext context) => showZChoiceSheet(
        context,
        choices: _pays,
        searchable: true,
        labelOf: (ZFieldChoice choice) => choice.label,
        pinnedChoices: const <ZFieldChoice>[
          ZFieldChoice(value: 'pin', label: 'Épinglé'),
        ],
      ),
    );
    expect(find.text('Épinglé'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz');
    await tester.pump();
    expect(find.text('Épinglé'), findsNothing);
  });

  testWidgets('une section a un en-tête épinglé et une puce de saut', (
    tester,
  ) async {
    await _open(
      tester,
      _Opened(),
      (BuildContext context) => showZChoiceSheet(
        context,
        choices: const <ZFieldChoice>[
          ZFieldChoice(value: 'a', label: 'Alpha'),
          ZFieldChoice(value: 'b', label: 'Bravo'),
        ],
        labelOf: (ZFieldChoice choice) => choice.label,
        sectionOf: (ZFieldChoice choice) =>
            choice.value == 'a' ? 'Afrique' : 'Europe',
        sectionJumpBar: true,
      ),
    );
    expect(find.byType(PinnedHeaderSliver), findsWidgets);
    expect(find.widgetWithText(ChoiceChip, 'Europe'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Europe'));
    await tester.pump();
    expect(find.text('Europe'), findsWidgets);
  });

  testWidgets('la tuile et la grille viennent de l\'hôte', (tester) async {
    await _open(
      tester,
      _Opened(),
      (BuildContext context) => showZChoiceSheet(
        context,
        choices: _pays,
        labelOf: (ZFieldChoice choice) => choice.label,
        gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: 2,
        ),
        optionBuilder:
            (
              BuildContext context,
              ZFieldChoice choice, {
              required bool selected,
              required VoidCallback onTap,
            }) => TextButton(
              key: ValueKey<Object?>(choice.value),
              onPressed: onTap,
              child: Text(choice.label),
            ),
      ),
    );
    expect(find.byType(SliverGrid), findsOneWidget);
    expect(find.byKey(const ValueKey<Object?>('fr')), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
  });

  testWidgets('un groupe replié ne construit pas ses options', (tester) async {
    await _open(
      tester,
      _Opened(),
      (BuildContext context) => showZChoiceSheet(
        context,
        choices: const <ZFieldChoice>[],
        labelOf: (ZFieldChoice choice) => choice.label,
        groups: const <ZChoiceGroup>[
          ZChoiceGroup(
            title: 'Tarif',
            collapsible: true,
            initiallyExpanded: false,
            choices: <ZFieldChoice>[ZFieldChoice(value: 'tec', label: 'TEC')],
          ),
        ],
      ),
    );
    expect(find.text('TEC'), findsNothing);
    await tester.tap(find.text('Tarif'));
    await tester.pump();
    expect(find.text('TEC'), findsOneWidget);
  });
}
