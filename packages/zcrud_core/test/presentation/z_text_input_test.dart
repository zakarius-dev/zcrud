// Champ texte autonome : il se monte sans formulaire ni scope, porte la
// décoration des champs de formulaire, borne et compte la saisie, prend le
// focus à l'ouverture, et ne recrée jamais sa saisie.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

Widget _app(Widget child, {ThemeData? theme, ZcrudTheme? tokens, bool scope = false}) {
  final Widget body = Scaffold(
    body: Padding(padding: const EdgeInsetsDirectional.all(16), child: child),
  );
  return MaterialApp(
    theme: theme,
    home: scope ? ZcrudScope(theme: tokens, child: body) : body,
  );
}

InputDecoration _decorationOf(WidgetTester tester, Finder field) =>
    tester.widget<InputDecorator>(
      find.descendant(of: field, matching: find.byType(InputDecorator)),
    ).decoration;

void main() {
  testWidgets('se monte sans ZcrudScope ni ZFormController', (tester) async {
    final changes = <String>[];
    await tester.pumpWidget(_app(
      ZTextInput(label: 'Nom', hintText: 'ex. Bureau', onChanged: changes.add),
    ));
    expect(tester.takeException(), isNull);
    expect(find.text('Nom'), findsOneWidget);
    await tester.enterText(find.byType(ZTextInput), 'abc');
    expect(changes, <String>['abc']);
  });

  testWidgets('une seule ligne par défaut ; `onSubmitted` rend le texte',
      (tester) async {
    String? submitted;
    await tester.pumpWidget(_app(
      ZTextInput(onSubmitted: (v) => submitted = v),
    ));
    expect(tester.widget<TextField>(find.byType(TextField)).maxLines, 1);
    await tester.enterText(find.byType(ZTextInput), 'clé A');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(submitted, 'clé A');
  });

  group('longueur maximale', () {
    testWidgets('compteur « n / max » mis à jour à la frappe', (tester) async {
      await tester.pumpWidget(_app(const ZTextInput(maxLength: 60)));
      expect(find.text('0 / 60'), findsOneWidget);
      await tester.enterText(find.byType(ZTextInput), 'abcd');
      await tester.pump();
      expect(find.text('4 / 60'), findsOneWidget);
      expect(find.text('0 / 60'), findsNothing);
    });

    testWidgets('la saisie est tronquée à la limite', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _app(ZTextInput(controller: controller, maxLength: 5)),
      );
      await tester.enterText(find.byType(ZTextInput), 'abcdefghij');
      await tester.pump();
      expect(controller.text, 'abcde');
      expect(find.text('5 / 5'), findsOneWidget);
    });

    testWidgets('le compteur annonce les caractères restants', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(_app(const ZTextInput(maxLength: 60)));
      await tester.enterText(find.byType(ZTextInput), 'abcd');
      await tester.pump();
      final BuildContext context = tester.element(find.byType(ZTextInput));
      final String expected = MaterialLocalizations.of(
        context,
      ).remainingTextFieldCharacterCount(56);
      expect(find.bySemanticsLabel(expected), findsOneWidget);
      handle.dispose();
    });

    testWidgets('`showCounter: false` garde la limite sans l\'afficher',
        (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(
        ZTextInput(controller: controller, maxLength: 3, showCounter: false),
      ));
      await tester.enterText(find.byType(ZTextInput), 'abcdef');
      await tester.pump();
      expect(controller.text, 'abc');
      expect(find.textContaining(' / 3'), findsNothing);
      expect(find.textContaining('3/3'), findsNothing);
    });

    testWidgets('sans `maxLength` : aucun compteur', (tester) async {
      await tester.pumpWidget(_app(const ZTextInput()));
      await tester.enterText(find.byType(ZTextInput), 'abc');
      await tester.pump();
      expect(find.textContaining(' / '), findsNothing);
    });
  });

  group('focus', () {
    testWidgets('`autofocus` prend le focus à l\'ouverture d\'une boîte',
        (tester) async {
      await tester.pumpWidget(_app(
        Builder(
          builder: (context) => TextButton(
            onPressed: () => showDialog<void>(
              context: context,
              builder: (_) => const AlertDialog(
                content: ZTextInput(label: 'Nom', maxLength: 60, autofocus: true),
              ),
            ),
            child: const Text('ouvrir'),
          ),
        ),
      ));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      final EditableTextState state = tester.state(find.byType(EditableText));
      expect(state.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.isVisible, isTrue);
    });

    testWidgets('sans `autofocus` : le champ ne prend pas le focus',
        (tester) async {
      await tester.pumpWidget(_app(const ZTextInput()));
      await tester.pump();
      final EditableTextState state = tester.state(find.byType(EditableText));
      expect(state.widget.focusNode.hasFocus, isFalse);
    });

    testWidgets('taper 100 caractères : même saisie, même contrôleur, focus tenu',
        (tester) async {
      await tester.pumpWidget(_app(const ZTextInput(maxLength: 200, autofocus: true)));
      await tester.pump();
      final EditableTextState before = tester.state(find.byType(EditableText));
      final TextEditingController controller = before.widget.controller;
      final FocusNode focus = before.widget.focusNode;
      final StringBuffer typed = StringBuffer();
      for (int i = 0; i < 100; i++) {
        typed.write(String.fromCharCode(97 + i % 26));
        await tester.enterText(find.byType(ZTextInput), typed.toString());
        await tester.pump();
        final EditableTextState now = tester.state(find.byType(EditableText));
        expect(identical(now, before), isTrue, reason: 'frappe $i');
        expect(identical(now.widget.controller, controller), isTrue);
        expect(identical(now.widget.focusNode, focus), isTrue);
        expect(focus.hasFocus, isTrue, reason: 'frappe $i');
      }
      expect(controller.text, hasLength(100));
      expect(find.text('100 / 200'), findsOneWidget);
    });
  });

  group('propriété du contrôleur et du nœud de focus', () {
    testWidgets('un contrôleur et un nœud fournis survivent au démontage',
        (tester) async {
      final controller = TextEditingController(text: 'départ');
      final focus = FocusNode();
      await tester.pumpWidget(
        _app(ZTextInput(controller: controller, focusNode: focus)),
      );
      expect(find.text('départ'), findsOneWidget);
      await tester.pumpWidget(_app(const SizedBox.shrink()));
      // Toujours utilisables : le champ ne les a pas libérés.
      controller.text = 'après';
      focus.addListener(() {});
      expect(controller.text, 'après');
      controller.dispose();
      focus.dispose();
    });

    testWidgets('`initialValue` amorce le contrôleur possédé, une seule fois',
        (tester) async {
      await tester.pumpWidget(_app(const ZTextInput(initialValue: 'un')));
      expect(find.text('un'), findsOneWidget);
      await tester.enterText(find.byType(ZTextInput), 'deux');
      // Une reconstruction avec une autre valeur de départ n'écrase pas la saisie.
      await tester.pumpWidget(_app(const ZTextInput(initialValue: 'trois')));
      expect(find.text('deux'), findsOneWidget);
    });

    testWidgets('passer d\'un contrôleur fourni à aucun conserve le texte',
        (tester) async {
      final controller = TextEditingController(text: 'gardé');
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(ZTextInput(controller: controller)));
      await tester.pumpWidget(_app(const ZTextInput()));
      expect(find.text('gardé'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    test('`controller` et `initialValue` ensemble sont refusés', () {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      expect(
        () => ZTextInput(controller: controller, initialValue: 'x'),
        throwsAssertionError,
      );
    });
  });

  group('style des champs de formulaire', () {
    // Le champ de formulaire de référence : un `text` rendu par `DynamicEdition`.
    Widget pair() {
      final form = ZFormController(
        initialValues: const <String, Object?>{'nom': ''},
        visibleFields: const <String>['nom'],
      );
      addTearDown(form.dispose);
      return Column(
        children: <Widget>[
          const ZTextInput(
            key: ValueKey<String>('autonome'),
            label: 'Nom',
            hintText: 'indice',
            helperText: 'aide',
          ),
          SizedBox(
            key: const ValueKey<String>('formulaire'),
            height: 240,
            child: DynamicEdition(
              controller: form,
              fields: const <ZFieldSpec>[
                ZFieldSpec(
                  name: 'nom',
                  type: EditionFieldType.text,
                  label: 'Nom',
                  hintText: 'indice',
                  helperText: 'aide',
                ),
              ],
            ),
          ),
        ],
      );
    }

    void expectSameDecoration(WidgetTester tester) {
      final InputDecoration a = _decorationOf(
        tester,
        find.byKey(const ValueKey<String>('autonome')),
      );
      final InputDecoration b = _decorationOf(
        tester,
        find.byKey(const ValueKey<String>('formulaire')),
      );
      expect(a.border, b.border);
      expect(a.enabledBorder, b.enabledBorder);
      expect(a.focusedBorder, b.focusedBorder);
      expect(a.errorBorder, b.errorBorder);
      expect(a.filled, b.filled);
      expect(a.fillColor, b.fillColor);
      expect(a.contentPadding, b.contentPadding);
      expect(a.isDense, b.isDense);
      expect(a.hintText, b.hintText);
      expect(a.helperText, b.helperText);
      expect(a.hintStyle, b.hintStyle);
      expect(a.label.runtimeType, b.label.runtimeType);
      final TextStyle? styleA = tester
          .widget<TextField>(find.descendant(
            of: find.byKey(const ValueKey<String>('autonome')),
            matching: find.byType(TextField),
          ))
          .style;
      final TextStyle? styleB = tester
          .widget<TextField>(find.descendant(
            of: find.byKey(const ValueKey<String>('formulaire')),
            matching: find.byType(TextField),
          ))
          .style;
      expect(styleA, styleB);
    }

    testWidgets('thème Material seul : décoration identique', (tester) async {
      await tester.pumpWidget(_app(pair()));
      expectSameDecoration(tester);
    });

    testWidgets('jetons injectés par le scope : décoration identique, et '
        'les jetons sont bien appliqués', (tester) async {
      final ThemeData theme = ThemeData.light();
      final ZcrudTheme tokens = ZcrudTheme.fallback(theme).copyWith(
        fieldFillColor: const Color(0xFF123456),
      );
      await tester.pumpWidget(
        _app(pair(), theme: theme, tokens: tokens, scope: true),
      );
      expectSameDecoration(tester);
      expect(
        _decorationOf(
          tester,
          find.byKey(const ValueKey<String>('autonome')),
        ).fillColor,
        const Color(0xFF123456),
      );
    });

    testWidgets('`errorText` met le champ en erreur', (tester) async {
      await tester.pumpWidget(_app(const ZTextInput(errorText: 'Nom déjà pris')));
      expect(find.text('Nom déjà pris'), findsOneWidget);
    });
  });

  testWidgets('RTL : le champ se monte et aligne son texte au début',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Directionality(
        textDirection: TextDirection.rtl,
        child: const Scaffold(body: ZTextInput(label: 'اسم', maxLength: 10)),
      ),
    ));
    expect(tester.takeException(), isNull);
    expect(
      tester.widget<TextField>(find.byType(TextField)).textAlign,
      TextAlign.start,
    );
  });

  testWidgets('`inputFormatters` de l\'appelant sont appliqués', (tester) async {
    final controller = TextEditingController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(ZTextInput(
      controller: controller,
      inputFormatters: <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly],
    )));
    await tester.enterText(find.byType(ZTextInput), 'a1b2');
    expect(controller.text, '12');
  });
}
