import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_ui_kit/zcrud_ui_kit.dart';

void main() {
  testWidgets('le défaut ne pose pas de carte', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: ZEmptyState(message: 'vide')),
    );
    expect(find.text('vide'), findsOneWidget);
    expect(find.byType(FilledButton), findsNothing);
  });

  testWidgets('la carte aligne, annonce et offre les deux actions', (
    tester,
  ) async {
    final SemanticsHandle handle = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(useMaterial3: true),
        home: ZEmptyState(
          title: 'Rien ici',
          message: 'aucun dossier',
          icon: Icons.inbox,
          card: true,
          tone: ZEmptyStateTone.info,
          alignStart: true,
          announce: true,
          actionLabel: 'Créer',
          onAction: () {},
          secondaryAction: const ZEmptyStateAction(
            label: 'Plus',
            onPressed: null,
          ),
        ),
      ),
    );
    expect(
      tester.widget<Text>(find.text('aucun dossier')).textAlign,
      TextAlign.start,
    );
    expect(find.text('Créer'), findsOneWidget);
    expect(find.text('Plus'), findsOneWidget);
    final DecoratedBox well = tester.widget<DecoratedBox>(
      find.byWidgetPredicate((Widget widget) {
        if (widget is! DecoratedBox) return false;
        final Decoration decoration = widget.decoration;
        return decoration is BoxDecoration &&
            decoration.shape == BoxShape.circle;
      }),
    );
    final BuildContext context = tester.element(find.text('Rien ici'));
    expect(
      (well.decoration as BoxDecoration).color,
      Theme.of(context).colorScheme.secondaryContainer,
    );
    expect(
      tester.getSemantics(find.text('Rien ici')).flagsCollection.isHeader,
      isTrue,
    );
    expect(
      tester
          .getSemantics(find.text('aucun dossier'))
          .flagsCollection
          .isLiveRegion,
      isTrue,
    );
    handle.dispose();
  });
}
