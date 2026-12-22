// Une réponse garde la même mise en page quand elle se règle : la tuile en
// cours et la tuile établie posent le même interligne entre deux blocs.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

ZResult<ZChatStreamEvent> _table() => Right<ZFailure, ZChatStreamEvent>(
  const ZChatContentBlockEvent(
    block: ZTableBlock(
      headers: <String>['code'],
      rows: <List<String>>[
        <String>['0101'],
      ],
    ),
  ),
);

String _paragraph(String tag, int lines) =>
    List<String>.generate(lines, (int i) => '$tag ligne $i').join('\n');

/// Les rectangles des blocs de la réponse : les trois blocs les plus bas à
/// l'écran, la question étant au-dessus.
List<Rect> _answerBlocks(WidgetTester tester) {
  final List<Rect> all = tester
      .widgetList<ZChatBlockView>(find.byType(ZChatBlockView))
      .map((ZChatBlockView w) => tester.getRect(find.byWidget(w)))
      .toList()
    // Par position à l'écran, pas par ordre de montage : une liste inversée
    // monte ses tuiles dans l'autre sens.
    ..sort((Rect a, Rect b) => a.top.compareTo(b.top));
  return all.sublist(all.length - 3);
}

List<double> _gaps(List<Rect> blocks) => <double>[
  for (int i = 1; i < blocks.length; i++) blocks[i].top - blocks[i - 1].bottom,
];

void main() {
  for (final bool reverse in <bool>[true, false]) {
    testWidgets(
        'réponse de trois blocs (liste ${reverse ? 'inversée' : 'directe'}) : '
        'même interligne en cours et établie, aucun bloc ne bouge au règlement',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final rig = buildController();
      addTearDown(rig.controller.dispose);
      addTearDown(rig.port.closeAll);
      await tester.pumpWidget(
        harness(
          ZChatConversationView(controller: rig.controller, reverse: reverse),
        ),
      );

      rig.controller.composer.text = 'question';
      final Future<ZResult<ZChatRequestToken>> sending = rig.controller.send();
      await tester.pump();
      rig.port.last.add(tok(_paragraph('avant', 6)));
      rig.port.last.add(_table());
      rig.port.last.add(tok(_paragraph('après', 6)));
      await tester.pump();
      await tester.pump();

      final List<Rect> streaming = _answerBlocks(tester);
      final BuildContext context = tester.element(
        find.byType(ZChatConversationView),
      );
      final double gap = ZcrudTheme.of(context).gapM;
      expect(gap, greaterThan(0), reason: 'un interligne nul ne mesure rien');
      expect(
        _gaps(streaming),
        <double>[gap, gap],
        reason: 'tuile EN COURS : interligne entre blocs',
      );

      rig.port.last.add(done(id: 'a1'));
      // Le cadre même où la tuile établie remplace la tuile en cours.
      await tester.pump();
      final List<Rect> settled = _answerBlocks(tester);
      expect(_gaps(settled), <double>[gap, gap], reason: 'tuile ÉTABLIE');
      for (int i = 0; i < 3; i++) {
        expect(
          settled[i],
          streaming[i],
          reason: 'le bloc $i a bougé au règlement : '
              '${streaming[i]} → ${settled[i]}',
        );
      }
      await tester.pumpAndSettle();
      await sending;
      expect(_answerBlocks(tester), settled);
    });
  }
}
