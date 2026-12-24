/// Balayage de tous les champs à saisie de texte, servis par leurs vrais
/// paquets : ce qui est affiché est écrit dans la tranche ou signalé comme
/// restant à écrire, et un `reset()` finit toujours par rendre l'affichage
/// d'origine.
///
/// Les champs riches (Markdown, HTML) ont la même garde dans leur paquet.
@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_example/demos/showcase/showcase_data.dart';
import 'package:zcrud_example/demos/showcase/showcase_registry.dart';
import 'package:zcrud_geo/zcrud_geo.dart';
import 'package:zcrud_intl/zcrud_intl.dart';

const ZFieldSpec _ligne =
    ZFieldSpec(name: 'nom', type: EditionFieldType.text, label: 'Nom');

/// Montages absents de la vitrine : champ, valeur initiale.
const List<(ZFieldSpec, Object?)> _autres = <(ZFieldSpec, Object?)>[
  (ZFieldSpec(name: 'devise', type: EditionFieldType.custom), null),
  (
    ZFieldSpec(
        name: 'region', type: EditionFieldType.custom, widgetKind: 'region'),
    null,
  ),
  (
    ZFieldSpec(
        name: 'cercle',
        type: EditionFieldType.location,
        config: ZGeoFieldConfig(geometry: ZGeoGeometry.circle)),
    null,
  ),
  (
    ZFieldSpec(
        name: 'polygone',
        type: EditionFieldType.location,
        config: ZGeoFieldConfig(geometry: ZGeoGeometry.polygon)),
    null,
  ),
  (
    ZFieldSpec(name: 'table', type: EditionFieldType.editableTable),
    <Map<String, Object?>>[
      <String, Object?>{'a': 'x', 'b': 'y'},
    ],
  ),
  (
    ZFieldSpec(
        name: 'item',
        type: EditionFieldType.dynamicItem,
        config: ZSubListConfig(itemFields: <ZFieldSpec>[_ligne])),
    <String, Object?>{'nom': 'Ama'},
  ),
];

final Finder _textes = find.byType(EditableText);

String _affiche(WidgetTester tester, int i) =>
    tester.widget<EditableText>(_textes.at(i)).controller.text;

Future<ZFormController> _monter(
    WidgetTester tester, ZFieldSpec champ, Object? valeur) async {
  await tester.pumpWidget(const SizedBox());
  final ZFormController form =
      ZFormController(initialValues: <String, Object?>{champ.name: valeur});
  addTearDown(form.dispose);
  await tester.pumpWidget(MaterialApp(
    home: ZcrudScope(
      widgetRegistry: buildShowcaseWidgetRegistry()
        ..register('custom', ZCurrencyField.builder(showAmount: true))
        ..register('region', ZStateField.builder()),
      child: Scaffold(
        body: DynamicEdition(controller: form, fields: <ZFieldSpec>[champ]),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return form;
}

void main() {
  final Map<String, Object?> valeurs = ShowcaseData.socleInitialValues();
  final Set<String> balayes = <String>{};

  for (final (ZFieldSpec champ, Object? valeur) in <(ZFieldSpec, Object?)>[
    for (final ZFieldSpec f in ShowcaseData.socleFields)
      if (!f.readOnly && f.condition == null) (f, valeurs[f.name]),
    ..._autres,
  ]) {
    testWidgets('${champ.type.name} (${champ.name})',
        (WidgetTester tester) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(900, 1400);
      addTearDown(tester.view.reset);
      await _monter(tester, champ, valeur);
      final int nombre = _textes.evaluate().length;
      if (nombre > 0) balayes.add(champ.name);
      for (int i = 0; i < nombre; i++) {
        for (final String saisie in <String>['abc', '7', '1,5', '-']) {
          final ZFormController form = await _monter(tester, champ, valeur);
          final String avant = _affiche(tester, i);
          await tester.enterText(_textes.at(i), saisie);
          await tester.pump();
          final String vu = _affiche(tester, i);
          if (vu != avant) {
            expect(form.hasUnsavedChanges.value, isTrue,
                reason: 'texte n° $i : « $vu » n’est ni écrit ni signalé');
          }
          form.reset();
          await tester.pump();
          FocusManager.instance.primaryFocus?.unfocus();
          await tester.pump(const Duration(seconds: 1));
          await tester.pump(const Duration(seconds: 1));
          expect(_affiche(tester, i), avant,
              reason: 'texte n° $i : « $vu » reste affiché après reset()');
          expect(form.hasUnsavedChanges.value, isFalse);
          expect(tester.takeException(), isNull);
        }
      }
    });
  }

  test('les champs attendus ont bien été balayés', () {
    expect(
      balayes,
      containsAll(<String>[
        'sText', 'sMultiline', 'sPassword', 'sNumber', 'sInteger', 'sFloat', //
        'sTags', 'sPhone', 'sAddress', 'sLocation', 'sGeoArea', 'sPin',
        'sAutocomplete', 'devise', 'region', 'cercle', 'polygone', 'table',
        'item',
      ]),
    );
  });
}
