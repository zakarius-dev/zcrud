// Un champ à l'écran dont la saisie ne peut pas être écrite retient
// l'enregistrement, quelle que soit la raison pour laquelle il est affiché ; et
// sa saisie le suit quand la mise en page change autour de lui.
@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const String _illisible = 'Invalid number';

const ZFieldSpec _montant =
    ZFieldSpec(name: 'montant', type: EditionFieldType.number, label: 'Montant');
const ZFieldSpec _note =
    ZFieldSpec(name: 'note', type: EditionFieldType.text, label: 'Note');
const ZFieldSpec _memo =
    ZFieldSpec(name: 'memo', type: EditionFieldType.text, label: 'Mémo');
const ZFieldSpec _avec =
    ZFieldSpec(name: 'avec', type: EditionFieldType.boolean, label: 'Avec');
const ZFieldSpec _detail = ZFieldSpec(
  name: 'detail',
  type: EditionFieldType.text,
  label: 'Détail',
  condition: ZCondition.truthy('avec'),
);

/// [_montant] affiché seulement si [condition] est satisfaite.
ZFieldSpec _montantSi(ZCondition condition, {bool requis = false}) => ZFieldSpec(
      name: 'montant',
      type: EditionFieldType.number,
      label: 'Montant',
      condition: condition,
      validators: <ZValidatorSpec>[
        if (requis) const ZValidatorSpec.required(errorText: 'REQUIS'),
      ],
    );

const ZCondition _siContexte = ZCondition.equals('mode', 'edition',
    source: ZValueSource.context);
const ZCondition _siOuvert = ZCondition.equals('statut', 'ouvert',
    source: ZValueSource.persisted);

class _Store implements ZStepIndexStore {
  int? index;

  @override
  int? loadStepIndex(String? formId) => index;

  @override
  void saveStepIndex(String? formId, int value) => index = value;
}

/// Un formulaire, son bouton, et ce qu'il envoie.
class _Banc {
  _Banc(
    this.champs, {
    Map<String, Object?> valeurs = const <String, Object?>{},
    Map<String, Object?> contexte = const <String, Object?>{},
  }) : form = ZFormController(initialValues: valeurs) {
    envoi = ZEditionSubmitController<void>(
      controller: form,
      fields: champs,
      conditionContext: contexte,
      onSubmit: (Map<String, Object?> v) async {
        envois.add(v);
        return const Right<ZFailure, void>(null);
      },
    );
    addTearDown(form.dispose);
    addTearDown(envoi.dispose);
  }

  final List<ZFieldSpec> champs;
  final ZFormController form;
  final List<Map<String, Object?>> envois = <Map<String, Object?>>[];
  late final ZEditionSubmitController<void> envoi;

  Future<void> monter(WidgetTester tester, Widget corps,
      {Size taille = const Size(900, 1200)}) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = taille;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(ZcrudScope(
      acl: const ZAllowAllAcl(),
      child: MaterialApp(
        home: Scaffold(
          body: Column(children: <Widget>[
            Expanded(child: corps),
            FilledButton(
                onPressed: envoi.submit, child: const Text('ENREGISTRER')),
          ]),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }
}

Finder _saisie(String libelle) => find.widgetWithText(TextField, libelle);

Future<void> _appuyer(WidgetTester tester, String bouton) async {
  await tester.ensureVisible(find.text(bouton));
  await tester.tap(find.text(bouton));
  await tester.pumpAndSettle();
}

Future<void> _basculer(WidgetTester tester) async {
  await tester.tap(find.byType(Switch));
  await tester.pumpAndSettle();
}

/// Tape un nombre illisible, le curseur au milieu.
Future<void> _taper(WidgetTester tester) async {
  await tester.enterText(_saisie('Montant'), '1.2.3');
  tester.widget<TextField>(_saisie('Montant')).controller!.selection =
      const TextSelection.collapsed(offset: 2);
  await tester.pump();
}

/// La saisie est là, telle quelle : texte, curseur et focus.
void _intacte(WidgetTester tester) {
  final EditableText champ = tester.widget<EditableText>(find.descendant(
      of: _saisie('Montant'), matching: find.byType(EditableText)));
  expect(champ.controller.text, '1.2.3');
  expect(champ.controller.selection.baseOffset, 2);
  expect(champ.focusNode.hasFocus, isTrue);
}

/// L'enregistrement s'arrête, puis passe une fois le nombre corrigé.
Future<void> _retenu(WidgetTester tester, _Banc banc) async {
  await _appuyer(tester, 'ENREGISTRER');
  expect(banc.envois, isEmpty);
  expect(find.text(_illisible), findsOneWidget);
  await tester.enterText(_saisie('Montant'), '7');
  await _appuyer(tester, 'ENREGISTRER');
  expect(banc.envois.single['montant'], 7);
}

void main() {
  group('affiché par une condition', () {
    testWidgets('de contexte : retenu, même si l’envoi ignore ce contexte',
        (WidgetTester tester) async {
      final _Banc banc = _Banc(<ZFieldSpec>[_montantSi(_siContexte)],
          valeurs: const <String, Object?>{'montant': 5});
      await banc.monter(
        tester,
        DynamicEdition(
          controller: banc.form,
          fields: banc.champs,
          conditionContext: const <String, Object?>{'mode': 'edition'},
        ),
      );
      await _taper(tester);
      await _retenu(tester, banc);
    });

    testWidgets('sur la valeur enregistrée : retenu',
        (WidgetTester tester) async {
      final _Banc banc = _Banc(<ZFieldSpec>[_montantSi(_siOuvert)],
          valeurs: const <String, Object?>{'montant': 5, 'statut': 'ouvert'});
      await banc.monter(tester,
          DynamicEdition(controller: banc.form, fields: banc.champs));
      await _taper(tester);
      await _retenu(tester, banc);
      expect(
        zNormalizeFormValues(fields: banc.champs, controller: banc.form),
        <String, Object?>{'montant': 7},
      );
    });

    for (final (String nom, ZCondition condition) in <(String, ZCondition)>[
      ('de contexte', _siContexte),
      ('sur la valeur enregistrée', _siOuvert),
    ]) {
      testWidgets('$nom : ses validateurs jouent à l’enregistrement',
          (WidgetTester tester) async {
        const Map<String, Object?> contexte = <String, Object?>{
          'mode': 'edition'
        };
        final _Banc banc = _Banc(
          <ZFieldSpec>[_montantSi(condition, requis: true)],
          valeurs: const <String, Object?>{'montant': null, 'statut': 'ouvert'},
          contexte: contexte,
        );
        await banc.monter(
          tester,
          DynamicEdition(
            controller: banc.form,
            fields: banc.champs,
            conditionContext: contexte,
          ),
        );
        await _appuyer(tester, 'ENREGISTRER');
        expect(banc.envois, isEmpty);
        expect(find.text('REQUIS'), findsOneWidget);
      });
    }

    testWidgets('fausse sur la valeur enregistrée : rien à l’écran, rien à '
        'valider', (WidgetTester tester) async {
      final _Banc banc = _Banc(
        <ZFieldSpec>[
          _montantSi(const ZCondition.not(_siOuvert), requis: true),
          _note,
        ],
        valeurs: const <String, Object?>{'statut': 'ouvert'},
      );
      await banc.monter(tester,
          DynamicEdition(controller: banc.form, fields: banc.champs));
      expect(_saisie('Montant'), findsNothing);
      await _appuyer(tester, 'ENREGISTRER');
      expect(banc.envois, hasLength(1));
    });
  });

  group('assistant', () {
    late int finis;
    setUp(() => finis = 0);

    ZStepperEdition assistant(
      _Banc banc,
      List<ZEditionStep> etapes, {
      ZStepperConfig config = const ZStepperConfig(),
      ZStepIndexStore? store,
    }) =>
        ZStepperEdition(
          controller: banc.form,
          fields: banc.champs,
          steps: etapes,
          config: config,
          stepStore: store,
          formId: store == null ? null : 'f',
          onComplete: () => finis++,
          previousLabel: 'PRÉCÉDENT',
          nextLabel: 'SUIVANT',
          finishLabel: 'TERMINER',
        );

    const List<ZEditionStep> deuxEtapes = <ZEditionStep>[
      ZEditionStep(title: 'Un', fields: <String>['montant']),
      ZEditionStep(title: 'Deux', fields: <String>['note']),
    ];

    testWidgets('condition sur la valeur enregistrée : « Suivant » attend',
        (WidgetTester tester) async {
      final _Banc banc = _Banc(<ZFieldSpec>[_montantSi(_siOuvert), _note],
          valeurs: const <String, Object?>{'statut': 'ouvert'});
      await banc.monter(tester, assistant(banc, deuxEtapes));
      expect(tester.takeException(), isNull);
      await _taper(tester);
      await _appuyer(tester, 'SUIVANT');
      expect(find.text(_illisible), findsOneWidget);
      expect(_saisie('Note'), findsNothing);
      await tester.enterText(_saisie('Montant'), '1');
      await _appuyer(tester, 'SUIVANT');
      expect(_saisie('Note'), findsOneWidget);
    });

    for (final ZStepsDisplay affichage in ZStepsDisplay.values) {
      testWidgets('un rechargement réévalue ces conditions (${affichage.name})',
          (WidgetTester tester) async {
        final _Banc banc = _Banc(<ZFieldSpec>[_montantSi(_siOuvert), _note],
            valeurs: const <String, Object?>{'statut': 'clos'});
        await banc.monter(
            tester,
            assistant(banc, deuxEtapes,
                config: ZStepperConfig(stepsDisplay: affichage)));
        expect(_saisie('Montant'), findsNothing);
        banc.form.reseed(const <String, Object?>{'statut': 'ouvert'});
        await tester.pumpAndSettle();
        expect(_saisie('Montant'), findsOneWidget);
      });
    }

    for (final ZStepsDisplay affichage in <ZStepsDisplay>[
      ZStepsDisplay.paged,
      ZStepsDisplay.accordion,
    ]) {
      testWidgets('une étape qui disparaît avant la sienne ne lui prend rien '
          '(${affichage.name})', (WidgetTester tester) async {
        final _Store store = _Store();
        final _Banc banc = _Banc(const <ZFieldSpec>[_note, _avec, _montant],
            valeurs: const <String, Object?>{'avec': true});
        await banc.monter(
          tester,
          assistant(
            banc,
            const <ZEditionStep>[
              ZEditionStep(
                  title: 'Un',
                  fields: <String>['note'],
                  condition: ZCondition.truthy('avec')),
              ZEditionStep(title: 'Deux', fields: <String>['avec', 'montant']),
              ZEditionStep(title: 'Trois', fields: <String>[]),
            ],
            config: ZStepperConfig(stepsDisplay: affichage),
            store: store,
          ),
        );
        await _appuyer(tester, 'SUIVANT');
        await _taper(tester);
        await _basculer(tester);
        _intacte(tester);
        expect(store.index, 0, reason: 'la reprise retrouve cette étape');
        await _basculer(tester);
        _intacte(tester);
        expect(store.index, 1);
        await _retenu(tester, banc);
      });
    }

    testWidgets('… ni à une sous-étape', (WidgetTester tester) async {
      final _Banc banc = _Banc(
          const <ZFieldSpec>[_note, _avec, _memo, _montant],
          valeurs: const <String, Object?>{'avec': true});
      await banc.monter(
        tester,
        assistant(banc, const <ZEditionStep>[
          ZEditionStep(
              title: 'Un',
              fields: <String>['note'],
              condition: ZCondition.truthy('avec')),
          ZEditionStep(
            title: 'Deux',
            fields: <String>['avec'],
            nestedSteps: <ZEditionStep>[
              ZEditionStep(title: 'Deux A', fields: <String>['memo']),
              ZEditionStep(title: 'Deux B', fields: <String>['montant']),
            ],
          ),
        ]),
      );
      await _appuyer(tester, 'SUIVANT');
      await tester.tap(find.text('SUIVANT').first);
      await tester.pumpAndSettle();
      await _taper(tester);
      await _basculer(tester);
      _intacte(tester);
      await _basculer(tester);
      _intacte(tester);
      await _retenu(tester, banc);

      // Sans « Un », la sous-étape précédente montre toujours ses champs.
      await _basculer(tester);
      await tester.tap(find.text('PRÉCÉDENT').first);
      await tester.pumpAndSettle();
      expect(_saisie('Mémo'), findsOneWidget);
      expect(_saisie('Montant'), findsNothing);
    });

    for (final (String nom, ZStepperConfig apres)
        in const <(String, ZStepperConfig)>[
      (
        'indicateur sur le côté',
        ZStepperConfig(indicatorPosition: ZStepIndicatorPosition.start)
      ),
      ('accordéon', ZStepperConfig(stepsDisplay: ZStepsDisplay.accordion)),
      ('tout affiché', ZStepperConfig(showAllSteps: true)),
    ]) {
      testWidgets('changer de présentation garde la saisie ($nom)',
          (WidgetTester tester) async {
        final _Banc banc = _Banc(const <ZFieldSpec>[_montant, _note]);
        await banc.monter(tester, assistant(banc, deuxEtapes));
        await _taper(tester);
        await banc.monter(tester, assistant(banc, deuxEtapes, config: apres));
        _intacte(tester);
        await banc.monter(tester, assistant(banc, deuxEtapes));
        _intacte(tester);
        await _retenu(tester, banc);
      });
    }

    testWidgets('un nombre illisible hors de l’assistant ne le retient pas',
        (WidgetTester tester) async {
      final _Banc banc = _Banc(const <ZFieldSpec>[_montant, _note]);
      await banc.monter(
        tester,
        Column(children: <Widget>[
          ZFieldWidget(controller: banc.form, field: _montant),
          Expanded(
            child: assistant(banc, const <ZEditionStep>[
              ZEditionStep(title: 'Un', fields: <String>['note']),
              ZEditionStep(title: 'Deux', fields: <String>[]),
            ]),
          ),
        ]),
      );
      await _taper(tester);
      await _appuyer(tester, 'SUIVANT');
      expect(_saisie('Note'), findsNothing);
      expect(find.text('TERMINER'), findsOneWidget);
      await _retenu(tester, banc);
    });
  });

  group('la mise en page change', () {
    testWidgets('une section disparaît au-dessus du champ',
        (WidgetTester tester) async {
      final _Banc banc = _Banc(const <ZFieldSpec>[_avec, _detail, _montant],
          valeurs: const <String, Object?>{'avec': true});
      await banc.monter(
        tester,
        DynamicEdition(
          controller: banc.form,
          fields: banc.champs,
          sections: const <ZEditionSection>[
            ZEditionSection(
                title: 'Détails', fields: <String>['detail'], collapsible: true),
          ],
        ),
      );
      await _taper(tester);
      await _basculer(tester);
      expect(_saisie('Détail'), findsNothing);
      _intacte(tester);
      await _basculer(tester);
      _intacte(tester);
      await _retenu(tester, banc);
    });

    testWidgets('la colonne devient une grille', (WidgetTester tester) async {
      final _Banc banc = _Banc(const <ZFieldSpec>[_montant, _note]);
      Widget page() => Builder(
            builder: (BuildContext context) => DynamicEdition(
              controller: banc.form,
              fields: banc.champs,
              layout: MediaQuery.sizeOf(context).width > 700
                  ? const <String, ZResponsiveSpan>{
                      'montant': ZResponsiveSpan(md: 6),
                      'note': ZResponsiveSpan(md: 6),
                    }
                  : const <String, ZResponsiveSpan>{},
            ),
          );
      await banc.monter(tester, page(), taille: const Size(500, 1200));
      await _taper(tester);
      await banc.monter(tester, page());
      _intacte(tester);
      expect(tester.getTopLeft(_saisie('Note')).dy,
          tester.getTopLeft(_saisie('Montant')).dy,
          reason: 'la grille est bien en place');
      await banc.monter(tester, page(), taille: const Size(500, 1200));
      _intacte(tester);
      await _retenu(tester, banc);
    });

    testWidgets('un champ que deux sections revendiquent s’affiche deux fois',
        (WidgetTester tester) async {
      final _Banc banc = _Banc(const <ZFieldSpec>[_montant, _note]);
      await banc.monter(
        tester,
        DynamicEdition(
          controller: banc.form,
          fields: banc.champs,
          sections: const <ZEditionSection>[
            ZEditionSection(
                title: 'A', fields: <String>['montant'], collapsible: true),
            ZEditionSection(
                title: 'B',
                fields: <String>['montant', 'note'],
                collapsible: true),
          ],
        ),
      );
      expect(tester.takeException(), isNull);
      expect(_saisie('Montant'), findsNWidgets(2));
    });
  });
}
