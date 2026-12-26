/// Ouvrir un texte riche ne le modifie pas, et ne le perd pas : le champ le
/// convertit en Delta à l'ouverture, un Delta sans saut final est lu en entier,
/// et une valeur illisible reste dans le formulaire tant que rien n'est tapé. Un
/// chargement posé juste après la première image reste en place.
@TestOn('vm')
library;

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_markdown/zcrud_markdown.dart';

const ZFieldSpec _notes = ZFieldSpec(
    name: 'notes', type: EditionFieldType.inlineMarkdown, label: 'Notes');

enum _Voie { ctx, controller }

/// Charge une fiche dès la première image rendue, comme un cache immédiat.
class _ChargeAussitot extends StatefulWidget {
  const _ChargeAussitot(
      {required this.form, required this.valeur, required this.child});
  final ZFormController form;
  final Object valeur;
  final Widget child;
  @override
  State<_ChargeAussitot> createState() => _ChargeAussitotState();
}

class _ChargeAussitotState extends State<_ChargeAussitot> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.form.reseed(<String, Object?>{'notes': widget.valeur});
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

QuillController _quill(WidgetTester tester) =>
    tester.widget<QuillEditor>(find.byType(QuillEditor).first).controller;

String _vu(WidgetTester tester) => _quill(tester).document.toPlainText();

Future<ZFormController> _ouvrir(
    WidgetTester tester, _Voie voie, Object? valeur, ZCodec? codec,
    {Object? chargement}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(800, 1000);
  addTearDown(tester.view.reset);
  final ZFormController form =
      ZFormController(initialValues: <String, Object?>{'notes': valeur});
  addTearDown(form.dispose);
  final ZWidgetRegistry registre = ZWidgetRegistry();
  registerZMarkdownFields(registre, codec: codec);
  final Widget champ = switch (voie) {
    _Voie.ctx =>
      DynamicEdition(controller: form, fields: const <ZFieldSpec>[_notes]),
    _Voie.controller =>
      ZMarkdownField(controller: form, field: _notes, codec: codec),
  };
  await tester.pumpWidget(ZcrudScope(
    widgetRegistry: registre,
    child: MaterialApp(
      home: Scaffold(
        body: chargement == null
            ? champ
            : _ChargeAussitot(form: form, valeur: chargement, child: champ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return form;
}

void main() {
  const List<Map<String, dynamic>> sansSaut = <Map<String, dynamic>>[
    <String, dynamic>{'insert': 'un\ndeux'},
  ];

  for (final _Voie voie in _Voie.values) {
    for (final (String nom, Object valeur, ZCodec? codec)
        in <(String, Object, ZCodec?)>[
      ('un texte Markdown', 'un\n\ndeux', const ZMarkdownCodec()),
      ('un Delta en JSON', r'[{"insert":"un\ndeux\n"}]', null),
      ('un Delta sans saut final', sansSaut, null),
    ]) {
      testWidgets('voie ${voie.name} : ouvrir $nom ne le modifie pas',
          (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, voie, valeur, codec);
        final String ouvert = _vu(tester);
        expect(ouvert, allOf(contains('un'), contains('deux')));
        expect(form.valueOf('notes'), isA<List<Object?>>());
        expect(form.hasUnsavedChanges.value, isFalse);
        expect(form.isTouched('notes'), isFalse);

        _quill(tester).document.insert(0, 'tapé ');
        await tester.pumpAndSettle();
        expect(form.hasUnsavedChanges.value, isTrue);
        form.reset();
        await tester.pumpAndSettle();
        expect(_vu(tester), ouvert);
        expect(form.hasUnsavedChanges.value, isFalse);
      });
    }

    testWidgets('voie ${voie.name} : un chargement posé juste après la '
        'première image n’est pas remplacé par la conversion d’ouverture',
        (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(
          tester, voie, 'ancien', const ZMarkdownCodec(),
          chargement: 'serveur');
      expect(_vu(tester), contains('serveur'));
      expect(form.valueOf('notes'), 'serveur');
      expect(form.baselineValueOf('notes'), 'serveur');
      expect(form.hasUnsavedChanges.value, isFalse);
    });

    testWidgets('voie ${voie.name} : une valeur illisible n’est écrasée que par '
        'une saisie', (WidgetTester tester) async {
      const List<Map<String, dynamic>> illisible = <Map<String, dynamic>>[
        <String, dynamic>{'insert': 42},
      ];
      final ZFormController form =
          await _ouvrir(tester, voie, illisible, null);
      expect(_vu(tester), '\n');
      expect(form.valueOf('notes'), illisible);
      expect(form.hasUnsavedChanges.value, isFalse);
      _quill(tester).document.insert(0, 'neuf');
      await tester.pumpAndSettle();
      expect(form.valueOf('notes'), <Map<String, dynamic>>[
        <String, dynamic>{'insert': 'neuf\n'},
      ]);
    });
  }

  testWidgets('un widget d’hôte qui ne transmet pas `normalizeValue` reçoit la '
      'conversion par `onChanged`', (WidgetTester tester) async {
    Object? ecrit;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ZMarkdownField.fromContext(
          ctx: ZFieldWidgetContext(
              field: _notes, value: 'texte', onChanged: (Object? v) => ecrit = v),
          mode: ZMarkdownFieldMode.inline,
          codec: const ZMarkdownCodec(),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    expect(ecrit, isA<List<Object?>>());
  });

  testWidgets('le lecteur montre aussi un Delta sans saut final',
      (WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: Scaffold(body: ZMarkdownReader(value: sansSaut))));
    await tester.pumpAndSettle();
    expect(find.text('un', findRichText: true), findsOneWidget);
    expect(find.text('deux', findRichText: true), findsOneWidget);
  });
}
