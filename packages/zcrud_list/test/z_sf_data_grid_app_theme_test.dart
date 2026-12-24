// Le texte de la grille suit le thème de l'application.
//
// Syncfusion a déplacé sa lecture du thème de `package:flutter/material.dart`
// vers `package:material_ui`, dont le `Theme` ne voit pas celui d'une
// application Flutter : sous un thème sombre, le texte retombe alors sur la
// couleur du thème clair, illisible sur la surface de l'hôte. Ce test tient la
// borne haute posée dans le `pubspec.yaml` de ce paquet.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_list/zcrud_list.dart';

/// Rapport de contraste WCAG entre deux couleurs opaques.
double _contraste(Color a, Color b) {
  final double la = a.computeLuminance() + 0.05;
  final double lb = b.computeLuminance() + 0.05;
  return la > lb ? la / lb : lb / la;
}

void main() {
  for (final Brightness luminosite in Brightness.values) {
    testWidgets('cellule et en-tête lisibles sur la surface de l\'hôte '
        '($luminosite)', (WidgetTester tester) async {
      final ThemeData theme = ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.green,
          brightness: luminosite,
        ),
      );
      final ZListRenderRequest requete = ZListRenderRequest.fromSchema(
        const <ZFieldSpec>[
          ZFieldSpec(name: 'name', type: EditionFieldType.text, label: 'Nom'),
        ],
        const <ZListRow>[
          ZListRow(id: '1', cells: <String, Object?>{'name': 'Alice'}),
        ],
        policy: const ZColumnPolicy(),
      );
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) =>
                  const ZSfDataGridRenderer().build(context, requete),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final Color surface = theme.colorScheme.surface;
      for (final String texte in <String>['Nom', 'Alice']) {
        final Color couleur = tester
            .widget<RichText>(
              find.descendant(
                of: find.text(texte),
                matching: find.byType(RichText),
              ),
            )
            .text
            .style!
            .color!;
        expect(
          _contraste(Color.alphaBlend(couleur, surface), surface),
          greaterThanOrEqualTo(4.5),
          reason: '« $texte » est illisible : la grille ne lit plus le thème '
              'de l\'application.',
        );
      }
    });
  }
}
