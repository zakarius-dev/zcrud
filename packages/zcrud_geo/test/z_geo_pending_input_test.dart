/// Saisie géographique incomplète : affichée, impossible à écrire dans la
/// tranche, et pourtant jamais perdue en silence — ni à la fermeture, ni à
/// l'enregistrement (refusé), ni à une reconstruction, ni au défilement.
@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_geo/zcrud_geo.dart';

import 'support/fake_map_adapter.dart';

ZFieldSpec _lieu({
  ZGeoGeometry geometrie = ZGeoGeometry.point,
  List<ZValidatorSpec> validateurs = const <ZValidatorSpec>[],
  ZCondition? condition,
  ZDerivation? derivation,
}) =>
    ZFieldSpec(
      name: 'lieu',
      type: EditionFieldType.location,
      label: 'Lieu',
      validators: validateurs,
      condition: condition,
      derivedFrom: derivation,
      config: ZGeoFieldConfig(
        geometry: geometrie,
        toolbarConfig: ZGeoEditorToolbarConfig.none,
      ),
    );

final ZGeoShape _triangle = ZGeoShape(vertices: const <ZGeoPoint>[
  ZGeoPoint(lat: 1, lng: 1),
  ZGeoPoint(lat: 2, lng: 1),
  ZGeoPoint(lat: 2, lng: 2),
]);

class _Question {
  int demandes = 0;
  bool reponse = false;

  Future<bool> call() async {
    demandes++;
    return reponse;
  }
}

/// Ouvre une feuille gardée portant un vrai `DynamicEdition`.
Future<ZFormController> _ouvrir(
  WidgetTester tester,
  _Question question, {
  List<ZFieldSpec>? champs,
  Map<String, Object?> valeurs = const <String, Object?>{'lieu': null},
  ZMapAdapter? carte,
  ValueNotifier<ThemeData>? theme,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(800, 1000);
  addTearDown(tester.view.reset);
  final ZFormController form = ZFormController(initialValues: valeurs);
  addTearDown(form.dispose);
  final ZWidgetRegistry registre = ZWidgetRegistry()
    ..register(
      EditionFieldType.location.name,
      ZGeoFieldWidget.builder(
        adapterFactory: carte == null ? null : () => carte,
      ),
    );
  await tester.pumpWidget(ZcrudScope(
    widgetRegistry: registre,
    child: ValueListenableBuilder<ThemeData>(
      valueListenable: theme ?? ValueNotifier<ThemeData>(ThemeData()),
      builder: (_, ThemeData donnees, _) => MaterialApp(
        theme: donnees,
        themeAnimationDuration: Duration.zero,
        home: const Scaffold(body: Text('ACCUEIL')),
      ),
    ),
  ));
  unawaited(showModalBottomSheet<void>(
    context: tester.element(find.text('ACCUEIL')),
    isScrollControlled: true,
    builder: (_) => ZDiscardGuard(
      controller: form,
      onConfirmDiscard: question.call,
      child: SizedBox(
        height: 700,
        child: Column(
          children: <Widget>[
            const SizedBox(height: 40, child: Text('EN-TETE')),
            Expanded(
              child: DynamicEdition(
                controller: form,
                fields: champs ?? <ZFieldSpec>[_lieu()],
              ),
            ),
          ],
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  expect(find.text('EN-TETE'), findsOneWidget);
  return form;
}

Finder _champ(String libelle) =>
    find.widgetWithText(TextField, libelle, skipOffstage: false);

String _texte(WidgetTester tester, String libelle) =>
    tester.widget<TextField>(_champ(libelle)).controller!.text;

void _quitter() => FocusManager.instance.primaryFocus?.unfocus();

final Map<String, Future<void> Function(WidgetTester)> _fermetures =
    <String, Future<void> Function(WidgetTester)>{
  'glissement': (WidgetTester t) =>
      t.fling(find.text('EN-TETE'), const Offset(0, 500), 2500),
  'voile': (WidgetTester t) => t.tapAt(const Offset(400, 20)),
  'retour système': (WidgetTester t) async {
    await t.binding.handlePopRoute();
  },
};

Future<void> _reposer(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

ZEditionSubmitController<void> _envoi(
  ZFormController form,
  List<ZFieldSpec> champs,
  void Function(Map<String, Object?>) recu,
) {
  final ZEditionSubmitController<void> envoi = ZEditionSubmitController<void>(
    controller: form,
    fields: champs,
    onSubmit: (Map<String, Object?> valeurs) async {
      recu(valeurs);
      return const Right<ZFailure, void>(null);
    },
  );
  addTearDown(envoi.dispose);
  return envoi;
}

void main() {
  for (final MapEntry<String, Future<void> Function(WidgetTester)> geste
      in _fermetures.entries) {
    testWidgets('une latitude seule demande confirmation à la fermeture par '
        '${geste.key}, et refuser garde le texte', (WidgetTester tester) async {
      final _Question question = _Question();
      await _ouvrir(tester, question);
      await tester.enterText(_champ('latitude'), '6.13');
      await tester.pump();
      await geste.value(tester);
      await _reposer(tester);
      expect(question.demandes, 1, reason: 'la saisie serait perdue');
      expect(find.text('EN-TETE'), findsOneWidget);
      expect(_texte(tester, 'latitude'), '6.13');
    });
  }

  testWidgets('accepter la confirmation ferme', (WidgetTester tester) async {
    final _Question question = _Question()..reponse = true;
    await _ouvrir(tester, question);
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await _reposer(tester);
    expect(question.demandes, 1);
    expect(find.text('EN-TETE'), findsNothing);
  });

  testWidgets('effacer la latitude rend la fermeture libre',
      (WidgetTester tester) async {
    final _Question question = _Question();
    await _ouvrir(tester, question);
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.pump();
    await tester.enterText(_champ('latitude'), '');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await _reposer(tester);
    expect(question.demandes, 0);
    expect(find.text('EN-TETE'), findsNothing);
  });

  testWidgets('un sommet candidat est signalé à la fermeture',
      (WidgetTester tester) async {
    final _Question question = _Question();
    final ZFormController form = await _ouvrir(tester, question,
        champs: <ZFieldSpec>[_lieu(geometrie: ZGeoGeometry.polygon)]);
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.enterText(_champ('longitude'), '1.22');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await _reposer(tester);
    expect(question.demandes, 1);
    expect(_texte(tester, 'longitude'), '1.22');
    expect(form.valueOf('lieu'), isNull, reason: 'jamais ajouté d’office');
  });

  testWidgets('un enregistrement refusé garde la latitude à l’écran',
      (WidgetTester tester) async {
    final List<ZFieldSpec> champs = <ZFieldSpec>[
      _lieu(validateurs: const <ZValidatorSpec>[ZValidatorSpec.required()]),
    ];
    final ZFormController form =
        await _ouvrir(tester, _Question(), champs: champs);
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.pump();
    var envois = 0;
    await _envoi(form, champs, (_) => envois++).submit();
    await _reposer(tester);
    expect(envois, 0, reason: 'le champ est obligatoire');
    expect(_texte(tester, 'latitude'), '6.13');
  });

  testWidgets('hors foyer, une reconstruction garde la latitude',
      (WidgetTester tester) async {
    final ValueNotifier<ThemeData> theme =
        ValueNotifier<ThemeData>(ThemeData());
    addTearDown(theme.dispose);
    await _ouvrir(tester, _Question(), theme: theme);
    await tester.enterText(_champ('latitude'), '6.13');
    _quitter();
    await tester.pump();
    theme.value = ThemeData.dark();
    await _reposer(tester);
    expect(_texte(tester, 'latitude'), '6.13');
  });

  testWidgets('hors foyer, le défilement garde la latitude',
      (WidgetTester tester) async {
    await _ouvrir(
      tester,
      _Question(),
      champs: <ZFieldSpec>[
        _lieu(),
        for (int i = 0; i < 40; i++)
          ZFieldSpec(name: 'v$i', type: EditionFieldType.text, label: 'V$i'),
      ],
    );
    await tester.enterText(_champ('latitude'), '6.13');
    _quitter();
    await tester.pump();
    final ScrollPosition position = tester
        .state<ScrollableState>(find
            .descendant(
                of: find.byType(ListView), matching: find.byType(Scrollable))
            .first)
        .position;
    position.jumpTo(1500);
    await tester.pumpAndSettle();
    position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(_texte(tester, 'latitude'), '6.13');
  });

  testWidgets('une valeur chargée pendant la saisie s’affiche à la sortie du '
      'champ', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question());
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.pump();
    form.setValue('lieu', const ZGeoPoint(lat: 9, lng: 2));
    await tester.pump();
    expect(_texte(tester, 'latitude'), '6.13',
        reason: 'le texte sous le curseur prime');
    _quitter();
    await tester.pump();
    await tester.pump();
    expect(_texte(tester, 'latitude'), '9.0');
    expect(_texte(tester, 'longitude'), '2.0');
  });

  testWidgets('cercle : le centre posé au premier tap est protégé et survit à '
      'une reconstruction', (WidgetTester tester) async {
    final ValueNotifier<ThemeData> theme =
        ValueNotifier<ThemeData>(ThemeData());
    addTearDown(theme.dispose);
    final _Question question = _Question();
    await _ouvrir(
      tester,
      question,
      champs: <ZFieldSpec>[_lieu(geometrie: ZGeoGeometry.circle)],
      carte: FakeMapAdapter(tapPoint: const ZGeoPoint(lat: 12.5, lng: 34.5)),
      theme: theme,
    );
    await tester.tap(find.byKey(FakeMapAdapter.mapKey));
    await tester.pump();
    theme.value = ThemeData.dark();
    await _reposer(tester);
    expect(_texte(tester, 'latitude'), '12.5');
    expect(_texte(tester, 'longitude'), '34.5');
    await tester.binding.handlePopRoute();
    await _reposer(tester);
    expect(question.demandes, 1);
  });

  testWidgets('une coordonnée incomplète retient l’enregistrement, et le champ '
      'dit pourquoi', (WidgetTester tester) async {
    final List<ZFieldSpec> champs = <ZFieldSpec>[_lieu()];
    final ZFormController form =
        await _ouvrir(tester, _Question(), champs: champs);
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.pump();
    int envois = 0;
    final ZEditionSubmitController<void> envoi =
        _envoi(form, champs, (_) => envois++);
    await envoi.submit();
    await _reposer(tester);
    expect(envois, 0);
    expect(find.text('Coordonnée incomplète ou invalide.'), findsOneWidget);
    expect(_texte(tester, 'latitude'), '6.13');
    await tester.enterText(_champ('longitude'), '1.22');
    await tester.pump();
    expect(find.text('Coordonnée incomplète ou invalide.'), findsNothing);
    expect(form.valueOf('lieu'), const ZGeoPoint(lat: 6.13, lng: 1.22));
    await envoi.submit();
    expect(envois, 1);
    await _reposer(tester);
  });

  testWidgets('un sommet tapé et pas ajouté retient l’enregistrement d’une aire '
      'valide', (WidgetTester tester) async {
    const String message =
        "Ajoutez le point saisi, ou effacez-le, avant d'enregistrer.";
    final List<ZFieldSpec> champs = <ZFieldSpec>[
      _lieu(geometrie: ZGeoGeometry.polygon),
    ];
    final ZFormController form = await _ouvrir(tester, _Question(),
        champs: champs, valeurs: <String, Object?>{'lieu': _triangle});
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.enterText(_champ('longitude'), '1.22');
    await tester.pump();
    int envois = 0;
    final ZEditionSubmitController<void> envoi =
        _envoi(form, champs, (_) => envois++);
    await envoi.submit();
    await _reposer(tester);
    expect(envois, 0);
    expect(find.text(message), findsOneWidget);
    await tester.tap(find.byKey(const Key('z-geo-add-vertex')));
    await tester.pump();
    expect(find.text(message), findsNothing);
    expect((form.valueOf('lieu')! as ZGeoShape).vertices, hasLength(4));
    await envoi.submit();
    expect(envois, 1);
    await _reposer(tester);
  });

  testWidgets('rendre invalide un point déjà écrit ne passe jamais par '
      '« enregistré »', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question());
    await tester.enterText(_champ('latitude'), '6.13');
    final List<bool> bascules = <bool>[];
    form.hasUnsavedChanges
        .addListener(() => bascules.add(form.hasUnsavedChanges.value));
    await tester.enterText(_champ('longitude'), '1.22');
    expect(form.valueOf('lieu'), isNotNull);
    await tester.enterText(_champ('longitude'), '1.2.2');
    expect(form.valueOf('lieu'), isNull);
    await tester.enterText(_champ('longitude'), '1.22');
    expect(form.valueOf('lieu'), isNotNull);
    expect(bascules, isEmpty);
  });

  testWidgets('cent frappes incomplètes ne reconstruisent rien et ne signalent '
      'qu’une fois', (WidgetTester tester) async {
    int rendus = 0;
    final List<ZPendingInput?> signaux = <ZPendingInput?>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ZGeoFieldWidget(
          ctx: ZFieldWidgetContext(
            field: _lieu(),
            value: null,
            onChanged: (_) {},
            setPendingInput: signaux.add,
          ),
          onBuild: () => rendus++,
        ),
      ),
    ));
    rendus = 0;
    for (int i = 1; i <= 100; i++) {
      await tester.enterText(_champ('latitude'), '6.${'1' * i}');
      await tester.pump();
    }
    expect(rendus, 0);
    expect(signaux.single!.commit, isNull);
    expect(signaux.single!.error, 'Coordonnée incomplète ou invalide.');
  });

  testWidgets('contrôle remplacé par un autre dans le même champ : son signal '
      'part avec lui', (WidgetTester tester) async {
    final List<ZPendingInput?> signaux = <ZPendingInput?>[];
    Widget page(Widget champ) =>
        MaterialApp(home: Scaffold(body: Material(child: champ)));
    await tester.pumpWidget(page(ZGeoFieldWidget(
      ctx: ZFieldWidgetContext(
        field: _lieu(),
        value: null,
        onChanged: (_) {},
        setPendingInput: signaux.add,
      ),
    )));
    await tester.enterText(_champ('latitude'), '6.13');
    expect(signaux.last, isNotNull);
    await tester.pumpWidget(page(const SizedBox()));
    expect(signaux.last, isNull);
  });

  for (final ZGeoGeometry geometrie in <ZGeoGeometry>[
    ZGeoGeometry.point,
    ZGeoGeometry.polygon,
  ]) {
    testWidgets('reset() pendant la saisie (${geometrie.name}) retire aussitôt '
        'le texte', (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question(),
          champs: <ZFieldSpec>[_lieu(geometrie: geometrie)]);
      await tester.enterText(_champ('latitude'), '6.13');
      await tester.pump();
      form.reset();
      expect(_texte(tester, 'latitude'), '');
      await _reposer(tester);
      expect(_texte(tester, 'latitude'), '');
      expect(form.hasUnsavedChanges.value, isFalse);
    });

    testWidgets('reprendre sa saisie (${geometrie.name}) après un reset() la '
        'garde', (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question(),
          champs: <ZFieldSpec>[_lieu(geometrie: geometrie)]);
      await tester.enterText(_champ('latitude'), '6');
      form.reset();
      await tester.enterText(_champ('latitude'), '6.13');
      expect(form.pendingInputNames, <String>['lieu']);
      _quitter();
      await _reposer(tester);
      expect(_texte(tester, 'latitude'), '6.13');
    });

    testWidgets('reset() hors foyer (${geometrie.name}) retire aussitôt le '
        'texte', (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question(),
          champs: <ZFieldSpec>[_lieu(geometrie: geometrie)]);
      await tester.enterText(_champ('latitude'), '6.13');
      _quitter();
      await tester.pump();
      form.reset();
      await tester.pump();
      expect(_texte(tester, 'latitude'), '');
      expect(form.hasUnsavedChanges.value, isFalse);
    });
  }

  testWidgets('reset() pendant la saisie rend aussitôt le point d’origine',
      (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question(),
        valeurs: const <String, Object?>{
          'lieu': ZGeoPoint(lat: 6.13, lng: 1.22),
        });
    await tester.enterText(_champ('longitude'), '1.2.2');
    await tester.pump();
    expect(form.valueOf('lieu'), isNull);
    form.reset();
    expect(_texte(tester, 'longitude'), '1.22');
    await _reposer(tester);
    expect(_texte(tester, 'latitude'), '6.13');
    expect(_texte(tester, 'longitude'), '1.22');
    expect(form.valueOf('lieu'), const ZGeoPoint(lat: 6.13, lng: 1.22));
    expect(form.hasUnsavedChanges.value, isFalse);
  });

  testWidgets('verrouillé pendant la saisie, le champ ne garde pas un texte que '
      'plus personne ne peut corriger', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question(),
        champs: <ZFieldSpec>[
          _lieu(
            derivation: ZDerivation(
              sources: const <String>['mode'],
              overwrite: ZDerivationOverwrite.always,
              readOnly: (Map<String, Object?> v) => v['mode'] == 'verrou',
            ),
          ),
        ],
        valeurs: const <String, Object?>{'lieu': null, 'mode': ''});
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.pump();
    form.setValue('mode', 'verrou');
    await _reposer(tester);
    expect(_texte(tester, 'latitude'), '');
    expect(form.commitPendingInputs(), isTrue);
  });

  testWidgets('ajouter le sommet candidat par le bouton retire son signal',
      (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question(),
        champs: <ZFieldSpec>[_lieu(geometrie: ZGeoGeometry.polygon)]);
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.enterText(_champ('longitude'), '1.22');
    await tester.pump();
    final List<bool> bascules = <bool>[];
    form.hasUnsavedChanges
        .addListener(() => bascules.add(form.hasUnsavedChanges.value));
    await tester.tap(find.byKey(const Key('z-geo-add-vertex')));
    await tester.pump();
    expect((form.valueOf('lieu')! as ZGeoShape).vertices.single,
        const ZGeoPoint(lat: 6.13, lng: 1.22));
    expect(form.pendingInputNames, isEmpty);
    expect(bascules, isEmpty);
  });

  testWidgets('une forme chargée garde le sommet candidat',
      (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question(),
        champs: <ZFieldSpec>[_lieu(geometrie: ZGeoGeometry.polygon)]);
    await tester.enterText(_champ('latitude'), '6.13');
    _quitter();
    await tester.pump();
    form.reseed(<String, Object?>{
      'lieu': ZGeoShape(vertices: const <ZGeoPoint>[ZGeoPoint(lat: 1, lng: 2)]),
    });
    await tester.pump();
    expect(_texte(tester, 'latitude'), '6.13');
    expect(form.pendingInputNames, <String>['lieu']);
  });

  for (final bool foyer in <bool>[true, false]) {
    testWidgets('reset() d’une aire modifiée abandonne aussi le sommet candidat '
        '(${foyer ? 'avec' : 'hors'} foyer)', (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question(),
          champs: <ZFieldSpec>[_lieu(geometrie: ZGeoGeometry.polygon)],
          valeurs: <String, Object?>{'lieu': _triangle});
      await tester.enterText(_champ('latitude'), '6.13');
      await tester.enterText(_champ('longitude'), '1.22');
      await tester.pump();
      await tester.tap(find.byKey(const Key('z-geo-add-vertex')));
      await tester.pump();
      expect((form.valueOf('lieu')! as ZGeoShape).vertices, hasLength(4));
      await tester.enterText(_champ('latitude'), '7.5');
      if (!foyer) _quitter();
      await tester.pump();
      form.reset();
      await _reposer(tester);
      expect(form.hasUnsavedChanges.value, isFalse);
      _quitter();
      await _reposer(tester);
      expect(_texte(tester, 'latitude'), '');
      expect(form.valueOf('lieu'), _triangle);
      expect(form.hasUnsavedChanges.value, isFalse);
    });
  }

  testWidgets('champ démonté : son signal part avec lui, sans erreur',
      (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(
      tester,
      _Question(),
      champs: <ZFieldSpec>[
        _lieu(condition: const ZCondition.equals('montrer', true)),
      ],
      valeurs: const <String, Object?>{'lieu': null, 'montrer': false},
    );
    form.setValue('montrer', true);
    await tester.pump();
    await tester.pump();
    await tester.enterText(_champ('latitude'), '6.13');
    await tester.pump();
    expect(form.pendingInputNames, <String>['lieu']);
    form.setValue('montrer', false);
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(form.pendingInputNames, isEmpty);
  });

  testWidgets('plein écran : une latitude seule demande confirmation',
      (WidgetTester tester) async {
    await _ouvrir(tester, _Question(), carte: FakeMapAdapter());
    await tester.tap(find.byKey(const Key('z-geo-fullscreen')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'latitude'), '6.13');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('z-geo-fullscreen-keep')), findsOneWidget);
    await tester.tap(find.byKey(const Key('z-geo-fullscreen-keep')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('z-geo-fullscreen-save')), findsOneWidget);
    expect(find.text('6.13'), findsOneWidget);
    // Effacée, elle ne retient plus rien.
    await tester.enterText(find.widgetWithText(TextField, 'latitude'), '');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('z-geo-fullscreen-save')), findsNothing);
  });

  testWidgets('plein écran : la valeur enregistrée remplace la saisie '
      'incomplète d’origine', (WidgetTester tester) async {
    final ZFormController form =
        await _ouvrir(tester, _Question(), carte: FakeMapAdapter());
    await tester.enterText(_champ('latitude'), '5');
    await tester.pump();
    final List<bool> bascules = <bool>[];
    form.hasUnsavedChanges
        .addListener(() => bascules.add(form.hasUnsavedChanges.value));
    await tester.tap(find.byKey(const Key('z-geo-fullscreen')));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'latitude'), '6.13');
    await tester.enterText(find.widgetWithText(TextField, 'longitude'), '1.22');
    await tester.pump();
    await tester.tap(find.byKey(const Key('z-geo-fullscreen-save')));
    await tester.pumpAndSettle();
    expect(form.valueOf('lieu'), const ZGeoPoint(lat: 6.13, lng: 1.22));
    expect(_texte(tester, 'latitude'), '6.13');
    expect(_texte(tester, 'longitude'), '1.22');
    expect(form.pendingInputNames, isEmpty);
    expect(bascules, isEmpty);
  });

  testWidgets('plein écran : « Enregistrer » retient un sommet tapé et pas '
      'ajouté', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question(),
        champs: const <ZFieldSpec>[
          ZFieldSpec(
            name: 'lieu',
            type: EditionFieldType.location,
            label: 'Lieu',
            config: ZGeoFieldConfig(geometry: ZGeoGeometry.polygon),
          ),
        ],
        carte: FakeMapAdapter(),
        valeurs: <String, Object?>{'lieu': _triangle});
    await tester.tap(find.byKey(const Key('z-geo-fullscreen')));
    await tester.pumpAndSettle();
    final Finder enregistrer = find.byKey(const Key('z-geo-fullscreen-save'));
    await tester.enterText(find.widgetWithText(TextField, 'latitude'), '6.13');
    await tester.enterText(find.widgetWithText(TextField, 'longitude'), '1.22');
    await tester.pump();
    await tester.tap(enregistrer);
    await tester.pumpAndSettle();
    expect(enregistrer, findsOneWidget, reason: 'le sommet serait perdu');
    expect(find.text("Ajoutez le point saisi, ou effacez-le, avant "
        "d'enregistrer."), findsOneWidget);
    await tester.tap(find.byKey(const Key('z-geo-add-vertex')));
    await tester.pump();
    await tester.tap(enregistrer);
    await tester.pumpAndSettle();
    expect(enregistrer, findsNothing);
    expect((form.valueOf('lieu')! as ZGeoShape).vertices, hasLength(4));
  });
}
