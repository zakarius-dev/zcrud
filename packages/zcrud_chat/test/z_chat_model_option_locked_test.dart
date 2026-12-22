// Options de modèle : ligne secondaire (`caption`) et état verrouillé.
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';

import 'support/z_chat_render_harness.dart';

String _fb(String key) => kZChatLabelFallbacks[key]!;

const List<ZChatModelOption> _tiers = <ZChatModelOption>[
  ZChatModelOption(
    id: 'mini',
    label: 'Mini',
    description: 'Réponses rapides',
    caption: 'Inclus dans votre offre',
  ),
  ZChatModelOption(
    id: 'pro',
    label: 'Pro',
    description: 'Analyse approfondie',
    caption: 'Offre Pro requise',
    locked: true,
  ),
];

class _Rig {
  final List<String> selected = <String>[];
  final List<String> lockedTaps = <String>[];
}

Widget _selector(
  _Rig rig, {
  List<ZChatModelOption> options = _tiers,
  bool withLockedHandler = true,
  Widget? lockedMark,
  ZChatModelMenuBuilder? menuBuilder,
}) => harness(
  Align(
    alignment: AlignmentDirectional.bottomEnd,
    child: ZChatComposerModelSelector(
      options: options,
      activeId: 'mini',
      onSelect: rig.selected.add,
      onLockedSelect: withLockedHandler ? rig.lockedTaps.add : null,
      lockedMark: lockedMark,
      menuBuilder: menuBuilder,
    ),
  ),
);

Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byType(ZChatComposerModelSelector));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('la ligne secondaire est rendue sous la description, dans un '
      'style distinct', (tester) async {
    final rig = _Rig();
    await tester.pumpWidget(_selector(rig));
    await _open(tester);
    final Rect description = tester.getRect(find.text('Réponses rapides'));
    final Rect caption = tester.getRect(find.text('Inclus dans votre offre'));
    expect(caption.top, greaterThanOrEqualTo(description.bottom));
    expect(caption.left, description.left);
    final TextStyle descriptionStyle = tester
        .widget<Text>(find.text('Réponses rapides'))
        .style!;
    final TextStyle captionStyle = tester
        .widget<Text>(find.text('Inclus dans votre offre'))
        .style!;
    expect(captionStyle, isNot(descriptionStyle));
  });

  testWidgets('une ligne secondaire sans description est rendue seule sous '
      'le libellé', (tester) async {
    final rig = _Rig();
    await tester.pumpWidget(_selector(
      rig,
      options: const <ZChatModelOption>[
        ZChatModelOption(id: 'mini', label: 'Mini', caption: 'Offre Pro'),
      ],
    ));
    await _open(tester);
    expect(
      tester.getRect(find.text('Offre Pro')).top,
      greaterThanOrEqualTo(tester.getRect(find.text('Mini').last).bottom),
    );
  });

  testWidgets('`captionKey` passe par le registre de libellés', (tester) async {
    final rig = _Rig();
    await tester.pumpWidget(harness(
      Align(
        alignment: AlignmentDirectional.bottomEnd,
        child: ZChatComposerModelSelector(
          options: const <ZChatModelOption>[
            ZChatModelOption(id: 'a', label: 'A', captionKey: 'host.plan.pro'),
          ],
          onSelect: rig.selected.add,
        ),
      ),
      labels: const <String, String>{'host.plan.pro': 'Plan Pro'},
    ));
    await _open(tester);
    expect(find.text('Plan Pro'), findsOneWidget);
  });

  testWidgets('une option verrouillée n\'est JAMAIS remontée par `onSelect` : '
      'son toucher appelle `onLockedSelect` et referme le menu', (tester) async {
    final rig = _Rig();
    await tester.pumpWidget(_selector(rig));
    await _open(tester);
    await tester.tap(find.text('Pro'));
    await tester.pump();
    expect(rig.selected, isEmpty);
    expect(rig.lockedTaps, <String>['pro']);
    expect(find.text('Analyse approfondie'), findsNothing, reason: 'menu fermé');
  });

  testWidgets('une option non verrouillée remonte par `onSelect`, pas par '
      '`onLockedSelect`', (tester) async {
    final rig = _Rig();
    await tester.pumpWidget(_selector(rig));
    await _open(tester);
    await tester.tap(find.text('Réponses rapides'));
    await tester.pump();
    expect(rig.selected, <String>['mini']);
    expect(rig.lockedTaps, isEmpty);
  });

  testWidgets('sans `onLockedSelect` : l\'option verrouillée est inerte, le '
      'menu reste ouvert', (tester) async {
    final rig = _Rig();
    await tester.pumpWidget(_selector(rig, withLockedHandler: false));
    await _open(tester);
    await tester.tap(find.text('Pro'));
    await tester.pump();
    expect(rig.selected, isEmpty);
    expect(rig.lockedTaps, isEmpty);
    expect(find.text('Analyse approfondie'), findsOneWidget);
  });

  testWidgets('la marque de verrou est rendue par le socle : libellé localisé '
      'par défaut', (tester) async {
    final rig = _Rig();
    await tester.pumpWidget(_selector(rig));
    await _open(tester);
    expect(find.text(_fb(kZChatLabelModelLocked)), findsOneWidget);
  });

  testWidgets('un glyphe d\'hôte remplace le libellé de verrou', (tester) async {
    const Key mark = ValueKey<String>('lock');
    await tester.pumpWidget(_selector(
      _Rig(),
      lockedMark: const SizedBox(key: mark, width: 16, height: 16),
    ));
    await _open(tester);
    expect(find.byKey(mark), findsOneWidget);
    expect(find.text(_fb(kZChatLabelModelLocked)), findsNothing);
  });

  testWidgets('lecteur d\'écran : la ligne secondaire et l\'état verrouillé '
      'sont annoncés ; l\'action sémantique suit la même règle', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final rig = _Rig();
    await tester.pumpWidget(_selector(rig));
    await _open(tester);
    final SemanticsNode pro = tester.getSemantics(find.text('Pro'));
    expect(pro.label, 'Pro');
    expect(pro.value, contains('Analyse approfondie'));
    expect(pro.value, contains('Offre Pro requise'));
    expect(pro.value, contains(_fb(kZChatLabelModelLocked)));
    final SemanticsNode mini = tester.getSemantics(
      find.text('Réponses rapides'),
    );
    expect(mini.value, contains('Inclus dans votre offre'));
    expect(mini.value, isNot(contains(_fb(kZChatLabelModelLocked))));

    tester.semantics.performAction(
      find.semantics.byLabel('Pro'),
      SemanticsAction.tap,
    );
    await tester.pump();
    expect(rig.selected, isEmpty);
    expect(rig.lockedTaps, <String>['pro']);
    handle.dispose();
  });

  testWidgets('lecteur d\'écran, sans `onLockedSelect` : l\'option verrouillée '
      'n\'offre aucune action', (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final rig = _Rig();
    await tester.pumpWidget(_selector(rig, withLockedHandler: false));
    await _open(tester);
    final SemanticsNode pro = tester.getSemantics(find.text('Pro'));
    expect(pro.getSemanticsData().hasAction(SemanticsAction.tap), isFalse);
    handle.dispose();
  });

  testWidgets('menu d\'hôte : `select` applique la même règle, et les options '
      'portent `caption` et `locked`', (tester) async {
    final rig = _Rig();
    await tester.pumpWidget(_selector(
      rig,
      menuBuilder: (context, options, activeId, select, close) => Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final ZChatModelOption o in options)
            GestureDetector(
              onTap: () => select(o.id),
              child: Text('${o.label}|${o.caption}|${o.locked}'),
            ),
        ],
      ),
    ));
    await _open(tester);
    await tester.tap(find.text('Pro|Offre Pro requise|true'));
    await tester.pump();
    expect(rig.selected, isEmpty);
    expect(rig.lockedTaps, <String>['pro']);
  });

  testWidgets('menu d\'hôte sans `onLockedSelect` : `select` d\'une option '
      'verrouillée ne remonte rien', (tester) async {
    final rig = _Rig();
    await tester.pumpWidget(_selector(
      rig,
      withLockedHandler: false,
      menuBuilder: (context, options, activeId, select, close) => Column(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          for (final ZChatModelOption o in options)
            GestureDetector(
              onTap: () => select(o.id),
              child: Text('hôte ${o.label}'),
            ),
        ],
      ),
    ));
    await _open(tester);
    await tester.tap(find.text('hôte Pro'));
    await tester.pump();
    expect(rig.selected, isEmpty);
    expect(rig.lockedTaps, isEmpty);
    expect(find.text('hôte Pro'), findsOneWidget, reason: 'menu resté ouvert');
  });

  testWidgets('sans `caption` ni `locked` : même entrée de menu qu\'avant',
      (tester) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    final rig = _Rig();
    await tester.pumpWidget(_selector(
      rig,
      options: const <ZChatModelOption>[
        ZChatModelOption(id: 'mini', label: 'Mini', description: 'Rapide'),
        ZChatModelOption(id: 'max', label: 'Max'),
      ],
    ));
    await _open(tester);
    expect(find.text(_fb(kZChatLabelModelLocked)), findsNothing);
    final SemanticsNode mini = tester.getSemantics(find.text('Rapide'));
    expect(mini.value, 'Rapide');
    final SemanticsNode max = tester.getSemantics(find.text('Max'));
    expect(max.value, isEmpty);
    // Une option sans description ni ligne secondaire reste un texte seul,
    // pas une colonne.
    expect(
      find.ancestor(of: find.text('Max'), matching: find.byType(Column)).evaluate().length,
      find.ancestor(of: find.text('Rapide'), matching: find.byType(Column)).evaluate().length - 1,
    );
    handle.dispose();
  });

  test('égalité : `caption`, `captionKey` et `locked` distinguent deux options',
      () {
    const ZChatModelOption a = ZChatModelOption(id: 'x', label: 'X');
    expect(a, const ZChatModelOption(id: 'x', label: 'X'));
    expect(a, isNot(const ZChatModelOption(id: 'x', label: 'X', locked: true)));
    expect(a, isNot(const ZChatModelOption(id: 'x', label: 'X', caption: 'c')));
    expect(
      const ZChatModelOption(id: 'x', label: 'X', caption: 'c').hashCode,
      const ZChatModelOption(id: 'x', label: 'X', caption: 'c').hashCode,
    );
    expect(
      () => ZChatModelOption(id: 'x', label: 'X', caption: 'c', captionKey: 'k'),
      throwsAssertionError,
    );
  });
}
