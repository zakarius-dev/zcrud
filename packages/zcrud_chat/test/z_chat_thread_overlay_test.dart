// Surcouche d'hôte posée sur le fil seul, jamais sur la zone de saisie.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

const Key _overlay = ValueKey<String>('overlay');
const Key _composer = ValueKey<String>('composer');

List<ZChatMessage> _thread(int n) => <ZChatMessage>[
  for (int i = 0; i < n; i++)
    ZChatMessage(
      id: 'm$i',
      conversationId: 'c1',
      role: i.isEven ? ZChatRole.user : ZChatRole.assistant,
      contentBlocks: <ZContentBlock>[ZTextBlock(text: 'message $i')],
    ),
];

void main() {
  testWidgets('la surcouche couvre le fil et s\'arrête au-dessus de la saisie',
      (tester) async {
    final rig = buildController(initialMessages: _thread(4));
    addTearDown(rig.controller.dispose);
    var taps = 0;
    await tester.pumpWidget(harness(
      ZChatConversationView(
        controller: rig.controller,
        composer: const SizedBox(key: _composer, height: 80),
        threadOverlayBuilder: (BuildContext context) => Align(
          alignment: AlignmentDirectional.bottomEnd,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => taps++,
            child: const SizedBox(key: _overlay, width: 48, height: 48),
          ),
        ),
      ),
    ));
    final Rect overlay = tester.getRect(find.byKey(_overlay));
    final Rect composer = tester.getRect(find.byKey(_composer));
    final Rect list = tester.getRect(find.byType(ListView));
    // Collée au bas du FIL, pas au bas de l'écran.
    expect(overlay.bottom, list.bottom);
    expect(overlay.bottom, lessThanOrEqualTo(composer.top));
    await tester.tap(find.byKey(_overlay));
    expect(taps, 1);
  });

  testWidgets('là où la surcouche ne pose rien, le fil reçoit les gestes', (
    tester,
  ) async {
    final rig = buildController(initialMessages: _thread(60));
    addTearDown(rig.controller.dispose);
    final ScrollController scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(harness(
      ZChatConversationView(
        controller: rig.controller,
        scrollController: scroll,
        threadOverlayBuilder: (BuildContext context) => const Align(
          alignment: AlignmentDirectional.bottomEnd,
          child: SizedBox(key: _overlay, width: 48, height: 48),
        ),
      ),
    ));
    expect(scroll.offset, 0);
    await tester.drag(find.byType(ListView), const Offset(0, -200));
    await tester.pump();
    expect(scroll.offset, greaterThan(0));
  });

  testWidgets('sans surcouche : aucune pile ajoutée autour du fil', (
    tester,
  ) async {
    final rig = buildController(initialMessages: _thread(2));
    addTearDown(rig.controller.dispose);
    await tester.pumpWidget(
      harness(ZChatConversationView(controller: rig.controller)),
    );
    expect(
      find.descendant(
        of: find.byType(ZChatConversationView),
        matching: find.byWidgetPredicate(
          (Widget w) => w is Stack && w.children.any((Widget c) => c is Positioned),
        ),
      ),
      findsNothing,
    );
  });
}
