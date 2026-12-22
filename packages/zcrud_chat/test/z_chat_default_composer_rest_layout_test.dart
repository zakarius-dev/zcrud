// Composer par défaut : créneau de tête, disposition « une ligne » tant que la
// saisie est vide, envoi rangé en fin de bande. Tout est facultatif : sans ces
// paramètres, le rendu est celui d'avant.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

const Key _hostLeading = ValueKey<String>('hostLeading');
const List<ZChatModelOption> _models = <ZChatModelOption>[
  ZChatModelOption(id: 'mini', label: 'Mini'),
  ZChatModelOption(id: 'pro', label: 'Pro'),
];

class _Glyph extends StatelessWidget {
  const _Glyph();
  @override
  Widget build(BuildContext context) => const SizedBox(width: 18, height: 18);
}

/// Compte les constructions de la zone de saisie : un créneau du composer est
/// résolu à chaque `build` de `ZChatComposer`, et à aucun autre moment.
class _Builds {
  int count = 0;
}

Widget _assembled(
  ZChatController controller,
  ZChatSettingsController settings, {
  ZChatComposerRestLayout? restLayout,
  bool? sendInBand,
  bool hostLeading = false,
  _Builds? builds,
  TextDirection direction = TextDirection.ltr,
}) => harness(
  Align(
    alignment: AlignmentDirectional.bottomStart,
    child: ZDefaultChatComposer(
      controller: controller,
      settings: settings,
      cursorColor: const Color(0xFF000000),
      restLayout: restLayout ?? ZChatComposerRestLayout.stacked,
      sendInBand: sendInBand ?? false,
      leadingBuilder: hostLeading
          ? (BuildContext context, ZChatComposerSlot slot) =>
                const SizedBox(key: _hostLeading, width: 24, height: 24)
          : null,
      pickers: <ZChatComposerPickerAction>[
        ZChatComposerPickerAction(label: 'Photo', onTap: () {}),
      ],
      onDictate: () {},
      modelOptions: _models,
      modelActiveId: 'mini',
      onSelectModel: (String id) {},
      pickerGlyph: const _Glyph(),
      dictationGlyph: const _Glyph(),
      stopGlyph: const _Glyph(),
      sendGlyph: const _Glyph(),
      hintBuilder: builds == null
          ? null
          : (BuildContext context, ZChatComposerSlot slot) {
              builds.count++;
              return null;
            },
    ),
  ),
  direction: direction,
);

Rect _rect(WidgetTester tester, Type type) => tester.getRect(find.byType(type));
Rect _field(WidgetTester tester) => tester.getRect(find.byType(EditableText));
EditableTextState _state(WidgetTester tester) =>
    tester.state<EditableTextState>(find.byType(EditableText));

/// `true` si [a] est sur la ligne de [b] (leurs étendues verticales se
/// recouvrent).
bool _sameLine(Rect a, Rect b) => a.top < b.bottom && b.top < a.bottom;

void main() {
  late ({ZChatController controller, FakeStreamPort port}) rig;
  late ZChatSettingsController settings;

  setUp(() {
    final built = buildController();
    rig = (controller: built.controller, port: built.port);
    settings = ZChatSettingsController();
  });
  tearDown(() {
    settings.dispose();
    rig.controller.dispose();
  });

  group('défaut inchangé', () {
    testWidgets('sans paramètre neuf : la bande est sous le champ, l\'envoi '
        'à côté du champ, saisie vide ou non', (tester) async {
      await tester.pumpWidget(_assembled(rig.controller, settings));
      for (final String text in <String>['', 'bonjour']) {
        await tester.enterText(find.byType(EditableText), text);
        await tester.pump();
        final Rect field = _field(tester);
        expect(_rect(tester, ZChatComposerPickerTrigger).top,
            greaterThanOrEqualTo(field.bottom), reason: 'saisie « $text »');
        expect(_rect(tester, ZChatComposerModelSelector).top,
            greaterThanOrEqualTo(field.bottom));
        expect(_sameLine(_rect(tester, ZChatComposerSendTarget), field), isTrue);
        expect(find.byKey(_hostLeading), findsNothing);
      }
    });

    testWidgets('sans paramètre neuf : la zone de saisie n\'est jamais '
        'reconstruite par la frappe', (tester) async {
      final builds = _Builds();
      await tester.pumpWidget(
        _assembled(rig.controller, settings, builds: builds),
      );
      final int mounted = builds.count;
      await tester.enterText(find.byType(EditableText), 'a');
      await tester.pump();
      await tester.enterText(find.byType(EditableText), '');
      await tester.pump();
      expect(builds.count, mounted);
    });
  });

  for (final TextDirection direction in TextDirection.values) {
    testWidgets('`leadingBuilder` : le créneau d\'hôte précède le champ, sur '
        'sa ligne (${direction.name})', (tester) async {
      await tester.pumpWidget(_assembled(
        rig.controller,
        settings,
        hostLeading: true,
        direction: direction,
      ));
      final Rect host = tester.getRect(find.byKey(_hostLeading));
      final Rect field = _field(tester);
      expect(_sameLine(host, field), isTrue);
      if (direction == TextDirection.ltr) {
        expect(host.right, lessThanOrEqualTo(field.left));
      } else {
        expect(host.left, greaterThanOrEqualTo(field.right));
      }
    });
  }

  group('disposition « une ligne »', () {
    testWidgets('saisie vide : `+`, champ, dictée et envoi sur une ligne ; '
        'ni bande ni sélecteur de modèle', (tester) async {
      await tester.pumpWidget(_assembled(
        rig.controller,
        settings,
        restLayout: ZChatComposerRestLayout.singleLine,
        hostLeading: true,
      ));
      final Rect field = _field(tester);
      final Rect plus = _rect(tester, ZChatComposerPickerTrigger);
      final Rect mic = _rect(tester, ZChatComposerDictationTrigger);
      final Rect send = _rect(tester, ZChatComposerSendTarget);
      final Rect host = tester.getRect(find.byKey(_hostLeading));
      for (final Rect piece in <Rect>[plus, mic, send, host]) {
        expect(_sameLine(piece, field), isTrue, reason: '$piece / $field');
      }
      // Ordre de lecture : hôte, `+`, champ, dictée, envoi.
      expect(host.right, lessThanOrEqualTo(plus.left));
      expect(plus.right, lessThanOrEqualTo(field.left));
      expect(field.right, lessThanOrEqualTo(mic.left));
      expect(mic.right, lessThanOrEqualTo(send.left));
      expect(find.byType(ZChatComposerModelSelector), findsNothing);
      // Cibles tactiles.
      for (final Rect piece in <Rect>[plus, mic, send]) {
        expect(piece.width, greaterThanOrEqualTo(48));
        expect(piece.height, greaterThanOrEqualTo(48));
      }
    });

    testWidgets('RTL, saisie vide : le `+` est côté début (à droite)', (
      tester,
    ) async {
      await tester.pumpWidget(_assembled(
        rig.controller,
        settings,
        restLayout: ZChatComposerRestLayout.singleLine,
        direction: TextDirection.rtl,
      ));
      final Rect field = _field(tester);
      expect(_rect(tester, ZChatComposerPickerTrigger).left,
          greaterThanOrEqualTo(field.right));
      expect(_rect(tester, ZChatComposerSendTarget).right,
          lessThanOrEqualTo(field.left));
    });

    testWidgets('au premier caractère la bande revient sous le champ, puis '
        'repart quand la saisie se vide — même champ, focus tenu', (
      tester,
    ) async {
      await tester.pumpWidget(_assembled(
        rig.controller,
        settings,
        restLayout: ZChatComposerRestLayout.singleLine,
      ));
      await tester.tap(find.byType(EditableText));
      await tester.pump();
      final EditableTextState before = _state(tester);
      expect(before.widget.focusNode.hasFocus, isTrue);
      final double restHeight = _rect(tester, ZDefaultChatComposer).height;

      await tester.enterText(find.byType(EditableText), 'b');
      await tester.pump();
      Rect field = _field(tester);
      expect(_rect(tester, ZChatComposerPickerTrigger).top,
          greaterThanOrEqualTo(field.bottom));
      expect(_rect(tester, ZChatComposerDictationTrigger).top,
          greaterThanOrEqualTo(field.bottom));
      expect(find.byType(ZChatComposerModelSelector), findsOneWidget);
      expect(_sameLine(_rect(tester, ZChatComposerSendTarget), field), isTrue);
      expect(_rect(tester, ZDefaultChatComposer).height,
          greaterThan(restHeight));
      expect(identical(_state(tester), before), isTrue);
      expect(before.widget.focusNode.hasFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      expect(rig.controller.composer.text, 'b');

      await tester.enterText(find.byType(EditableText), '');
      await tester.pump();
      field = _field(tester);
      expect(_sameLine(_rect(tester, ZChatComposerPickerTrigger), field), isTrue);
      expect(find.byType(ZChatComposerModelSelector), findsNothing);
      expect(_rect(tester, ZDefaultChatComposer).height, restHeight);
      expect(identical(_state(tester), before), isTrue);
      expect(before.widget.focusNode.hasFocus, isTrue);
    });

    testWidgets('la zone de saisie n\'est reconstruite qu\'au passage vide ↔ '
        'non vide, jamais aux frappes suivantes', (tester) async {
      final builds = _Builds();
      await tester.pumpWidget(_assembled(
        rig.controller,
        settings,
        restLayout: ZChatComposerRestLayout.singleLine,
        builds: builds,
      ));
      final int mounted = builds.count;
      await tester.enterText(find.byType(EditableText), 'a');
      await tester.pump();
      expect(builds.count, mounted + 1);
      for (final String text in <String>['ab', 'abc', 'abcd', 'abc']) {
        await tester.enterText(find.byType(EditableText), text);
        await tester.pump();
      }
      expect(builds.count, mounted + 1);
      await tester.enterText(find.byType(EditableText), '');
      await tester.pump();
      expect(builds.count, mounted + 2);
    });
  });

  group('envoi rangé en fin de bande', () {
    testWidgets('bande sous le champ : l\'envoi est dans la bande, côté fin, '
        'et envoie', (tester) async {
      await tester.pumpWidget(
        _assembled(rig.controller, settings, sendInBand: true),
      );
      await tester.enterText(find.byType(EditableText), 'bonjour');
      await tester.pump();
      final Rect field = _field(tester);
      final Rect send = _rect(tester, ZChatComposerSendTarget);
      final Rect model = _rect(tester, ZChatComposerModelSelector);
      expect(send.top, greaterThanOrEqualTo(field.bottom));
      expect(_sameLine(send, model), isTrue);
      expect(find.byType(ZChatComposerSendTarget), findsOneWidget);
      // Épinglé en fin de bande, DANS l'écran, même quand les autres pièces
      // de la bande débordent et défilent.
      final Rect composer = _rect(tester, ZDefaultChatComposer);
      expect(send.right, lessThanOrEqualTo(composer.right));
      expect(send.left, greaterThanOrEqualTo(composer.left));
      expect(
        _rect(tester, ZChatComposerPickerTrigger).right,
        lessThanOrEqualTo(send.left),
      );

      expect(rig.port.calls, isEmpty);
      await tester.tap(find.byType(ZChatComposerSendTarget));
      await tester.pump();
      // Le site d'envoi unique du composer : une requête, portant la saisie.
      expect(rig.port.calls, hasLength(1));
      expect(rig.port.calls.single.request.subject, 'bonjour');
    });

    testWidgets('avec la disposition « une ligne » : envoi à côté du champ '
        'au repos, en fin de bande en saisie — toujours un seul', (
      tester,
    ) async {
      await tester.pumpWidget(_assembled(
        rig.controller,
        settings,
        restLayout: ZChatComposerRestLayout.singleLine,
        sendInBand: true,
      ));
      expect(_sameLine(_rect(tester, ZChatComposerSendTarget), _field(tester)),
          isTrue);
      await tester.enterText(find.byType(EditableText), 'x');
      await tester.pump();
      expect(find.byType(ZChatComposerSendTarget), findsOneWidget);
      expect(_rect(tester, ZChatComposerSendTarget).top,
          greaterThanOrEqualTo(_field(tester).bottom));
    });
  });
}
