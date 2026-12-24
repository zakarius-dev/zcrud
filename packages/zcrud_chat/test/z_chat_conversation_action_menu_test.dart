// Menu d'actions d'une conversation : icône ET libellé dans le menu déplié,
// verbe destructif dans la couleur d'erreur du thème.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

const Key _renameIcon = ValueKey<String>('renameIcon');
const Key _deleteIcon = ValueKey<String>('deleteIcon');
const Color _danger = Color(0xFFB00020);

List<ZChatConversationAction> _actions(List<String> invoked) =>
    <ZChatConversationAction>[
      ZChatConversationAction(
        labelKey: 'host.rename',
        onInvoke: (ZChatConversation c) => invoked.add('rename'),
        iconBuilder: (BuildContext c) => const Icon(Icons.edit, key: _renameIcon),
      ),
      ZChatConversationAction(
        labelKey: 'host.delete',
        onInvoke: (ZChatConversation c) => invoked.add('delete'),
        iconBuilder: (BuildContext c) =>
            const Icon(Icons.delete, key: _deleteIcon),
        isDestructive: true,
      ),
    ];

/// Une tuile dans un tiroir ÉTROIT (les actions s'y replient dans un menu) ou
/// large (elles restent en rangée).
Widget _tile(
  List<String> invoked, {
  required double width,
  ZcrudTheme Function(ZcrudTheme base)? tokens,
}) {
  final ThemeData theme = ThemeData.light();
  final ZcrudTheme base = ZcrudTheme.fallback(theme).copyWith(errorColor: _danger);
  return MaterialApp(
    theme: theme,
    home: ZcrudScope(
      theme: tokens == null ? base : tokens(base),
      labels: ZcrudLabels(const <String, String>{
        'host.rename': 'Renommer',
        'host.delete': 'Supprimer',
      }),
      child: Scaffold(
        body: Align(
          alignment: AlignmentDirectional.topStart,
          child: SizedBox(
            width: width,
            child: ZChatConversationTile(
              conversation: const ZChatConversation(id: 'c1', title: 'Titre'),
              actions: _actions(invoked),
              actionsGlyph: const Icon(Icons.more_vert),
            ),
          ),
        ),
      ),
    ),
  );
}

Color? _iconColor(WidgetTester tester, Key key) =>
    IconTheme.of(tester.element(find.byKey(key))).color;
Color? _textColor(WidgetTester tester, String text) =>
    DefaultTextStyle.of(tester.element(find.text(text))).style.color;

void main() {
  testWidgets('menu déplié : chaque verbe montre son icône ET son libellé, sur '
      'une ligne', (tester) async {
    await tester.pumpWidget(_tile(<String>[], width: 220));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pump();
    await tester.pump();
    for (final (Key icon, String label) in <(Key, String)>[
      (_renameIcon, 'Renommer'),
      (_deleteIcon, 'Supprimer'),
    ]) {
      expect(find.byKey(icon), findsOneWidget);
      expect(find.text(label), findsOneWidget);
      final Rect i = tester.getRect(find.byKey(icon));
      final Rect t = tester.getRect(find.text(label));
      expect(i.right, lessThanOrEqualTo(t.left), reason: label);
      expect(i.top < t.bottom && t.top < i.bottom, isTrue, reason: label);
    }
  });

  testWidgets('menu déplié : le verbe destructif prend la couleur d\'erreur du '
      'thème, icône et libellé ; l\'autre garde la couleur ambiante', (
    tester,
  ) async {
    await tester.pumpWidget(_tile(<String>[], width: 220));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pump();
    await tester.pump();
    expect(_iconColor(tester, _deleteIcon), _danger);
    expect(_textColor(tester, 'Supprimer'), _danger);
    expect(_iconColor(tester, _renameIcon), isNot(_danger));
    expect(_textColor(tester, 'Renommer'), isNot(_danger));
  });

  testWidgets('thème d\'hôte sans jeton d\'erreur : le verbe destructif prend '
      'la couleur d\'erreur du thème Material', (tester) async {
    await tester.pumpWidget(_tile(
      <String>[],
      width: 220,
      tokens: (ZcrudTheme base) => const ZcrudTheme(),
    ));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pump();
    await tester.pump();
    final Color error = ThemeData.light().colorScheme.error;
    expect(_iconColor(tester, _deleteIcon), error);
    expect(_textColor(tester, 'Supprimer'), error);
    expect(_iconColor(tester, _renameIcon), isNot(error));
  });

  testWidgets('le verbe du menu s\'invoque et referme le menu', (tester) async {
    final List<String> invoked = <String>[];
    await tester.pumpWidget(_tile(invoked, width: 220));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('Supprimer'));
    await tester.pump();
    expect(invoked, <String>['delete']);
    expect(find.text('Supprimer'), findsNothing);
  });

  testWidgets('rangée large : icône seule comme avant, le destructif teinté', (
    tester,
  ) async {
    await tester.pumpWidget(_tile(<String>[], width: 700));
    expect(find.byKey(_renameIcon), findsOneWidget);
    expect(find.text('Renommer'), findsNothing);
    expect(find.text('Supprimer'), findsNothing);
    expect(_iconColor(tester, _deleteIcon), _danger);
    expect(_iconColor(tester, _renameIcon), isNot(_danger));
  });

  testWidgets('lecteur d\'écran : un seul nœud par verbe, nommé', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(_tile(<String>[], width: 220));
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pump();
    await tester.pump();
    expect(find.bySemanticsLabel('Supprimer'), findsOneWidget);
    expect(find.bySemanticsLabel('Renommer'), findsOneWidget);
    handle.dispose();
  });
}
