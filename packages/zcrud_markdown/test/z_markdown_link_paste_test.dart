/// Une adresse collée sur une sélection reste entière, et la ponctuation tapée
/// après un lien n'en change pas l'adresse.
@TestOn('vm')
library;

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_markdown/zcrud_markdown.dart';

const ZFieldSpec _notes = ZFieldSpec(
    name: 'notes', type: EditionFieldType.inlineMarkdown, label: 'Notes');

QuillController _quill(WidgetTester tester) =>
    tester.widget<QuillEditor>(find.byType(QuillEditor).first).controller;

List<Object?> _delta(WidgetTester tester) =>
    _quill(tester).document.toDelta().toJson();

Future<void> _ouvrir(WidgetTester tester, Object valeur) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(800, 1000);
  addTearDown(tester.view.reset);
  final ZFormController form =
      ZFormController(initialValues: <String, Object?>{'notes': valeur});
  addTearDown(form.dispose);
  final ZWidgetRegistry registre = ZWidgetRegistry();
  registerZMarkdownFields(registre);
  await tester.pumpWidget(ZcrudScope(
    widgetRegistry: registre,
    child: MaterialApp(
      home: Scaffold(
        body: DynamicEdition(
            controller: form, fields: const <ZFieldSpec>[_notes]),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('coller une adresse sur une sélection la garde entière',
      (WidgetTester tester) async {
    const String adresse = 'https://e.tg/x';
    await _ouvrir(tester, <Map<String, dynamic>>[
      <String, dynamic>{'insert': 'abc\n'},
    ]);
    _quill(tester).replaceText(
        0, 3, adresse, const TextSelection.collapsed(offset: adresse.length));
    await tester.pumpAndSettle();
    expect(_delta(tester), <Map<String, dynamic>>[
      <String, dynamic>{
        'insert': adresse,
        'attributes': <String, dynamic>{'link': adresse},
      },
      <String, dynamic>{'insert': '\n'},
    ]);
  });

  testWidgets('une virgule après un lien ne change pas son adresse',
      (WidgetTester tester) async {
    const String montre = 'https://example.com';
    const String lien = '$montre/?ref=42';
    await _ouvrir(tester, <Map<String, dynamic>>[
      <String, dynamic>{
        'insert': montre,
        'attributes': <String, dynamic>{'link': lien},
      },
      <String, dynamic>{'insert': '\n'},
    ]);
    _quill(tester).replaceText(montre.length, 0, ',',
        const TextSelection.collapsed(offset: montre.length + 1));
    await tester.pumpAndSettle();
    expect(_delta(tester).first, <String, dynamic>{
      'insert': montre,
      'attributes': <String, dynamic>{'link': lien},
    });
  });
}
