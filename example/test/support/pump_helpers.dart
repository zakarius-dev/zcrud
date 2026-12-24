import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_example/support/demo_file_picker.dart';

/// Enveloppe [child] dans un `MaterialApp` + `ZcrudScope` racine (thème/l10n/
/// filePicker de démo) reproduisant la coquille de l'app pour les tests unités.
Widget wrapForTest(Widget child) {
  return MaterialApp(
    localizationsDelegates: const <LocalizationsDelegate<Object?>>[
      ZcrudLocalizationsDelegate(),
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: ZcrudLocalizationsDelegate.supportedLocales,
    home: ZcrudScope(
      filePicker: const DemoFilePicker(),
      child: Scaffold(body: child),
    ),
  );
}

/// Comme [wrapForTest] mais injecte AUSSI un `widgetRegistry` au `ZcrudScope`
/// racine (EX-3) — nécessaire pour que les champs géo/intl servis par le registre
/// se résolvent (sinon `ZUnsupportedFieldWidget`). Reproduit le point d'injection
/// racine de `app.dart`.
Widget wrapForTestWithRegistry(
  Widget child, {
  required ZWidgetRegistry registry,
  TextDirection textDirection = TextDirection.ltr,
}) {
  return MaterialApp(
    localizationsDelegates: const <LocalizationsDelegate<Object?>>[
      ZcrudLocalizationsDelegate(),
      ...GlobalMaterialLocalizations.delegates,
    ],
    supportedLocales: ZcrudLocalizationsDelegate.supportedLocales,
    builder: (context, home) => Directionality(
      textDirection: textDirection,
      child: ZcrudScope(
        filePicker: const DemoFilePicker(),
        widgetRegistry: registry,
        child: home ?? const SizedBox.shrink(),
      ),
    ),
    home: Scaffold(body: child),
  );
}

/// Étire la fenêtre de test pour maximiser le nombre de champs construits par le
/// `ListView.builder` de `DynamicEdition`. Restaure automatiquement en teardown.
///
/// 🔴 **2026-08-09 — défaut porté de 6000 à 7500.** `DynamicEdition.interFieldGap`
/// est passé d'un défaut NUL à 12 dp (CR DODLP « défauts legacy », arbitrage du
/// propriétaire), et l'écart s'applique désormais aussi à la voie PLATE. La
/// hauteur cumulée des formulaires de démonstration croît en conséquence — le
/// showcase (65 champs) gagne à lui seul ~768 dp. Or cette surface n'est PAS
/// décorative : elle existe pour que le `ListView.builder` construise **tous**
/// les champs, faute de quoi les suites cessent silencieusement de mesurer les
/// derniers (un champ hors viewport n'est jamais monté — le test reste VERT en
/// ayant cessé d'observer). Le nouveau plancher couvre le formulaire le plus
/// long avec de la marge.
///
/// Un pixel physique par pixel logique : la hauteur LOGIQUE, seule à décider des
/// champs construits, est inchangée, mais la surface réelle est trois fois plus
/// petite. `material_ui` fige la page en image pendant une transition ; à la
/// densité 3 du banc (3600 × 22500), cette image dépassait la taille maximale
/// d'un bitmap et la navigation levait.
void useTallSurface(WidgetTester tester, {double height = 7500}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = Size(1200, height);
  addTearDown(tester.view.reset);
}
