/// Le voile derrière une feuille ou un dialogue est le même sous GetX que sous
/// `ZAdaptivePresenter`, que le thème de l'hôte en déclare un ou non.
///
/// La référence est ce que `showModalBottomSheet` et `showDialog` rendent
/// vraiment : si `material_ui` change son défaut, ces essais rougissent.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_get/zcrud_get.dart';
import 'package:zcrud_navigation/zcrud_navigation.dart';

const Color _duTheme = Color(0x66123456);
const Color _herite = Color(0x33654321);

final ThemeData _voileDeclare = ThemeData(
  dialogTheme: const DialogThemeData(barrierColor: _duTheme),
  bottomSheetTheme: const BottomSheetThemeData(modalBarrierColor: _duTheme),
);

/// Voile rendu par [presenter] ouvert depuis une page au thème [theme], sous un
/// [dialogTheme] posé dans l'arbre s'il est fourni.
Future<int> _voile(
  WidgetTester tester,
  ZFormPresenter presenter,
  ZEditionPresentation mode,
  ThemeData theme, {
  DialogThemeData? dialogTheme,
}) async {
  const Widget page = Scaffold(body: Text('ACCUEIL'));
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(GetMaterialApp(
    home: Theme(
      data: theme,
      child: dialogTheme == null
          ? page
          : DialogTheme(data: dialogTheme, child: page),
    ),
  ));
  unawaited(presenter.present<void>(
    tester.element(find.text('ACCUEIL')),
    mode: mode,
    builder: (_) => const SizedBox(height: 200, child: Text('CORPS')),
  ));
  await tester.pumpAndSettle();
  expect(find.text('CORPS'), findsOneWidget);
  final Color voile =
      tester.widgetList<ModalBarrier>(find.byType(ModalBarrier)).last.color!;
  Get.back<void>();
  await tester.pumpAndSettle();
  return voile.toARGB32();
}

void main() {
  setUp(() => Get.testMode = true);

  for (final ZEditionPresentation mode in <ZEditionPresentation>[
    ZEditionPresentation.sheet,
    ZEditionPresentation.dialog,
  ]) {
    group(mode.name, () {
      for (final MapEntry<String, ThemeData> theme in <String, ThemeData>{
        'clair': ThemeData(),
        'sombre': ThemeData(brightness: Brightness.dark),
        'rôle `scrim` de l’hôte': ThemeData(
          colorScheme: const ColorScheme.light()
              .copyWith(scrim: const Color(0xFF204060)),
        ),
        'Material 2': ThemeData(useMaterial3: false),
      }.entries) {
        testWidgets('thème muet (${theme.key}) : le défaut de `material_ui`',
            (WidgetTester tester) async {
          final int attendu = await _voile(
              tester, const ZAdaptivePresenter(), mode, theme.value);
          expect(
            await _voile(tester, const ZGetFormPresenter(), mode, theme.value),
            attendu,
          );
        });
      }

      testWidgets('voile déclaré par le thème', (WidgetTester tester) async {
        for (final ZFormPresenter presenter in <ZFormPresenter>[
          const ZAdaptivePresenter(),
          const ZGetFormPresenter(),
        ]) {
          expect(await _voile(tester, presenter, mode, _voileDeclare),
              _duTheme.toARGB32());
        }
      });
    });
  }

  testWidgets('dialogue : un `DialogTheme` posé dans l’arbre l’emporte, et '
      'laisse la main au thème s’il ne dit rien', (WidgetTester tester) async {
    for (final ZFormPresenter presenter in <ZFormPresenter>[
      const ZAdaptivePresenter(),
      const ZGetFormPresenter(),
    ]) {
      expect(
        await _voile(
          tester,
          presenter,
          ZEditionPresentation.dialog,
          _voileDeclare,
          dialogTheme: const DialogThemeData(barrierColor: _herite),
        ),
        _herite.toARGB32(),
      );
      expect(
        await _voile(
          tester,
          presenter,
          ZEditionPresentation.dialog,
          _voileDeclare,
          dialogTheme: const DialogThemeData(),
        ),
        _duTheme.toARGB32(),
      );
    }
  });
}
