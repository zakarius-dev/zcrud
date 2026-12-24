// Les menus du composer prennent le focus à un champ focalisé : Échap les
// referme, et le focus revient au champ. Vaut pour le menu du socle comme pour
// un menu d'hôte.
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';

import 'support/z_chat_render_harness.dart';

const List<ZChatModelOption> _models = <ZChatModelOption>[
  ZChatModelOption(id: 'mini', label: 'Mini'),
  ZChatModelOption(id: 'pro', label: 'Pro'),
];

const Key _hostMenu = ValueKey<String>('hostMenu');

/// Un champ focalisé au-dessus d'un déclencheur, comme dans une zone de saisie.
Widget _withField(FocusNode field, Widget trigger) => harness(
  Column(
    mainAxisAlignment: MainAxisAlignment.end,
    children: <Widget>[
      TextField(focusNode: field),
      Align(alignment: AlignmentDirectional.centerEnd, child: trigger),
    ],
  ),
);

Future<void> _focusThenOpen(
  WidgetTester tester,
  FocusNode field,
  Finder trigger,
) async {
  field.requestFocus();
  await tester.pump();
  expect(field.hasPrimaryFocus, isTrue);
  await tester.tap(trigger);
  // Un cadre pour monter le menu, un pour appliquer la demande de focus.
  await tester.pump();
  await tester.pump();
}

void main() {
  group('sélecteur de modèle', () {
    testWidgets('menu du socle : il prend le focus au champ, Échap le referme, '
        'le focus revient au champ', (tester) async {
      final FocusNode field = FocusNode();
      addTearDown(field.dispose);
      await tester.pumpWidget(_withField(
        field,
        ZChatComposerModelSelector(options: _models, onSelect: (_) {}),
      ));
      await _focusThenOpen(
        tester,
        field,
        find.byType(ZChatComposerModelSelector),
      );
      expect(find.text('Pro'), findsOneWidget);
      expect(field.hasPrimaryFocus, isFalse, reason: 'le menu a le focus');

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();
      expect(find.text('Pro'), findsNothing, reason: 'Échap referme le menu');
      expect(field.hasPrimaryFocus, isTrue, reason: 'le focus revient au champ');
    });

    testWidgets('menu d\'hôte : même prise de focus, même Échap', (tester) async {
      final FocusNode field = FocusNode();
      addTearDown(field.dispose);
      await tester.pumpWidget(_withField(
        field,
        ZChatComposerModelSelector(
          options: _models,
          onSelect: (_) {},
          menuBuilder: (context, options, activeId, select, close) =>
              const SizedBox(key: _hostMenu, width: 160, height: 96),
        ),
      ));
      await _focusThenOpen(
        tester,
        field,
        find.byType(ZChatComposerModelSelector),
      );
      expect(find.byKey(_hostMenu), findsOneWidget);
      expect(field.hasPrimaryFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(_hostMenu), findsNothing);
      expect(field.hasPrimaryFocus, isTrue);
    });

    testWidgets('choisir une option referme et rend le focus au champ', (
      tester,
    ) async {
      final FocusNode field = FocusNode();
      addTearDown(field.dispose);
      final List<String> selected = <String>[];
      await tester.pumpWidget(_withField(
        field,
        ZChatComposerModelSelector(options: _models, onSelect: selected.add),
      ));
      await _focusThenOpen(
        tester,
        field,
        find.byType(ZChatComposerModelSelector),
      );
      await tester.tap(find.text('Pro'));
      await tester.pump();
      await tester.pump();
      expect(selected, <String>['pro']);
      expect(field.hasPrimaryFocus, isTrue);
    });
  });

  group('menu « + »', () {
    testWidgets('menu d\'hôte : il prend le focus au champ, Échap le referme', (
      tester,
    ) async {
      final FocusNode field = FocusNode();
      addTearDown(field.dispose);
      await tester.pumpWidget(_withField(
        field,
        ZChatComposerPickerTrigger(
          actions: <ZChatComposerPickerAction>[
            ZChatComposerPickerAction(label: 'Photo', onTap: () {}),
          ],
          menuBuilder: (BuildContext context, VoidCallback close) =>
              const SizedBox(key: _hostMenu, width: 160, height: 96),
        ),
      ));
      await _focusThenOpen(tester, field, find.byType(ZChatComposerPickerTrigger));
      expect(find.byKey(_hostMenu), findsOneWidget);
      expect(field.hasPrimaryFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();
      expect(find.byKey(_hostMenu), findsNothing);
      expect(field.hasPrimaryFocus, isTrue);
    });

    testWidgets('menu du socle : comportement inchangé', (tester) async {
      final FocusNode field = FocusNode();
      addTearDown(field.dispose);
      await tester.pumpWidget(_withField(
        field,
        ZChatComposerPickerTrigger(
          actions: <ZChatComposerPickerAction>[
            ZChatComposerPickerAction(label: 'Photo', onTap: () {}),
          ],
        ),
      ));
      await _focusThenOpen(tester, field, find.byType(ZChatComposerPickerTrigger));
      expect(find.text('Photo'), findsOneWidget);
      expect(field.hasPrimaryFocus, isFalse);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump();
      expect(find.text('Photo'), findsNothing);
      expect(field.hasPrimaryFocus, isTrue);
    });
  });
}
