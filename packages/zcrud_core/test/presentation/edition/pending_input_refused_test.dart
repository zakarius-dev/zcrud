// Ce qui ne peut pas s'écrire (nombre illisible, saisie incomplète) retient
// l'enregistrement et « Suivant », et le champ dit pourquoi : rien ne part vide
// sans que l'utilisateur le sache.
@TestOn('vm')
library;

import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const String _illisible = 'Invalid number';

const ZFieldSpec _montant =
    ZFieldSpec(name: 'montant', type: EditionFieldType.number, label: 'Montant');
const ZFieldSpec _note =
    ZFieldSpec(name: 'note', type: EditionFieldType.text, label: 'Note');

/// Champ d'hôte à état propre : une référence n'est écrite qu'à trois lettres.
class _Reference extends StatefulWidget {
  const _Reference(this.ctx);

  final ZFieldWidgetContext ctx;

  @override
  State<_Reference> createState() => _ReferenceState();
}

class _ReferenceState extends State<_Reference> {
  final TextEditingController _texte = TextEditingController();

  void _surFrappe(String texte) {
    final bool complete = texte.length == 3;
    widget.ctx.onChanged(complete ? texte : null);
    widget.ctx.setPendingInput?.call(complete || texte.isEmpty
        ? null
        : ZPendingInput.invalid('Référence incomplète', discard: () {
            _texte.clear();
            widget.ctx.setPendingInput?.call(null);
          }));
  }

  @override
  void dispose() {
    _texte.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => TextField(
        controller: _texte,
        onChanged: _surFrappe,
        decoration: const InputDecoration(labelText: 'Référence'),
      );
}

/// Monte [champs] au-dessus d'un bouton ; [envois] reçoit ce qui est envoyé.
Future<ZFormController> _page(
  WidgetTester tester,
  List<ZFieldSpec> champs, {
  Map<String, Object?> valeurs = const <String, Object?>{},
  List<Map<String, Object?>>? envois,
  List<ZEditionSection> sections = const <ZEditionSection>[],
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(900, 1200);
  addTearDown(tester.view.reset);
  final ZFormController form = ZFormController(initialValues: valeurs);
  addTearDown(form.dispose);
  final ZEditionSubmitController<void> envoi = ZEditionSubmitController<void>(
    controller: form,
    fields: champs,
    onSubmit: (Map<String, Object?> v) async {
      envois?.add(v);
      return const Right<ZFailure, void>(null);
    },
  );
  addTearDown(envoi.dispose);
  await tester.pumpWidget(ZcrudScope(
    acl: const ZAllowAllAcl(),
    widgetRegistry: ZWidgetRegistry()
      ..register(EditionFieldType.custom.name, (_, ctx) => _Reference(ctx)),
    child: MaterialApp(
      home: Scaffold(
        body: Column(children: <Widget>[
          Expanded(
            child: DynamicEdition(
                controller: form, fields: champs, sections: sections),
          ),
          FilledButton(
              onPressed: envoi.submit, child: const Text('ENREGISTRER')),
        ]),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  return form;
}

Finder _saisie(String libelle) => find.widgetWithText(TextField, libelle);

String _lu(WidgetTester tester, Finder champ) =>
    tester.widget<TextField>(champ).controller!.text;

Future<void> _quitter(WidgetTester tester) async {
  FocusManager.instance.primaryFocus!.unfocus();
  await tester.pump();
}

Future<void> _appuyer(WidgetTester tester, String bouton) async {
  await tester.ensureVisible(find.text(bouton));
  await tester.tap(find.text(bouton));
  await tester.pumpAndSettle();
}

void main() {
  group('nombre illisible', () {
    testWidgets('quitter le champ garde le texte et dit pourquoi',
        (WidgetTester tester) async {
      final ZFormController form = await _page(
          tester, const <ZFieldSpec>[_montant, _note],
          valeurs: const <String, Object?>{'montant': 5});
      await tester.enterText(_saisie('Montant'), '1.2.3');
      await tester.pump();
      expect(find.text(_illisible), findsNothing,
          reason: 'la frappe n’est pas finie');
      await tester.tap(_saisie('Note'));
      await tester.pumpAndSettle();
      expect(_lu(tester, _saisie('Montant')), '1.2.3');
      expect(find.text(_illisible), findsOneWidget);
      expect(form.hasUnsavedChanges.value, isTrue);
    });

    testWidgets('le signe d’un nombre négatif n’est pas signalé pendant la '
        'frappe', (WidgetTester tester) async {
      final ZFormController form =
          await _page(tester, const <ZFieldSpec>[_montant]);
      await tester.enterText(_saisie('Montant'), '-');
      await tester.pump();
      expect(find.text(_illisible), findsNothing);
      await tester.enterText(_saisie('Montant'), '-5');
      await _quitter(tester);
      expect(form.valueOf('montant'), -5);
      expect(find.text(_illisible), findsNothing);
      expect(form.hasPendingInput.value, isFalse);
    });

    testWidgets('l’enregistrement est refusé jusqu’à la correction',
        (WidgetTester tester) async {
      final List<Map<String, Object?>> envois = <Map<String, Object?>>[];
      await _page(tester, const <ZFieldSpec>[_montant], envois: envois);
      await tester.enterText(_saisie('Montant'), '1.2.3');
      await _appuyer(tester, 'ENREGISTRER');
      expect(envois, isEmpty);
      expect(find.text(_illisible), findsOneWidget);
      expect(_lu(tester, _saisie('Montant')), '1.2.3');
      await tester.enterText(_saisie('Montant'), '12.3');
      await tester.pump();
      expect(find.text(_illisible), findsNothing);
      await _appuyer(tester, 'ENREGISTRER');
      expect(envois.single, containsPair('montant', 12.3));
    });

    testWidgets('effacer le texte permet d’enregistrer sans nombre',
        (WidgetTester tester) async {
      final List<Map<String, Object?>> envois = <Map<String, Object?>>[];
      await _page(tester, const <ZFieldSpec>[_montant],
          valeurs: const <String, Object?>{'montant': 5}, envois: envois);
      await tester.enterText(_saisie('Montant'), '1.2.3');
      await _quitter(tester);
      await tester.enterText(_saisie('Montant'), '');
      await _appuyer(tester, 'ENREGISTRER');
      expect(envois.single, containsPair('montant', null));
      expect(find.text(_illisible), findsNothing);
    });

    testWidgets('au clavier et à la souris, cliquer sur Enregistrer fait '
        'd’abord quitter le champ : refusé quand même',
        (WidgetTester tester) async {
      final List<Map<String, Object?>> envois = <Map<String, Object?>>[];
      await _page(tester, const <ZFieldSpec>[_montant], envois: envois);
      await tester.enterText(_saisie('Montant'), '1.2.3');
      await tester.pump();
      final TestGesture souris = await tester.startGesture(
          tester.getCenter(find.text('ENREGISTRER')),
          kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(tester.widget<TextField>(_saisie('Montant')).focusNode!.hasFocus,
          isFalse,
          reason: 'l’appui fait déjà perdre le focus');
      await souris.up();
      await tester.pumpAndSettle();
      expect(envois, isEmpty);
      expect(_lu(tester, _saisie('Montant')), '1.2.3');
      expect(find.text(_illisible), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

    testWidgets('un champ requis dit « illisible », pas « requis »',
        (WidgetTester tester) async {
      final List<Map<String, Object?>> envois = <Map<String, Object?>>[];
      await _page(
        tester,
        const <ZFieldSpec>[
          ZFieldSpec(
            name: 'montant',
            type: EditionFieldType.number,
            label: 'Montant',
            validators: <ZValidatorSpec>[
              ZValidatorSpec.required(errorText: 'REQUIS'),
            ],
          ),
        ],
        envois: envois,
      );
      final Finder montant = find.byType(TextField);
      await tester.enterText(montant, '1.2.3');
      await _appuyer(tester, 'ENREGISTRER');
      expect(envois, isEmpty);
      expect(find.text(_illisible), findsOneWidget);
      expect(find.text('REQUIS'), findsNothing);
      await tester.enterText(montant, '');
      await tester.pump();
      expect(find.text(_illisible), findsNothing);
      expect(find.text('REQUIS'), findsOneWidget);
    });

    testWidgets('un entier trop grand n’est pas envoyé vide',
        (WidgetTester tester) async {
      final List<Map<String, Object?>> envois = <Map<String, Object?>>[];
      await _page(
        tester,
        const <ZFieldSpec>[
          ZFieldSpec(
              name: 'n', type: EditionFieldType.integer, label: 'Quantité'),
        ],
        envois: envois,
      );
      await tester.enterText(_saisie('Quantité'), '9' * 25);
      await _appuyer(tester, 'ENREGISTRER');
      expect(envois, isEmpty);
      expect(find.text(_illisible), findsOneWidget);
    });

    testWidgets('une valeur venue d’ailleurs remplace le texte, tout de suite '
        'ou à la sortie du champ', (WidgetTester tester) async {
      final ZFormController form =
          await _page(tester, const <ZFieldSpec>[_montant]);
      await tester.enterText(_saisie('Montant'), '1.2.3');
      await _quitter(tester);
      form.setValue('montant', 7);
      await tester.pumpAndSettle();
      expect(_lu(tester, _saisie('Montant')), '7');
      expect(find.text(_illisible), findsNothing);
      expect(form.hasPendingInput.value, isFalse);

      await tester.enterText(_saisie('Montant'), '4.5.6');
      form.setValue('montant', 8);
      await tester.pumpAndSettle();
      expect(_lu(tester, _saisie('Montant')), '4.5.6',
          reason: 'le texte sous le curseur prime');
      await _quitter(tester);
      await tester.pumpAndSettle();
      expect(_lu(tester, _saisie('Montant')), '8');
      expect(form.hasPendingInput.value, isFalse);
    });

    testWidgets('reset() rend la valeur tout de suite, même pendant la frappe',
        (WidgetTester tester) async {
      final ZFormController form = await _page(
          tester, const <ZFieldSpec>[_montant],
          valeurs: const <String, Object?>{'montant': null});
      await tester.enterText(_saisie('Montant'), '1.2.3');
      await _quitter(tester);
      form.reset();
      await tester.pumpAndSettle();
      expect(_lu(tester, _saisie('Montant')), isEmpty);
      expect(find.text(_illisible), findsNothing);

      await tester.enterText(_saisie('Montant'), '1.2.3');
      form.reset();
      await tester.pumpAndSettle();
      expect(_lu(tester, _saisie('Montant')), isEmpty,
          reason: 'gardé, il ne serait pas ce qui part');
      expect(find.text(_illisible), findsNothing);
      expect(form.hasUnsavedChanges.value, isFalse);
    });

    for (final bool enFrappe in <bool>[false, true]) {
      testWidgets('verrouillé ${enFrappe ? 'pendant la frappe' : 'entre-temps'}, '
          'il ne retient plus l’enregistrement', (WidgetTester tester) async {
        final List<Map<String, Object?>> envois = <Map<String, Object?>>[];
        final ZFormController form = await _page(
          tester,
          <ZFieldSpec>[
            ZFieldSpec(
              name: 'montant',
              type: EditionFieldType.number,
              label: 'Montant',
              derivedFrom: ZDerivation(
                sources: const <String>['mode'],
                overwrite: ZDerivationOverwrite.always,
                readOnly: (Map<String, Object?> v) => v['mode'] == 'verrou',
              ),
            ),
          ],
          valeurs: const <String, Object?>{'mode': ''},
          envois: envois,
        );
        await tester.enterText(_saisie('Montant'), '1.2.3');
        if (!enFrappe) await _quitter(tester);
        form.setValue('mode', 'verrou');
        await tester.pumpAndSettle();
        expect(_lu(tester, _saisie('Montant')), isEmpty,
            reason: 'plus personne ne pourrait le corriger');
        await _appuyer(tester, 'ENREGISTRER');
        expect(envois, hasLength(1));
      });
    }
  });

  testWidgets('un widget d’hôte incomplet retient l’enregistrement : le message '
      's’affiche sous lui, sans lui faire perdre son état',
      (WidgetTester tester) async {
    final List<Map<String, Object?>> envois = <Map<String, Object?>>[];
    final ZFormController form = await _page(
      tester,
      const <ZFieldSpec>[
        ZFieldSpec(name: 'ref', type: EditionFieldType.custom),
      ],
      envois: envois,
    );
    await tester.enterText(_saisie('Référence'), 'AB');
    await tester.pump();
    expect(find.text('Référence incomplète'), findsNothing);
    await _appuyer(tester, 'ENREGISTRER');
    expect(envois, isEmpty);
    expect(find.text('Référence incomplète'), findsOneWidget);
    expect(_lu(tester, _saisie('Référence')), 'AB');
    await tester.enterText(_saisie('Référence'), 'ABC');
    await tester.pump();
    expect(find.text('Référence incomplète'), findsNothing);
    await _appuyer(tester, 'ENREGISTRER');
    expect(envois.single, containsPair('ref', 'ABC'));

    await tester.enterText(_saisie('Référence'), 'AB');
    form.reset();
    await tester.pump();
    expect(_lu(tester, _saisie('Référence')), isEmpty);
    await _appuyer(tester, 'ENREGISTRER');
    expect(envois, hasLength(2));
  });

  testWidgets('une section ne se replie pas sur un nombre illisible',
      (WidgetTester tester) async {
    await _page(
      tester,
      const <ZFieldSpec>[_montant, _note],
      sections: const <ZEditionSection>[
        ZEditionSection(
            title: 'Repliable', fields: <String>['montant'], collapsible: true),
        ZEditionSection(
            title: 'Autre', fields: <String>['note'], collapsible: true),
      ],
    );
    await tester.enterText(_saisie('Montant'), '1.2.3');
    await _appuyer(tester, 'Autre');
    expect(_saisie('Note'), findsNothing, reason: 'elle n’en contient pas');
    await _appuyer(tester, 'Autre');
    await _appuyer(tester, 'Repliable');
    expect(_lu(tester, _saisie('Montant')), '1.2.3');
    expect(find.text(_illisible), findsOneWidget);
    await tester.enterText(_saisie('Montant'), '');
    await _appuyer(tester, 'Repliable');
    expect(_saisie('Montant'), findsNothing);
  });

  testWidgets('SM-1 : un texte illisible ne reconstruit que son champ, et '
      'seulement quand son message change', (WidgetTester tester) async {
    final ZFormController form = ZFormController();
    addTearDown(form.dispose);
    int montant = 0;
    int note = 0;
    int formulaire = 0;
    form.addListener(() => formulaire++);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: Column(children: <Widget>[
          ZFieldWidget(
              controller: form, field: _montant, onBuild: () => montant++),
          ZFieldWidget(controller: form, field: _note, onBuild: () => note++),
        ]),
      ),
    ));
    montant = 0;
    note = 0;
    for (int i = 1; i <= 100; i++) {
      await tester.enterText(_saisie('Montant'), '1.2.${'3' * i}');
      await tester.pump();
    }
    expect(montant, 1);
    expect(note, 0);
    expect(formulaire, 0);
  });

  group('étapes', () {
    late int finis;
    setUp(() => finis = 0);

    Future<ZFormController> assistant(
      WidgetTester tester, {
      ZStepperConfig config = const ZStepperConfig(),
      bool optionnelle = false,
      List<ZEditionStep>? etapes,
    }) async {
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = const Size(900, 1200);
      addTearDown(tester.view.reset);
      final ZFormController form = ZFormController();
      addTearDown(form.dispose);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ZStepperEdition(
            controller: form,
            fields: const <ZFieldSpec>[_montant, _note],
            steps: etapes ??
                <ZEditionStep>[
                  ZEditionStep(
                      title: 'Un',
                      fields: const <String>['montant'],
                      optional: optionnelle),
                  const ZEditionStep(title: 'Deux', fields: <String>['note']),
                ],
            config: config,
            onComplete: () => finis++,
            previousLabel: 'PRÉCÉDENT',
            nextLabel: 'SUIVANT',
            finishLabel: 'TERMINER',
          ),
        ),
      ));
      await tester.pumpAndSettle();
      return form;
    }

    final Map<String, (ZStepperConfig, bool)> cas =
        <String, (ZStepperConfig, bool)>{
      'étape contrôlée': (const ZStepperConfig(), false),
      'sans contrôle d’étape': (
        const ZStepperConfig(validateOnNext: false),
        false
      ),
      'étape facultative': (const ZStepperConfig(), true),
    };
    for (final MapEntry<String, (ZStepperConfig, bool)> e in cas.entries) {
      testWidgets('${e.key} : « Suivant » attend un nombre lisible',
          (WidgetTester tester) async {
        final ZFormController form = await assistant(tester,
            config: e.value.$1, optionnelle: e.value.$2);
        await tester.enterText(_saisie('Montant'), '1.2.3');
        await _appuyer(tester, 'SUIVANT');
        expect(_lu(tester, _saisie('Montant')), '1.2.3');
        expect(find.text(_illisible), findsOneWidget);
        await tester.enterText(_saisie('Montant'), '12.3');
        await _appuyer(tester, 'SUIVANT');
        expect(_saisie('Note'), findsOneWidget);
        expect(form.valueOf('montant'), 12.3);
      });
    }

    testWidgets('le saut vers une étape suivante attend aussi, le retour non',
        (WidgetTester tester) async {
      await assistant(
        tester,
        config: const ZStepperConfig(
          stepsDisplay: ZStepsDisplay.accordion,
          validateOnNext: false,
        ),
      );
      await tester.enterText(_saisie('Montant'), '1.2.3');
      await tester.tap(find.text('Deux'));
      await tester.pumpAndSettle();
      expect(find.text(_illisible), findsOneWidget);
      expect(_saisie('Note'), findsNothing);
      await tester.enterText(_saisie('Montant'), '1');
      await tester.tap(find.text('Deux'));
      await tester.pumpAndSettle();
      expect(_saisie('Note'), findsOneWidget);
      await tester.tap(find.text('Un'));
      await tester.pumpAndSettle();
      expect(_saisie('Montant'), findsOneWidget);
    });

    testWidgets('« Précédent » est libre : le nombre illisible y reste',
        (WidgetTester tester) async {
      final ZFormController form = await assistant(
        tester,
        etapes: const <ZEditionStep>[
          ZEditionStep(title: 'Un', fields: <String>['note']),
          ZEditionStep(title: 'Deux', fields: <String>['montant']),
        ],
      );
      await _appuyer(tester, 'SUIVANT');
      await tester.enterText(_saisie('Montant'), '1.2.3');
      await _appuyer(tester, 'PRÉCÉDENT');
      expect(_saisie('Note'), findsOneWidget);
      expect(form.pendingInputErrors.value, isEmpty);
      await _appuyer(tester, 'SUIVANT');
      expect(_lu(tester, _saisie('Montant')), isEmpty);
    });

    for (final ZStepperConfig config in const <ZStepperConfig>[
      ZStepperConfig(validateOnNext: false),
      ZStepperConfig(showAllSteps: true),
    ]) {
      testWidgets('« Terminer » attend un nombre lisible '
          '(${config.showAllSteps ? 'tout affiché' : 'dernière étape'})',
          (WidgetTester tester) async {
        await assistant(tester, config: config, etapes: const <ZEditionStep>[
          ZEditionStep(title: 'Seule', fields: <String>['montant']),
        ]);
        await tester.enterText(_saisie('Montant'), '1.2.3');
        await _appuyer(tester, 'TERMINER');
        expect(finis, 0);
        expect(find.text(_illisible), findsOneWidget);
        await tester.enterText(_saisie('Montant'), '12');
        await _appuyer(tester, 'TERMINER');
        expect(finis, 1);
      });
    }
  });

  group('formulaires imbriqués', () {
    ZFieldSpec lignes(ZSubListDisplayMode mode,
            [ZSubItemFormPresentation forme =
                ZSubItemFormPresentation.dialog]) =>
        ZFieldSpec(
          name: 'lignes',
          type: EditionFieldType.subItems,
          label: 'Lignes',
          config: ZSubListConfig(
            itemFields: const <ZFieldSpec>[_montant],
            displayMode: mode,
            itemFormPresentation: forme,
          ),
        );
    const ZFieldSpec fiche = ZFieldSpec(
      name: 'fiche',
      type: EditionFieldType.dynamicItem,
      label: 'Fiche',
      config: ZSubListConfig(itemFields: <ZFieldSpec>[_montant]),
    );
    final Map<String, (ZFieldSpec, Object)> cas = <String, (ZFieldSpec, Object)>{
      'dans une sous-liste': (
        lignes(ZSubListDisplayMode.inline),
        <Map<String, dynamic>>[
          <String, dynamic>{'montant': 5},
        ],
      ),
      'dans un élément dynamique': (
        fiche,
        <String, dynamic>{'montant': 5},
      ),
    };
    for (final MapEntry<String, (ZFieldSpec, Object)> e in cas.entries) {
      testWidgets('un nombre illisible ${e.key} retient l’enregistrement du '
          'formulaire', (WidgetTester tester) async {
        final (ZFieldSpec champ, Object graine) = e.value;
        final List<Map<String, Object?>> envois = <Map<String, Object?>>[];
        await _page(tester, <ZFieldSpec>[champ],
            valeurs: <String, Object?>{champ.name: graine}, envois: envois);
        await tester.enterText(_saisie('Montant'), '1.2.3');
        await _appuyer(tester, 'ENREGISTRER');
        expect(envois, isEmpty);
        expect(_lu(tester, _saisie('Montant')), '1.2.3');
        expect(find.text(_illisible), findsOneWidget,
            reason: 'le message est sous le nombre, dans l’élément');
        await tester.enterText(_saisie('Montant'), '12');
        await _appuyer(tester, 'ENREGISTRER');
        expect('${envois.single[champ.name]}', contains('montant: 12'));
        expect(find.text(_illisible), findsNothing);
      });
    }

    for (final ZSubItemFormPresentation forme
        in ZSubItemFormPresentation.values) {
      testWidgets('le formulaire d’une ligne (${forme.name}) ne se ferme pas '
          'sur un nombre illisible', (WidgetTester tester) async {
        final ZFormController form = await _page(
            tester, <ZFieldSpec>[lignes(ZSubListDisplayMode.compact, forme)],
            valeurs: const <String, Object?>{'lignes': null});
        await tester.tap(find.byIcon(Icons.add).first);
        await tester.pumpAndSettle();
        await tester.enterText(_saisie('Montant'), '1.2.3');
        await _appuyer(tester, 'Save');
        expect(find.text(_illisible), findsOneWidget);
        expect(form.valueOf('lignes'), isNull);
        await tester.enterText(_saisie('Montant'), '12');
        await _appuyer(tester, 'Save');
        expect(form.valueOf('lignes'), <Map<String, dynamic>>[
          <String, dynamic>{'montant': 12},
        ]);
      });
    }
  });
}
