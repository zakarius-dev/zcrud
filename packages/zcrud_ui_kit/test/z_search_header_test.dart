import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_ui_kit/zcrud_ui_kit.dart';

void main() {
  testWidgets('le champ persistant est là sans toucher la loupe', (
    tester,
  ) async {
    final List<String> changed = <String>[];
    final List<String> submitted = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: ZSearchableAppBar(
            title: 'Titre',
            search: ZAppBarSearchConfig(
              persistent: true,
              onQueryChanged: changed.add,
              onSubmitted: submitted.add,
              trailing: const Icon(Icons.tune, key: Key('filtre')),
            ),
          ),
        ),
      ),
    );
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Titre'), findsNothing);
    await tester.enterText(find.byType(TextField), 'code');
    await tester.pump();
    expect(changed, <String>['code']);
    expect(submitted, isEmpty);
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pump();
    expect(submitted, <String>['code']);
    expect(find.byKey(const Key('filtre')), findsOneWidget);
  });

  testWidgets('la bande épinglée reste après le défilement', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CustomScrollView(
            slivers: <Widget>[
              ZSearchHeader.sliver(onQueryChanged: (_) {}),
              SliverList.builder(
                itemCount: 40,
                itemBuilder: (BuildContext context, int index) =>
                    SizedBox(height: 40, child: Text('ligne $index')),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.byType(TextField), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
    await tester.pump();
    expect(find.byType(TextField), findsOneWidget);
  });
}
