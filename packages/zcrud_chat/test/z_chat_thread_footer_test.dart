// Pied de fil d'hôte (tour local) et aperçu masqué.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

const List<ZChatMessage> _thread = <ZChatMessage>[
  ZChatMessage(
    id: 'u1',
    conversationId: 'c1',
    role: ZChatRole.user,
    contentBlocks: <ZContentBlock>[ZTextBlock(text: 'première question')],
  ),
  ZChatMessage(
    id: 'a1',
    conversationId: 'c1',
    role: ZChatRole.assistant,
    contentBlocks: <ZContentBlock>[ZTextBlock(text: 'première réponse')],
  ),
];

/// Le tour local de l'hôte : sa question, rendue comme un message, puis un
/// aperçu masqué et un choix.
Widget _localTurn(BuildContext context, {VoidCallback? onChoose}) => Column(
  mainAxisSize: MainAxisSize.min,
  crossAxisAlignment: CrossAxisAlignment.stretch,
  children: <Widget>[
    const ZChatMessageTile(
      message: ZChatMessage(
        role: ZChatRole.user,
        contentBlocks: <ZContentBlock>[ZTextBlock(text: 'question locale')],
      ),
    ),
    const ZChatObscuredPreview(
      semanticLabel: 'Réponse prête',
      child: Text('gabarit de réponse', textAlign: TextAlign.start),
    ),
    GestureDetector(
      onTap: onChoose,
      child: const Text('Voir les offres', textAlign: TextAlign.start),
    ),
  ],
);

void main() {
  for (final bool reverse in <bool>[false, true]) {
    testWidgets(
        'le pied de fil est rendu après le dernier message, dans la liste '
        '(${reverse ? 'inversée' : 'directe'})', (tester) async {
      final rig = buildController(initialMessages: _thread);
      addTearDown(rig.controller.dispose);
      await tester.pumpWidget(harness(
        ZChatConversationView(
          controller: rig.controller,
          reverse: reverse,
          footerBuilder: _localTurn,
        ),
      ));
      final double answer = tester.getTopLeft(find.text('première réponse')).dy;
      final double local = tester.getTopLeft(find.text('question locale')).dy;
      expect(local, greaterThan(answer));
      // Dans la liste, pas par-dessus : il défile avec elle.
      expect(
        find.ancestor(
          of: find.text('question locale'),
          matching: find.byType(ListView),
        ),
        findsOneWidget,
      );
    });
  }

  testWidgets('rien de ce que rend le pied de fil n\'entre dans le fil du '
      'contrôleur : ni message, ni requête', (tester) async {
    final rig = buildController(initialMessages: _thread);
    addTearDown(rig.controller.dispose);
    var chosen = 0;
    await tester.pumpWidget(harness(
      ZChatConversationView(
        controller: rig.controller,
        footerBuilder: (BuildContext context) =>
            _localTurn(context, onChoose: () => chosen++),
      ),
    ));
    await tester.tap(find.text('Voir les offres'));
    await tester.pump();
    expect(chosen, 1);
    expect(rig.controller.messages.value, _thread);
    expect(rig.controller.activeRequests.value, isEmpty);
    expect(rig.port.calls, isEmpty);
  });

  testWidgets('fil vide avec pied de fil : le pied est rendu, pas l\'état vide',
      (tester) async {
    final rig = buildController();
    addTearDown(rig.controller.dispose);
    await tester.pumpWidget(harness(
      ZChatConversationView(
        controller: rig.controller,
        emptyBuilder: (BuildContext context) =>
            const Text('rien encore', textAlign: TextAlign.start),
        footerBuilder: _localTurn,
      ),
    ));
    expect(find.text('question locale'), findsOneWidget);
    expect(find.text('rien encore'), findsNothing);
  });

  testWidgets('sans pied de fil : même nombre de tuiles, état vide inchangé', (
    tester,
  ) async {
    final rig = buildController(initialMessages: _thread);
    addTearDown(rig.controller.dispose);
    await tester.pumpWidget(
      harness(ZChatConversationView(controller: rig.controller)),
    );
    expect(find.byType(ZChatMessageTile), findsNWidgets(2));

    final empty = buildController();
    addTearDown(empty.controller.dispose);
    await tester.pumpWidget(harness(
      ZChatConversationView(
        controller: empty.controller,
        emptyBuilder: (BuildContext context) =>
            const Text('rien encore', textAlign: TextAlign.start),
      ),
    ));
    expect(find.text('rien encore'), findsOneWidget);
  });

  testWidgets('le pied de fil suit un tour en vol : il reste le dernier', (
    tester,
  ) async {
    final rig = buildController(initialMessages: _thread);
    addTearDown(rig.controller.dispose);
    addTearDown(rig.port.closeAll);
    await tester.pumpWidget(harness(
      ZChatConversationView(
        controller: rig.controller,
        footerBuilder: _localTurn,
      ),
    ));
    rig.controller.composer.text = 'deuxième question';
    final sending = rig.controller.send();
    await tester.pump();
    rig.port.last.add(tok('en cours'));
    await tester.pump();
    await tester.pump();
    expect(
      tester.getTopLeft(find.text('question locale')).dy,
      greaterThan(tester.getTopLeft(find.textContaining('en cours')).dy),
    );
    rig.port.last.add(done(id: 'a2'));
    await tester.pumpAndSettle();
    await sending;
  });

  group('ZChatObscuredPreview', () {
    testWidgets('flouté, inerte, hors sémantique et hors sélection', (
      tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      var taps = 0;
      await tester.pumpWidget(harness(
        Align(
          alignment: AlignmentDirectional.topStart,
          child: ZChatObscuredPreview(
            semanticLabel: 'Réponse prête',
            child: GestureDetector(
              onTap: () => taps++,
              child: const Text('contenu secret', textAlign: TextAlign.start),
            ),
          ),
        ),
      ));
      final ImageFiltered filter = tester.widget<ImageFiltered>(
        find.byType(ImageFiltered),
      );
      expect(filter.enabled, isTrue);
      expect(filter.imageFilter.toString(), contains('blur'));
      await tester.tap(find.text('contenu secret'), warnIfMissed: false);
      expect(taps, 0, reason: 'le contenu masqué ne reçoit aucun geste');
      expect(find.bySemanticsLabel('Réponse prête'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('contenu secret')), findsNothing);
      handle.dispose();
    });

    testWidgets('rien n\'y est atteint au clavier', (tester) async {
      final FocusNode inside = FocusNode();
      addTearDown(inside.dispose);
      await tester.pumpWidget(harness(
        ZChatObscuredPreview(
          child: Focus(
            focusNode: inside,
            child: const Text('contenu secret', textAlign: TextAlign.start),
          ),
        ),
      ));
      inside.requestFocus();
      await tester.pump();
      expect(inside.hasFocus, isFalse);
    });

    testWidgets('sans `semanticLabel` : muet', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(harness(
        const ZChatObscuredPreview(
          child: Text('contenu secret', textAlign: TextAlign.start),
        ),
      ));
      expect(find.bySemanticsLabel(RegExp('contenu secret')), findsNothing);
      handle.dispose();
    });

    testWidgets('`sigma` règle l\'intensité', (tester) async {
      await tester.pumpWidget(harness(
        const ZChatObscuredPreview(sigma: 12, child: SizedBox(width: 10, height: 10)),
      ));
      expect(
        tester.widget<ImageFiltered>(find.byType(ImageFiltered)).imageFilter
            .toString(),
        contains('12'),
      );
    });
  });
}
