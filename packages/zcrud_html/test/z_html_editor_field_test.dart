/// Comportement du champ d'édition HTML, monté pour de vrai.
@TestOn('vm')
library;

// ignore_for_file: experimental_member_use

import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoLocalizations, DefaultCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/internal.dart'
    show ClipboardService, ClipboardServiceProvider;
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_html/src/data/z_html_document.dart';
import 'package:zcrud_html/zcrud_html.dart';

const String _table = '<table class="table table-bordered"><tbody><tr>'
    '<td>Riz</td><td style="text-align: right;">12 000</td></tr></tbody>'
    '</table>';

/// Formulaire minimal : une tranche HTML et un voisin.
class _Form extends StatefulWidget {
  const _Form({required this.initial});

  final Object? initial;

  @override
  State<_Form> createState() => _FormState();
}

class _FormState extends State<_Form> {
  late Object? value = widget.initial;
  final List<Object?> commits = <Object?>[];
  final ZWidgetRegistry registry = ZWidgetRegistry();
  bool shown = true;
  int ticks = 0;

  @override
  void initState() {
    super.initState();
    registerZHtmlFields(registry);
  }

  void external(Object? v) => setState(() => value = v);
  void rebuild() => setState(() => ticks++);
  void hide() => setState(() => shown = false);

  @override
  Widget build(BuildContext context) => Column(
        children: <Widget>[
          Text('$ticks'),
          if (shown)
            registry.builderFor(EditionFieldType.html.name)(
              context,
              ZFieldWidgetContext(
                field: const ZFieldSpec(
                    name: 'note', type: EditionFieldType.html, label: 'Note'),
                value: value,
                onChanged: (Object? v) {
                  commits.add(v);
                  if (mounted && shown) setState(() => value = v);
                },
              ),
            ),
          const TextField(key: ValueKey<String>('voisin')),
        ],
      );
}

Future<_FormState> _pump(
  WidgetTester tester,
  Object? initial, {
  Locale locale = const Locale('fr'),
  TextDirection direction = TextDirection.ltr,
}) async {
  await tester.binding.setSurfaceSize(const Size(1000, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(MaterialApp(
    locale: locale,
    supportedLocales: const <Locale>[Locale('fr'), Locale('en')],
    localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
      ZcrudLocalizationsDelegate(),
      DefaultMaterialLocalizations.delegate,
      DefaultWidgetsLocalizations.delegate,
      _AnyMaterial(),
      _AnyCupertino(),
    ],
    home: Directionality(
      textDirection: direction,
      child: Scaffold(
        body: SingleChildScrollView(child: _Form(initial: initial)),
      ),
    ),
  ));
  await tester.pump();
  return tester.state<_FormState>(find.byType(_Form));
}

/// Libellés Material anglais servis pour toute langue : le test n'a pas à
/// dépendre des traductions du SDK.
class _AnyMaterial extends LocalizationsDelegate<MaterialLocalizations> {
  const _AnyMaterial();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<MaterialLocalizations> load(Locale locale) =>
      DefaultMaterialLocalizations.load(const Locale('en'));

  @override
  bool shouldReload(_AnyMaterial old) => false;
}

class _AnyCupertino extends LocalizationsDelegate<CupertinoLocalizations> {
  const _AnyCupertino();

  @override
  bool isSupported(Locale locale) => true;

  @override
  Future<CupertinoLocalizations> load(Locale locale) =>
      DefaultCupertinoLocalizations.load(const Locale('en'));

  @override
  bool shouldReload(_AnyCupertino old) => false;
}

class _FakeClipboard implements ClipboardService {
  _FakeClipboard(this.html);

  final String html;

  @override
  Future<String?> getHtmlText() async => html;

  @override
  Object? noSuchMethod(Invocation invocation) => null;
}

QuillController _quill(WidgetTester tester) =>
    tester.widget<QuillEditor>(find.byType(QuillEditor).last).controller;

/// Insère comme au clavier, à l'offset [at].
void _type(WidgetTester tester, int at, String text) =>
    _quill(tester).replaceText(
        at, 0, text, TextSelection.collapsed(offset: at + text.length));

const Duration _window = Duration(milliseconds: 500);

void main() {
  group('écriture', () {
    testWidgets('ouvrir et quitter un contenu ne l’écrit jamais',
        (WidgetTester tester) async {
      final _FormState form =
          await _pump(tester, '<P>Un <strong>mot</strong></P>\n$_table');
      await tester.pump(_window);
      _quill(tester); // monté
      form.rebuild();
      await tester.pump(_window);
      form.hide();
      await tester.pump(_window);
      expect(form.commits, isEmpty);
    });

    testWidgets('la frappe est différée puis n’écrit que le bloc touché',
        (WidgetTester tester) async {
      final _FormState form = await _pump(
          tester, '<p>Un</p><p><strong>Deux</strong></p>$_table');
      _type(tester, 2, ' seul');
      await tester.pump();
      expect(form.commits, isEmpty, reason: 'jamais à la frappe');
      await tester.pump(_window);
      expect(form.commits,
          <String>['<p>Un seul</p><p><strong>Deux</strong></p>$_table']);
    });

    testWidgets('annuler sa saisie rend le HTML d’origine à l’identique',
        (WidgetTester tester) async {
      const String source = '<P>Un <strong>mot</strong></P>\n';
      final _FormState form = await _pump(tester, source);
      _type(tester, 0, 'x');
      await tester.pump(_window);
      _quill(tester).undo();
      await tester.pump(_window);
      expect(form.commits.last, source);
    });

    testWidgets('la saisie en attente survit à la disparition du champ',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>a</p>');
      _type(tester, 1, 'b');
      form.hide();
      await tester.pump();
      expect(form.commits, <String>['<p>ab</p>']);
      await tester.pump(_window);
    });

    testWidgets('un champ vide reçoit un paragraphe, et redevient vide',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, null);
      _type(tester, 0, 'Bonjour');
      await tester.pump(_window);
      _quill(tester).replaceText(
          0, 7, '', const TextSelection.collapsed(offset: 0));
      await tester.pump(_window);
      expect(form.commits, <String>['<p>Bonjour</p>', '']);
    });

    testWidgets('un contenu vidé s’écrit vide', (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>abc</p>');
      _quill(tester).replaceText(
          0, 3, '', const TextSelection.collapsed(offset: 0));
      await tester.pump(_window);
      expect(form.commits, <String>['']);
    });
  });

  group('édition d’un contenu conservé', () {
    testWidgets('la saisie au clavier traverse retours et fragments',
        (WidgetTester tester) async {
      const String image = '<img src="data:image/png;base64,AAAA" alt="s">';
      final _FormState form =
          await _pump(tester, '<p class="x">un<br>deux $image fin</p>');
      await tester.tapAt(
          tester.getTopLeft(find.byType(QuillEditor)) + const Offset(30, 10));
      await tester.pump(_window);
      final TextEditingValue shown = tester.testTextInput.editingState == null
          ? TextEditingValue.empty
          : TextEditingValue.fromJSON(tester.testTextInput.editingState!);
      expect(shown.text, contains('un'));
      final String next = shown.text.replaceFirst(' fin', ' fini');
      tester.testTextInput.updateEditingValue(TextEditingValue(
        text: next,
        selection: TextSelection.collapsed(offset: next.indexOf('fini') + 4),
      ));
      await tester.pump(_window);
      expect(form.commits.single,
          '<p class="x">un<br>deux $image fini</p>');
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('taper dans un texte à classe garde la classe',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester,
          '<p class="MsoNormal"><span class="x" style="font-size: 12pt;">'
          'abc</span></p>');
      _type(tester, 2, 'Z');
      await tester.pump(_window);
      expect(form.commits.single,
          '<p class="MsoNormal"><span class="x" style="font-size: 12pt;">'
          'abZc</span></p>');
    });

    testWidgets('la ligne suivante garde le style, pas l’abréviation',
        (WidgetTester tester) async {
      final _FormState form = await _pump(
          tester,
          '<p><span style="font-size: 12pt;">un </span><abbr title="T">'
          'abc</abbr></p><p><span style="font-size: 12pt;">fin</span></p>');
      _type(tester, 6, '\n');
      _type(tester, 7, 'x');
      _type(tester, 11, '\n');
      _type(tester, 12, 'y');
      await tester.pump(_window);
      expect(
          form.commits.single,
          '<p><span style="font-size: 12pt;">un </span><abbr title="T">abc'
          '</abbr></p><p>x</p><p><span style="font-size: 12pt;">fi</span></p>'
          '<p><span style="font-size: 12pt;">yn</span></p>');
    });

    testWidgets('Entrée dans un texte sans paragraphe donne un <br>',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, 'un<br>deux');
      _type(tester, 5, '\n');
      await tester.pump(_window);
      expect(form.commits.single, 'un<br>de<br>ux');
    });

    testWidgets('Entrée dans une liste ajoute un item à la même liste',
        (WidgetTester tester) async {
      final _FormState form = await _pump(
          tester, '<ol class="c"><li>un</li><li>deux</li></ol>');
      _type(tester, 7, '\n');
      _type(tester, 8, 'trois');
      await tester.pump(_window);
      expect(form.commits.single,
          '<ol class="c"><li>un</li><li>deux</li><li>trois</li></ol>');
    });

    testWidgets('une ligne insérée dans un conteneur y reste',
        (WidgetTester tester) async {
      final _FormState form = await _pump(
          tester, '<div class="page"><p>un</p><p>deux</p></div>');
      _type(tester, 2, '\n');
      _type(tester, 3, 'bis');
      await tester.pump(_window);
      expect(form.commits.single,
          '<div class="page"><p>un</p><p>bis</p><p>deux</p></div>');
    });

    testWidgets('les mises en forme s’écrivent en balises simples',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>abcd</p>');
      final QuillController quill = _quill(tester);
      quill
        ..formatText(0, 1, Attribute.bold)
        ..formatText(1, 1, Attribute.italic)
        ..formatText(2, 1, Attribute.underline)
        ..formatText(3, 1, const ColorAttribute('#FF112233'))
        ..formatText(0, 0, Attribute.centerAlignment);
      await tester.pump(_window);
      expect(
          form.commits.single,
          '<p style="text-align: center;"><b>a</b><i>b</i><u>c</u>'
          '<span style="color: #112233;">d</span></p>');
    });

    testWidgets('les espaces multiples restent visibles',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>ab</p>');
      _type(tester, 1, '  ');
      await tester.pump(_window);
      expect(form.commits.single, '<p>a &nbsp;b</p>');
    });

    testWidgets('effacer la mise en forme retire aussi la conservée',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester,
          '<p>a<b><span style="font-size: 12pt;">bcd</span></b>e</p>');
      _quill(tester).updateSelection(
          const TextSelection(baseOffset: 0, extentOffset: 3),
          ChangeSource.local);
      await tester.pump();
      await _tapTool(tester, 'z.html.clearFormat');
      await tester.pump(_window);
      expect(tester.takeException(), isNull);
      expect(form.commits.single,
          '<p>abc<span style="font-size: 12pt;"><b>d</b></span>e</p>');
    });
  });

  group('AD-2 — stabilité', () {
    testWidgets('reconstruire ne recrée ni contrôleur ni curseur',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>abcdef</p>');
      final QuillController quill = _quill(tester);
      await tester.tapAt(
          tester.getCenter(find.byType(QuillEditor)));
      await tester.pump();
      final FocusNode focus =
          tester.widget<QuillEditor>(find.byType(QuillEditor)).focusNode;
      expect(focus.hasFocus, isTrue);
      quill.updateSelection(
          const TextSelection.collapsed(offset: 3), ChangeSource.local);
      for (int i = 0; i < 100; i++) {
        _type(tester, 3 + i, 'x');
        await tester.pump(const Duration(milliseconds: 16));
        if (i % 10 == 0) form.rebuild();
      }
      await tester.pump(_window);
      await tester.pump();
      expect(_quill(tester), same(quill));
      expect(focus.hasFocus, isTrue);
      expect(quill.selection, const TextSelection.collapsed(offset: 103));
      expect(form.value, '<p>abc${'x' * 100}def</p>');
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgets('une valeur externe attend la perte du focus',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>abc</p>');
      form.external('<p>dehors</p>');
      await tester.pump();
      expect(_quill(tester).document.toPlainText(), 'dehors\n');
      await tester.tapAt(tester.getCenter(find.byType(QuillEditor)));
      await tester.pump();
      form.external('<p>pendant</p>');
      await tester.pump();
      expect(_quill(tester).document.toPlainText(), 'dehors\n');
      await tester.pump(const Duration(seconds: 1));
    });
  });

  group('fragments', () {
    testWidgets('un tableau s’affiche et se modifie cellule par cellule',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>avant</p>$_table');
      expect(find.text('Riz', findRichText: true), findsOneWidget);
      await tester.tap(find.text('Riz', findRichText: true));
      await tester.pumpAndSettle();
      expect(find.text('Modifier le tableau'), findsOneWidget);
      await tester.tap(find.text('Riz', findRichText: true).last);
      await tester.pumpAndSettle();
      _type(tester, 3, ' long');
      await tester.tap(
          find.byKey(const ValueKey<String>('z-html-dialog-submit')).last);
      await tester.pumpAndSettle();
      await tester.tap(
          find.byKey(const ValueKey<String>('z-html-dialog-submit')).last);
      await tester.pumpAndSettle();
      await tester.pump(_window);
      expect(form.commits.single,
          '<p>avant</p>${_table.replaceFirst('Riz', 'Riz long')}');
    });

    testWidgets('lignes et colonnes gardent le modèle du tableau',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, _table);
      await tester.tap(find.text('Riz', findRichText: true));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey<String>('z.html.addRow')));
      await tester.pump();
      await tester
          .tap(find.byKey(const ValueKey<String>('z.html.removeColumn')));
      await tester.pump();
      await tester.tap(
          find.byKey(const ValueKey<String>('z-html-dialog-submit')));
      await tester.pumpAndSettle();
      await tester.pump(_window);
      expect(
          form.commits.single,
          '<table class="table table-bordered"><tbody><tr><td>Riz</td></tr>'
          '<tr><td><br></td></tr></tbody></table>');
    });

    testWidgets('renoncer laisse le tableau intact',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, _table);
      await tester.tap(find.text('Riz', findRichText: true));
      await tester.pumpAndSettle();
      await tester
          .tap(find.byKey(const ValueKey<String>('z.html.addRow')));
      await tester.pump();
      await tester.tap(
          find.byKey(const ValueKey<String>('z-html-dialog-cancel')));
      await tester.pumpAndSettle();
      await tester.pump(_window);
      expect(form.commits, isEmpty);
    });

    testWidgets('insérer un tableau depuis la barre',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>avant</p>');
      _quill(tester).updateSelection(
          const TextSelection.collapsed(offset: 5), ChangeSource.local);
      await _tapTool(tester, 'z.html.insertTable');
      await tester.pumpAndSettle();
      await tester.tap(
          find.byKey(const ValueKey<String>('z-html-dialog-submit')));
      await tester.pumpAndSettle();
      await tester.pump(_window);
      const String row = '<tr><td><br></td><td><br></td></tr>';
      expect(
          form.commits.single,
          startsWith('<p>avant</p><table class="table table-bordered"><tbody>'
              '$row$row</tbody></table>'));
    });

    testWidgets('le code source remplace le contenu',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>avant</p>');
      await _tapTool(tester, 'z.html.source');
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey<String>('z-html-source')),
          '<p>après</p><hr>');
      await tester.tap(
          find.byKey(const ValueKey<String>('z-html-dialog-submit')));
      await tester.pumpAndSettle();
      await tester.pump(_window);
      expect(form.commits, <String>['<p>après</p><hr>']);
    });

    testWidgets('une image refuse une adresse dangereuse',
        (WidgetTester tester) async {
      final _FormState form = await _pump(tester, '<p>a</p>');
      await _tapTool(tester, 'z.html.insertImage');
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const ValueKey<String>('z-html-image-address')),
          'javascript:alert(1)');
      await tester.tap(
          find.byKey(const ValueKey<String>('z-html-dialog-submit')));
      await tester.pumpAndSettle();
      expect(find.text('Adresse http, https ou image intégrée attendue'),
          findsOneWidget);
      expect(form.commits, isEmpty);
    });
  });

  group('collage', () {
    testWidgets('un HTML collé garde son tableau, sans script',
        (WidgetTester tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (MethodCall call) async => call.method == 'Clipboard.getData'
            ? <String, dynamic>{'text': 'x'}
            : null,
      );
      addTearDown(ClipboardServiceProvider.setInstanceToDefault);
      ClipboardServiceProvider.setInstance(_FakeClipboard(
          '<!--StartFragment--><p onclick="x()">collé</p>$_table'
          '<script>alert(1)</script>'));
      final _FormState form = await _pump(tester, '<p>a</p>');
      await _quill(tester).clipboardPaste();
      await tester.pump(_window);
      expect(form.commits.single, contains(_table));
      expect(form.commits.single, contains('collé'));
      expect(form.commits.single, isNot(contains('script')));
      expect(form.commits.single, isNot(contains('onclick')));
    });
  });

  group('accessibilité et langue', () {
    testWidgets('champ nommé, boutons nommés, cibles de 48',
        (WidgetTester tester) async {
      final SemanticsHandle handle = tester.ensureSemantics();
      await _pump(tester, '<p>a</p>$_table');
      expect(find.bySemanticsLabel('Mise en forme'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('^Note')), findsWidgets);
      expect(find.byTooltip('Insérer un tableau'), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Modifier le tableau')),
          findsOneWidget);
      for (final String key in <String>[
        'z.html.insertTable',
        'z.html.source',
      ]) {
        final Size size = tester.getSize(find.ancestor(
          of: find.byKey(ValueKey<String>(key), skipOffstage: false),
          matching: find.byType(IconButton, skipOffstage: false),
        ));
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      handle.dispose();
      await tester.pump(_window);
    });

    testWidgets('une petite image reste facile à toucher',
        (WidgetTester tester) async {
      await _pump(tester, '<p>a <img src="x" width="4" height="4" alt="p"></p>');
      final Size size = tester.getSize(find.ancestor(
        of: find.text('p'),
        matching: find.byType(InkWell),
      ));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
      await tester.pump(_window);
    });

    testWidgets('anglais, et droite à gauche sans erreur',
        (WidgetTester tester) async {
      await _pump(tester, '<p dir="rtl">مرحبا</p>$_table',
          locale: const Locale('en'), direction: TextDirection.rtl);
      expect(find.byTooltip('Insert a table'), findsOneWidget);
      await tester.pump(_window);
      expect(tester.takeException(), isNull);
    });
  });

  test('un fragment illisible n’est pas une exception', () {
    expect(ZHtmlFragment.tryParse('{'), isNull);
    expect(ZHtmlFragment.tryParse(3), isNull);
  });
}

Future<void> _tapTool(WidgetTester tester, String key) async {
  final Finder tool = find.byKey(ValueKey<String>(key), skipOffstage: false);
  await tester.ensureVisible(tool);
  await tester.pump();
  await tester.tap(tool);
  await tester.pump();
}
