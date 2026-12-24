/// Coordonnées et rayon : la virgule décimale se tape comme le point.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_geo/zcrud_geo.dart';

Future<ZFormController> _ouvrir(
  WidgetTester tester,
  ZGeoGeometry geometrie,
) async {
  final ZFormController form =
      ZFormController(initialValues: <String, Object?>{'lieu': null});
  addTearDown(form.dispose);
  await tester.pumpWidget(MaterialApp(
    locale: const Locale('fr'),
    supportedLocales: const <Locale>[Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: ZcrudScope(
        widgetRegistry: ZWidgetRegistry()
          ..register(
            EditionFieldType.location.name,
            ZGeoFieldWidget.builder(),
          ),
        child: DynamicEdition(
          controller: form,
          fields: <ZFieldSpec>[
            ZFieldSpec(
              name: 'lieu',
              type: EditionFieldType.location,
              config: ZGeoFieldConfig(
                geometry: geometrie,
                toolbarConfig: ZGeoEditorToolbarConfig.none,
              ),
            ),
          ],
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return form;
}

final Finder _latitude = find.widgetWithText(TextField, 'latitude');
final Finder _longitude = find.widgetWithText(TextField, 'longitude');
final Finder _rayon = find.byKey(const Key('z-geo-radius'));

Future<void> _taper(WidgetTester tester, Finder champ, String texte) async {
  await tester.enterText(champ, texte);
  await tester.pump();
}

void main() {
  testWidgets('point : « 6,13 » et « 1,22 » donnent une position',
      (tester) async {
    final ZFormController form = await _ouvrir(tester, ZGeoGeometry.point);
    await _taper(tester, _latitude, '6,13');
    await _taper(tester, _longitude, '1,22');
    final ZGeoPoint? point = form.valueOf('lieu') as ZGeoPoint?;
    expect((point?.lat, point?.lng), (6.13, 1.22));
    expect(form.hasPendingInput.value, isFalse);
  });

  testWidgets('cercle : le rayon aussi', (tester) async {
    final ZFormController form = await _ouvrir(tester, ZGeoGeometry.circle);
    await _taper(tester, _latitude, '6,13');
    await _taper(tester, _longitude, '1,22');
    await _taper(tester, _rayon, '150,5');
    expect((form.valueOf('lieu') as ZGeoCircle?)?.radiusMeters, 150.5);
    expect(form.hasPendingInput.value, isFalse);
  });
}
