// Panneau des sources : liste défilante en hauteur au contenu, ligne d'hôte
// qui garde le retrait, créneaux d'import, de vide et de chargement.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/domain.dart';

class _Port implements ZNotebookSourcesPort {
  _Port(this.sources, {this.gate});
  List<ZNotebookSource> sources;
  final Completer<void>? gate;
  final List<String> removed = <String>[];
  int lists = 0;

  @override
  Future<ZResult<List<ZNotebookSource>>> list() async {
    lists++;
    await gate?.future;
    return Right<ZFailure, List<ZNotebookSource>>(sources);
  }

  @override
  Future<ZResult<ZNotebookSource>> attach({
    required String title,
    String? fileId,
  }) async => Right<ZFailure, ZNotebookSource>(
    ZNotebookSource(id: 'new', title: title),
  );

  @override
  Future<ZResult<Unit>> remove(String id) async {
    removed.add(id);
    sources = <ZNotebookSource>[
      for (final ZNotebookSource s in sources)
        if (s.id != id) s,
    ];
    return const Right<ZFailure, Unit>(unit);
  }
}

List<ZNotebookSource> _many(int n) => <ZNotebookSource>[
  for (int i = 0; i < n; i++) ZNotebookSource(id: 's$i', title: 'Source $i'),
];

Widget _host(Widget panel, {double? maxHeight}) => MaterialApp(
  home: Scaffold(
    body: Align(
      alignment: AlignmentDirectional.topStart,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 360,
          maxHeight: maxHeight ?? double.infinity,
        ),
        child: panel,
      ),
    ),
  ),
);

void main() {
  group('`shrinkWrap`', () {
    testWidgets('40 sources dans 448 dp : aucun débordement, la liste défile, '
        'les lignes ne sont pas toutes construites', (tester) async {
      final _Port port = _Port(_many(40));
      await tester.pumpWidget(
        _host(ZNotebookSourcesPanel(port: port, shrinkWrap: true), maxHeight: 448),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(
        tester.getSize(find.byType(ZNotebookSourcesPanel)).height,
        lessThanOrEqualTo(448),
      );
      expect(find.text('Source 0'), findsOneWidget);
      expect(find.text('Source 39'), findsNothing, reason: 'pas toutes construites');

      await tester.drag(find.byType(ListView), const Offset(0, -4000));
      await tester.pumpAndSettle();
      expect(find.text('Source 39'), findsOneWidget, reason: 'la liste défile');
      expect(tester.takeException(), isNull);
    });

    testWidgets('peu de sources : la hauteur suit le contenu, sous le plafond', (
      tester,
    ) async {
      final _Port port = _Port(_many(2));
      await tester.pumpWidget(
        _host(ZNotebookSourcesPanel(port: port, shrinkWrap: true), maxHeight: 448),
      );
      await tester.pumpAndSettle();
      expect(
        tester.getSize(find.byType(ZNotebookSourcesPanel)).height,
        lessThan(448),
      );
      expect(find.text('Source 1'), findsOneWidget);
    });
  });

  testWidgets('`sourceItemBuilder` : la ligne d\'hôte déclenche le retrait du '
      'panneau — confirmation, port, relecture', (tester) async {
    final _Port port = _Port(_many(3));
    final List<String> confirmed = <String>[];
    await tester.pumpWidget(_host(
      ZNotebookSourcesPanel(
        port: port,
        confirmRemove: (ZNotebookSource s) async {
          confirmed.add(s.id);
          return s.id != 's2';
        },
        sourceItemBuilder: (context, source, {required onRemove}) => Row(
          children: <Widget>[
            Expanded(child: Text('hôte ${source.title}')),
            TextButton(
              onPressed: () => unawaited(onRemove()),
              child: Text('retirer ${source.id}'),
            ),
          ],
        ),
      ),
      maxHeight: 400,
    ));
    await tester.pumpAndSettle();
    expect(find.text('hôte Source 0'), findsOneWidget);
    final int listsBefore = port.lists;

    await tester.tap(find.text('retirer s1'));
    await tester.pumpAndSettle();
    expect(confirmed, <String>['s1']);
    expect(port.removed, <String>['s1']);
    expect(port.lists, greaterThan(listsBefore), reason: 'liste relue');
    expect(find.text('hôte Source 1'), findsNothing);

    // Confirmation refusée : rien n'est retiré.
    await tester.tap(find.text('retirer s2'));
    await tester.pumpAndSettle();
    expect(port.removed, <String>['s1']);
    expect(find.text('hôte Source 2'), findsOneWidget);
  });

  testWidgets('`sourceItemBuilder` l\'emporte sur `sourceBuilder`', (
    tester,
  ) async {
    await tester.pumpWidget(_host(
      ZNotebookSourcesPanel(
        port: _Port(_many(1)),
        sourceBuilder: (context, source) => const Text('ancien'),
        sourceItemBuilder: (context, source, {required onRemove}) =>
            const Text('nouveau'),
      ),
      maxHeight: 300,
    ));
    await tester.pumpAndSettle();
    expect(find.text('nouveau'), findsOneWidget);
    expect(find.text('ancien'), findsNothing);
  });

  testWidgets('`loadingBuilder` puis `emptyBuilder`', (tester) async {
    final Completer<void> gate = Completer<void>();
    await tester.pumpWidget(_host(
      ZNotebookSourcesPanel(
        port: _Port(const <ZNotebookSource>[], gate: gate),
        loadingBuilder: (BuildContext c) => const Text('chargement hôte'),
        emptyBuilder: (BuildContext c) => const Text('vide hôte'),
      ),
      maxHeight: 300,
    ));
    await tester.pump();
    expect(find.text('chargement hôte'), findsOneWidget);
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.text('chargement hôte'), findsNothing);
    expect(find.text('vide hôte'), findsOneWidget);
  });

  testWidgets('`importingBuilder` reçoit les noms en cours, et n\'est pas '
      'appelé hors import', (tester) async {
    final ValueNotifier<List<String>> names = ValueNotifier<List<String>>(
      const <String>[],
    );
    addTearDown(names.dispose);
    final List<List<String>> calls = <List<String>>[];
    await tester.pumpWidget(_host(
      ZNotebookSourcesPanel(
        port: _Port(_many(1)),
        importingNames: names,
        importingBuilder: (BuildContext c, List<String> files) {
          calls.add(files);
          return Text('import ${files.join(',')}');
        },
      ),
      maxHeight: 300,
    ));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    names.value = const <String>['a.pdf', 'b.pdf'];
    await tester.pump();
    expect(find.text('import a.pdf,b.pdf'), findsOneWidget);
  });

  testWidgets('sans créneau : textes par défaut inchangés', (tester) async {
    await tester.pumpWidget(_host(
      ZNotebookSourcesPanel(port: _Port(const <ZNotebookSource>[])),
      maxHeight: 300,
    ));
    await tester.pumpAndSettle();
    expect(find.text(kZChatLabelFallbacks[kZChatLabelSourcesEmpty]!), findsOneWidget);
  });
}
