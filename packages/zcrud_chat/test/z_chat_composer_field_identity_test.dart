// La saisie du composer n'est jamais démontée par un créneau qui apparaît ou
// disparaît : même état d'`EditableText`, focus tenu, texte et curseur intacts.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

const Color _cursor = Color(0xFF123456);

ZChatComposerSlotBuilder _mark(String name) =>
    (BuildContext context, ZChatComposerSlot slot) =>
        SizedBox(key: ValueKey<String>(name), width: 48, height: 12);

/// Les créneaux du composer, par nom : la table que les scénarios combinent.
const List<String> _slots = <String>[
  'status',
  'editingBanner',
  'progress',
  'suggestions',
  'attachments',
  'capture',
  'leading',
  'trailing',
  'tools',
  'counter',
];

ZChatComposer _composer(
  ZChatController controller,
  Set<String> present, {
  ZChatComposerBandPlacement band = ZChatComposerBandPlacement.below,
}) {
  ZChatComposerSlotBuilder? on(String name) =>
      present.contains(name) ? _mark(name) : null;
  return ZChatComposer(
    controller: controller,
    cursorColor: _cursor,
    bandPlacement: band,
    status: on('status'),
    editingBanner: on('editingBanner'),
    progress: on('progress'),
    suggestions: on('suggestions'),
    attachments: on('attachments'),
    capture: on('capture'),
    leading: on('leading'),
    trailing: on('trailing'),
    tools: on('tools'),
    counter: on('counter'),
  );
}

EditableTextState _field(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText));

/// Monte [from], focalise et saisit, passe à [to], et vérifie que la saisie
/// est la même.
Future<void> _expectSameField(
  WidgetTester tester,
  Set<String> from,
  Set<String> to, {
  ZChatComposerBandPlacement bandFrom = ZChatComposerBandPlacement.below,
  ZChatComposerBandPlacement bandTo = ZChatComposerBandPlacement.below,
}) async {
  final rig = buildController();
  addTearDown(rig.controller.dispose);
  await tester.pumpWidget(
    harness(_composer(rig.controller, from, band: bandFrom)),
  );
  await tester.tap(find.byType(EditableText));
  await tester.enterText(find.byType(EditableText), 'brouillon');
  rig.controller.composer.selection = const TextSelection.collapsed(offset: 4);
  await tester.pump();
  final EditableTextState before = _field(tester);
  expect(before.widget.focusNode.hasFocus, isTrue);
  expect(tester.testTextInput.hasAnyClients, isTrue);

  await tester.pumpWidget(
    harness(_composer(rig.controller, to, band: bandTo)),
  );
  await tester.pump();
  final EditableTextState after = _field(tester);
  final String scenario = '$from → $to';
  expect(identical(after, before), isTrue, reason: 'saisie recréée : $scenario');
  expect(after.widget.focusNode.hasFocus, isTrue, reason: scenario);
  expect(tester.testTextInput.hasAnyClients, isTrue, reason: scenario);
  expect(rig.controller.composer.text, 'brouillon');
  expect(rig.controller.composer.selection.baseOffset, 4);
}

void main() {
  group('rangée d\'ancre', () {
    testWidgets('`leading` seul disparaît', (tester) async {
      await _expectSameField(tester, {'leading'}, {});
    });
    testWidgets('`trailing` seul disparaît', (tester) async {
      await _expectSameField(tester, {'trailing'}, {});
    });
    testWidgets('`leading` et `trailing` disparaissent ensemble', (tester) async {
      await _expectSameField(tester, {'leading', 'trailing'}, {});
    });
    testWidgets('`leading` et `trailing` apparaissent ensemble', (tester) async {
      await _expectSameField(tester, {}, {'leading', 'trailing'});
    });
    testWidgets('`leading` remplacé par `trailing`', (tester) async {
      await _expectSameField(tester, {'leading'}, {'trailing'});
    });
  });

  group('colonne des rangs', () {
    testWidgets('un créneau au-dessus et un en dessous apparaissent ensemble', (
      tester,
    ) async {
      await _expectSameField(tester, {}, {'attachments', 'tools'});
    });
    testWidgets('un créneau au-dessus et un en dessous disparaissent ensemble', (
      tester,
    ) async {
      await _expectSameField(tester, {'attachments', 'tools'}, {});
    });
    testWidgets('la bande passe du dessous au-dessus du champ', (tester) async {
      await _expectSameField(
        tester,
        {'tools', 'counter'},
        {'tools', 'counter'},
        bandTo: ZChatComposerBandPlacement.above,
      );
    });
    testWidgets('tous les créneaux apparaissent, puis disparaissent', (
      tester,
    ) async {
      await _expectSameField(tester, {}, _slots.toSet());
    });
    testWidgets('tous les créneaux disparaissent d\'un coup', (tester) async {
      await _expectSameField(tester, _slots.toSet(), {});
    });
  });

  testWidgets('toute paire de créneaux qui apparaît ou disparaît garde la '
      'saisie', (tester) async {
    for (int i = 0; i < _slots.length; i++) {
      for (int j = i + 1; j < _slots.length; j++) {
        final Set<String> pair = <String>{_slots[i], _slots[j]};
        await _expectSameField(tester, {}, pair);
        await tester.pumpWidget(const SizedBox.shrink());
        await _expectSameField(tester, pair, {});
        await tester.pumpWidget(const SizedBox.shrink());
      }
    }
  });
}
