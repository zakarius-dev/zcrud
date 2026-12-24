/// Écriture différée : une saisie Markdown affichée mais pas encore écrite
/// n'est jamais perdue en silence — ni à la fermeture, ni à l'enregistrement,
/// ni au démontage, ni au défilement.
///
/// Les deux voies d'écriture sont couvertes : `ctx` (champ servi par le
/// registre, dans un `DynamicEdition`) et `controller` (champ posé à la main).
@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_markdown/zcrud_markdown.dart';

const ZFieldSpec _notes = ZFieldSpec(
    name: 'notes', type: EditionFieldType.inlineMarkdown, label: 'Notes');

const ZMarkdownFieldChrome _differe = ZMarkdownFieldChrome(deferWrites: true);

enum _Voie { ctx, controller }

class _Question {
  int demandes = 0;
  bool reponse = false;

  Future<bool> call() async {
    demandes++;
    return reponse;
  }
}

/// Champs voisins, pour faire défiler le champ riche hors de l'écran.
List<ZFieldSpec> _voisins(int n) => <ZFieldSpec>[
      for (int i = 0; i < n; i++)
        ZFieldSpec(name: 'v$i', type: EditionFieldType.text, label: 'V$i'),
    ];

Widget _formulaire(
  ZFormController form,
  _Voie voie,
  List<ZFieldSpec> champs,
) =>
    switch (voie) {
      _Voie.ctx => DynamicEdition(controller: form, fields: champs),
      _Voie.controller => ListView.builder(
          itemCount: champs.length,
          itemBuilder: (BuildContext context, int i) =>
              champs[i].type == EditionFieldType.inlineMarkdown
                  ? ZMarkdownField(
                      key: ValueKey<String>(champs[i].name),
                      controller: form,
                      field: champs[i],
                      chrome: _differe,
                    )
                  : ZFieldWidget(
                      key: ValueKey<String>(champs[i].name),
                      controller: form,
                      field: champs[i],
                    ),
        ),
    };

/// Ouvre une feuille gardée portant le formulaire, sous un aperçu de la valeur
/// écrite : un widget qui reste monté quand le champ s'en va.
Future<ZFormController> _ouvrir(
  WidgetTester tester,
  _Voie voie,
  _Question question, {
  List<ZFieldSpec> champs = const <ZFieldSpec>[_notes],
  Map<String, Object?> valeurs = const <String, Object?>{'notes': null},
  ZMarkdownFieldChrome chrome = _differe,
  ValueNotifier<bool>? montrer,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(800, 1000);
  addTearDown(tester.view.reset);
  final ZWidgetRegistry registre = ZWidgetRegistry();
  registerZMarkdownFields(registre, chrome: chrome);
  final ZFormController form = ZFormController(initialValues: valeurs);
  addTearDown(form.dispose);
  await tester.pumpWidget(ZcrudScope(
    widgetRegistry: registre,
    child: const MaterialApp(home: Scaffold(body: Text('ACCUEIL'))),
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
            ValueListenableBuilder<Object?>(
              valueListenable: form.fieldListenable('notes'),
              builder: (_, Object? valeur, _) => Text('APERÇU $valeur'),
            ),
            Expanded(
              child: montrer == null
                  ? _formulaire(form, voie, champs)
                  : ValueListenableBuilder<bool>(
                      valueListenable: montrer,
                      builder: (_, bool visible, _) => visible
                          ? _formulaire(form, voie, champs)
                          : const SizedBox(),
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

const List<Map<String, dynamic>> _origine = <Map<String, dynamic>>[
  <String, dynamic>{'insert': 'Origine\n'},
];

void _quitter() => FocusManager.instance.primaryFocus!.unfocus();

QuillController _quill(WidgetTester tester) =>
    tester.widget<QuillEditor>(find.byType(QuillEditor).first).controller;

Future<void> _saisir(WidgetTester tester, String texte) async {
  await tester.tapAt(
      tester.getTopLeft(find.byType(QuillEditor).first) + const Offset(30, 8));
  await tester.pump(const Duration(milliseconds: 500));
  expect(tester.testTextInput.hasAnyClients, isTrue,
      reason: 'l’éditeur doit avoir le foyer');
  await _remplacer(tester, texte);
}

Future<void> _remplacer(WidgetTester tester, String texte) async {
  tester.testTextInput.updateEditingValue(TextEditingValue(
    text: '$texte\n',
    selection: TextSelection.collapsed(offset: texte.length),
  ));
  await tester.pump(const Duration(milliseconds: 16));
}

/// Insère une formule par la barre d'outils, sans jamais donner le foyer à
/// l'éditeur.
Future<void> _insererFormule(WidgetTester tester, String source) async {
  tester
      .widgetList<QuillToolbarCustomButton>(
          find.byType(QuillToolbarCustomButton))
      .firstWhere((QuillToolbarCustomButton b) =>
          b.options.tooltip == 'Insérer une formule')
      .options
      .onPressed!();
  await tester.pumpAndSettle();
  await tester.enterText(
      find.descendant(
          of: find.byType(AlertDialog), matching: find.byType(TextField)),
      source);
  await tester.tap(find.text('OK'));
  await tester.pumpAndSettle();
}

String _affiche(WidgetTester tester) =>
    _quill(tester).document.toPlainText();

Object? _texte(Object? valeur) =>
    valeur is List && valeur.isNotEmpty ? (valeur.first as Map)['insert'] : null;

bool _porteFormule(Object? valeur) =>
    valeur is List &&
    valeur.any((Object? op) {
      final Object? insert = (op! as Map<Object?, Object?>)['insert'];
      return insert is Map && insert.containsKey('latex');
    });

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

Future<Map<String, Object?>?> _enregistrer(ZFormController form) async {
  Map<String, Object?>? envoye;
  final ZEditionSubmitController<void> envoi = ZEditionSubmitController<void>(
    controller: form,
    fields: const <ZFieldSpec>[_notes],
    onSubmit: (Map<String, Object?> valeurs) async {
      envoye = valeurs;
      return const Right<ZFailure, void>(null);
    },
  );
  addTearDown(envoi.dispose);
  await envoi.submit();
  return envoye;
}

void main() {
  for (final _Voie voie in _Voie.values) {
    group('voie ${voie.name}', () {
      for (final MapEntry<String, Future<void> Function(WidgetTester)> geste
          in _fermetures.entries) {
        testWidgets('fermer par ${geste.key} pendant la saisie demande '
            'confirmation, et refuser garde le texte',
            (WidgetTester tester) async {
          final _Question question = _Question();
          await _ouvrir(tester, voie, question);
          await _saisir(tester, 'Bonjour');
          await geste.value(tester);
          await _reposer(tester);
          expect(question.demandes, 1, reason: 'la saisie serait perdue');
          expect(find.text('EN-TETE'), findsOneWidget);
          expect(_affiche(tester), 'Bonjour\n');
        });
      }

      testWidgets('accepter la confirmation ferme',
          (WidgetTester tester) async {
        final _Question question = _Question()..reponse = true;
        await _ouvrir(tester, voie, question);
        await _saisir(tester, 'Bonjour');
        await tester.binding.handlePopRoute();
        await _reposer(tester);
        expect(question.demandes, 1);
        expect(find.text('EN-TETE'), findsNothing);
      });

      testWidgets('effacer la saisie rend la fermeture libre',
          (WidgetTester tester) async {
        final _Question question = _Question();
        await _ouvrir(tester, voie, question);
        await _saisir(tester, 'Bonjour');
        await _remplacer(tester, '');
        await tester.binding.handlePopRoute();
        await _reposer(tester);
        expect(question.demandes, 0);
        expect(find.text('EN-TETE'), findsNothing);
      });

      testWidgets('enregistrer sans quitter le champ envoie le texte affiché',
          (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, voie, _Question());
        await _saisir(tester, 'Bonjour');
        final Map<String, Object?>? envoye = await _enregistrer(form);
        expect(_texte(envoye?['notes']), 'Bonjour\n');
        await _reposer(tester);
      });

      testWidgets('une formule insérée sans foyer est protégée à la fermeture '
          'et part à l’enregistrement', (WidgetTester tester) async {
        final _Question question = _Question();
        final ZFormController form = await _ouvrir(tester, voie, question);
        await _insererFormule(tester, 'x^2');
        await tester.binding.handlePopRoute();
        await _reposer(tester);
        expect(question.demandes, 1);
        final Map<String, Object?>? envoye = await _enregistrer(form);
        expect(_porteFormule(envoye?['notes']), isTrue);
        await _reposer(tester);
      });

      testWidgets('une formule insérée sans foyer survit au défilement',
          (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(
          tester,
          voie,
          _Question(),
          champs: <ZFieldSpec>[_notes, ..._voisins(40)],
        );
        await _insererFormule(tester, 'x^2');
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
        expect(find.byType(QuillEditor), findsOneWidget);
        final Map<String, Object?>? envoye = await _enregistrer(form);
        expect(_porteFormule(envoye?['notes']), isTrue);
        await _reposer(tester);
      });

      testWidgets('une mise en forme, à longueur égale, est signalée elle aussi',
          (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, voie, _Question(),
            valeurs: const <String, Object?>{
              'notes': <Map<String, dynamic>>[
                <String, dynamic>{'insert': 'Bonjour\n'},
              ],
            });
        final QuillController quill = _quill(tester);
        quill.formatText(0, 7, Attribute.bold);
        await tester.pump();
        expect(form.pendingInputNames, <String>['notes']);
        quill.formatText(0, 7, Attribute.clone(Attribute.bold, null));
        await tester.pump();
        expect(form.pendingInputNames, isEmpty);
      });

      testWidgets('le signal bascule une fois pour cent frappes, sans '
          'reconstruire le champ ni écrire la tranche',
          (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, voie, _Question());
        await _saisir(tester, 'x');
        final List<bool> bascules = <bool>[];
        form.hasUnsavedChanges
            .addListener(() => bascules.add(form.hasUnsavedChanges.value));
        int ecritures = 0;
        form.fieldListenable('notes').addListener(() => ecritures++);
        for (int i = 2; i <= 100; i++) {
          await _remplacer(tester, 'x' * i);
        }
        expect(bascules, isEmpty, reason: 'déjà signalé à la première frappe');
        expect(form.hasUnsavedChanges.value, isTrue);
        expect(ecritures, 0);
        _quitter();
        await _reposer(tester);
        expect(ecritures, 1);
        expect(_texte(form.valueOf('notes')), '${'x' * 100}\n');
        expect(form.pendingInputNames, isEmpty);
        expect(bascules, isEmpty,
            reason: 'écrit d’abord, signal retiré ensuite');
      });

      for (final bool ecrit in <bool>[false, true]) {
        testWidgets(
            'reset() pendant la saisie rend aussitôt le texte d’origine, sans '
            'jamais écrire celui qu’il abandonne'
            '${ecrit ? ', même après une première écriture' : ''}',
            (WidgetTester tester) async {
          final ZFormController form = await _ouvrir(tester, voie, _Question(),
              valeurs: const <String, Object?>{'notes': _origine});
          if (ecrit) {
            await _saisir(tester, 'Écrit');
            form.commitPendingInputs();
            await tester.pump();
            await _remplacer(tester, 'Abandonné');
          } else {
            await _saisir(tester, 'Abandonné');
          }
          expect(form.pendingInputNames, <String>['notes']);
          form.reset();
          await tester.pump();
          expect(_affiche(tester), 'Origine\n');
          await _reposer(tester);
          expect(_affiche(tester), 'Origine\n');
          expect(_texte(form.valueOf('notes')), 'Origine\n');
          expect(form.hasUnsavedChanges.value, isFalse);
        });
      }

      testWidgets('un texte abandonné par reset() ne s’écrit pas non plus au '
          'démontage', (WidgetTester tester) async {
        final ValueNotifier<bool> montrer = ValueNotifier<bool>(true);
        addTearDown(montrer.dispose);
        final ZFormController form = await _ouvrir(tester, voie, _Question(),
            valeurs: const <String, Object?>{'notes': _origine},
            montrer: montrer);
        await _saisir(tester, 'Abandonné');
        form.reset();
        montrer.value = false;
        await _reposer(tester);
        expect(find.byType(QuillEditor), findsNothing);
        expect(_texte(form.valueOf('notes')), 'Origine\n');
        expect(form.hasUnsavedChanges.value, isFalse);
      });

      testWidgets('reprendre sa saisie après un reset() la garde',
          (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, voie, _Question());
        await _saisir(tester, 'Bon');
        form.reset();
        await _remplacer(tester, 'Bonjour');
        expect(form.hasUnsavedChanges.value, isTrue);
        _quitter();
        await _reposer(tester);
        expect(_affiche(tester), 'Bonjour\n');
        expect(_texte(form.valueOf('notes')), 'Bonjour\n');
      });

      testWidgets('reset() hors foyer retire aussitôt ce qui n’est pas écrit',
          (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, voie, _Question(),
            valeurs: const <String, Object?>{'notes': _origine});
        await _insererFormule(tester, 'x^2');
        expect(form.pendingInputNames, <String>['notes']);
        form.reset();
        await tester.pump();
        expect(_affiche(tester), 'Origine\n');
        expect(form.hasUnsavedChanges.value, isFalse);
      });

      testWidgets('une valeur chargée pendant que le champ a le foyer '
          's’affiche quand il le perd', (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, voie, _Question());
        await _saisir(tester, 'Bonjour');
        form.commitPendingInputs();
        await tester.pump();
        form.reseed(const <String, Object?>{'notes': _origine});
        await _reposer(tester);
        expect(_affiche(tester), 'Bonjour\n');
        _quitter();
        await _reposer(tester);
        expect(_affiche(tester), 'Origine\n');
        expect(form.hasUnsavedChanges.value, isFalse);
      });

      testWidgets('une valeur chargée pendant une saisie en attente ne '
          'l’efface pas', (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, voie, _Question());
        await _saisir(tester, 'Bonjour');
        form.reseed(const <String, Object?>{'notes': _origine});
        await _reposer(tester);
        expect(form.hasUnsavedChanges.value, isTrue);
        _quitter();
        await _reposer(tester);
        expect(_affiche(tester), 'Bonjour\n');
        expect(_texte(form.valueOf('notes')), 'Bonjour\n');
        expect(form.isDirty.value, isTrue);
      });

      for (final bool enregistrer in <bool>[true, false]) {
        testWidgets('retaper après un reset() le texte déjà écrit l’écrit à '
            'nouveau (${enregistrer ? 'enregistrer' : 'sortie du champ'})',
            (WidgetTester tester) async {
          final ZFormController form = await _ouvrir(tester, voie, _Question(),
              valeurs: const <String, Object?>{'notes': _origine});
          await _saisir(tester, 'Version 2');
          form.commitPendingInputs();
          await tester.pump();
          expect(_texte(form.valueOf('notes')), 'Version 2\n');
          form.reset();
          await _reposer(tester);
          await _remplacer(tester, 'Version 2 b');
          await _remplacer(tester, 'Version 2');
          expect(form.hasUnsavedChanges.value, isTrue,
              reason: 'le texte affiché n’est pas celui du formulaire');
          if (enregistrer) {
            expect(_texte((await _enregistrer(form))!['notes']), 'Version 2\n');
          } else {
            _quitter();
          }
          await _reposer(tester);
          expect(_affiche(tester), 'Version 2\n');
          expect(_texte(form.valueOf('notes')), 'Version 2\n');
        });
      }

      testWidgets('effacer sa saisie après l’arrivée d’une valeur : le champ '
          'vide qu’on voit est celui qui s’écrit', (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, voie, _Question());
        await _saisir(tester, 'Bonjour');
        form.reseed(const <String, Object?>{'notes': _origine});
        await _reposer(tester);
        await _remplacer(tester, '');
        expect(form.hasUnsavedChanges.value, isTrue);
        _quitter();
        await _reposer(tester);
        expect(_affiche(tester), '\n');
        expect(_texte(form.valueOf('notes')) ?? '\n', '\n');
      });

      testWidgets('champ démonté pendant la saisie : aucune erreur, et la '
          'saisie est écrite', (WidgetTester tester) async {
        final ValueNotifier<bool> montrer = ValueNotifier<bool>(true);
        addTearDown(montrer.dispose);
        final ZFormController form =
            await _ouvrir(tester, voie, _Question(), montrer: montrer);
        await _saisir(tester, 'Bonjour');
        final List<bool> bascules = <bool>[];
        form.hasUnsavedChanges
            .addListener(() => bascules.add(form.hasUnsavedChanges.value));
        montrer.value = false;
        await tester.pump();
        expect(tester.takeException(), isNull);
        expect(find.byType(QuillEditor), findsNothing);
        expect(_texte(form.valueOf('notes')), 'Bonjour\n');
        expect(form.pendingInputNames, isEmpty);
        expect(bascules, isEmpty,
            reason: 'écrit d’abord, signal retiré ensuite');
        await _reposer(tester);
      });
    });
  }

  group('éditeur plein écran', () {
    const ZFieldSpec corps = ZFieldSpec(
        name: 'notes', type: EditionFieldType.markdown, label: 'Notes');
    final Finder editeur = find.byType(ZRichTextFullscreenDialog);
    final Finder rester = find.byKey(const Key('z-richtext-dialog-keep'));
    final Finder abandonner =
        find.byKey(const Key('z-richtext-dialog-discard'));

    Future<ZFormController> ouvrir(WidgetTester tester) async {
      final ZFormController form = await _ouvrir(
          tester, _Voie.ctx, _Question(),
          champs: const <ZFieldSpec>[corps],
          valeurs: const <String, Object?>{'notes': _origine});
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(editeur, findsOneWidget);
      return form;
    }

    Future<void> taper(WidgetTester tester, String texte) async {
      await tester.tapAt(tester.getTopLeft(
              find.descendant(of: editeur, matching: find.byType(QuillEditor))) +
          const Offset(30, 8));
      await tester.pump(const Duration(milliseconds: 500));
      await _remplacer(tester, texte);
    }

    String affiche(WidgetTester tester) => tester
        .widget<QuillEditor>(
            find.descendant(of: editeur, matching: find.byType(QuillEditor)))
        .controller
        .document
        .toPlainText();

    for (final (String nom, Future<void> Function(WidgetTester) fermer)
        in <(String, Future<void> Function(WidgetTester))>[
      ('voile', (WidgetTester t) => t.tapAt(const Offset(5, 5))),
      ('retour système', _fermetures['retour système']!),
    ]) {
      testWidgets('fermer par $nom un texte modifié demande confirmation, et '
          'refuser le garde', (WidgetTester tester) async {
        final ZFormController form = await ouvrir(tester);
        await taper(tester, 'Long texte');
        await fermer(tester);
        await tester.pumpAndSettle();
        expect(editeur, findsOneWidget, reason: 'le texte serait perdu');
        await tester.tap(rester);
        await tester.pumpAndSettle();
        expect(editeur, findsOneWidget);
        expect(affiche(tester), 'Long texte\n');
        // La question revient tant que le texte n’est ni validé ni abandonné.
        await fermer(tester);
        await tester.pumpAndSettle();
        await tester.tap(abandonner);
        await tester.pumpAndSettle();
        expect(editeur, findsNothing);
        expect(_texte(form.valueOf('notes')), 'Origine\n');
      });

      testWidgets('fermer par $nom un texte intact, ou remis à l’identique, ne '
          'demande rien', (WidgetTester tester) async {
        await ouvrir(tester);
        await taper(tester, 'Autre');
        await _remplacer(tester, 'Origine');
        await fermer(tester);
        await tester.pumpAndSettle();
        expect(rester, findsNothing);
        expect(editeur, findsNothing);
      });
    }

    testWidgets('« Annuler » reste un abandon explicite, sans question',
        (WidgetTester tester) async {
      final ZFormController form = await ouvrir(tester);
      await taper(tester, 'Long texte');
      await tester.tap(find.byKey(const Key('z-richtext-dialog-cancel')));
      await tester.pumpAndSettle();
      expect(editeur, findsNothing);
      expect(_texte(form.valueOf('notes')), 'Origine\n');
    });
  });

  testWidgets('sans écriture différée aussi, une valeur chargée pendant la '
      'saisie s’affiche à la sortie du champ', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(
        tester, _Voie.ctx, _Question(),
        chrome: const ZMarkdownFieldChrome());
    await _saisir(tester, 'Bonjour');
    expect(_texte(form.valueOf('notes')), 'Bonjour\n');
    expect(form.pendingInputNames, isEmpty, reason: 'écrit à chaque frappe');
    form.reset();
    await _reposer(tester);
    expect(_affiche(tester), 'Bonjour\n');
    _quitter();
    await _reposer(tester);
    expect(_affiche(tester), '\n');
    expect(form.hasUnsavedChanges.value, isFalse);
  });

  testWidgets('éditeur rebranché sur un autre formulaire : son signal le suit',
      (WidgetTester tester) async {
    final ZFormController ancien = ZFormController();
    final ZFormController nouveau = ZFormController();
    addTearDown(ancien.dispose);
    addTearDown(nouveau.dispose);
    final ValueNotifier<ZFormController> courant =
        ValueNotifier<ZFormController>(ancien);
    addTearDown(courant.dispose);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ValueListenableBuilder<ZFormController>(
          valueListenable: courant,
          builder: (_, ZFormController form, _) => ZMarkdownField(
              controller: form, field: _notes, chrome: _differe),
        ),
      ),
    ));
    await _saisir(tester, 'Bonjour');
    expect(ancien.pendingInputNames, <String>['notes']);
    courant.value = nouveau;
    await tester.pump();
    expect(tester.takeException(), isNull);
    expect(ancien.pendingInputNames, isEmpty);
    expect(nouveau.pendingInputNames, <String>['notes']);
    nouveau.commitPendingInputs();
    expect(_texte(nouveau.valueOf('notes')), 'Bonjour\n');
    expect(ancien.valueOf('notes'), isNull);
    await _reposer(tester);
  });

  testWidgets('hors formulaire, le champ différé écrit toujours à la sortie',
      (WidgetTester tester) async {
    final List<Object?> ecrites = <Object?>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ZMarkdownField.fromContext(
          ctx: ZFieldWidgetContext(
              field: _notes, value: null, onChanged: ecrites.add),
          mode: ZMarkdownFieldMode.inline,
          chrome: _differe,
        ),
      ),
    ));
    await _saisir(tester, 'Bonjour');
    expect(ecrites, isEmpty);
    _quitter();
    await _reposer(tester);
    expect(tester.takeException(), isNull);
    expect(_texte(ecrites.single), 'Bonjour\n');
  });

  testWidgets('champ conditionnel masqué pendant la saisie : aucune erreur, et '
      'la saisie est écrite', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(
      tester,
      _Voie.ctx,
      _Question(),
      champs: const <ZFieldSpec>[
        ZFieldSpec(
          name: 'notes',
          type: EditionFieldType.inlineMarkdown,
          label: 'Notes',
          condition: ZCondition.equals('montrer', true),
        ),
      ],
      valeurs: const <String, Object?>{'notes': null, 'montrer': false},
    );
    form.setValue('montrer', true);
    await tester.pump();
    await tester.pump();
    await _saisir(tester, 'Bonjour');
    form.setValue('montrer', false);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull);
    expect(find.byType(QuillEditor), findsNothing);
    await _reposer(tester);
    expect(_texte(form.valueOf('notes')), 'Bonjour\n');
  });
}
