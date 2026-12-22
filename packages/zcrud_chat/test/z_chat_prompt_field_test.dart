// Champ d'amorce : la zone de saisie du composer, sans conversation.
import 'dart:ui' show Tristate;


import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

const Color _cursor = Color(0xFF123456);
const Widget _glyph = SizedBox(width: 18, height: 18);

String _fb(String key) => kZChatLabelFallbacks[key]!;

Widget _prompt(
  List<String> submitted, {
  TextEditingController? controller,
  FocusNode? focusNode,
  String? hintText = 'Posez votre question…',
  bool clearOnSubmit = true,
  Widget? leading,
  ZChatComposerSubmitPolicy submitPolicy = ZChatComposerSubmitPolicy.standard,
  TextDirection direction = TextDirection.ltr,
}) => harness(
  Align(
    alignment: AlignmentDirectional.bottomStart,
    child: ZChatPromptField(
      onSubmit: submitted.add,
      cursorColor: _cursor,
      controller: controller,
      focusNode: focusNode,
      hintText: hintText,
      clearOnSubmit: clearOnSubmit,
      leading: leading,
      sendGlyph: _glyph,
      submitPolicy: submitPolicy,
    ),
  ),
  direction: direction,
);

EditableTextState _state(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText));

void main() {
  testWidgets('se monte sans contrôleur de conversation ; l\'invite s\'efface '
      'à la première frappe', (tester) async {
    final submitted = <String>[];
    await tester.pumpWidget(_prompt(submitted));
    expect(tester.takeException(), isNull);
    expect(find.text('Posez votre question…'), findsOneWidget);
    await tester.enterText(find.byType(EditableText), 'a');
    await tester.pump();
    expect(find.text('Posez votre question…'), findsNothing);
    expect(submitted, isEmpty);
  });

  testWidgets('sans `hintText` : l\'invite par défaut du composer', (
    tester,
  ) async {
    await tester.pumpWidget(_prompt(<String>[], hintText: null));
    expect(find.text(_fb(kZChatLabelComposerHint)), findsOneWidget);
  });

  group('soumission', () {
    testWidgets('le toucher de l\'envoi rend la question, sans ses espaces, '
        'et vide la saisie', (tester) async {
      final submitted = <String>[];
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_prompt(submitted, controller: controller));
      await tester.enterText(find.byType(EditableText), '  Quel est le taux ?  ');
      await tester.pump();
      await tester.tap(find.byType(ZChatPromptSendTarget));
      await tester.pump();
      expect(submitted, <String>['Quel est le taux ?']);
      expect(controller.text, isEmpty);
    });

    testWidgets('une saisie vide ou faite d\'espaces n\'est pas soumise', (
      tester,
    ) async {
      final submitted = <String>[];
      await tester.pumpWidget(_prompt(submitted));
      await tester.tap(find.byType(ZChatPromptSendTarget));
      await tester.enterText(find.byType(EditableText), '   \n ');
      await tester.pump();
      await tester.tap(find.byType(ZChatPromptSendTarget));
      await tester.pump();
      expect(submitted, isEmpty);
    });

    testWidgets('deux appuis rapprochés donnent UN appel', (tester) async {
      final submitted = <String>[];
      await tester.pumpWidget(_prompt(submitted));
      await tester.enterText(find.byType(EditableText), 'question');
      await tester.pump();
      // Aucun cadre entre les deux appuis : le second arrive avant que quoi
      // que ce soit ait été reconstruit.
      await tester.tap(find.byType(ZChatPromptSendTarget));
      await tester.tap(find.byType(ZChatPromptSendTarget), warnIfMissed: false);
      await tester.pump();
      expect(submitted, <String>['question']);
    });

    testWidgets('`clearOnSubmit: false` : la saisie reste, et ne repart '
        'qu\'une fois modifiée', (tester) async {
      final submitted = <String>[];
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        _prompt(submitted, controller: controller, clearOnSubmit: false),
      );
      await tester.enterText(find.byType(EditableText), 'question');
      await tester.pump();
      await tester.tap(find.byType(ZChatPromptSendTarget));
      await tester.pump();
      await tester.tap(find.byType(ZChatPromptSendTarget));
      await tester.pump();
      expect(submitted, <String>['question']);
      expect(controller.text, 'question');

      await tester.enterText(find.byType(EditableText), 'question bis');
      await tester.pump();
      await tester.tap(find.byType(ZChatPromptSendTarget));
      await tester.pump();
      expect(submitted, <String>['question', 'question bis']);
    });

    testWidgets('clavier physique : Entrée soumet, Maj+Entrée ne soumet pas', (
      tester,
    ) async {
      final submitted = <String>[];
      await tester.pumpWidget(_prompt(submitted));
      await tester.tap(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), 'ligne');
      await tester.pump();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(submitted, isEmpty);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(submitted, <String>['ligne']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('plateforme tactile : Entrée ne soumet pas par raccourci', (
      tester,
    ) async {
      final submitted = <String>[];
      await tester.pumpWidget(_prompt(submitted));
      await tester.tap(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), 'ligne');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(submitted, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('politique `disabled` : aucun raccourci, l\'envoi reste', (
      tester,
    ) async {
      final submitted = <String>[];
      await tester.pumpWidget(_prompt(
        submitted,
        submitPolicy: ZChatComposerSubmitPolicy.disabled,
      ));
      await tester.tap(find.byType(EditableText));
      await tester.enterText(find.byType(EditableText), 'ligne');
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(submitted, isEmpty);
      await tester.tap(find.byType(ZChatPromptSendTarget));
      await tester.pump();
      expect(submitted, <String>['ligne']);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));
  });

  group('mêmes briques que le composer de conversation', () {
    testWidgets('même surface, même cible d\'envoi, même style de saisie', (
      tester,
    ) async {
      final rig = buildController();
      addTearDown(rig.controller.dispose);
      final settings = ZChatSettingsController();
      addTearDown(settings.dispose);
      await tester.pumpWidget(harness(
        Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: <Widget>[
            ZChatPromptField(
              onSubmit: (_) {},
              cursorColor: _cursor,
              sendGlyph: _glyph,
            ),
            ZDefaultChatComposer(
              controller: rig.controller,
              settings: settings,
              cursorColor: _cursor,
              sendGlyph: _glyph,
              showThinkingToggle: false,
              showWebSearchToggle: false,
              showEffortSelector: false,
            ),
          ],
        ),
      ));
      expect(find.byType(ZChatComposerSurface), findsNWidgets(2));
      expect(
        tester.getSize(find.byType(ZChatPromptSendTarget)),
        tester.getSize(find.byType(ZChatComposerSendTarget)),
      );
      final List<EditableText> fields = tester
          .widgetList<EditableText>(find.byType(EditableText))
          .toList();
      expect(fields, hasLength(2));
      expect(fields[0].style, fields[1].style);
      expect(fields[0].minLines, fields[1].minLines);
      expect(fields[0].maxLines, fields[1].maxLines);
      expect(fields[0].cursorColor, fields[1].cursorColor);
      // Même hauteur de zone de saisie au repos.
      expect(
        tester.getSize(find.byType(EditableText).first).height,
        tester.getSize(find.byType(EditableText).last).height,
      );
      expect(
        tester.getSize(find.byType(ZChatComposerSurface).first).height,
        tester.getSize(find.byType(ZChatComposerSurface).last).height,
      );
    });

    testWidgets('la cible d\'envoi s\'anime entre vide et non vide, et ne '
        'reconstruit pas son glyphe à la frappe', (tester) async {
      await tester.pumpWidget(_prompt(<String>[]));
      AnimatedScale scale() => tester.widget<AnimatedScale>(
        find.descendant(
          of: find.byType(ZChatPromptSendTarget),
          matching: find.byType(AnimatedScale),
        ),
      );
      final double idle = scale().scale;
      await tester.enterText(find.byType(EditableText), 'a');
      await tester.pump();
      final double active = scale().scale;
      expect(active, greaterThan(idle));
      await tester.pumpAndSettle();
    });
  });

  testWidgets('la saisie n\'est jamais recréée : frappe, soumission, focus',
      (tester) async {
    final submitted = <String>[];
    await tester.pumpWidget(_prompt(submitted));
    await tester.tap(find.byType(EditableText));
    await tester.pump();
    final EditableTextState before = _state(tester);
    final StringBuffer typed = StringBuffer();
    for (int i = 0; i < 100; i++) {
      typed.write(String.fromCharCode(97 + i % 26));
      await tester.enterText(find.byType(EditableText), typed.toString());
      await tester.pump();
      expect(identical(_state(tester), before), isTrue, reason: 'frappe $i');
      expect(before.widget.focusNode.hasFocus, isTrue, reason: 'frappe $i');
    }
    await tester.tap(find.byType(ZChatPromptSendTarget));
    await tester.pump();
    expect(submitted, hasLength(1));
    expect(identical(_state(tester), before), isTrue);
    expect(before.widget.focusNode.hasFocus, isTrue);
  });

  testWidgets('un contrôleur et un nœud fournis survivent au démontage', (
    tester,
  ) async {
    final controller = TextEditingController(text: 'amorce');
    final focus = FocusNode();
    await tester.pumpWidget(
      _prompt(<String>[], controller: controller, focusNode: focus),
    );
    expect(find.text('amorce'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    controller.text = 'encore utilisable';
    focus.addListener(() {});
    controller.dispose();
    focus.dispose();
  });

  testWidgets('lecteur d\'écran : champ libellé par l\'invite, envoi désactivé '
      'tant que la saisie est vide', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(_prompt(<String>[]));
    expect(find.bySemanticsLabel('Posez votre question…'), findsOneWidget);
    SemanticsNode send() =>
        tester.getSemantics(find.byType(ZChatPromptSendTarget));
    expect(send().label, _fb(kZChatLabelSend));
    expect(send().flagsCollection.isEnabled, Tristate.isFalse);
    await tester.enterText(find.byType(EditableText), 'a');
    await tester.pump();
    expect(send().flagsCollection.isEnabled, Tristate.isTrue);
    handle.dispose();
  });

  testWidgets('RTL : le créneau de tête est côté début, l\'envoi côté fin', (
    tester,
  ) async {
    const Key lead = ValueKey<String>('lead');
    await tester.pumpWidget(_prompt(
      <String>[],
      leading: const SizedBox(key: lead, width: 24, height: 24),
      direction: TextDirection.rtl,
    ));
    final Rect field = tester.getRect(find.byType(EditableText));
    expect(tester.getRect(find.byKey(lead)).left, greaterThanOrEqualTo(field.right));
    expect(
      tester.getRect(find.byType(ZChatPromptSendTarget)).right,
      lessThanOrEqualTo(field.left),
    );
    // Cible tactile de l'envoi.
    final Size send = tester.getSize(find.byType(ZChatPromptSendTarget));
    expect(send.width, greaterThanOrEqualTo(48));
    expect(send.height, greaterThanOrEqualTo(48));
  });
}
