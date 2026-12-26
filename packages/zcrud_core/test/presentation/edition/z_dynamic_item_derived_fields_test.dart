// `dynamicItem` dont les sous-champs dépendent de son propre état
// (`itemFieldsResolver`) : ce qui est rendu suit la saisie, sans rien perdre et
// sans reconstruire plus que lui.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _genre = ZFieldSpec(
  name: 'genre',
  label: 'Genre',
  type: EditionFieldType.text,
);
const _note = ZFieldSpec(
  name: 'note',
  label: 'Note',
  type: EditionFieldType.text,
);
const _a = ZFieldSpec(
  name: 'a',
  label: 'Champ A',
  type: EditionFieldType.number,
);
const _b = ZFieldSpec(
  name: 'b',
  label: 'Champ B',
  type: EditionFieldType.text,
);

const _block = ZFieldSpec(
  name: 'bloc',
  label: 'Bloc',
  type: EditionFieldType.dynamicItem,
  config: ZSubListConfig(itemFields: <ZFieldSpec>[_genre, _note, _a, _b]),
);

/// `b` quand le genre est « b », sinon `a` — en lecture seule sous « verrou ».
List<ZFieldSpec> _fieldsFor(Map<String, dynamic> state) => <ZFieldSpec>[
  _genre,
  _note,
  if (state['genre'] == 'b')
    _b
  else
    _a.copyWith(readOnly: state['genre'] == 'verrou'),
];

Widget _host(Widget child, {ZSubListSeamRegistry? seams}) => MaterialApp(
  home: ZcrudScope(
    subListSeamRegistry: seams,
    child: Scaffold(body: child),
  ),
);

/// Chemin nominal : `DynamicEdition` → `ZFieldWidget` → famille, résolveur au
/// registre.
Future<ZFormController> _pump(
  WidgetTester tester,
  Map<String, Object?> item,
) async {
  final controller = ZFormController(
    initialValues: <String, Object?>{'bloc': item},
    visibleFields: <String>['bloc'],
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    _host(
      DynamicEdition(controller: controller, fields: const <ZFieldSpec>[_block]),
      seams: ZSubListSeamRegistry()
        ..register(
          'bloc',
          const ZSubListSeams(itemFieldsResolver: _fieldsFor),
        ),
    ),
  );
  await tester.pump();
  return controller;
}

Finder _input(String label) => find.widgetWithText(TextFormField, label);

EditableText _editable(WidgetTester tester, String label) =>
    tester.widget<EditableText>(
      find.descendant(of: _input(label), matching: find.byType(EditableText)),
    );

Object? _value(ZFormController controller, String name) =>
    (controller.valueOf('bloc')! as Map<String, dynamic>)[name];

void main() {
  testWidgets('la saisie fait apparaître le sous-champ, clavier et autres '
      'saisies gardés', (tester) async {
    await _pump(tester, <String, Object?>{'genre': ''});
    await tester.enterText(_input('Note'), 'gardée');
    final note = _editable(tester, 'Note').controller;
    expect(_input('Champ B'), findsNothing);

    await tester.enterText(_input('Genre'), 'b');
    await tester.pump();

    expect(_input('Champ B'), findsOneWidget);
    expect(_input('Champ A'), findsNothing);
    expect(_editable(tester, 'Genre').focusNode.hasFocus, isTrue);
    expect(tester.testTextInput.isVisible, isTrue, reason: 'clavier ouvert');
    expect(find.text('gardée'), findsOneWidget);
    expect(identical(_editable(tester, 'Note').controller, note), isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('un sous-champ qui disparaît garde sa valeur, pas sa saisie '
      'illisible', (tester) async {
    final controller = await _pump(tester, <String, Object?>{
      'genre': '',
      'a': 3,
    });
    await tester.enterText(_input('Genre'), 'b');
    await tester.pumpAndSettle();
    expect(_input('Champ A'), findsNothing);
    expect(_value(controller, 'a'), 3);

    await tester.enterText(_input('Genre'), 'x');
    await tester.pumpAndSettle();
    expect(_editable(tester, 'Champ A').controller.text, '3');

    await tester.enterText(_input('Champ A'), '1.2.3');
    await tester.pumpAndSettle();
    expect(controller.hasPendingInput.value, isTrue);
    await tester.enterText(_input('Genre'), 'b');
    await tester.pumpAndSettle();
    expect(_input('Champ A'), findsNothing);
    expect(controller.hasPendingInput.value, isFalse);
    expect(controller.pendingInputErrors.value, isEmpty);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('une spécification qui change sous le même nom est rendue', (
    tester,
  ) async {
    await _pump(tester, <String, Object?>{'genre': ''});
    expect(_editable(tester, 'Champ A').readOnly, isFalse);
    await tester.enterText(_input('Genre'), 'verrou');
    await tester.pumpAndSettle();
    // Verrouillé, le champ est une fiche — comme il le serait à l'ouverture dans
    // le même état : un champ `readOnly` ne garde pas de zone de saisie.
    expect(_input('Champ A'), findsNothing);
    expect(find.text('Champ A'), findsOneWidget);
  });

  testWidgets('le conteneur ne se reconstruit que si les sous-champs changent', (
    tester,
  ) async {
    final builds = <String, int>{};
    await tester.pumpWidget(
      _host(
        SingleChildScrollView(
          child: ZDynamicItemFieldWidget(
            field: _block,
            initialValue: const <String, dynamic>{'genre': ''},
            onChanged: (_) {},
            fieldsResolver: _fieldsFor,
            itemFieldBuilder: (context, controller, field, itemId) {
              builds[field.name] = (builds[field.name] ?? 0) + 1;
              return ZFieldWidget(controller: controller, field: field);
            },
          ),
        ),
      ),
    );
    await tester.enterText(_input('Note'), 'u');
    await tester.enterText(_input('Note'), 'un');
    await tester.enterText(_input('Genre'), 'a');
    await tester.pumpAndSettle();
    expect(builds, <String, int>{'genre': 1, 'note': 1, 'a': 1});

    await tester.enterText(_input('Genre'), 'b');
    await tester.pumpAndSettle();
    expect(builds, <String, int>{'genre': 2, 'note': 2, 'a': 1, 'b': 1});
  });
}
