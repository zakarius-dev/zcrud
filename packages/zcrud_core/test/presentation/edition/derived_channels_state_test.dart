// Options, bornes et lecture seule DÉRIVÉES voyagent par des tranches compagnes
// du contrôleur. Personne ne les a saisies : elles ne rendent pas le formulaire
// modifié, ne partent pas à l'enregistrement et survivent à `reset()`.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const ZFieldSpec _mode = ZFieldSpec(name: 'mode', type: EditionFieldType.text);

ZFieldSpec _champ(
  EditionFieldType type, {
  bool Function(Map<String, Object?>)? readOnly,
  bool Function(Map<String, Object?>)? visible,
  ZFieldBounds? Function(Map<String, Object?>)? bounds,
  Future<List<ZFieldChoice>> Function(Map<String, Object?>)? options,
}) =>
    ZFieldSpec(
      name: 'cible',
      type: type,
      derivedFrom: ZDerivation(
        sources: const <String>['mode'],
        overwrite: ZDerivationOverwrite.always,
        readOnly: readOnly,
        visible: visible,
        bounds: bounds,
        options: options,
      ),
    );

final Map<String, ZFieldSpec> _canaux = <String, ZFieldSpec>{
  'readOnly': _champ(EditionFieldType.text,
      readOnly: (Map<String, Object?> v) => v['mode'] == 'verrou'),
  'visible': _champ(EditionFieldType.text,
      visible: (Map<String, Object?> v) => v['mode'] != 'verrou'),
  'bounds': _champ(EditionFieldType.number,
      bounds: (_) => const ZFieldBounds(min: 1, max: 9)),
  'options': _champ(EditionFieldType.select,
      options: (Map<String, Object?> v) async => <ZFieldChoice>[
            ZFieldChoice(value: 'a', label: 'Option ${v['mode']}'),
          ]),
};

Future<ZFormController> _monter(WidgetTester tester, ZFieldSpec champ) async {
  final ZFormController form = ZFormController(
      initialValues: const <String, Object?>{'mode': 'libre', 'cible': null});
  addTearDown(form.dispose);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: ZDiscardGuard(
        controller: form,
        child: DynamicEdition(
            controller: form, fields: <ZFieldSpec>[_mode, champ]),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return form;
}

void main() {
  for (final MapEntry<String, ZFieldSpec> canal in _canaux.entries) {
    testWidgets('${canal.key} dérivé : rien à abandonner à l’ouverture, rien '
        'de plus à envoyer', (WidgetTester tester) async {
      final ZFormController form = await _monter(tester, canal.value);
      expect(tester.takeException(), isNull);
      expect(form.isDirty.value, isFalse);
      expect(form.values.keys, unorderedEquals(<String>['mode', 'cible']));
      form.setValue('mode', 'autre');
      form.markPristine();
      await tester.pumpAndSettle();
      expect(form.isDirty.value, isFalse);
    });
  }

  testWidgets('reset() garde les options et la lecture seule dérivées',
      (WidgetTester tester) async {
    final ZFormController form = await _monter(tester, _canaux['options']!);
    Object? options() =>
        form.valueOf(ZDerivationChannels.optionsKey('cible'));
    expect(options(), hasLength(1));
    form
      ..setValue('cible', 'a')
      ..reset();
    await tester.pumpAndSettle();
    expect(options(), hasLength(1), reason: 'sa source n’a pas changé');
  });

  testWidgets('reset() laisse la lecture seule suivre sa source restaurée',
      (WidgetTester tester) async {
    final ZFormController form = await _monter(
      tester,
      _champ(EditionFieldType.text,
          readOnly: (Map<String, Object?> v) => v['mode'] == 'libre'),
    );
    bool verrou() =>
        form.valueOf(ZDerivationChannels.readOnlyKey('cible')) == true;
    expect(verrou(), isTrue);
    form.setValue('mode', 'autre');
    await tester.pumpAndSettle();
    expect(verrou(), isFalse);
    form.reset();
    await tester.pumpAndSettle();
    expect(verrou(), isTrue);
    expect(form.isDirty.value, isFalse);
  });

  testWidgets('des options arrivées pendant l’envoi ne laissent pas le '
      'formulaire modifié', (WidgetTester tester) async {
    final ZFieldSpec champ = _champ(EditionFieldType.select,
        options: (Map<String, Object?> v) =>
            Future<List<ZFieldChoice>>.delayed(
              const Duration(milliseconds: 50),
              () => <ZFieldChoice>[
                ZFieldChoice(value: 'a', label: 'Option ${v['mode']}'),
              ],
            ));
    final ZFormController form = await _monter(tester, champ);
    await tester.enterText(find.byType(TextField).first, 'tapé');
    final ZEditionSubmitController<void> envoi = ZEditionSubmitController<void>(
      controller: form,
      fields: <ZFieldSpec>[_mode, champ],
      onSubmit: (_) => Future<Either<ZFailure, void>>.delayed(
        const Duration(milliseconds: 200),
        () => const Right<ZFailure, void>(null),
      ),
    );
    addTearDown(envoi.dispose);
    final Future<ZSubmissionOutcome<void>> fin = envoi.submit();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 200));
    expect((await fin).isSuccess, isTrue);
    expect(form.isDirty.value, isFalse);
  });
}
