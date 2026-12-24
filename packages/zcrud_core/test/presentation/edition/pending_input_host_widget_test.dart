// Saisies en attente d'un widget d'édition PROPRE À L'HÔTE, et leur sort quand
// le champ change d'étape, de section, de formulaire, ou disparaît.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '_pending_input_harness.dart';

/// Champ d'hôte qui n'écrit qu'à la demande : son texte reste en attente.
class _Differe extends StatefulWidget {
  const _Differe(this.ctx);

  final ZFieldWidgetContext ctx;

  @override
  State<_Differe> createState() => _DiffereState();
}

class _DiffereState extends State<_Differe> {
  late final TextEditingController _texte =
      TextEditingController(text: _ecrit);

  String get _ecrit => '${widget.ctx.value ?? ''}';

  void _surFrappe(String texte) => widget.ctx.setPendingInput?.call(
        texte == _ecrit
            ? null
            : ZPendingInput(
                commit: () {
                  widget.ctx.onChanged(_texte.text);
                  widget.ctx.setPendingInput?.call(null);
                },
                discard: () {
                  _texte.text = '${widget.ctx.liveValue ?? ''}';
                  widget.ctx.setPendingInput?.call(null);
                },
              ),
      );

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      TextField(controller: _texte, onChanged: _surFrappe);
}

/// Champ d'hôte qui signale pendant sa construction et depuis `dispose`.
class _Bavard extends StatefulWidget {
  const _Bavard(this.ctx);

  final ZFieldWidgetContext ctx;

  @override
  State<_Bavard> createState() => _BavardState();
}

class _BavardState extends State<_Bavard> {
  @override
  void initState() {
    super.initState();
    widget.ctx.setPendingInput?.call(const ZPendingInput.invalid('incomplet'));
  }

  @override
  void dispose() {
    final ZFieldWidgetContext ctx = widget.ctx;
    zRunOutsideBuild(() => ctx.onChanged('au démontage'));
    ctx.setPendingInput?.call(null);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Text('BAVARD');
}

const ZFieldSpec _note = ZFieldSpec(
    name: 'note', type: EditionFieldType.custom, label: 'Note');

const ZFieldSpec _mots = ZFieldSpec(
  name: 'mots',
  type: EditionFieldType.tags,
  label: 'Mots-clés',
  validators: <ZValidatorSpec>[ZValidatorSpec.required()],
);

const ZFieldSpec _autre =
    ZFieldSpec(name: 'autre', type: EditionFieldType.text, label: 'Autre');

ZWidgetRegistry _registre([ZFieldWidgetBuilder? champ]) => ZWidgetRegistry()
  ..register(EditionFieldType.custom.name, champ ?? (_, ctx) => _Differe(ctx))
  ..register(EditionFieldType.boolean.name, (_, ctx) => _Differe(ctx))
  ..register('libre', (_, ctx) => _Differe(ctx));

Finder get _saisie => find.descendant(
    of: find.byType(_Differe), matching: find.byType(TextField));

Finder get _ajout => find.descendant(
    of: find.byType(ZTagsFieldWidget), matching: find.byType(TextField));

String _lu(WidgetTester tester, Finder champ) =>
    tester.widget<TextField>(champ).controller!.text;

/// Monte [corps] sous le scope d'un formulaire.
Future<void> _monter(WidgetTester tester, Widget corps,
        {ZWidgetRegistry? registre}) =>
    tester.pumpWidget(ZcrudScope(
      widgetRegistry: registre ?? _registre(),
      child: MaterialApp(home: Scaffold(body: corps)),
    ));

void main() {
  group('un widget d’hôte signale sa saisie', () {
    final Map<String, ZFieldSpec> voies = <String, ZFieldSpec>{
      'champ servi par registre': _note,
      'booléen servi par registre': const ZFieldSpec(
          name: 'note', type: EditionFieldType.boolean, label: 'Note'),
      'widget libre': const ZFieldSpec(
        name: 'note',
        type: EditionFieldType.widget,
        widgetKind: 'libre',
        label: 'Note',
      ),
    };
    for (final MapEntry<String, ZFieldSpec> voie in voies.entries) {
      testWidgets('${voie.key} : fermeture gardée, puis enregistrement',
          (WidgetTester tester) async {
        final Question question = Question();
        final ZFormController form = await ouvrirFeuille(tester, question,
            champs: <ZFieldSpec>[voie.value], registre: _registre());
        await tester.enterText(_saisie, 'tapé');
        expect(form.pendingInputNames, <String>['note']);
        await tester.pump();
        await retourSysteme(tester);
        await reposer(tester);
        expect(question.demandes, 1);
        expect(_lu(tester, _saisie), 'tapé');
        final Map<String, Object?>? envoi =
            await enregistrer(form, <ZFieldSpec>[voie.value]);
        expect(envoi?['note'], 'tapé');
        expect(form.hasUnsavedChanges.value, isFalse);
      });
    }

    testWidgets('reset() rend au champ la valeur écrite',
        (WidgetTester tester) async {
      final ZFormController form = await ouvrirFeuille(tester, Question(),
          champs: const <ZFieldSpec>[_note],
          valeurs: const <String, Object?>{'note': 'écrit'},
          registre: _registre());
      await tester.enterText(_saisie, 'tapé');
      form.commitPendingInputs();
      await tester.pump();
      await tester.enterText(_saisie, 'tapé encore');
      form.reset();
      expect(_lu(tester, _saisie), 'écrit',
          reason: 'la valeur restaurée, avant même que le champ se reconstruise');
      await tester.pump();
      expect(_lu(tester, _saisie), 'écrit');
      expect(form.hasUnsavedChanges.value, isFalse);
    });

    test('hors d’un formulaire, la valeur du moment est celle reçue', () {
      final ZFieldWidgetContext ctx =
          ZFieldWidgetContext(field: _note, value: 'reçue', onChanged: (_) {});
      expect(ctx.liveValue, 'reçue');
    });

    testWidgets('un ornement ne peut ni écrire ni signaler',
        (WidgetTester tester) async {
      ZFieldWidgetContext? recu;
      final ZFormController form = ZFormController();
      addTearDown(form.dispose);
      await _monter(
        tester,
        ZFieldWidget(
          controller: form,
          field: const ZFieldSpec(
            name: 'texte',
            type: EditionFieldType.text,
            suffix: ZFieldAdornment.widget('suffixe'),
          ),
        ),
        registre: ZWidgetRegistry()
          ..register('suffixe', (_, ctx) {
            recu = ctx;
            return const Text('SUFFIXE');
          }),
      );
      expect(find.text('SUFFIXE'), findsOneWidget);
      expect(recu!.setPendingInput, isNull);
      expect(recu!.normalizeValue, isNull);
    });
  });

  group('hors formulaire', () {
    testWidgets('sans rappel, le widget d’hôte et l’éditeur d’étiquettes se '
        'taisent', (WidgetTester tester) async {
      List<String>? ecrites;
      await _monter(
        tester,
        Column(children: <Widget>[
          _Differe(ZFieldWidgetContext(
              field: _note, value: null, onChanged: (_) {})),
          ZTagsFieldWidget(
            field: _mots,
            value: null,
            onChanged: (List<String> v) => ecrites = v,
          ),
        ]),
      );
      await tester.enterText(_saisie, 'tapé');
      await tester.enterText(_ajout, 'urgent');
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
      expect(ecrites, isNull);
    });
  });

  group('pendant une construction', () {
    testWidgets('signaler dans initState et dispose, sous une garde montée, ne '
        'lève rien', (WidgetTester tester) async {
      final ZFormController form = await ouvrirFeuille(
        tester,
        Question(),
        champs: const <ZFieldSpec>[
          ZFieldSpec(
            name: 'note',
            type: EditionFieldType.custom,
            condition: ZCondition.equals('montrer', true),
          ),
        ],
        valeurs: const <String, Object?>{'note': null, 'montrer': false},
        registre: _registre((_, ctx) => _Bavard(ctx)),
      );
      final List<bool> bascules = <bool>[];
      form.setValue('montrer', true);
      await tester.pump();
      await tester.pump();
      expect(find.text('BAVARD'), findsOneWidget);
      expect(form.pendingInputNames, <String>['note']);
      form.hasUnsavedChanges
          .addListener(() => bascules.add(form.hasUnsavedChanges.value));
      form.setValue('montrer', false);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('BAVARD'), findsNothing);
      expect(form.pendingInputNames, isEmpty);
      expect(form.valueOf('note'), 'au démontage');
      expect(bascules, isEmpty,
          reason: 'écrit d’abord, signal retiré ensuite');
    });

    testWidgets('zRunOutsideBuild : tout de suite hors trame, sinon après elle '
        'et dans l’ordre', (WidgetTester tester) async {
      final List<String> journal = <String>[];
      zRunOutsideBuild(() => journal.add('hors trame'));
      expect(journal, <String>['hors trame']);
      await tester.pumpWidget(Builder(builder: (_) {
        zRunOutsideBuild(() => journal.add('premier'));
        zRunOutsideBuild(() => journal.add('second'));
        journal.add('construction');
        return const SizedBox();
      }));
      expect(journal,
          <String>['hors trame', 'construction', 'premier', 'second']);
    });
  });

  group('le signal suit son champ', () {
    testWidgets('champ démonté : son signal est retiré',
        (WidgetTester tester) async {
      final ZFormController form = ZFormController();
      addTearDown(form.dispose);
      await _monter(tester, ZFieldWidget(controller: form, field: _note));
      await tester.enterText(_saisie, 'tapé');
      expect(form.hasPendingInput.value, isTrue);
      await _monter(tester, const SizedBox());
      expect(form.hasPendingInput.value, isFalse);
    });

    testWidgets('champ rebranché sur un autre formulaire : l’ancien est libéré',
        (WidgetTester tester) async {
      final ZFormController ancien = ZFormController();
      final ZFormController nouveau = ZFormController();
      addTearDown(ancien.dispose);
      addTearDown(nouveau.dispose);
      await _monter(tester, ZFieldWidget(controller: ancien, field: _note));
      await tester.enterText(_saisie, 'tapé');
      await _monter(tester, ZFieldWidget(controller: nouveau, field: _note));
      expect(tester.takeException(), isNull);
      expect(ancien.pendingInputNames, isEmpty);
      expect(nouveau.pendingInputNames, <String>['note']);
    });

    testWidgets('formulaire détruit avant ses champs : aucune erreur',
        (WidgetTester tester) async {
      final ZFormController form = ZFormController(
          initialValues: const <String, Object?>{'note': null});
      await _monter(tester, ZFieldWidget(controller: form, field: _mots));
      await tester.enterText(_ajout, 'urgent');
      form.dispose();
      await tester.pumpWidget(const SizedBox());
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('SM-1 : cent frappes en attente ne reconstruisent que leur champ',
      (WidgetTester tester) async {
    final ZFormController form = ZFormController(
        initialValues: const <String, Object?>{'note': '', 'autre': ''});
    addTearDown(form.dispose);
    int note = 0;
    int autre = 0;
    int formulaire = 0;
    form.addListener(() => formulaire++);
    await _monter(
      tester,
      Column(children: <Widget>[
        ZFieldWidget(controller: form, field: _note, onBuild: () => note++),
        ZFieldWidget(controller: form, field: _autre, onBuild: () => autre++),
      ]),
    );
    final int avantNote = note;
    final int avantAutre = autre;
    final List<bool> bascules = <bool>[];
    form.hasUnsavedChanges
        .addListener(() => bascules.add(form.hasUnsavedChanges.value));
    for (int i = 1; i <= 100; i++) {
      await tester.enterText(_saisie, 'x' * i);
      await tester.pump();
    }
    expect(_lu(tester, _saisie), 'x' * 100);
    expect(note, avantNote, reason: 'signaler ne reconstruit rien');
    expect(autre, avantAutre);
    expect(formulaire, 0);
    expect(bascules, <bool>[true]);
  });

  group('étapes', () {
    Future<ZFormController> assistant(
      WidgetTester tester, {
      ZStepperConfig config = const ZStepperConfig(),
      VoidCallback? fini,
    }) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(900, 1200);
      addTearDown(tester.view.reset);
      final ZFormController form = ZFormController(
          initialValues: const <String, Object?>{'mots': null, 'autre': ''});
      addTearDown(form.dispose);
      await _monter(
        tester,
        ZStepperEdition(
          controller: form,
          fields: const <ZFieldSpec>[_mots, _autre],
          steps: const <ZEditionStep>[
            ZEditionStep(title: 'Un', fields: <String>['mots']),
            ZEditionStep(title: 'Deux', fields: <String>['autre']),
          ],
          config: config,
          onComplete: fini,
          previousLabel: 'PRÉCÉDENT',
          nextLabel: 'SUIVANT',
          finishLabel: 'TERMINER',
        ),
      );
      await tester.pumpAndSettle();
      return form;
    }

    testWidgets('suivant écrit l’étiquette tapée avant de juger l’étape',
        (WidgetTester tester) async {
      final ZFormController form = await assistant(tester);
      await tester.enterText(_ajout, 'urgent');
      await tester.tap(find.text('SUIVANT'));
      await tester.pumpAndSettle();
      expect(find.byType(ZTagsFieldWidget), findsNothing,
          reason: 'requis satisfait : l’étape est franchie');
      expect(form.valueOf('mots'), <String>['urgent']);
    });

    testWidgets('précédent et saut écrivent aussi',
        (WidgetTester tester) async {
      const ZFieldSpec seconds = ZFieldSpec(
          name: 'seconds', type: EditionFieldType.tags, label: 'Seconds');
      final ZFormController form = ZFormController(
          initialValues: const <String, Object?>{'autre': '', 'seconds': null});
      addTearDown(form.dispose);
      await _monter(
        tester,
        ZStepperEdition(
          controller: form,
          fields: const <ZFieldSpec>[_autre, seconds],
          steps: const <ZEditionStep>[
            ZEditionStep(title: 'Un', fields: <String>['autre']),
            ZEditionStep(title: 'Deux', fields: <String>['seconds']),
          ],
          config: ZStepperConfig.accordionVertical,
          previousLabel: 'PRÉCÉDENT',
          nextLabel: 'SUIVANT',
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Deux'));
      await tester.pumpAndSettle();
      await tester.enterText(_ajout, 'saut');
      await tester.tap(find.text('Un'));
      await tester.pumpAndSettle();
      expect(_ajout, findsNothing);
      expect(form.valueOf('seconds'), <String>['saut']);
      await tester.tap(find.text('Deux'));
      await tester.pumpAndSettle();
      await tester.enterText(_ajout, 'retour');
      await tester.ensureVisible(find.text('PRÉCÉDENT'));
      await tester.tap(find.text('PRÉCÉDENT'));
      await tester.pumpAndSettle();
      expect(_ajout, findsNothing);
      expect(form.valueOf('seconds'), <String>['saut', 'retour']);
    });

    testWidgets('terminer écrit, toutes étapes affichées',
        (WidgetTester tester) async {
      Object? lu;
      late final ZFormController form;
      form = await assistant(
        tester,
        config: const ZStepperConfig(showAllSteps: true),
        fini: () => lu = form.valueOf('mots'),
      );
      await tester.enterText(_ajout, 'urgent');
      await tester.ensureVisible(find.text('TERMINER'));
      await tester.tap(find.text('TERMINER'));
      expect(lu, <String>['urgent']);
    });
  });

  group('formulaires imbriqués', () {
    ZFieldSpec lignes({
      ZSubListDisplayMode mode = ZSubListDisplayMode.inline,
      ZCondition? condition,
      List<ZFieldSpec> champs = const <ZFieldSpec>[_note],
    }) =>
        ZFieldSpec(
          name: 'lignes',
          type: EditionFieldType.subItems,
          label: 'Lignes',
          condition: condition,
          config: ZSubListConfig(itemFields: champs, displayMode: mode),
        );
    ZFieldSpec fiche({ZCondition? condition}) => ZFieldSpec(
          name: 'fiche',
          type: EditionFieldType.dynamicItem,
          label: 'Fiche',
          condition: condition,
          config: const ZSubListConfig(itemFields: <ZFieldSpec>[_note]),
        );
    List<Map<String, dynamic>> uneLigne([Object? note]) =>
        <Map<String, dynamic>>[
          <String, dynamic>{'note': note},
        ];

    testWidgets('une saisie écrite au démontage remonte jusqu’au formulaire',
        (WidgetTester tester) async {
      const ZCondition visible = ZCondition.equals('montrer', true);
      final ZFormController form = await ouvrirFeuille(
        tester,
        Question(),
        champs: <ZFieldSpec>[
          lignes(condition: visible),
          fiche(condition: visible),
        ],
        valeurs: <String, Object?>{
          'lignes': uneLigne(),
          'fiche': <String, dynamic>{'note': null},
          'montrer': true,
        },
        registre: _registre((_, ctx) => _Bavard(ctx)),
      );
      expect(find.text('BAVARD'), findsNWidgets(2));
      expect(form.pendingInputNames,
          unorderedEquals(<String>['lignes', 'fiche']));
      form.setValue('montrer', false);
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(find.text('BAVARD'), findsNothing);
      expect(form.valueOf('lignes'), uneLigne('au démontage'));
      expect(form.valueOf('fiche'), <String, dynamic>{'note': 'au démontage'});
      expect(form.pendingInputNames, isEmpty);
    });

    testWidgets('recharger le formulaire l’emporte sur les saisies démontées',
        (WidgetTester tester) async {
      final ZFormController form = await ouvrirFeuille(
        tester,
        Question(),
        champs: <ZFieldSpec>[lignes(), fiche()],
        valeurs: <String, Object?>{
          'lignes': uneLigne(),
          'fiche': <String, dynamic>{'note': null},
        },
        registre: _registre((_, ctx) => _Bavard(ctx)),
      );
      form.reseed(<String, Object?>{
        'lignes': uneLigne('rechargé'),
        'fiche': <String, dynamic>{'note': 'rechargé'},
      });
      await tester.pump();
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(form.valueOf('lignes'), uneLigne('rechargé'));
      expect(form.valueOf('fiche'), <String, dynamic>{'note': 'rechargé'});
      expect(form.isDirty.value, isFalse);
    });

    testWidgets('reset() vide les saisies imbriquées',
        (WidgetTester tester) async {
      final ZFormController form = await ouvrirFeuille(tester, Question(),
          champs: <ZFieldSpec>[lignes()],
          valeurs: <String, Object?>{'lignes': uneLigne('écrit')},
          registre: _registre());
      await tester.enterText(_saisie, 'tapé');
      expect(form.pendingInputNames, <String>['lignes']);
      form.reset();
      await tester.pump();
      expect(_lu(tester, _saisie), 'écrit');
      expect(form.hasUnsavedChanges.value, isFalse);
    });

    testWidgets('une saisie imbriquée illisible n’empêche pas d’écrire l’autre, '
        'et refuse l’enregistrement',
        (WidgetTester tester) async {
      const ZFieldSpec montant = ZFieldSpec(
          name: 'montant', type: EditionFieldType.number, label: 'Montant');
      final ZFormController form = await ouvrirFeuille(tester, Question(),
          champs: <ZFieldSpec>[
            lignes(champs: const <ZFieldSpec>[_note, montant]),
          ],
          valeurs: <String, Object?>{'lignes': uneLigne()},
          registre: _registre());
      await tester.enterText(_saisie, 'tapé');
      await tester.enterText(find.byType(TextField).last, '1.2.3');
      expect(form.commitPendingInputs(), isFalse);
      expect(form.pendingInputErrors.value,
          <String, String>{'lignes': 'Invalid number'});
      expect(form.valueOf('lignes'), <Map<String, dynamic>>[
        <String, dynamic>{'note': 'tapé', 'montant': null},
      ]);
    });

    testWidgets('retirer la ligne ou la fiche retire sa saisie en attente',
        (WidgetTester tester) async {
      final ZFormController form = await ouvrirFeuille(tester, Question(),
          champs: <ZFieldSpec>[lignes(), fiche()],
          valeurs: <String, Object?>{
            'lignes': uneLigne(),
            'fiche': <String, dynamic>{'note': null},
          },
          registre: _registre());
      await tester.enterText(_saisie.first, 'tapé');
      await tester.enterText(_saisie.last, 'tapé');
      expect(form.pendingInputNames, <String>['lignes', 'fiche']);
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.pump();
      expect(form.pendingInputNames, <String>['fiche']);
      await tester.tap(find.byIcon(Icons.clear));
      await tester.pump();
      expect(form.pendingInputNames, isEmpty);
      expect(tester.takeException(), isNull);
    });

    testWidgets('enregistrer le dialogue d’une ligne écrit l’étiquette tapée',
        (WidgetTester tester) async {
      const ZFieldSpec mots = ZFieldSpec(
          name: 'mots', type: EditionFieldType.tags, label: 'Mots-clés');
      final ZFormController form = await ouvrirFeuille(tester, Question(),
          champs: <ZFieldSpec>[
            lignes(
                mode: ZSubListDisplayMode.compact,
                champs: const <ZFieldSpec>[mots]),
          ],
          valeurs: const <String, Object?>{'lignes': null});
      await tester.tap(find.byIcon(Icons.add).first);
      await tester.pumpAndSettle();
      await tester.enterText(_ajout, 'urgent');
      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();
      expect(form.valueOf('lignes'), <Map<String, dynamic>>[
        <String, dynamic>{
          'mots': <String>['urgent'],
        },
      ]);
    });
  });

  testWidgets('replier une section écrit ce qu’elle affiche, et rien d’autre',
      (WidgetTester tester) async {
    const ZFieldSpec ailleurs = ZFieldSpec(
        name: 'ailleurs', type: EditionFieldType.tags, label: 'Ailleurs');
    final ZFormController form = ZFormController();
    addTearDown(form.dispose);
    await _monter(
      tester,
      DynamicEdition(
        controller: form,
        fields: const <ZFieldSpec>[_mots, ailleurs],
        sections: const <ZEditionSection>[
          ZEditionSection(
              title: 'Repliable', fields: <String>['mots'], collapsible: true),
          ZEditionSection(title: 'Autre', fields: <String>['ailleurs']),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(_ajout.first, 'urgent');
    await tester.enterText(_ajout.last, 'en cours');
    await tester.tap(find.text('Repliable'));
    await tester.pumpAndSettle();
    expect(_ajout, findsOneWidget);
    expect(form.valueOf('mots'), <String>['urgent']);
    expect(form.valueOf('ailleurs'), isNull);
    expect(_lu(tester, _ajout), 'en cours');
    expect(form.pendingInputNames, <String>['ailleurs']);
  });
}
