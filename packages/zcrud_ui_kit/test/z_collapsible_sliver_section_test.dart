import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_ui_kit/zcrud_ui_kit.dart';

void main() {
  testWidgets('repliée, aucun élément n\'est construit', (tester) async {
    var built = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: <Widget>[
              ZCollapsibleSliverSection(
                title: 'Semaine',
                initiallyExpanded: false,
                itemCount: 3,
                itemBuilder: (BuildContext context, int index) {
                  built += 1;
                  return Text('ligne $index');
                },
              ),
            ],
          ),
        ),
      ),
    );
    expect(built, 0);
    expect(find.text('ligne 0'), findsNothing);
    await tester.tap(find.text('Semaine'));
    await tester.pump();
    expect(built, 3);
    expect(find.text('ligne 0'), findsOneWidget);
  });

  testWidgets('l\'en-tête reste visible après le défilement', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: <Widget>[
              ZCollapsibleSliverSection(
                title: 'Titre épinglé',
                itemCount: 40,
                itemBuilder: (BuildContext context, int index) =>
                    SizedBox(height: 40, child: Text('ligne $index')),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(PinnedHeaderSliver), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
    await tester.pump();
    expect(find.text('Titre épinglé'), findsOneWidget);
  });
}
