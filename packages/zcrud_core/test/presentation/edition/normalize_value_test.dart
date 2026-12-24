// Un éditeur convertit parfois à l'ouverture ce qu'il reçoit (un texte Markdown
// en Delta). Personne n'a rien saisi : le formulaire n'est pas modifié, et le
// fermer ne demande rien.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

ZFormController _formulaire([Map<String, Object?>? valeurs]) {
  final ZFormController form = ZFormController(initialValues: valeurs);
  addTearDown(form.dispose);
  return form;
}

void main() {
  group('ZFormController.normalizeValue', () {
    test('un champ intact le reste, seule sa tranche est prévenue', () {
      final ZFormController form =
          _formulaire(const <String, Object?>{'note': '7', 'autre': 'x'});
      final List<String> prevenus = <String>[];
      for (final String nom in <String>['note', 'autre']) {
        form.fieldListenable(nom).addListener(() => prevenus.add(nom));
      }
      form.normalizeValue('note', 7);
      expect(form.valueOf('note'), 7);
      expect(form.isDirty.value, isFalse);
      expect(form.hasUnsavedChanges.value, isFalse);
      expect(form.isTouched('note'), isFalse);
      expect(prevenus, <String>['note']);
    });

    test('`reset()` rend la nouvelle écriture, pas l’ancienne', () {
      final ZFormController form =
          _formulaire(const <String, Object?>{'note': '7'});
      form
        ..normalizeValue('note', 7)
        ..setValue('note', 8);
      expect(form.isDirty.value, isTrue);
      form.reset();
      expect(form.valueOf('note'), 7);
      expect(form.isDirty.value, isFalse);
    });

    test('un champ déjà modifié le reste, et garde son origine', () {
      final ZFormController form =
          _formulaire(const <String, Object?>{'note': '7'});
      form
        ..setValue('note', '8')
        ..normalizeValue('note', 8);
      expect(form.valueOf('note'), 8);
      expect(form.isDirty.value, isTrue);
      form.reset();
      expect(form.valueOf('note'), '7');
    });

    test('après `dispose` : sans effet', () {
      final ZFormController form = ZFormController()..dispose();
      form.normalizeValue('note', 7);
      expect(form.valueOf('note'), isNull);
      expect(form.baselineValueOf('note'), isNull);
    });
  });

  for (final MapEntry<String, ZFieldSpec> voie in <String, ZFieldSpec>{
    'champ servi par registre':
        const ZFieldSpec(name: 'note', type: EditionFieldType.custom),
    'booléen servi par registre':
        const ZFieldSpec(name: 'note', type: EditionFieldType.boolean),
    'widget libre': const ZFieldSpec(
        name: 'note', type: EditionFieldType.widget, widgetKind: 'libre'),
  }.entries) {
    testWidgets('${voie.key} : son widget réécrit la valeur sans la modifier',
        (WidgetTester tester) async {
      final ZFormController form =
          _formulaire(const <String, Object?>{'note': '7'});
      late ZFieldWidgetContext recu;
      Widget champ(BuildContext _, ZFieldWidgetContext ctx) {
        recu = ctx;
        return Text('VALEUR ${ctx.value.runtimeType}');
      }

      await tester.pumpWidget(MaterialApp(
        home: ZcrudScope(
          widgetRegistry: ZWidgetRegistry()
            ..register(EditionFieldType.custom.name, champ)
            ..register(EditionFieldType.boolean.name, champ)
            ..register('libre', champ),
          child: Scaffold(
            body: DynamicEdition(
                controller: form, fields: <ZFieldSpec>[voie.value]),
          ),
        ),
      ));
      expect(recu.normalizeValue, isNotNull);
      recu.normalizeValue!(7);
      await tester.pump();
      expect(find.text('VALEUR int'), findsOneWidget);
      expect(form.hasUnsavedChanges.value, isFalse);
      recu.onChanged(8);
      expect(form.hasUnsavedChanges.value, isTrue);
    });
  }
}
