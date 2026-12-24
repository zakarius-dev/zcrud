// AC12 (E3-3b-1, L-2) — comportemental : le champ nombre porte des
// `inputFormatters` PURS (`FilteringTextInputFormatter`) qui FILTRENT la saisie
// non numérique (aucun caractère non-numérique transitoire), en plus du parsing
// typé défensif de la tranche.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

ZFormController _controller(String name) => ZFormController(
      initialValues: <String, Object?>{name: null},
      visibleFields: <String>[name],
    );

Widget _app(
  ZFormController controller,
  ZFieldSpec field, {
  Locale langue = const Locale('en'),
}) =>
    MaterialApp(
      locale: langue,
      supportedLocales: const <Locale>[Locale('en'), Locale('fr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: DynamicEdition(controller: controller, fields: <ZFieldSpec>[field]),
      ),
    );

void main() {
  testWidgets('integer : la saisie non-numérique est filtrée (digitsOnly)',
      (tester) async {
    final controller = _controller('n');
    addTearDown(controller.dispose);
    const field = ZFieldSpec(name: 'n', type: EditionFieldType.integer, label: 'N');

    await tester.pumpWidget(_app(controller, field));
    await tester.pump();

    await tester.enterText(find.byType(TextField), 'a1b2c3');
    await tester.pump();

    // Texte affiché filtré → uniquement les chiffres.
    final tf = tester.widget<TextField>(find.byType(TextField));
    expect(tf.controller!.text, '123');
    // Valeur typée en tranche.
    expect(controller.valueOf('n'), 123);
  });

  testWidgets('float : chiffres + point conservés, lettres filtrées',
      (tester) async {
    final controller = _controller('f');
    addTearDown(controller.dispose);
    const field = ZFieldSpec(name: 'f', type: EditionFieldType.float, label: 'F');

    await tester.pumpWidget(_app(controller, field));
    await tester.pump();

    await tester.enterText(find.byType(TextField), '12x.5y');
    await tester.pump();

    final tf = tester.widget<TextField>(find.byType(TextField));
    expect(tf.controller!.text, '12.5');
    expect(controller.valueOf('f'), 12.5);
  });

  group('virgule', () {
    // (langue, texte saisi, affiché, valeur)
    for (final (String langue, String saisi, String affiche, num valeur)
        in <(String, String, String, num)>[
      ('fr', '12,5', '12.5', 12.5),
      ('fr', '-0,75', '-0.75', -0.75),
      ('fr', '12,', '12.', 12),
      ('fr', '1\u202f234,56', '1234.56', 1234.56),
      ('fr', '12.5,', '12.5', 12.5),
      ('fr', '1,234.56', '1234.56', 1234.56),
      ('fr', '1,234,567', '1234567', 1234567),
      ('en', '1,234', '1234', 1234),
      ('en', '12.5', '12.5', 12.5),
    ]) {
      testWidgets('$langue : « $saisi » vaut $valeur', (tester) async {
        final controller = _controller('f');
        addTearDown(controller.dispose);
        await tester.pumpWidget(_app(
          controller,
          const ZFieldSpec(name: 'f', type: EditionFieldType.float),
          langue: Locale(langue),
        ));
        await tester.pump();
        await tester.enterText(find.byType(TextField), saisi);
        await tester.pump();
        expect(
          tester.widget<TextField>(find.byType(TextField)).controller!.text,
          affiche,
        );
        expect(controller.valueOf('f'), valeur);
      });
    }

    testWidgets('tapée au milieu du nombre, elle laisse le curseur en place',
        (tester) async {
      final controller = _controller('f');
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(
        controller,
        const ZFieldSpec(name: 'f', type: EditionFieldType.float),
        langue: const Locale('fr'),
      ));
      await tester.pump();
      await tester.enterText(find.byType(TextField), '125');
      tester.testTextInput.updateEditingValue(const TextEditingValue(
        text: '12,5',
        selection: TextSelection.collapsed(offset: 3),
      ));
      await tester.pump();
      final TextEditingController texte =
          tester.widget<TextField>(find.byType(TextField)).controller!;
      expect(texte.text, '12.5');
      expect(texte.selection, const TextSelection.collapsed(offset: 3));
      expect(controller.valueOf('f'), 12.5);
    });

    testWidgets('sous une langue changée à chaud, la règle suit',
        (tester) async {
      final controller = _controller('f');
      addTearDown(controller.dispose);
      const field = ZFieldSpec(name: 'f', type: EditionFieldType.float);
      await tester
          .pumpWidget(_app(controller, field, langue: const Locale('en')));
      await tester.pumpAndSettle();
      await tester
          .pumpWidget(_app(controller, field, langue: const Locale('fr')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '12,5');
      await tester.pump();
      expect(controller.valueOf('f'), 12.5);
    });
  });
}
