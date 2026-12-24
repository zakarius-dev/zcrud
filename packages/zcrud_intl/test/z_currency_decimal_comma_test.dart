/// Montant d'une devise : la virgule décimale se tape comme le point, dans les
/// langues où elle ne groupe pas les milliers.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_intl/zcrud_intl.dart';

Future<ZFormController> _taper(
  WidgetTester tester,
  String langue,
  String texte,
) async {
  final ZFormController form =
      ZFormController(initialValues: <String, Object?>{'prix': null});
  addTearDown(form.dispose);
  final ZWidgetRegistry registre = ZWidgetRegistry()
    ..register(
      'custom',
      ZCurrencyField.builder(
        catalog: ZCurrencyCatalog.fromList(const <ZCurrencyInfo>[
          ZCurrencyInfo(code: 'XOF', name: 'Franc CFA', symbol: 'CFA'),
        ]),
        showAmount: true,
      ),
    );
  await tester.pumpWidget(MaterialApp(
    locale: Locale(langue),
    supportedLocales: const <Locale>[Locale('en'), Locale('fr')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: Scaffold(
      body: ZcrudScope(
        widgetRegistry: registre,
        child: DynamicEdition(
          controller: form,
          fields: const <ZFieldSpec>[
            ZFieldSpec(name: 'prix', type: EditionFieldType.custom),
          ],
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('z-currency-amount')), texte);
  await tester.pump();
  return form;
}

void main() {
  testWidgets('en français, « 12,5 » est un montant', (tester) async {
    final ZFormController form = await _taper(tester, 'fr', '12,5');
    expect((form.valueOf('prix') as ZMoney?)?.amount, 12.5);
    expect(form.hasPendingInput.value, isFalse);
  });

  testWidgets('en anglais, « 1,234 » reste illisible et signalé',
      (tester) async {
    final ZFormController form = await _taper(tester, 'en', '1,234');
    expect((form.valueOf('prix') as ZMoney?)?.amount, isNull);
    expect(form.hasPendingInput.value, isTrue);
  });
}
