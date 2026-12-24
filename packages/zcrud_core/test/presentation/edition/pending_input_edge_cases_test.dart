// Saisies affichées et pas encore écrites, dans les situations où elles se
// perdaient encore : le focus part vers une question, la ligne est glissée, le
// champ est masqué ou verrouillé, la tranche change juste avant l'enregistrement.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '_pending_input_harness.dart';

/// Une vraie boîte de dialogue : elle prend le focus, contrairement à une
/// question qui répond toute seule.
class _VraiDialogue extends Question {
  _VraiDialogue(this.tester);
  final WidgetTester tester;

  @override
  Future<bool> call() async {
    demandes++;
    return await showDialog<bool>(
          context: tester.element(find.text('ACCUEIL', skipOffstage: false)),
          builder: (BuildContext c) => AlertDialog(
            content: const Text('Abandonner ?'),
            actions: <Widget>[
              TextButton(
                onPressed: () => Navigator.of(c).pop(false),
                child: const Text('CONTINUER'),
              ),
            ],
          ),
        ) ??
        false;
  }
}

const ZFieldSpec _montant = ZFieldSpec(
    name: 'montant', type: EditionFieldType.number, label: 'Montant');
const ZFieldSpec _note =
    ZFieldSpec(name: 'note', type: EditionFieldType.text, label: 'Note');
const ZFieldSpec _mots =
    ZFieldSpec(name: 'mots', type: EditionFieldType.tags, label: 'Mots');

Finder get _ajout => find.descendant(
    of: find.byType(ZTagsFieldWidget), matching: find.byType(TextField));

String _lu(WidgetTester tester, Finder champ) =>
    tester.widget<TextField>(champ).controller!.text;

void main() {
  group('nombre illisible', () {
    testWidgets('refuser d’abandonner dans un vrai dialogue garde le texte',
        (WidgetTester tester) async {
      final _VraiDialogue question = _VraiDialogue(tester);
      final ZFormController form = await ouvrirFeuille(tester, question,
          champs: const <ZFieldSpec>[_montant],
          valeurs: const <String, Object?>{'montant': 5});
      await tester.enterText(find.byType(TextField), '1.2.3');
      await tester.pump();
      await retourSysteme(tester);
      await tester.pumpAndSettle();
      expect(question.demandes, 1);
      await tester.tap(find.text('CONTINUER'));
      await tester.pumpAndSettle();
      expect(_lu(tester, find.byType(TextField)), '1.2.3');
      expect(form.pendingInputNames, <String>['montant']);
    });

    testWidgets('passer au champ suivant l’efface toujours',
        (WidgetTester tester) async {
      final ZFormController form = await ouvrirFeuille(tester, Question(),
          champs: const <ZFieldSpec>[_montant, _note],
          valeurs: const <String, Object?>{'montant': 5, 'note': ''});
      await tester.enterText(find.byType(TextField).first, '1.2.3');
      await tester.pump();
      await tester.tap(find.byType(TextField).last);
      await tester.pumpAndSettle();
      expect(_lu(tester, find.byType(TextField).first), isEmpty);
      expect(form.hasPendingInput.value, isFalse);
    });
  });

  group('glisser une ligne de sous-liste', () {
    const ZFieldSpec lignes = ZFieldSpec(
      name: 'lignes',
      type: EditionFieldType.subItems,
      label: 'Lignes',
      config: ZSubListConfig(
        itemFields: <ZFieldSpec>[_mots],
        displayMode: ZSubListDisplayMode.inline,
      ),
    );

    for (final (String cas, int tapee) in <(String, int)>[
      ('la ligne glissée', 0),
      ('la ligne survolée', 1),
    ]) {
      testWidgets('$cas garde l’étiquette tapée', (WidgetTester tester) async {
        final ZFormController form = await ouvrirFeuille(tester, Question(),
            champs: const <ZFieldSpec>[lignes],
            valeurs: <String, Object?>{
              'lignes': <Map<String, dynamic>>[
                <String, dynamic>{'mots': <String>['A']},
                <String, dynamic>{'mots': <String>['B']},
              ],
            });
        await tester.enterText(_ajout.at(tapee), 'urgent');
        await tester.pump();
        final Finder poignees = find.byIcon(Icons.drag_indicator_rounded);
        expect(poignees, findsNWidgets(2));
        final TestGesture geste =
            await tester.startGesture(tester.getCenter(poignees.first));
        await tester.pump(const Duration(milliseconds: 50));
        await geste.moveBy(const Offset(0, 30));
        await tester.pump();
        await geste.moveTo(tester.getCenter(poignees.last));
        await tester.pump();
        await tester.pump();
        await geste.up();
        await tester.pumpAndSettle();
        expect(
          tester
              .widgetList<TextField>(_ajout)
              .map((TextField t) => t.controller!.text),
          contains('urgent'),
        );
        expect(form.pendingInputNames, <String>['lignes']);
        final Map<String, Object?>? envoi =
            await enregistrer(form, const <ZFieldSpec>[lignes]);
        expect('${envoi?['lignes']}', contains('urgent'));
      });
    }
  });

  group('étiquette tapée', () {
    testWidgets('l’hôte pose la tranche puis enregistre aussitôt : sa valeur '
        'part, avec l’étiquette', (WidgetTester tester) async {
      final ZFormController form = await ouvrirFeuille(tester, Question(),
          champs: const <ZFieldSpec>[_mots],
          valeurs: const <String, Object?>{
            'mots': <String>['ancien'],
          });
      await tester.enterText(_ajout, 'urgent');
      await tester.pump();
      form.setValue('mots', <String>['ancien', 'imposé']);
      final Map<String, Object?>? envoi =
          await enregistrer(form, const <ZFieldSpec>[_mots]);
      expect(envoi?['mots'], <String>['ancien', 'imposé', 'urgent']);
    });

    testWidgets('deux montages du même champ : les deux étiquettes partent',
        (WidgetTester tester) async {
      final ZFormController form = ZFormController();
      addTearDown(form.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: <Widget>[
            ZFieldWidget(controller: form, field: _mots),
            ZFieldWidget(controller: form, field: _mots),
          ]),
        ),
      ));
      await tester.enterText(_ajout.first, 'mer');
      await tester.enterText(_ajout.last, 'terre');
      form.commitPendingInputs();
      expect(form.valueOf('mots'), <String>['mer', 'terre']);
    });

    testWidgets('champ verrouillé entre-temps : rien n’y est écrit',
        (WidgetTester tester) async {
      final List<ZFieldSpec> champs = <ZFieldSpec>[
        const ZFieldSpec(name: 'mode', type: EditionFieldType.text),
        ZFieldSpec(
          name: 'mots',
          type: EditionFieldType.tags,
          derivedFrom: ZDerivation(
            sources: const <String>['mode'],
            overwrite: ZDerivationOverwrite.always,
            readOnly: (Map<String, Object?> v) => v['mode'] == 'verrou',
          ),
        ),
      ];
      final ZFormController form = await ouvrirFeuille(tester, Question(),
          champs: champs,
          valeurs: const <String, Object?>{'mode': '', 'mots': null});
      await tester.enterText(_ajout, 'urgent');
      form.setValue('mode', 'verrou');
      await tester.pumpAndSettle();
      expect(_ajout, findsNothing);
      expect((await enregistrer(form, champs))?['mots'], isNull);
      expect(form.hasPendingInput.value, isFalse);
    });

    testWidgets('champ masqué par une condition puis réaffiché : elle est là',
        (WidgetTester tester) async {
      final ZFormController form = await ouvrirFeuille(tester, Question(),
          champs: const <ZFieldSpec>[
            ZFieldSpec(name: 'avec', type: EditionFieldType.boolean),
            ZFieldSpec(
              name: 'mots',
              type: EditionFieldType.tags,
              condition: ZCondition.equals('avec', true),
            ),
          ],
          valeurs: const <String, Object?>{'avec': true, 'mots': null});
      await tester.enterText(_ajout, 'urgent');
      await tester.pump();
      form.setValue('avec', false);
      await tester.pumpAndSettle();
      expect(_ajout, findsNothing);
      expect(form.hasUnsavedChanges.value, isTrue);
      form.setValue('avec', true);
      await tester.pumpAndSettle();
      expect(form.valueOf('mots'), <String>['urgent']);
      expect(find.text('urgent'), findsOneWidget);
    });

    testWidgets('retirée de la page pendant que l’hôte affiche la liste : elle '
        's’y ajoute sans rien lever', (WidgetTester tester) async {
      final ZFormController form = ZFormController();
      addTearDown(form.dispose);
      Widget page({required bool avec}) => MaterialApp(
            home: Scaffold(
              body: Column(children: <Widget>[
                ValueListenableBuilder<Object?>(
                  valueListenable: form.fieldListenable('mots'),
                  builder: (_, Object? v, _) => Text('LISTE $v'),
                ),
                if (avec) ZFieldWidget(controller: form, field: _mots),
              ]),
            ),
          );
      await tester.pumpWidget(page(avec: true));
      await tester.enterText(_ajout, 'urgent');
      await tester.pumpWidget(page(avec: false));
      expect(tester.takeException(), isNull);
      await tester.pump();
      expect(find.text('LISTE [urgent]'), findsOneWidget);
    });

    testWidgets('un hôte qui garde le signal après le démontage peut encore s’en '
        'servir', (WidgetTester tester) async {
      ZPendingInput? garde;
      List<String>? ecrites;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ZTagsFieldWidget(
            field: _mots,
            value: null,
            onChanged: (List<String> v) => ecrites = v,
            setPendingInput: (ZPendingInput? signal) => garde = signal,
          ),
        ),
      ));
      await tester.enterText(_ajout, 'urgent');
      final ZPendingInput signal = garde!;
      await tester.pumpWidget(const SizedBox());
      expect(signal.commit, returnsNormally);
      expect(ecrites, <String>['urgent']);
      expect(signal.discard, returnsNormally);
    });
  });

  testWidgets('un widget d’hôte qui signale après son démontage ne laisse pas '
      'un signal que personne ne retirera', (WidgetTester tester) async {
    final ZFormController form = ZFormController();
    addTearDown(form.dispose);
    late ZFieldWidgetContext garde;
    final ZWidgetRegistry registre = ZWidgetRegistry()
      ..register(EditionFieldType.custom.name, (_, ZFieldWidgetContext ctx) {
        garde = ctx;
        return const SizedBox();
      });
    Widget page(bool avec) => MaterialApp(
          home: ZcrudScope(
            widgetRegistry: registre,
            child: Scaffold(
              body: avec
                  ? ZFieldWidget(
                      controller: form,
                      field: const ZFieldSpec(
                          name: 'note', type: EditionFieldType.custom))
                  : const SizedBox(),
            ),
          ),
        );
    await tester.pumpWidget(page(true));
    await tester.pumpWidget(page(false));
    garde.setPendingInput!(const ZPendingInput());
    await tester.pump();
    expect(form.hasUnsavedChanges.value, isFalse);
  });
}
