// Barre d'artefacts au clavier : chaque artefact actionnable et chaque entrée
// de son menu sont atteints par Tab, activés par Entrée et Espace, avec un
// focus visible ; Échap ferme le menu et rend le focus au glyphe. À la souris
// et au doigt, rien ne change.
import 'dart:ui' show PointerDeviceKind, Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'support/z_chat_render_harness.dart';

const IconData _iconA = IconData(0xE900);
const IconData _iconB = IconData(0xE901);
const IconData _iconC = IconData(0xE902);

String _fb(String key) => kZChatLabelFallbacks[key]!;

String get _open => _fb(kZChatLabelArtifactOpen);
String get _delete => _fb(kZChatLabelArtifactDelete);
String get _confirm => _fb(kZChatLabelArtifactConfirm);
String get _cancel => _fb(kZChatLabelArtifactCancel);

const ZChatMessage _message = ZChatMessage(
  id: 'm1',
  conversationId: 'c1',
  role: ZChatRole.assistant,
  contentBlocks: <ZContentBlock>[ZTextBlock(text: 'corps')],
);

/// Carte : un menu de deux verbes, dont un destructeur. Statistiques : un
/// indicateur sans verbe. Résumé : un menu d'un verbe.
List<ZChatArtifactSpec> _specs(List<String> calls) => <ZChatArtifactSpec>[
  ZChatArtifactSpec(
    key: 'mindmap',
    icon: _iconA,
    label: 'Carte',
    presence: (ZChatMessage _) => true,
    actions: <ZChatArtifactAction>[
      ZChatArtifactAction.open(onSelected: (_) => calls.add('open')),
      ZChatArtifactAction.delete(onSelected: (_) => calls.add('delete')),
    ],
  ),
  ZChatArtifactSpec(
    key: 'stats',
    icon: _iconB,
    label: 'Statistiques',
    presence: (ZChatMessage _) => true,
  ),
  ZChatArtifactSpec(
    key: 'summary',
    icon: _iconC,
    label: 'Résumé',
    presence: (ZChatMessage _) => false,
    actions: <ZChatArtifactAction>[
      ZChatArtifactAction.create(onSelected: (_) => calls.add('create')),
    ],
  ),
];

Widget _bar(List<String> calls, {ZChatArtifactMenuBuilder? menuBuilder}) =>
    harness(
      Center(
        child: ZChatArtifactBar(
          message: _message,
          artifacts: _specs(calls),
          menuBuilder: menuBuilder,
        ),
      ),
    );

/// Le nœud sémantique portant [label] tient-il le focus ? Faux aussi quand
/// ce nœud n'existe pas.
bool _focused(WidgetTester tester, String label) {
  final Finder node = find.bySemanticsLabel(label);
  return node.evaluate().isNotEmpty &&
      tester.getSemantics(node).flagsCollection.isFocused == Tristate.isTrue;
}

Future<void> _key(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyEvent(key);
  // Un cadre pour monter le portail, un pour appliquer la demande de focus.
  await tester.pump();
  await tester.pump();
}

Color _focusColor(WidgetTester tester) {
  final BuildContext context = tester.element(find.byType(ZChatArtifactBar));
  return ZcrudTheme.of(context).focusColorOf(context);
}

/// Les anneaux de focus réellement PEINTS dans la barre, menu compris.
List<Rect> _rings(WidgetTester tester) {
  final Matcher ring = (paints..rrect(color: _focusColor(tester))) as Matcher;
  final Finder boxes = find.descendant(
    of: find.byType(ZChatArtifactBar),
    matching: find.byType(CustomPaint),
  );
  return <Rect>[
    for (int i = 0; i < boxes.evaluate().length; i++)
      if (ring.matches(tester.renderObject(boxes.at(i)), <Object?, Object?>{}))
        tester.getRect(boxes.at(i)),
  ];
}

/// [target] est-il entouré du seul anneau peint ?
void _expectRingOn(WidgetTester tester, Finder target) {
  final List<Rect> rings = _rings(tester);
  expect(rings, hasLength(1), reason: 'un seul anneau à la fois');
  expect(rings.single.contains(tester.getCenter(target)), isTrue);
}

/// Aucun anneau de focus peint nulle part.
void _expectNoRing(WidgetTester tester) => expect(_rings(tester), isEmpty);

void main() {
  group('atteindre et activer', () {
    testWidgets('Tab atteint chaque artefact actionnable, pas l\'indicateur', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_bar(<String>[]));
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester, 'Carte'), isTrue);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester, 'Résumé'), isTrue);
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Statistiques'))
            .flagsCollection
            .isFocused,
        Tristate.none,
        reason: 'un indicateur sans verbe n\'est pas une cible',
      );
      handle.dispose();
    });

    testWidgets('l\'annonce garde son rôle de bouton et son état', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_bar(<String>[]));
      final SemanticsNode node = tester.getSemantics(
        find.bySemanticsLabel('Carte'),
      );
      expect(node.flagsCollection.isButton, isTrue);
      expect(node.flagsCollection.isFocused, Tristate.isFalse);
      expect(node.flagsCollection.isExpanded, Tristate.isFalse);
      expect(node.value, _fb(kZChatLabelGenerated));
      expect(
        node.getSemanticsData().hasAction(SemanticsAction.tap),
        isTrue,
      );
      handle.dispose();
    });

    for (final LogicalKeyboardKey key in <LogicalKeyboardKey>[
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
      LogicalKeyboardKey.space,
    ]) {
      testWidgets('${key.debugName} ouvre le menu, première entrée focalisée', (
        WidgetTester tester,
      ) async {
        final SemanticsHandle handle = tester.ensureSemantics();
        await tester.pumpWidget(_bar(<String>[]));
        await _key(tester, LogicalKeyboardKey.tab);
        await _key(tester, key);
        expect(find.text(_open), findsOneWidget);
        expect(find.text(_delete), findsOneWidget);
        expect(_focused(tester, _open), isTrue);
        handle.dispose();
      });
    }

    testWidgets('Entrée sur le web (ButtonActivateIntent) ouvre aussi', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_bar(<String>[]));
      await _key(tester, LogicalKeyboardKey.tab);
      Actions.maybeInvoke(
        FocusManager.instance.primaryFocus!.context!,
        const ButtonActivateIntent(),
      );
      await tester.pump();
      expect(find.text(_open), findsOneWidget);
    });
  });

  group('le menu au clavier', () {
    testWidgets('Tab parcourt les entrées, Entrée choisit et rend le focus', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> calls = <String>[];
      await tester.pumpWidget(_bar(calls));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester, _delete), isTrue);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester, _open), isTrue, reason: 'le menu boucle');
      await _key(tester, LogicalKeyboardKey.enter);
      expect(calls, <String>['open']);
      expect(find.text(_delete), findsNothing, reason: 'menu refermé');
      expect(_focused(tester, 'Carte'), isTrue);
      handle.dispose();
    });

    testWidgets('Échap ferme le menu et rend le focus au déclencheur', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> calls = <String>[];
      await tester.pumpWidget(_bar(calls));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.space);
      expect(find.text(_open), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.text(_open), findsNothing);
      expect(_focused(tester, 'Carte'), isTrue);
      expect(calls, isEmpty);
      // Le déclencheur rouvre : rien n'est resté verrouillé.
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text(_open), findsOneWidget);
      handle.dispose();
    });

    testWidgets('destructeur : « annuler » est focalisé, Entrée n\'efface rien', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> calls = <String>[];
      await tester.pumpWidget(_bar(calls));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text(_confirm), findsOneWidget);
      expect(_focused(tester, _cancel), isTrue);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(calls, isEmpty);
      expect(find.text(_confirm), findsNothing);
      expect(_focused(tester, 'Carte'), isTrue);
      handle.dispose();
    });

    testWidgets('destructeur : confirmer au clavier appelle le verbe', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> calls = <String>[];
      await tester.pumpWidget(_bar(calls));
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester, _confirm), isTrue);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(calls, <String>['delete']);
      expect(_focused(tester, 'Carte'), isTrue);
      handle.dispose();
    });

    testWidgets('une présentation injectée reçoit le focus et se ferme', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> calls = <String>[];
      await tester.pumpWidget(
        _bar(
          calls,
          menuBuilder: (context, actions, select) => Material(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final ZChatArtifactAction a in actions)
                  TextButton(
                    onPressed: () => select(a),
                    child: Text('hôte ${a.labelKey}'),
                  ),
              ],
            ),
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(
        _focused(tester, 'hôte $kZChatLabelArtifactOpen'),
        isTrue,
      );
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.text('hôte $kZChatLabelArtifactOpen'), findsNothing);
      expect(_focused(tester, 'Carte'), isTrue);
      handle.dispose();
    });

    testWidgets('Échap dans un dialogue ferme le menu, pas le dialogue', (
      WidgetTester tester,
    ) async {
      final List<String> calls = <String>[];
      await tester.pumpWidget(
        harness(
          Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () => showDialog<void>(
                context: context,
                builder: (_) => Dialog(
                  child: ZChatArtifactBar(
                    message: _message,
                    artifacts: _specs(calls),
                  ),
                ),
              ),
              child: const Text('ouvrir le dialogue'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('ouvrir le dialogue'));
      await tester.pumpAndSettle();
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text(_open), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text(_open), findsNothing);
      expect(find.byType(Dialog), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.byType(Dialog), findsNothing);
    });

    testWidgets('ouvrir au clavier ne fait pas défiler la liste', (
      WidgetTester tester,
    ) async {
      final ScrollController scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        harness(
          Center(
            child: SizedBox(
              height: 300,
              child: ListView(
                controller: scroll,
                children: <Widget>[
                  const SizedBox(height: 500),
                  ZChatArtifactBar(
                    message: _message,
                    artifacts: _specs(<String>[]),
                  ),
                  const SizedBox(height: 500),
                ],
              ),
            ),
          ),
        ),
      );
      scroll.jumpTo(260);
      await tester.pump();
      await _key(tester, LogicalKeyboardKey.tab);
      final double offset = scroll.offset;
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text(_open), findsOneWidget);
      expect(scroll.offset, offset);
    });
  });

  group('activation sans menu', () {
    ZChatArtifactSpec sole(
      ZChatArtifactActivation activation,
      List<String> calls,
    ) => ZChatArtifactSpec(
      key: 'quiz',
      icon: _iconA,
      label: 'Quiz',
      presence: (ZChatMessage _) => false,
      activation: activation,
      actions: <ZChatArtifactAction>[
        ZChatArtifactAction.create(onSelected: (_) => calls.add('create')),
      ],
    );

    Widget bar(ZChatArtifactSpec spec) => harness(
      Center(
        child: ZChatArtifactBar(
          message: _message,
          artifacts: <ZChatArtifactSpec>[spec],
        ),
      ),
    );

    testWidgets('direct : Entrée puis Espace appellent le verbe', (
      WidgetTester tester,
    ) async {
      final List<String> calls = <String>[];
      await tester.pumpWidget(
        bar(sole(ZChatArtifactActivation.direct, calls)),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.space);
      expect(calls, <String>['create', 'create']);
    });

    testWidgets('confirm : la question se répond au clavier', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> calls = <String>[];
      await tester.pumpWidget(
        bar(sole(ZChatArtifactActivation.confirm, calls)),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_focused(tester, _cancel), isTrue);
      await _key(tester, LogicalKeyboardKey.tab);
      expect(_focused(tester, _confirm), isTrue);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(calls, <String>['create']);
      expect(_focused(tester, 'Quiz'), isTrue);
      handle.dispose();
    });

    testWidgets('direct et destructeur : « annuler » prend le focus', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> calls = <String>[];
      await tester.pumpWidget(
        bar(
          ZChatArtifactSpec(
            key: 'quiz',
            icon: _iconA,
            label: 'Quiz',
            presence: (ZChatMessage _) => true,
            activation: ZChatArtifactActivation.direct,
            actions: <ZChatArtifactAction>[
              ZChatArtifactAction.delete(onSelected: (_) => calls.add('delete')),
            ],
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_focused(tester, _cancel), isTrue);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.text(_confirm), findsNothing);
      expect(calls, isEmpty);
      expect(_focused(tester, 'Quiz'), isTrue);
      handle.dispose();
    });
  });

  group('cas limites', () {
    testWidgets('la question de l\'application rend le focus au glyphe', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> calls = <String>[];
      await tester.pumpWidget(
        harness(
          Center(
            child: ZChatArtifactBar(
              message: _message,
              artifacts: _specs(calls),
              confirm: (context, request) async =>
                  await showDialog<bool>(
                    context: context,
                    builder: (BuildContext context) => AlertDialog(
                      actions: <Widget>[
                        TextButton(
                          autofocus: true,
                          onPressed: () => Navigator.of(context).pop(true),
                          child: const Text('oui'),
                        ),
                      ],
                    ),
                  ) ??
                  false,
            ),
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(find.text('oui'), findsOneWidget);
      await _key(tester, LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(calls, <String>['delete']);
      expect(_focused(tester, 'Carte'), isTrue);
      handle.dispose();
    });

    testWidgets('une entrée d\'hôte avec autofocus garde le focus', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(
        _bar(
          <String>[],
          menuBuilder: (context, actions, select) => Material(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                for (final ZChatArtifactAction a in actions)
                  TextButton(
                    autofocus: a.destructive,
                    onPressed: () => select(a),
                    child: Text('hôte ${a.labelKey}'),
                  ),
              ],
            ),
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(_focused(tester, 'hôte $kZChatLabelArtifactDelete'), isTrue);
      handle.dispose();
    });

    testWidgets('le message retiré menu ouvert ne laisse rien derrière', (
      WidgetTester tester,
    ) async {
      final List<String> calls = <String>[];
      final ValueNotifier<bool> present = ValueNotifier<bool>(true);
      addTearDown(present.dispose);
      await tester.pumpWidget(
        harness(
          ValueListenableBuilder<bool>(
            valueListenable: present,
            builder: (BuildContext context, bool here, Widget? _) => here
                ? ZChatArtifactBar(message: _message, artifacts: _specs(calls))
                : const SizedBox.shrink(),
          ),
        ),
      );
      await _key(tester, LogicalKeyboardKey.tab);
      await _key(tester, LogicalKeyboardKey.enter);
      expect(find.text(_open), findsOneWidget);
      present.value = false;
      await tester.pump();
      await tester.pump();
      expect(find.text(_open), findsNothing);
      expect(tester.takeException(), isNull);
      // Le clavier reste utilisable.
      await _key(tester, LogicalKeyboardKey.tab);
      expect(tester.takeException(), isNull);
    });
  });

  group('focus visible', () {
    testWidgets('l\'anneau suit le focus clavier, sans rien déplacer', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(_bar(<String>[]));
      final Size before = tester.getSize(find.byType(ZChatArtifactBar));
      _expectNoRing(tester);
      await _key(tester, LogicalKeyboardKey.tab);
      _expectRingOn(tester, find.byIcon(_iconA));
      expect(tester.getSize(find.byType(ZChatArtifactBar)), before);
      await _key(tester, LogicalKeyboardKey.enter);
      _expectRingOn(tester, find.text(_open));
      await _key(tester, LogicalKeyboardKey.tab);
      _expectRingOn(tester, find.text(_delete));
    });
  });

  group('à la souris et au doigt', () {
    testWidgets('au doigt, la saisie garde le focus et rien n\'est cerclé', (
      WidgetTester tester,
    ) async {
      final FocusNode field = FocusNode();
      addTearDown(field.dispose);
      final List<String> calls = <String>[];
      await tester.pumpWidget(
        harness(
          Column(
            children: <Widget>[
              ZChatArtifactBar(message: _message, artifacts: _specs(calls)),
              TextField(focusNode: field),
            ],
          ),
        ),
      );
      field.requestFocus();
      await tester.pump();
      await tester.tap(find.byIcon(_iconA));
      await tester.pump();
      await tester.pump();
      expect(find.text(_open), findsOneWidget);
      expect(field.hasPrimaryFocus, isTrue);
      _expectNoRing(tester);
      await tester.tap(find.text(_open));
      await tester.pump();
      await tester.pump();
      expect(calls, <String>['open']);
      expect(field.hasPrimaryFocus, isTrue);
    });

    testWidgets('à la souris, aucun anneau ; Échap ferme quand même', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await tester.pumpWidget(_bar(<String>[]));
      await tester.tap(find.byIcon(_iconA), kind: PointerDeviceKind.mouse);
      await tester.pump();
      await tester.pump();
      expect(find.text(_open), findsOneWidget);
      _expectNoRing(tester);
      await _key(tester, LogicalKeyboardKey.escape);
      expect(find.text(_open), findsNothing);
      expect(_focused(tester, 'Carte'), isTrue);
      handle.dispose();
    });

    testWidgets('à la souris, choisir ne laisse ni focus ni anneau', (
      WidgetTester tester,
    ) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      final List<String> calls = <String>[];
      await tester.pumpWidget(_bar(calls));
      await tester.tap(find.byIcon(_iconA), kind: PointerDeviceKind.mouse);
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text(_open), kind: PointerDeviceKind.mouse);
      await tester.pump();
      await tester.pump();
      expect(calls, <String>['open']);
      expect(_focused(tester, 'Carte'), isFalse);
      _expectNoRing(tester);
      handle.dispose();
    });

    testWidgets('à la souris, un champ qui garde son focus le retrouve', (
      WidgetTester tester,
    ) async {
      final FocusNode field = FocusNode();
      addTearDown(field.dispose);
      final List<String> calls = <String>[];
      await tester.pumpWidget(
        harness(
          Column(
            children: <Widget>[
              ZChatArtifactBar(message: _message, artifacts: _specs(calls)),
              TextField(
                focusNode: field,
                onTapOutside: (PointerDownEvent _) {},
              ),
            ],
          ),
        ),
      );
      field.requestFocus();
      await tester.pump();
      // Une fois par un verbe choisi, une fois par la toile de fermeture.
      for (final bool byEntry in <bool>[true, false]) {
        await tester.tap(find.byIcon(_iconA), kind: PointerDeviceKind.mouse);
        await tester.pump();
        await tester.pump();
        expect(find.text(_open), findsOneWidget);
        await tester.tapAt(
          byEntry
              ? tester.getCenter(find.text(_open))
              : const Offset(780, 580),
          kind: PointerDeviceKind.mouse,
        );
        await tester.pump();
        await tester.pump();
        expect(find.text(_open), findsNothing);
        expect(field.hasPrimaryFocus, isTrue);
      }
      expect(calls, <String>['open']);
    });
  });
}
