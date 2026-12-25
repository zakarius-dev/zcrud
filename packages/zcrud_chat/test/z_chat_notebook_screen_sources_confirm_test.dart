// Le retrait d'une source depuis l'écran assemblé : l'application peut demander
// confirmation, comme avec le panneau monté seul.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_chat/zcrud_chat.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/domain.dart';

import 'support/z_chat_fakes.dart';
import 'support/z_chat_render_harness.dart';

class _Port implements ZNotebookSourcesPort {
  List<ZNotebookSource> sources = <ZNotebookSource>[
    const ZNotebookSource(id: 's1', title: 'Source 1'),
  ];
  final List<String> removed = <String>[];

  @override
  Future<ZResult<List<ZNotebookSource>>> list() async =>
      Right<ZFailure, List<ZNotebookSource>>(sources);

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
    sources = const <ZNotebookSource>[];
    return const Right<ZFailure, Unit>(unit);
  }
}

Widget _screen(
  _Port port, {
  Future<bool> Function(ZNotebookSource source)? confirmRemoveSource,
}) {
  final FakeStreamPort stream = FakeStreamPort();
  addTearDown(stream.closeAll);
  final ZChatInMemoryTranscript transcript = ZChatInMemoryTranscript();
  addTearDown(transcript.dispose);
  return harness(
    ZChatNotebookScreen(
      streamPort: stream,
      transcript: transcript,
      conversationId: 'c1',
      cursorColor: const Color(0xFF000000),
      sourcesPort: port,
      confirmRemoveSource: confirmRemoveSource,
    ),
  );
}

Finder get _remove => find.text(kZChatLabelFallbacks[kZChatLabelRemoveSource]!);

void main() {
  testWidgets('`confirmRemoveSource` est demandée avant le retrait', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port();
    final List<String> asked = <String>[];
    bool answer = false;
    await tester.pumpWidget(
      _screen(
        port,
        confirmRemoveSource: (ZNotebookSource source) async {
          asked.add(source.id);
          return answer;
        },
      ),
    );
    await tester.pumpAndSettle();

    // Refus : rien n'est retiré.
    await tester.tap(_remove);
    await tester.pumpAndSettle();
    expect(asked, <String>['s1']);
    expect(port.removed, isEmpty);
    expect(_remove, findsOneWidget);

    // Accord : la source est retirée.
    answer = true;
    await tester.tap(_remove);
    await tester.pumpAndSettle();
    expect(asked, <String>['s1', 's1']);
    expect(port.removed, <String>['s1']);
    expect(_remove, findsNothing);
  });

  testWidgets('sans `confirmRemoveSource`, le retrait est immédiat', (
    WidgetTester tester,
  ) async {
    final _Port port = _Port();
    await tester.pumpWidget(_screen(port));
    await tester.pumpAndSettle();
    await tester.tap(_remove);
    await tester.pumpAndSettle();
    expect(port.removed, <String>['s1']);
  });
}
