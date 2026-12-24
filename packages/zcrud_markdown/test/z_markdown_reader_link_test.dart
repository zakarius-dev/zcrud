import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';
import 'package:zcrud_markdown/zcrud_markdown.dart';

class _FakeLauncher extends UrlLauncherPlatform {
  String? launched;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launched = url;
    return true;
  }
}

const List<Map<String, dynamic>> _lien = <Map<String, dynamic>>[
  <String, dynamic>{
    'insert': 'lex',
    'attributes': <String, dynamic>{'link': 'sh://abc'},
  },
  <String, dynamic>{'insert': '\n'},
];

Future<QuillEditor> _editor(
  WidgetTester tester, {
  bool Function(String url, String text)? onLinkTap,
}) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: ZMarkdownReader(value: _lien, onLinkTap: onLinkTap),
      ),
    ),
  );
  await tester.pump();
  return tester.widget<QuillEditor>(find.byType(QuillEditor));
}

void main() {
  testWidgets('sans callback, l\'ouverture par défaut reste en place', (
    tester,
  ) async {
    final QuillEditor editor = await _editor(tester);
    expect(editor.config.onLaunchUrl, isNull);
    expect(editor.config.transformLink, isNull);
  });

  testWidgets('un lien brut est proposé avant l\'ouverture', (tester) async {
    final List<String> seen = <String>[];
    final _FakeLauncher launcher = _FakeLauncher();
    final UrlLauncherPlatform previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = previous);

    final QuillEditor editor = await _editor(
      tester,
      onLinkTap: (String url, String text) {
        seen.add('$url|$text');
        return true;
      },
    );
    expect(editor.config.transformLink!('sh://abc'), 'sh://abc');
    editor.config.onLaunchUrl!('sh://abc');
    await tester.pump();
    expect(seen, <String>['sh://abc|sh://abc']);
    expect(launcher.launched, isNull);
  });

  testWidgets('un lien non traité est ouvert tel quel', (tester) async {
    final _FakeLauncher launcher = _FakeLauncher();
    final UrlLauncherPlatform previous = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = previous);

    final QuillEditor editor = await _editor(
      tester,
      onLinkTap: (String url, String text) => false,
    );
    editor.config.onLaunchUrl!('sh://abc');
    await tester.pump();
    expect(launcher.launched, 'sh://abc');
  });
}
