// Présentation « résumé puis détail » : le bloc de résumé en tête, les autres
// derrière un dépli libellé par l'hôte.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

String _fb(String key) => kZChatLabelFallbacks[key]!;

/// Trois blocs ; le résumé est le DERNIER, comme dans un flux où il arrive
/// après la réponse.
const List<ZContentBlock> _blocks = <ZContentBlock>[
  ZTextBlock(text: 'Premier paragraphe du détail.'),
  ZTextBlock(text: 'Second paragraphe du détail.'),
  ZTextBlock(text: 'Le verdict en une phrase.'),
];

ZChatSummaryDetail _last({
  String? detailLabel,
  String? hideDetailLabel,
  ZToggleController? Function(ZChatMessage)? controllerOf,
  bool initiallyExpanded = false,
}) => ZChatSummaryDetail(
  summaryBlockOf: (ZChatMessage m) => m.contentBlocks.length - 1,
  detailLabel: detailLabel,
  hideDetailLabel: hideDetailLabel,
  controllerOf: controllerOf,
  initiallyExpanded: initiallyExpanded,
);

Widget _tile(ZChatSummaryDetail? presentation, {List<ZContentBlock> blocks = _blocks}) =>
    harness(
      Align(
        alignment: AlignmentDirectional.topStart,
        child: ZChatMessageTile(
          message: assistant(blocks),
          summaryDetail: presentation,
        ),
      ),
    );

double _top(WidgetTester tester, String text) =>
    tester.getTopLeft(find.text(text)).dy;

void main() {
  testWidgets('sans présentation : tous les blocs, dans leur ordre', (
    tester,
  ) async {
    await tester.pumpWidget(_tile(null));
    expect(_top(tester, 'Premier paragraphe du détail.'),
        lessThan(_top(tester, 'Second paragraphe du détail.')));
    expect(_top(tester, 'Second paragraphe du détail.'),
        lessThan(_top(tester, 'Le verdict en une phrase.')));
    expect(find.text(_fb(kZChatLabelShowDetail)), findsNothing);
  });

  testWidgets('replié : le résumé seul, puis le bouton ; les autres blocs ne '
      'sont pas montés et n\'occupent rien', (tester) async {
    await tester.pumpWidget(_tile(_last()));
    expect(find.text('Le verdict en une phrase.'), findsOneWidget);
    expect(find.text('Premier paragraphe du détail.'), findsNothing);
    expect(find.text('Second paragraphe du détail.'), findsNothing);
    expect(find.byType(ZChatBlockView), findsOneWidget);
    final Finder button = find.text(_fb(kZChatLabelShowDetail));
    expect(button, findsOneWidget);
    expect(_top(tester, 'Le verdict en une phrase.'),
        lessThan(tester.getTopLeft(button).dy));

    // Aucun espacement fantôme : la tuile a la hauteur du résumé et du bouton.
    final double summary = tester.getSize(find.byType(ZChatBlockView)).height;
    final double toggle = tester
        .getSize(
          find.ancestor(of: button, matching: find.byType(ConstrainedBox)).first,
        )
        .height;
    expect(toggle, greaterThanOrEqualTo(48));
    expect(
      tester.getSize(find.byType(ZChatMessageTile)).height,
      moreOrLessEquals(summary + toggle),
    );
  });

  testWidgets('déplié : le résumé reste en tête, les autres blocs suivent dans '
      'leur ordre d\'origine ; le bouton replie', (tester) async {
    await tester.pumpWidget(_tile(_last()));
    await tester.tap(find.text(_fb(kZChatLabelShowDetail)));
    await tester.pump();
    expect(find.byType(ZChatBlockView), findsNWidgets(3));
    final double verdict = _top(tester, 'Le verdict en une phrase.');
    final double first = _top(tester, 'Premier paragraphe du détail.');
    final double second = _top(tester, 'Second paragraphe du détail.');
    expect(verdict, lessThan(first));
    expect(first, lessThan(second));
    expect(find.text(_fb(kZChatLabelHideDetail)), findsOneWidget);
    expect(find.text(_fb(kZChatLabelShowDetail)), findsNothing);

    await tester.tap(find.text(_fb(kZChatLabelHideDetail)));
    await tester.pump();
    expect(find.text('Premier paragraphe du détail.'), findsNothing);
  });

  testWidgets('le dépli ne reconstruit pas le bloc de résumé', (tester) async {
    await tester.pumpWidget(_tile(_last()));
    final Element before = tester.element(find.byType(ZChatBlockView));
    final Widget widgetBefore = before.widget;
    await tester.tap(find.text(_fb(kZChatLabelShowDetail)));
    await tester.pump();
    final Element after = tester.element(find.byType(ZChatBlockView).first);
    expect(identical(after, before), isTrue);
    expect(identical(after.widget, widgetBefore), isTrue);
  });

  testWidgets('libellés de l\'hôte', (tester) async {
    await tester.pumpWidget(_tile(
      _last(detailLabel: 'Texte complet', hideDetailLabel: 'Refermer'),
    ));
    await tester.tap(find.text('Texte complet'));
    await tester.pump();
    expect(find.text('Refermer'), findsOneWidget);
    expect(find.text(_fb(kZChatLabelHideDetail)), findsNothing);
  });

  testWidgets('lecteur d\'écran : replié, seul le résumé est annoncé ; le '
      'bouton reste un bouton', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(_tile(_last()));
    expect(find.bySemanticsLabel(RegExp('Le verdict')), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('Premier paragraphe')), findsNothing);
    final SemanticsNode button = tester.getSemantics(
      find
          .ancestor(
            of: find.text(_fb(kZChatLabelShowDetail)),
            matching: find.byType(Semantics),
          )
          .first,
    );
    expect(button.getSemanticsData().flagsCollection.isButton, isTrue);

    await tester.tap(find.text(_fb(kZChatLabelShowDetail)));
    await tester.pump();
    expect(find.bySemanticsLabel(RegExp('Premier paragraphe')), findsOneWidget);
    handle.dispose();
  });

  group('rendu normal quand il n\'y a pas de résumé à isoler', () {
    testWidgets('`summaryBlockOf` rend `null`', (tester) async {
      await tester.pumpWidget(_tile(
        ZChatSummaryDetail(summaryBlockOf: (ZChatMessage m) => null),
      ));
      expect(find.byType(ZChatBlockView), findsNWidgets(3));
      expect(find.text(_fb(kZChatLabelShowDetail)), findsNothing);
    });

    testWidgets('index hors du message', (tester) async {
      for (final int index in <int>[-1, 3, 99]) {
        await tester.pumpWidget(_tile(
          ZChatSummaryDetail(summaryBlockOf: (ZChatMessage m) => index),
        ));
        expect(find.byType(ZChatBlockView), findsNWidgets(3), reason: '$index');
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('réponse encore en cours : blocs dans l\'ordre d\'arrivée', (
      tester,
    ) async {
      await tester.pumpWidget(harness(
        Align(
          alignment: AlignmentDirectional.topStart,
          child: ZChatMessageTile(
            message: assistant(_blocks),
            isStreaming: true,
            summaryDetail: _last(),
          ),
        ),
      ));
      expect(find.byType(ZChatBlockView), findsNWidgets(3));
      expect(find.text(_fb(kZChatLabelShowDetail)), findsNothing);
      expect(_top(tester, 'Premier paragraphe du détail.'),
          lessThan(_top(tester, 'Le verdict en une phrase.')));
    });

    testWidgets('message d\'un seul bloc : aucun bouton', (tester) async {
      await tester.pumpWidget(_tile(
        _last(),
        blocks: const <ZContentBlock>[ZTextBlock(text: 'Seul.')],
      ));
      expect(find.text('Seul.'), findsOneWidget);
      expect(find.text(_fb(kZChatLabelShowDetail)), findsNothing);
    });
  });

  testWidgets('le rendu d\'un bloc reçoit son index DANS LE MESSAGE, pas sa '
      'place à l\'écran', (tester) async {
    final List<int> indexes = <int>[];
    await tester.pumpWidget(harness(
      Align(
        alignment: AlignmentDirectional.topStart,
        child: ZChatMessageTile(
          message: assistant(_blocks),
          summaryDetail: _last(initiallyExpanded: true),
        ),
      ),
      renderer: _SpyRenderer(indexes),
    ));
    // Résumé (index 2) d'abord, puis 0 et 1.
    expect(indexes.take(3).toList(), <int>[2, 0, 1]);
  });

  testWidgets('un `ZToggleController` d\'hôte pilote le détail d\'un message',
      (tester) async {
    late ZToggleController toggle;
    await tester.pumpWidget(
      harness(_Host(onController: (ZToggleController c) => toggle = c)),
    );
    expect(find.text('Premier paragraphe du détail.'), findsNothing);
    toggle.set();
    await tester.pump();
    expect(find.text('Premier paragraphe du détail.'), findsOneWidget);
    await tester.tap(find.text(_fb(kZChatLabelHideDetail)));
    await tester.pump();
    expect(toggle.value, isFalse);
  });

  testWidgets('dans la conversation : en cours, les blocs dans l\'ordre '
      'd\'arrivée ; établie, le résumé arrivé en dernier passe en tête', (
    tester,
  ) async {
    final rig = buildController();
    addTearDown(rig.controller.dispose);
    addTearDown(rig.port.closeAll);
    await tester.pumpWidget(harness(
      ZChatConversationView(
        controller: rig.controller,
        summaryDetail: ZChatSummaryDetail(
          summaryBlockOf: (ZChatMessage m) {
            final int i = m.contentBlocks.indexWhere(
              (ZContentBlock b) => b is ZAlertBlock,
            );
            return i < 0 ? null : i;
          },
        ),
      ),
    ));
    rig.controller.composer.text = 'question';
    final Future<ZResult<ZChatRequestToken>> sending = rig.controller.send();
    await tester.pump();
    rig.port.last.add(tok('Le texte complet de la réponse.'));
    rig.port.last.add(
      Right<ZFailure, ZChatStreamEvent>(
        const ZChatContentBlockEvent(
          block: ZAlertBlock(message: 'Verdict : admis.'),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    // En cours : rien n'est masqué.
    expect(find.textContaining('Le texte complet'), findsOneWidget);
    expect(find.text(_fb(kZChatLabelShowDetail)), findsNothing);

    rig.port.last.add(done(id: 'a1'));
    await tester.pumpAndSettle();
    await sending;
    expect(find.textContaining('Verdict : admis.'), findsOneWidget);
    expect(find.textContaining('Le texte complet'), findsNothing);
    await tester.tap(find.text(_fb(kZChatLabelShowDetail)));
    await tester.pump();
    expect(find.textContaining('Le texte complet'), findsOneWidget);
    expect(
      tester.getTopLeft(find.textContaining('Verdict : admis.')).dy,
      lessThan(tester.getTopLeft(find.textContaining('Le texte complet')).dy),
    );
  });
}

class _SpyRenderer extends ZChatRenderer {
  const _SpyRenderer(this.indexes);
  final List<int> indexes;

  @override
  Widget? buildBlock(BuildContext context, ZChatBlockRenderRequest request) {
    indexes.add(request.blockIndex);
    return null;
  }
}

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
  Widget build(BuildContext context) => Align(
    alignment: AlignmentDirectional.topStart,
    child: ZChatMessageTile(
      message: assistant(_blocks),
      summaryDetail: _last(controllerOf: (ZChatMessage m) => _toggle),
    ),
  );
}
