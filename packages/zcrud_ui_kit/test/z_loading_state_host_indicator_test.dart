// `ZLoadingState` rend l'indicateur de chargement déclaré par l'application
// sur `ZcrudScope`, et garde son annonce de chargement.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_ui_kit/zcrud_ui_kit.dart';

const Key _hostKey = ValueKey<String>('hostLoadingIndicator');

void main() {
  testWidgets('sans constructeur déclaré : cercle Material', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: ZcrudScope(child: Scaffold(body: ZLoadingState())),
    ));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
  });

  testWidgets('constructeur déclaré : son indicateur, gabarit page, message '
      'et annonce conservés', (tester) async {
    final seen = <ZLoadingIndicatorSize>[];
    await tester.pumpWidget(MaterialApp(
      home: ZcrudScope(
        loadingIndicatorBuilder: (context, size) {
          seen.add(size);
          return const SizedBox(key: _hostKey, width: 32, height: 32);
        },
        child: const Scaffold(body: ZLoadingState(message: 'Chargement…')),
      ),
    ));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(_hostKey), findsOneWidget);
    expect(seen, <ZLoadingIndicatorSize>[ZLoadingIndicatorSize.page]);
    expect(find.text('Chargement…'), findsOneWidget);
    expect(
      tester
          .widgetList<Semantics>(find.byType(Semantics))
          .where((s) =>
              (s.properties.liveRegion ?? false) &&
              s.properties.label == 'Chargement…'),
      hasLength(1),
    );
  });

  testWidgets('`ZContentStateView` en chargement suit le même indicateur',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: ZcrudScope(
        loadingIndicatorBuilder: (context, size) =>
            const SizedBox(key: _hostKey, width: 32, height: 32),
        child: Scaffold(
          body: ZContentStateView(
            state: ZContentState.loading,
            successBuilder: (context) => const Text('contenu'),
          ),
        ),
      ),
    ));
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(_hostKey), findsOneWidget);
  });
}
