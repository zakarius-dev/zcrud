/// Un menu déroulant en lecture seule (`relation`, `select`) qui garde sa forme
/// de champ reste lisible : valeur et aide gardent les couleurs du champ
/// modifiable.
library;

import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

/// Contraste minimal d'un texte courant (WCAG 2.2, critère 1.4.3).
const double _plancher = 4.5;

const Color _aideDuTheme = Color(0xFF7A1FA2);

final Map<String, ThemeData> _themes = <String, ThemeData>{
  'clair': ThemeData(),
  'sombre': ThemeData(brightness: Brightness.dark),
  'Material 2 clair': ThemeData(useMaterial3: false),
  'Material 2 sombre':
      ThemeData(useMaterial3: false, brightness: Brightness.dark),
  'aide du thème': ThemeData(
    inputDecorationTheme: const InputDecorationThemeData(
      helperStyle: TextStyle(color: _aideDuTheme),
    ),
  ),
  'aide du thème sans couleur': ThemeData(
    inputDecorationTheme: const InputDecorationThemeData(
      helperStyle: TextStyle(fontSize: 11),
    ),
  ),
};

const List<ZFieldChoice> _choix = <ZFieldChoice>[
  ZFieldChoice(value: 'a', label: 'Alpha'),
  ZFieldChoice(value: 'b', label: 'Beta'),
];

Future<void> _monter(
  WidgetTester tester,
  ThemeData theme, {
  EditionFieldType type = EditionFieldType.relation,
  bool readOnly = false,
  List<ZFieldChoice> choix = _choix,
  Object? valeur = 'a',
}) async {
  await tester.pumpWidget(const SizedBox());
  final ZFormController form =
      ZFormController(initialValues: <String, Object?>{'rel': valeur});
  addTearDown(form.dispose);
  await tester.pumpWidget(MaterialApp(
    theme: theme,
    home: Scaffold(
      body: ZcrudScope(
        readOnlyFieldsAsCards: false,
        child: ZFieldWidget(
          controller: form,
          field: ZFieldSpec(
            name: 'rel',
            type: type,
            label: 'Relation',
            helperText: 'Aide',
            readOnly: readOnly,
            choices: choix,
          ),
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
}

/// Couleur rendue du texte [texte], fond de page compris.
Color _couleur(WidgetTester tester, String texte) {
  final RenderParagraph p = tester.renderObject<RenderParagraph>(
    find.descendant(of: find.text(texte), matching: find.byType(RichText)),
  );
  return Color.alphaBlend(p.text.style!.color!, _fond(tester));
}

Color _fond(WidgetTester tester) =>
    Theme.of(tester.element(find.byType(ZFieldWidget))).scaffoldBackgroundColor;

double _contraste(WidgetTester tester, String texte) {
  final double a = _couleur(tester, texte).computeLuminance();
  final double b = _fond(tester).computeLuminance();
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

void main() {
  for (final MapEntry<String, ThemeData> theme in _themes.entries) {
    group(theme.key, () {
      for (final EditionFieldType type in <EditionFieldType>[
        EditionFieldType.relation,
        EditionFieldType.select,
      ]) {
        testWidgets('${type.name} en lecture seule : valeur et aide se lisent '
            'comme dans le champ modifiable', (WidgetTester tester) async {
          await _monter(tester, theme.value, type: type);
          final Color valeur = _couleur(tester, 'Alpha');
          final Color aide = _couleur(tester, 'Aide');

          await _monter(tester, theme.value, type: type, readOnly: true);
          expect(
            tester
                .widget<DropdownButton<Object?>>(
                    find.byType(DropdownButton<Object?>))
                .onChanged,
            isNull,
          );
          expect(_couleur(tester, 'Alpha'), valeur);
          expect(_couleur(tester, 'Aide'), aide);
          expect(_contraste(tester, 'Alpha'), greaterThanOrEqualTo(_plancher));
          expect(_contraste(tester, 'Aide'), greaterThanOrEqualTo(_plancher));
        });
      }

      for (final EditionFieldType type in <EditionFieldType>[
        EditionFieldType.relation,
        EditionFieldType.select,
      ]) {
        testWidgets('${type.name} en lecture seule : le sous-titre d’une option '
            'garde sa couleur', (WidgetTester tester) async {
          const List<ZFieldChoice> choix = <ZFieldChoice>[
            ZFieldChoice(value: 'a', label: 'Alpha', subtitle: 'Détail'),
            ZFieldChoice(value: 'b', label: 'Beta'),
          ];
          await _monter(tester, theme.value, type: type, choix: choix);
          final Color sousTitre = _couleur(tester, 'Détail');
          await _monter(tester, theme.value,
              type: type, choix: choix, readOnly: true);
          expect(_couleur(tester, 'Détail'), sousTitre);
        });
      }

      testWidgets('relation sans aucun choix : l’aide se lit encore',
          (WidgetTester tester) async {
        await _monter(tester, theme.value);
        final Color aide = _couleur(tester, 'Aide');
        await _monter(tester, theme.value,
            choix: const <ZFieldChoice>[], valeur: null);
        expect(_couleur(tester, 'Aide'), aide);
      });
    });
  }

  testWidgets('relation : l’aide suit la couleur déclarée par le thème de l’hôte',
      (WidgetTester tester) async {
    await _monter(tester, _themes['aide du thème']!, readOnly: true);
    expect(_couleur(tester, 'Aide').toARGB32(), _aideDuTheme.toARGB32());
  });
}
