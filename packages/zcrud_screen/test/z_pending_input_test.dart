/// Enregistrer envoie ce qui est affiché, et fermer ne le perd pas en silence :
/// une étiquette tapée et pas encore ajoutée est à l'écran, donc elle compte. Ce
/// qui est illisible retient l'enregistrement.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_screen/zcrud_screen.dart';
import 'package:zcrud_ui_kit/zcrud_ui_kit.dart' show ZDiscardChangesGuard;

import 'support/fixtures.dart';

const ZFieldSpec _mots = ZFieldSpec(
    name: 'mots', type: EditionFieldType.tags, label: 'Mots');

final Finder _saisie = find.descendant(
    of: find.byType(ZTagsFieldWidget), matching: find.byType(EditableText));

final Finder _nombre = find.descendant(
    of: find.byType(ZNumberFieldWidget), matching: find.byType(EditableText));

/// Registre d'un article portant des étiquettes ; chaque map remise au décodage
/// est retenue dans [decodees].
ZcrudRegistry _registre(List<Map<String, dynamic>> decodees) =>
    ZcrudRegistry()
      ..register<Item>(
        'item',
        fromMap: (Map<String, dynamic> map) {
          decodees.add(map);
          return Item(id: map['id'] as String?, name: '${map['name']}');
        },
        toMap: (Item item) =>
            <String, dynamic>{'id': item.id, 'name': item.name},
        fieldSpecs: const <ZFieldSpec>[...itemSpecs, _mots],
      );

void main() {
  testWidgets('ZFormOnlyController : la soumission écrit la saisie en attente, '
      'les lectures non', (WidgetTester tester) async {
    final ZFormOnlyController form =
        ZFormOnlyController(fields: const <ZFieldSpec>[_mots]);
    addTearDown(form.dispose);
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ZFormOnly(controller: form))));
    await tester.enterText(_saisie, 'mer');
    expect(form.isDirty.value, isFalse);
    expect(form.hasUnsavedChanges.value, isTrue);
    expect(form.isValid, isTrue);
    expect(form.values['mots'], isNull);
    expect(form.submit()!['mots'], <String>['mer']);
    expect(form.isDirty.value, isTrue);
  });

  testWidgets('ZFormOnlyController : un nombre illisible retient la soumission',
      (WidgetTester tester) async {
    final ZFormOnlyController form = ZFormOnlyController(
      fields: const <ZFieldSpec>[
        ZFieldSpec(name: 'n', type: EditionFieldType.number),
      ],
    );
    addTearDown(form.dispose);
    await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: ZFormOnly(controller: form))));
    expect(form.isValid, isTrue);
    await tester.enterText(_nombre, '1.2.3');
    expect(form.validate(), <String, String>{'n': 'Invalid number'});
    expect(form.submit(), isNull);
    await tester.pump();
    expect(find.text('Invalid number'), findsOneWidget);
    await tester.enterText(_nombre, '12');
    expect(form.submit(), containsPair('n', 12));
  });

  group('presentFormEdition', () {
    Map<String, dynamic>? rendu;
    late int demandes;
    late bool reponse;

    Future<void> ouvrir(WidgetTester tester) async {
      rendu = null;
      demandes = 0;
      reponse = false;
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(500, 900);
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (BuildContext context) => TextButton(
              onPressed: () async {
                rendu = await presentFormEdition(
                  context,
                  fields: const <ZFieldSpec>[_mots],
                  title: 'EN-TETE',
                  submitLabel: 'Enregistrer',
                  onConfirmDiscard: () async {
                    demandes++;
                    return reponse;
                  },
                );
              },
              child: const Text('ouvrir'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('ouvrir'));
      await tester.pumpAndSettle();
      await tester.enterText(_saisie, 'mer');
      await tester.pump();
    }

    testWidgets('« Enregistrer » rend l’étiquette tapée',
        (WidgetTester tester) async {
      await ouvrir(tester);
      await tester.tap(find.text('Enregistrer'));
      await tester.pumpAndSettle();
      expect(rendu!['mots'], <String>['mer']);
      expect(demandes, 0);
    });

    for (final MapEntry<String, Future<void> Function(WidgetTester)> geste
        in <String, Future<void> Function(WidgetTester)>{
      'glissement': (WidgetTester t) =>
          t.fling(find.text('EN-TETE'), const Offset(0, 500), 2500),
      'voile': (WidgetTester t) => t.tapAt(const Offset(250, 20)),
      'retour système': (WidgetTester t) async {
        await t.binding.handlePopRoute();
      },
    }.entries) {
      testWidgets('fermer par ${geste.key} : refuser garde le texte, accepter '
          'ferme', (WidgetTester tester) async {
        await ouvrir(tester);
        await geste.value(tester);
        await tester.pumpAndSettle();
        expect(demandes, 1);
        expect(tester.widget<EditableText>(_saisie).controller.text, 'mer');
        reponse = true;
        await geste.value(tester);
        await tester.pumpAndSettle();
        expect(demandes, 2);
        expect(find.text('EN-TETE'), findsNothing);
        expect(rendu, isNull);
      });
    }
  });

  testWidgets('ZCrudScreen : « Enregistrer » écrit l’étiquette tapée',
      (WidgetTester tester) async {
    final FakeItemRepo depot = FakeItemRepo(const <Item>[]);
    addTearDown(depot.dispose);
    final List<Map<String, dynamic>> decodees = <Map<String, dynamic>>[];
    await pumpScreen(
      tester,
      ZCrudScreen<Item>(
        title: 'Articles',
        source: ZCrudSource<Item>.repository(depot),
        registry: _registre(decodees),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('zCrudCreate')));
    await tester.pumpAndSettle();
    await tester.enterText(_saisie, 'mer');
    await tester.tap(find.byKey(const ValueKey<String>('zCrudFormSave')));
    await tester.pumpAndSettle();
    expect(depot.saved, hasLength(1));
    expect(decodees.last['mots'], <String>['mer']);
  });

  testWidgets('ZCrudScreen : un entier trop grand retient « Enregistrer », et '
      'le champ dit pourquoi', (WidgetTester tester) async {
    final FakeItemRepo depot = FakeItemRepo(const <Item>[]);
    addTearDown(depot.dispose);
    await pumpScreen(
      tester,
      ZCrudScreen<Item>(
        title: 'Articles',
        source: ZCrudSource<Item>.repository(depot),
        registry: buildItemRegistry(),
      ),
    );
    await tester.tap(find.byKey(const ValueKey<String>('zCrudCreate')));
    await tester.pumpAndSettle();
    await tester.enterText(_nombre, '9' * 25);
    final Finder enregistrer =
        find.byKey(const ValueKey<String>('zCrudFormSave'));
    await tester.tap(enregistrer);
    await tester.pumpAndSettle();
    expect(depot.saved, isEmpty);
    expect(find.text('Invalid number'), findsOneWidget);
    await tester.enterText(_nombre, '9');
    await tester.tap(enregistrer);
    await tester.pumpAndSettle();
    expect(depot.saved.single.qty, 9);
  });

  testWidgets('ZDiscardChangesGuard sur hasUnsavedChanges : une étiquette tapée '
      'ne part pas sans question', (WidgetTester tester) async {
    final ZFormController form = ZFormController();
    addTearDown(form.dispose);
    await tester
        .pumpWidget(const MaterialApp(home: Scaffold(body: Text('ACCUEIL'))));
    Navigator.of(tester.element(find.text('ACCUEIL')))
        .push(MaterialPageRoute<void>(
      builder: (_) => Scaffold(
        body: ZDiscardChangesGuard(
          isDirty: form.hasUnsavedChanges,
          child: DynamicEdition(
              controller: form, fields: const <ZFieldSpec>[_mots]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
    await tester.enterText(_saisie, 'mer');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text(ZDiscardChangesGuard.defaultTitle), findsOneWidget);
  });
}
