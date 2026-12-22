// Réponse courte hors du fil : texte à plat borné en lignes, sources
// compactes, état « en cours », créneau d'action.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';

import 'support/z_chat_render_harness.dart';

String _fb(String key) => kZChatLabelFallbacks[key]!;

const ZChatMessage _answer = ZChatMessage(
  id: 'a1',
  role: ZChatRole.assistant,
  contentBlocks: <ZContentBlock>[
    ZTextBlock(text: '## Verdict\nLe taux est de **5 %** [1], voir `art. 12`.'),
    ZTableBlock(headers: <String>['code'], rows: <List<String>>[<String>['0101']]),
    ZTextBlock(text: 'Suite de la réponse.'),
  ],
  sources: <ZChatSource>[
    ZChatSource(displayText: 'Code des douanes'),
    ZChatSource(displayText: 'Tarif extérieur'),
    ZChatSource(displayText: 'Circulaire 12'),
    ZChatSource(displayText: 'Note 4'),
  ],
);

Widget _host(Widget child, {double width = 320}) => harness(
  Align(
    alignment: AlignmentDirectional.topStart,
    child: SizedBox(width: width, child: child),
  ),
);

void main() {
  group('zChatFlattenMarkdown', () {
    test('retire titres, emphase, code, citations de bloc, liens et images', () {
      expect(zChatFlattenMarkdown('# Titre\nTexte'), 'Titre\nTexte');
      expect(zChatFlattenMarkdown('un **gras** et __gras__'), 'un gras et gras');
      expect(zChatFlattenMarkdown('un *italique* ici'), 'un italique ici');
      expect(zChatFlattenMarkdown('voir `art. 12`'), 'voir art. 12');
      expect(zChatFlattenMarkdown('> cité\n> encore'), 'cité\nencore');
      expect(zChatFlattenMarkdown('un [lien](https://x.y) ici'), 'un lien ici');
      expect(zChatFlattenMarkdown('![schéma](a.png)'), 'schéma');
      expect(zChatFlattenMarkdown('```dart\ncode\n```'), 'code');
      expect(zChatFlattenMarkdown('a\n\n\nb'), 'a\nb');
    });

    test('conserve les appels de citation, les puces et le texte ordinaire', () {
      expect(zChatFlattenMarkdown('taux de 5 % [1] et [12]'), 'taux de 5 % [1] et [12]');
      expect(zChatFlattenMarkdown('- un\n- deux'), '- un\n- deux');
      expect(zChatFlattenMarkdown('2 * 3 * 4 = 24'), '2 * 3 * 4 = 24');
      expect(zChatFlattenMarkdown('snake_case_name'), 'snake_case_name');
      expect(zChatFlattenMarkdown(''), '');
    });
  });

  group('ZChatQuickAnswer', () {
    testWidgets('réponse établie : texte à plat, appels de citation gardés, '
        'blocs de texte dans l\'ordre', (tester) async {
      await tester.pumpWidget(_host(const ZChatQuickAnswer(message: _answer)));
      final Text text = tester.widget<Text>(
        find.textContaining('Le taux est de'),
      );
      expect(text.data, 'Verdict\nLe taux est de 5 % [1], voir art. 12.\n'
          'Suite de la réponse.');
      expect(text.maxLines, 5);
      expect(text.overflow, TextOverflow.ellipsis);
    });

    testWidgets('le texte est borné à `maxLines`', (tester) async {
      final String long = List<String>.generate(
        40,
        (int i) => 'ligne $i',
      ).join('\n');
      await tester.pumpWidget(_host(
        ZChatQuickAnswer(
          maxLines: 3,
          message: ZChatMessage(
            role: ZChatRole.assistant,
            contentBlocks: <ZContentBlock>[ZTextBlock(text: long)],
          ),
        ),
      ));
      final RenderParagraph paragraph = tester.renderObject<RenderParagraph>(
        find.byType(RichText).first,
      );
      expect(paragraph.didExceedMaxLines, isTrue);
      final double lineHeight = paragraph.preferredLineHeight;
      expect(paragraph.size.height, lessThanOrEqualTo(lineHeight * 3 + 0.5));
    });

    testWidgets('sources : les n premières seulement, sur une rangée, sans '
        'geste', (tester) async {
      await tester.pumpWidget(_host(const ZChatQuickAnswer(message: _answer)));
      expect(find.text('Code des douanes'), findsOneWidget);
      expect(find.text('Tarif extérieur'), findsOneWidget);
      expect(find.text('Circulaire 12'), findsOneWidget);
      expect(find.text('Note 4'), findsNothing);
      expect(find.byType(GestureDetector), findsNothing);
      expect(
        tester.getTopLeft(find.text('Code des douanes')).dy,
        greaterThan(tester.getTopLeft(find.textContaining('Le taux')).dy),
      );
    });

    testWidgets('`maxSources: 0` masque la rangée ; `sourceLabelOf` libelle', (
      tester,
    ) async {
      await tester.pumpWidget(
        _host(const ZChatQuickAnswer(message: _answer, maxSources: 0)),
      );
      expect(find.text('Code des douanes'), findsNothing);
      await tester.pumpWidget(_host(
        ZChatQuickAnswer(
          message: _answer,
          maxSources: 1,
          sourceLabelOf: (ZChatSource s) => 'src:${s.displayText}',
        ),
      ));
      expect(find.text('src:Code des douanes'), findsOneWidget);
    });

    testWidgets('message sans bloc de texte : son résumé, jamais un vide', (
      tester,
    ) async {
      await tester.pumpWidget(_host(
        const ZChatQuickAnswer(
          message: ZChatMessage(
            role: ZChatRole.assistant,
            contentBlocks: <ZContentBlock>[
              ZTableBlock(
                headers: <String>['code'],
                rows: <List<String>>[<String>['0101']],
              ),
            ],
          ),
        ),
      ));
      final Text text = tester.widget<Text>(find.byType(Text).first);
      expect(text.data, contains('0101'));
    });

    testWidgets('en cours : le texte suit le flux, l\'état est annoncé, ni '
        'sources ni action', (tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final ValueNotifier<String> live = ValueNotifier<String>('Le **taux**');
      addTearDown(live.dispose);
      const Key actionKey = ValueKey<String>('action');
      await tester.pumpWidget(_host(
        ZChatQuickAnswer(
          isStreaming: true,
          streamingText: live,
          message: _answer,
          action: const SizedBox(key: actionKey, width: 48, height: 48),
        ),
      ));
      expect(find.text('Le taux'), findsOneWidget);
      expect(find.text('Code des douanes'), findsNothing);
      expect(find.byKey(actionKey), findsNothing);
      // L'état précède le texte dans le même nœud annoncé.
      expect(
        find.bySemanticsLabel(RegExp('^${RegExp.escape(_fb(kZChatLabelStreaming))}')),
        findsOneWidget,
      );
      live.value = 'Le **taux** est de 5 %';
      await tester.pump();
      expect(find.text('Le taux est de 5 %'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('créneau d\'action de l\'hôte, sous les sources, côté début', (
      tester,
    ) async {
      const Key actionKey = ValueKey<String>('action');
      for (final TextDirection direction in TextDirection.values) {
        await tester.pumpWidget(harness(
          Align(
            alignment: AlignmentDirectional.topStart,
            child: SizedBox(
              width: 320,
              child: const ZChatQuickAnswer(
                message: _answer,
                action: SizedBox(key: actionKey, width: 48, height: 48),
              ),
            ),
          ),
          direction: direction,
        ));
        final Rect action = tester.getRect(find.byKey(actionKey));
        final Rect box = tester.getRect(find.byType(ZChatQuickAnswer));
        expect(action.top,
            greaterThan(tester.getRect(find.text('Code des douanes')).top));
        if (direction == TextDirection.ltr) {
          expect(action.left, box.left);
        } else {
          expect(action.right, box.right);
        }
      }
    });

    testWidgets('`plainTextOf` de l\'hôte remplace la mise à plat', (tester) async {
      await tester.pumpWidget(_host(
        ZChatQuickAnswer(
          message: _answer,
          plainTextOf: (String raw) => raw.length.toString(),
        ),
      ));
      expect(find.textContaining('Le taux'), findsNothing);
    });

    testWidgets('ni message ni flux : rien', (tester) async {
      await tester.pumpWidget(_host(const ZChatQuickAnswer()));
      expect(tester.getSize(find.byType(ZChatQuickAnswer)).height, 0);
    });
  });
}
