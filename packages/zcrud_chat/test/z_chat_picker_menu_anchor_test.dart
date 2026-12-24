// Le menu du déclencheur `+` s'ouvre AU-DESSUS du déclencheur, ancré côté
// début, et ne quitte cette place que s'il sortirait de l'écran.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';

import 'support/z_chat_render_harness.dart';

const Size _phone = Size(360, 640);

void _usePhone(WidgetTester tester) {
  tester.view.physicalSize = _phone;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

List<ZChatComposerPickerAction> _actions([VoidCallback? onTap]) =>
    <ZChatComposerPickerAction>[
      ZChatComposerPickerAction(label: 'Photo', onTap: onTap ?? () {}),
      ZChatComposerPickerAction(label: 'Document', onTap: () {}),
      ZChatComposerPickerAction(label: 'Scanner', onTap: () {}),
    ];

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byType(ZChatComposerPickerTrigger));
  // Un cadre pour monter le menu, un pour appliquer un éventuel recalage.
  await tester.pump();
  await tester.pump();
  await tester.pump();
}

void main() {
  for (final TextDirection direction in TextDirection.values) {
    final bool rtl = direction == TextDirection.rtl;
    testWidgets(
        'téléphone 360×640, déclencheur en bas (${direction.name}) : le bas '
        'du menu reste au-dessus du haut du déclencheur, ancré côté début', (
      WidgetTester tester,
    ) async {
      _usePhone(tester);
      await tester.pumpWidget(
        harness(
          Align(
            alignment: AlignmentDirectional.bottomStart,
            child: ZChatComposerPickerTrigger(actions: _actions()),
          ),
          direction: direction,
        ),
      );
      await _open(tester);

      final Rect trigger = tester.getRect(
        find.byType(ZChatComposerPickerTrigger),
      );
      final Rect menu = tester.getRect(find.byType(ZChatMenuSurface));
      expect(trigger.bottom, _phone.height, reason: 'déclencheur en bas');
      expect(
        menu.bottom,
        lessThanOrEqualTo(trigger.top),
        reason: 'le menu recouvre le déclencheur : $menu / $trigger',
      );
      // Collé au déclencheur, pas ailleurs au-dessus.
      expect(menu.bottom, moreOrLessEquals(trigger.top));
      if (rtl) {
        expect(menu.right, moreOrLessEquals(trigger.right));
      } else {
        expect(menu.left, moreOrLessEquals(trigger.left));
      }
      expect(menu.top, greaterThanOrEqualTo(0));
    });
  }

  testWidgets('un `menuBuilder` d\'hôte de taille ordinaire suit la même règle', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    const Key hostMenu = ValueKey<String>('hostMenu');
    await tester.pumpWidget(
      harness(
        Align(
          alignment: AlignmentDirectional.bottomStart,
          child: ZChatComposerPickerTrigger(
            actions: _actions(),
            menuBuilder: (BuildContext context, VoidCallback close) =>
                const SizedBox(key: hostMenu, width: 200, height: 120),
          ),
        ),
      ),
    );
    await _open(tester);
    final Rect trigger = tester.getRect(
      find.byType(ZChatComposerPickerTrigger),
    );
    final Rect menu = tester.getRect(find.byKey(hostMenu));
    expect(menu.size, const Size(200, 120));
    expect(menu.bottom, moreOrLessEquals(trigger.top));
    expect(menu.left, moreOrLessEquals(trigger.left));
  });

  testWidgets(
      'déclencheur en haut de l\'écran : le menu, qui sortirait par le haut, '
      'est ramené dans l\'écran et choisit encore', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    var taps = 0;
    await tester.pumpWidget(
      harness(
        Align(
          alignment: AlignmentDirectional.topStart,
          child: ZChatComposerPickerTrigger(actions: _actions(() => taps++)),
        ),
      ),
    );
    await _open(tester);
    final Rect menu = tester.getRect(find.byType(ZChatMenuSurface));
    expect(menu.top, greaterThanOrEqualTo(0));
    expect(menu.bottom, lessThanOrEqualTo(_phone.height));
    await tester.tap(find.text('Photo'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets(
      'déclencheur en bas côté fin, libellé long : le menu reste dans la '
      'largeur de l\'écran et au-dessus du déclencheur', (
    WidgetTester tester,
  ) async {
    _usePhone(tester);
    var taps = 0;
    await tester.pumpWidget(
      harness(
        Align(
          alignment: AlignmentDirectional.bottomEnd,
          child: ZChatComposerPickerTrigger(
            actions: <ZChatComposerPickerAction>[
              ZChatComposerPickerAction(
                label: 'Importer un document très long depuis le téléphone',
                onTap: () => taps++,
              ),
            ],
          ),
        ),
      ),
    );
    await _open(tester);
    final Rect trigger = tester.getRect(
      find.byType(ZChatComposerPickerTrigger),
    );
    final Rect menu = tester.getRect(find.byType(ZChatMenuSurface));
    expect(menu.left, greaterThanOrEqualTo(0));
    expect(menu.right, lessThanOrEqualTo(_phone.width));
    expect(menu.bottom, lessThanOrEqualTo(trigger.top + 0.5));
    await tester.tap(find.textContaining('Importer un document'));
    await tester.pump();
    expect(taps, 1);
  });

  testWidgets(
      'un `menuBuilder` qui remplit tout l\'espace offert ne lève rien, et '
      'reçoit au plus la taille de l\'écran', (WidgetTester tester) async {
    _usePhone(tester);
    const Key hostMenu = ValueKey<String>('hostMenu');
    await tester.pumpWidget(
      harness(
        Align(
          alignment: AlignmentDirectional.bottomStart,
          child: ZChatComposerPickerTrigger(
            actions: _actions(),
            menuBuilder: (BuildContext context, VoidCallback close) =>
                const SizedBox.expand(key: hostMenu),
          ),
        ),
      ),
    );
    await _open(tester);
    expect(tester.takeException(), isNull);
    // Un menu extensible occupe l'écran entier, recalé sur ses bords : il ne
    // peut pas tenir « au-dessus du déclencheur ». Son contenu se place
    // lui-même.
    expect(tester.getRect(find.byKey(hostMenu)), Offset.zero & _phone);
  });
}
