// Barre de transformations : une entrée focalisée au clavier se voit, et un
// rendu d'hôte reçoit focus, survol et appui.
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

const Color _ring = Color(0xFF1565C0);

/// `true` : l'hôte déclare le jeton de focus. `false` : il n'a rien déclaré,
/// et l'anneau doit quand même se voir.
bool _declareToken = true;

final ZTransformPalette _palette = ZTransformPalette(<ZTransformPaletteEntry>[
  const ZTransformPaletteEntry(artifactKey: 'a', label: 'Alpha'),
  const ZTransformPaletteEntry(artifactKey: 'b', label: 'Beta'),
]);

Widget _bar({
  Widget Function(BuildContext, ZTransformPaletteEntry, ZTransformPaletteEntryState)?
  entryStateBuilder,
  Widget Function(
    BuildContext,
    ZTransformPaletteEntry, {
    required bool locked,
    required bool busy,
  })?
  entryBuilder,
  List<String>? selected,
}) {
  final ThemeData theme = ThemeData.light();
  return MaterialApp(
    theme: theme,
    home: ZcrudScope(
      theme: _declareToken
          ? ZcrudTheme.fallback(theme).copyWith(fieldFocusedBorderColor: _ring)
          : null,
      child: Scaffold(
        body: Align(
          alignment: AlignmentDirectional.topStart,
          child: ZTransformPaletteBar(
            palette: _palette,
            onSelect: (ZTransformPaletteEntry e) async =>
                selected?.add(e.artifactKey),
            entryBuilder: entryBuilder,
            entryStateBuilder: entryStateBuilder,
          ),
        ),
      ),
    ),
  );
}

/// Les anneaux de focus peints (décorations de premier plan à bordure).
List<BoxDecoration> _rings(WidgetTester tester) => tester
    .widgetList<DecoratedBox>(
      find.descendant(
        of: find.byType(ZTransformPaletteBar),
        matching: find.byType(DecoratedBox),
      ),
    )
    .where((DecoratedBox b) => b.position == DecorationPosition.foreground)
    .map((DecoratedBox b) => b.decoration)
    .whereType<BoxDecoration>()
    .where((BoxDecoration d) => d.border != null)
    .toList();

void main() {
  setUp(() => _declareToken = true);

  testWidgets('hôte qui n\'a déclaré aucun jeton de focus : l\'anneau se voit '
      'quand même, à la couleur primaire de son thème', (tester) async {
    _declareToken = false;
    await tester.pumpWidget(_bar());
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    final List<BoxDecoration> rings = _rings(tester);
    expect(rings, hasLength(1));
    expect(
      (rings.single.border! as Border).top.color,
      ThemeData.light().colorScheme.primary,
    );
  });

  testWidgets('au repos : aucun anneau', (tester) async {
    await tester.pumpWidget(_bar());
    expect(_rings(tester), isEmpty);
  });

  testWidgets('Tab : l\'entrée focalisée porte un anneau à la couleur de focus '
      'du thème, sans changer de taille ; il suit le focus', (tester) async {
    await tester.pumpWidget(_bar());
    final Size before = tester.getSize(find.text('Alpha'));
    final Rect barBefore = tester.getRect(find.byType(ZTransformPaletteBar));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    List<BoxDecoration> rings = _rings(tester);
    expect(rings, hasLength(1));
    expect((rings.single.border! as Border).top.color, _ring);
    expect(
      find.ancestor(
        of: find.text('Alpha'),
        matching: find.byWidgetPredicate(
          (Widget w) =>
              w is DecoratedBox && w.position == DecorationPosition.foreground,
        ),
      ),
      findsOneWidget,
    );
    expect(tester.getSize(find.text('Alpha')), before);
    expect(tester.getRect(find.byType(ZTransformPaletteBar)), barBefore);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    rings = _rings(tester);
    expect(rings, hasLength(1));
    expect(
      find.ancestor(
        of: find.text('Beta'),
        matching: find.byWidgetPredicate(
          (Widget w) =>
              w is DecoratedBox && w.position == DecorationPosition.foreground,
        ),
      ),
      findsOneWidget,
    );
  });

  testWidgets('l\'entrée focalisée s\'active à la touche Entrée', (tester) async {
    final List<String> selected = <String>[];
    await tester.pumpWidget(_bar(selected: selected));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    expect(selected, <String>['a']);
  });

  testWidgets('un `entryBuilder` existant garde son rendu et gagne l\'anneau', (
    tester,
  ) async {
    await tester.pumpWidget(_bar(
      entryBuilder: (context, entry, {required locked, required busy}) =>
          Text('hôte ${entry.label}'),
    ));
    expect(find.text('hôte Alpha'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(_rings(tester), hasLength(1));
  });

  testWidgets('`entryStateBuilder` reçoit focus, survol et appui, et peint '
      'lui-même le focus', (tester) async {
    final Map<String, ZTransformPaletteEntryState> seen =
        <String, ZTransformPaletteEntryState>{};
    await tester.pumpWidget(_bar(
      entryStateBuilder: (context, entry, state) {
        seen[entry.artifactKey] = state;
        return Text(entry.label);
      },
    ));
    expect(seen['a']!.focused, isFalse);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();
    expect(seen['a']!.focused, isTrue);
    expect(seen['b']!.focused, isFalse);
    expect(_rings(tester), isEmpty, reason: 'le rendu d\'hôte peint son focus');

    final TestGesture mouse = await tester.createGesture(
      kind: PointerDeviceKind.mouse,
    );
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.text('Beta')));
    await tester.pump();
    expect(seen['b']!.hovered, isTrue);
    expect(seen['a']!.hovered, isFalse);

    final TestGesture touch = await tester.startGesture(
      tester.getCenter(find.text('Beta')),
    );
    await tester.pump();
    expect(seen['b']!.pressed, isTrue);
    await touch.up();
    await tester.pump();
    expect(seen['b']!.pressed, isFalse);
  });
}
