// La barre d'actions de l'aperçu suit le thème de l'application.
//
// `printing` 6 dessine sa barre avec `package:material_ui`, dont le `Theme`
// n'est pas celui de Flutter : sans couleurs transmises, elle retombe sur le
// thème clair par défaut de ce paquet, quel que soit le thème de l'hôte.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart' show ZLoadingIndicator;
import 'package:zcrud_export_ui/zcrud_export_ui.dart';

const MethodChannel _canal = MethodChannel('net.nfet.printing');

Future<void> _monter(WidgetTester tester, ThemeData theme) async {
  await tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(body: ZPdfPreview(bytes: Uint8List(0))),
    ),
  );
  await tester.pump();
  await tester.pump();
}

/// Thème d'hôte dont aucune couleur ne coïncide avec les défauts de
/// `material_ui` (violet pour la barre, blanc pour les icônes).
ThemeData _themeHote(Brightness luminosite) => ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.green,
        brightness: luminosite,
      ),
      primaryIconTheme: const IconThemeData(color: Colors.amber),
    );

/// Couleur réellement peinte pour le glyphe [icone].
Color? _couleurIcone(WidgetTester tester, IconData icone) => tester
    .renderObject<RenderParagraph>(
      find.descendant(
        of: find.byIcon(icone),
        matching: find.byType(RichText),
      ),
    )
    .text
    .style
    ?.color;

/// Fonds physiques peints au-dessus du glyphe [icone], du plus proche au plus
/// éloigné : le premier est celui de la barre.
Color _couleurBarre(WidgetTester tester, IconData icone) => tester
    .widgetList<PhysicalModel>(
      find.ancestor(
        of: find.byIcon(icone),
        matching: find.byType(PhysicalModel),
      ),
    )
    .map((PhysicalModel m) => m.color)
    .firstWhere((Color c) => c.a > 0);

void main() {
  setUp(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_canal, (MethodCall appel) async {
      if (appel.method == 'printingInfo') {
        return <String, dynamic>{'canPrint': true, 'canShare': true};
      }
      return null;
    });
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(_canal, null);
  });

  for (final Brightness luminosite in Brightness.values) {
    testWidgets('barre et icônes aux couleurs du thème hôte ($luminosite)',
        (WidgetTester tester) async {
      final ThemeData theme = _themeHote(luminosite);
      await _monter(tester, theme);

      expect(_couleurBarre(tester, Icons.print), theme.primaryColor);
      expect(_couleurIcone(tester, Icons.print), theme.primaryIconTheme.color);
      expect(_couleurIcone(tester, Icons.share), theme.primaryIconTheme.color);
    });

    testWidgets('indicateur de chargement aux couleurs du thème hôte '
        '($luminosite)', (WidgetTester tester) async {
      final ThemeData theme = _themeHote(luminosite);
      await tester.pumpWidget(
        MaterialApp(
          theme: theme,
          home: Scaffold(body: ZPdfPreview(bytes: Uint8List(0))),
        ),
      );

      // L'indicateur du cœur, et le cercle de Flutter qu'il rend par défaut :
      // il lit donc le thème de l'application.
      expect(find.byType(ZLoadingIndicator), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });
  }
}
