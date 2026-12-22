// Étapes de travail d'un tour : en direct pendant le flux, conservées et
// repliées une fois la réponse établie.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

String _fb(String key) => kZChatLabelFallbacks[key]!;

ZResult<ZChatStreamEvent> _status(String phase, String detail) =>
    Right<ZFailure, ZChatStreamEvent>(
      ZChatStatusEvent(phase: phase, detail: detail),
    );

const List<ZChatWorkStep> _steps = <ZChatWorkStep>[
  ZChatWorkStep(label: 'Recherche', state: ZChatWorkStepState.done),
  ZChatWorkStep(label: 'Lecture', state: ZChatWorkStepState.active),
  ZChatWorkStep(label: 'Vérification', state: ZChatWorkStepState.pending),
];

void main() {
  group('ZChatWorkStepList', () {
    testWidgets('une ligne par étape, l\'état nommé devant quand aucun glyphe '
        'n\'est fourni', (tester) async {
      await tester.pumpWidget(harness(const ZChatWorkStepList(steps: _steps)));
      for (final String label in <String>['Recherche', 'Lecture', 'Vérification']) {
        expect(find.text(label), findsOneWidget);
      }
      expect(find.text(_fb(kZChatLabelWorkStepDone)), findsOneWidget);
      expect(find.text(_fb(kZChatLabelWorkStepActive)), findsOneWidget);
      expect(find.text(_fb(kZChatLabelWorkStepPending)), findsOneWidget);
      // Dans l'ordre, de haut en bas.
      expect(
        tester.getTopLeft(find.text('Recherche')).dy,
        lessThan(tester.getTopLeft(find.text('Lecture')).dy),
      );
      expect(
        tester.getTopLeft(find.text('Lecture')).dy,
        lessThan(tester.getTopLeft(find.text('Vérification')).dy),
      );
    });

    testWidgets('les glyphes d\'hôte remplacent le nom de l\'état', (
      tester,
    ) async {
      const Key done = ValueKey<String>('done');
      const Key active = ValueKey<String>('active');
      const Key pending = ValueKey<String>('pending');
      await tester.pumpWidget(harness(
        const ZChatWorkStepList(
          steps: _steps,
          doneGlyph: SizedBox(key: done, width: 16, height: 16),
          activeGlyph: SizedBox(key: active, width: 16, height: 16),
          pendingGlyph: SizedBox(key: pending, width: 16, height: 16),
        ),
      ));
      expect(find.byKey(done), findsOneWidget);
      expect(find.byKey(active), findsOneWidget);
      expect(find.byKey(pending), findsOneWidget);
      expect(find.text(_fb(kZChatLabelWorkStepDone)), findsNothing);
      // Le glyphe précède le libellé de SON étape.
      expect(
        tester.getRect(find.byKey(active)).right,
        lessThanOrEqualTo(tester.getRect(find.text('Lecture')).left),
      );
    });

    testWidgets('l\'étape en cours porte une emphase que les autres n\'ont pas',
        (tester) async {
      await tester.pumpWidget(harness(const ZChatWorkStepList(steps: _steps)));
      final TextStyle active = tester.widget<Text>(find.text('Lecture')).style!;
      final TextStyle done = tester.widget<Text>(find.text('Recherche')).style!;
      final TextStyle pending = tester
          .widget<Text>(find.text('Vérification'))
          .style!;
      expect(active, isNot(done));
      expect(done, pending);
    });

    testWidgets('lecteur d\'écran : chaque étape annonce son libellé PUIS son '
        'état, glyphe ou non', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(harness(
        const ZChatWorkStepList(
          steps: _steps,
          activeGlyph: SizedBox(width: 16, height: 16),
        ),
      ));
      final SemanticsNode active = tester.getSemantics(find.text('Lecture'));
      expect(active.label, 'Lecture');
      expect(active.value, _fb(kZChatLabelWorkStepActive));
      final SemanticsNode done = tester.getSemantics(find.text('Recherche'));
      expect(done.value, _fb(kZChatLabelWorkStepDone));
      expect(find.bySemanticsLabel(_fb(kZChatLabelWorkSteps)), findsOneWidget);
      handle.dispose();
    });

    testWidgets('liste vide : rien n\'est rendu', (tester) async {
      await tester.pumpWidget(
        harness(const ZChatWorkStepList(steps: <ZChatWorkStep>[], collapsible: true)),
      );
      expect(find.text(_fb(kZChatLabelWorkSteps)), findsNothing);
      expect(tester.getSize(find.byType(ZChatWorkStepList)), Size.zero);
    });

    testWidgets('repliable : repliée au départ, le bouton (≥ 48 dp) déplie et '
        'replie', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        harness(const ZChatWorkStepList(steps: _steps, collapsible: true)),
      );
      expect(find.text('Recherche'), findsNothing);
      final Finder header = find.text(_fb(kZChatLabelWorkSteps));
      expect(header, findsOneWidget);
      SemanticsNode node() => tester.getSemantics(header);
      expect(node().getSemanticsData().flagsCollection.isButton, isTrue);
      expect(
        tester.getSize(
          find.ancestor(of: header, matching: find.byType(ConstrainedBox)).first,
        ).height,
        greaterThanOrEqualTo(48),
      );
      await tester.tap(header);
      await tester.pump();
      expect(find.text('Recherche'), findsOneWidget);
      await tester.tap(header);
      await tester.pump();
      expect(find.text('Recherche'), findsNothing);
      handle.dispose();
    });

    testWidgets('`summaryLabel` de l\'hôte remplace le libellé du bouton', (
      tester,
    ) async {
      await tester.pumpWidget(harness(
        const ZChatWorkStepList(
          steps: _steps,
          collapsible: true,
          summaryLabel: 'Voir le travail',
        ),
      ));
      expect(find.text('Voir le travail'), findsOneWidget);
      expect(find.text(_fb(kZChatLabelWorkSteps)), findsNothing);
    });

    testWidgets('un `ZToggleController` d\'hôte pilote le dépli', (tester) async {
      late ZToggleController toggle;
      await tester.pumpWidget(
        harness(_Host(onController: (ZToggleController c) => toggle = c)),
      );
      expect(find.text('Recherche'), findsNothing);
      toggle.set();
      await tester.pump();
      expect(find.text('Recherche'), findsOneWidget);
      await tester.tap(find.text(_fb(kZChatLabelWorkSteps)));
      await tester.pump();
      expect(toggle.value, isFalse);
      expect(find.text('Recherche'), findsNothing);
    });
  });

  group('ZChatTurnWorkSteps dans la conversation', () {
    testWidgets('en vol : les étapes suivent les avis en direct ; établie : '
        'elles restent, repliées, toutes terminées', (tester) async {
      final rig = buildController();
      addTearDown(rig.controller.dispose);
      addTearDown(rig.port.closeAll);
      await tester.pumpWidget(harness(
        ZChatConversationView(
          controller: rig.controller,
          thinkingBuilder: ZChatTurnWorkSteps.slot(
            controller: rig.controller,
            labelOf: (ZChatStatusNotice n) => switch (n.phase) {
              'search' => 'Je cherche',
              'internal' => '',
              _ => null,
            },
            announced: const <ZChatWorkStep>[
              ZChatWorkStep(label: 'Vérification des citations', phase: 'verify'),
            ],
          ),
        ),
      ));

      rig.controller.composer.text = 'question';
      final Future<ZResult<ZChatRequestToken>> sending = rig.controller.send();
      await tester.pump();
      // Avant tout avis : l'étape annoncée attend.
      await tester.pump();
      expect(find.text('Vérification des citations'), findsOneWidget);

      rig.port.last.add(_status('search', 'recherche brute'));
      rig.port.last.add(_status('internal', 'r42'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Je cherche'), findsOneWidget);
      expect(find.text('r42'), findsNothing, reason: 'avis écarté par l\'hôte');
      expect(find.text(_fb(kZChatLabelWorkStepActive)), findsOneWidget);
      expect(find.text(_fb(kZChatLabelWorkStepPending)), findsOneWidget);

      rig.port.last.add(_status('read', 'Lecture du tarif'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Lecture du tarif'), findsOneWidget);
      expect(find.text(_fb(kZChatLabelWorkStepDone)), findsOneWidget);

      rig.port.last.add(tok('La réponse.'));
      rig.port.last.add(done(id: 'a1'));
      await tester.pumpAndSettle();
      await sending;

      // Les avis ont suivi la réponse.
      final ZChatMessage reply = rig.controller.messages.value.last;
      expect(reply.statusNotices, hasLength(3));
      // Repliées derrière le bouton, puis dépliables.
      expect(find.text('Je cherche'), findsNothing);
      await tester.tap(find.text(_fb(kZChatLabelWorkSteps)));
      await tester.pump();
      expect(find.text('Je cherche'), findsOneWidget);
      expect(find.text('Lecture du tarif'), findsOneWidget);
      expect(find.text(_fb(kZChatLabelWorkStepDone)), findsNWidgets(2));
      expect(find.text(_fb(kZChatLabelWorkStepActive)), findsNothing);
      // L'étape annoncée que le flux n'a jamais atteinte a disparu.
      expect(find.text('Vérification des citations'), findsNothing);
    });

    testWidgets('le créneau ne rend rien pour la question, ni pour une réponse '
        'établie sans avis', (tester) async {
      final rig = buildController(
        initialMessages: const <ZChatMessage>[
          ZChatMessage(
            id: 'u1',
            conversationId: 'c1',
            role: ZChatRole.user,
            contentBlocks: <ZContentBlock>[ZTextBlock(text: 'question')],
          ),
          ZChatMessage(
            id: 'a1',
            conversationId: 'c1',
            role: ZChatRole.assistant,
            contentBlocks: <ZContentBlock>[ZTextBlock(text: 'réponse')],
          ),
        ],
      );
      addTearDown(rig.controller.dispose);
      await tester.pumpWidget(harness(
        ZChatConversationView(
          controller: rig.controller,
          thinkingBuilder: ZChatTurnWorkSteps.slot(controller: rig.controller),
        ),
      ));
      expect(find.byType(ZChatTurnWorkSteps), findsNothing);
      expect(find.text(_fb(kZChatLabelWorkSteps)), findsNothing);
    });

    testWidgets('`collapseWhenSettled: false` : les étapes d\'une réponse '
        'établie restent visibles', (tester) async {
      final rig = buildController(
        initialMessages: const <ZChatMessage>[
          ZChatMessage(
            id: 'a1',
            conversationId: 'c1',
            role: ZChatRole.assistant,
            contentBlocks: <ZContentBlock>[ZTextBlock(text: 'réponse')],
            statusNotices: <ZChatStatusNotice>[
              ZChatStatusNotice(phase: 'read', detail: 'Lecture'),
            ],
          ),
        ],
      );
      addTearDown(rig.controller.dispose);
      await tester.pumpWidget(harness(
        ZChatConversationView(
          controller: rig.controller,
          thinkingBuilder: ZChatTurnWorkSteps.slot(
            controller: rig.controller,
            collapseWhenSettled: false,
          ),
        ),
      ));
      expect(find.text('Lecture'), findsOneWidget);
      expect(find.text(_fb(kZChatLabelWorkStepDone)), findsOneWidget);
    });
  });
}

/// Hôte possédant le contrôleur de dépli, créé hors de `build`.
class _Host extends StatefulWidget {
  const _Host({required this.onController});
  final ValueChanged<ZToggleController> onController;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> with ZDisplayStateOwnerMixin<_Host> {
  late final ZToggleController _toggle;

  @override
  void initState() {
    super.initState();
    _toggle = ZToggleController(owner: this);
    widget.onController(_toggle);
  }

  @override
  Widget build(BuildContext context) => ZChatWorkStepList(
    steps: _steps,
    collapsible: true,
    expandController: _toggle,
  );
}
