// Couleurs effectives de focus et d'erreur : le jeton déclaré, sinon le thème
// Material ambiant.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

void main() {
  Future<BuildContext> pump(WidgetTester tester, ThemeData theme) async {
    late BuildContext captured;
    await tester.pumpWidget(MaterialApp(
      theme: theme,
      home: Builder(
        builder: (BuildContext context) {
          captured = context;
          return const SizedBox.shrink();
        },
      ),
    ));
    return captured;
  }

  testWidgets('sans jeton : couleurs du thème Material ambiant', (tester) async {
    final ThemeData theme = ThemeData.dark();
    final BuildContext context = await pump(tester, theme);
    const ZcrudTheme tokens = ZcrudTheme();
    expect(tokens.fieldFocusedBorderColor, isNull);
    expect(tokens.errorColor, isNull);
    expect(tokens.focusColorOf(context), theme.colorScheme.primary);
    expect(tokens.errorColorOf(context), theme.colorScheme.error);
  });

  testWidgets('jeton déclaré : il l\'emporte', (tester) async {
    final BuildContext context = await pump(tester, ThemeData.light());
    const Color focus = Color(0xFF112233);
    const Color error = Color(0xFF445566);
    const ZcrudTheme tokens = ZcrudTheme(
      fieldFocusedBorderColor: focus,
      errorColor: error,
    );
    expect(tokens.focusColorOf(context), focus);
    expect(tokens.errorColorOf(context), error);
  });
}
