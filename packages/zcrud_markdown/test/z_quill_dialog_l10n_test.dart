/// Les dialogues de l'éditeur (lien, couleur, recherche) s'ouvrent chez un hôte
/// qui ne déclare PAS `FlutterQuillLocalizations.delegate`, dans la langue de
/// l'application.
///
/// Ces dialogues partent du navigateur racine, hors du `Localizations` que
/// `ZMarkdownField` pose autour de l'éditeur : ils levaient une exception.
library;

import 'package:flutter_quill/flutter_quill.dart'
    show FlutterQuillLocalizations;
// Entrée interne de notre copie : c'est elle que lisent les dialogues.
// ignore: experimental_member_use
import 'package:flutter_quill/internal.dart' show LocalizationsExt;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_markdown/zcrud_markdown.dart';

const List<Map<String, dynamic>> _delta = <Map<String, dynamic>>[
  <String, dynamic>{'insert': 'Texte courant\n'},
];

/// Monte le champ sous un hôte dont les délégués ne citent pas Quill.
Future<void> _monter(WidgetTester tester, String langue) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1000, 800);
  addTearDown(tester.view.reset);
  final ZFormController c = ZFormController(
    initialValues: const <String, Object?>{'n': _delta},
    visibleFields: const <String>['n'],
  );
  addTearDown(c.dispose);
  await tester.pumpWidget(
    MaterialApp(
      locale: Locale(langue),
      supportedLocales: const <Locale>[
        Locale('en'),
        Locale('fr'),
        Locale('ar'),
      ],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: Scaffold(
        body: ZMarkdownField(
          controller: c,
          field: const ZFieldSpec(
            name: 'n',
            type: EditionFieldType.markdown,
            label: 'Note',
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  // Prémisse : l'hôte n'offre rien, sinon le test passerait pour rien.
  expect(
    FlutterQuillLocalizations.of(tester.element(find.byType(Scaffold))),
    isNull,
  );
}

Future<void> _ouvrir(WidgetTester tester, IconData icone) async {
  final Finder bouton = find.byIcon(icone).first;
  await tester.ensureVisible(bouton);
  await tester.pumpAndSettle();
  await tester.tap(bouton);
  await tester.pumpAndSettle();
  expect(tester.takeException(), isNull);
  expect(find.byType(Dialog), findsOneWidget);
}

/// Direction ambiante du dialogue ouvert.
TextDirection _direction(WidgetTester tester) => Directionality.of(
      tester.element(
        find
            .descendant(of: find.byType(Dialog), matching: find.byType(Material))
            .first,
      ),
    );

void main() {
  // langue → (direction, couleur, lien, recherche)
  const Map<String, (TextDirection, String, String, String)> attendus =
      <String, (TextDirection, String, String, String)>{
    'fr': (
      TextDirection.ltr,
      'Choisir une couleur',
      'Lien',
      'Respecter la casse',
    ),
    'ar': (TextDirection.rtl, 'اختار اللون', 'الرابط', 'حساسية الحالة'),
  };

  attendus.forEach((
    String langue,
    (TextDirection, String, String, String) attendu,
  ) {
    final (TextDirection sens, String couleur, String lien, String recherche) =
        attendu;

    testWidgets('$langue — dialogue de couleur', (WidgetTester tester) async {
      await _monter(tester, langue);
      await _ouvrir(tester, Icons.color_lens);
      expect(find.text(couleur), findsOneWidget);
      expect(_direction(tester), sens);
    });

    testWidgets('$langue — dialogue de lien', (WidgetTester tester) async {
      await _monter(tester, langue);
      await _ouvrir(tester, Icons.link);
      expect(find.text(lien), findsOneWidget);
      expect(_direction(tester), sens);
    });

    testWidgets('$langue — dialogue de recherche', (WidgetTester tester) async {
      await _monter(tester, langue);
      await _ouvrir(tester, Icons.search);
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text(recherche), findsOneWidget);
      expect(_direction(tester), sens);
    });
  });

  testWidgets('langue que Quill ne traduit pas — anglais, sans exception',
      (WidgetTester tester) async {
    late String libelle;
    await tester.pumpWidget(
      Localizations(
        locale: const Locale('ln'),
        delegates: const <LocalizationsDelegate<Object?>>[
          DefaultWidgetsLocalizations.delegate,
        ],
        child: Builder(
          builder: (BuildContext context) {
            libelle = context.loc.selectColor;
            return const SizedBox.shrink();
          },
        ),
      ),
    );
    expect(libelle, 'Select Color');
  });
}
