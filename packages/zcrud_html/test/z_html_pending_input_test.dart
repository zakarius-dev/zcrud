/// Une saisie HTML affichée mais pas encore écrite n'est jamais perdue en
/// silence : ni à la fermeture, ni à l'enregistrement, ni au démontage.
///
/// Le champ n'écrit qu'après un court repos (400 ms). Toute frappe suivie
/// aussitôt d'un geste de fermeture ou d'un « Enregistrer » tombe dans cette
/// fenêtre.
@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_quill/flutter_quill.dart' show QuillEditor;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_html/zcrud_html.dart';

const ZFieldSpec _note =
    ZFieldSpec(name: 'note', type: EditionFieldType.html, label: 'Note');

/// Nombre de confirmations demandées, et réponse rendue.
class _Question {
  int demandes = 0;
  bool reponse = false;

  Future<bool> call() async {
    demandes++;
    return reponse;
  }
}

/// Ouvre une feuille gardée portant [champs] dans un vrai formulaire, sous un
/// aperçu de la valeur écrite : un widget qui reste monté quand le champ s'en va.
Future<ZFormController> _ouvrir(
  WidgetTester tester,
  _Question question, {
  List<ZFieldSpec> champs = const <ZFieldSpec>[_note],
  Map<String, Object?> valeurs = const <String, Object?>{'note': ''},
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(600, 1000);
  addTearDown(tester.view.reset);
  final ZWidgetRegistry registre = ZWidgetRegistry();
  registerZHtmlFields(registre);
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
              valueListenable: form.fieldListenable('note'),
              builder: (_, Object? valeur, _) => Text('APERÇU $valeur'),
            ),
            Expanded(child: DynamicEdition(controller: form, fields: champs)),
          ],
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  expect(find.text('EN-TETE'), findsOneWidget);
  return form;
}

/// Saisie RÉELLE : l'appui donne le foyer, la suite passe par la méthode
/// d'entrée du système, comme au clavier.
Future<void> _saisir(WidgetTester tester, String texte) async {
  await tester.tapAt(
      tester.getTopLeft(find.byType(QuillEditor).first) + const Offset(30, 12));
  await tester.pump(const Duration(milliseconds: 500));
  expect(tester.testTextInput.hasAnyClients, isTrue,
      reason: 'l’éditeur doit avoir le foyer');
  await _remplacer(tester, texte);
}

/// Remplace le texte affiché par [texte], par la même voie.
Future<void> _remplacer(WidgetTester tester, String texte) async {
  tester.testTextInput.updateEditingValue(TextEditingValue(
    text: '$texte\n',
    selection: TextSelection.collapsed(offset: texte.length),
  ));
  await tester.pump(const Duration(milliseconds: 16));
}

/// Insère un filet par la barre d'outils, sans donner le foyer à l'éditeur.
Future<void> _insererFilet(WidgetTester tester) async {
  final Finder bouton =
      find.byKey(const ValueKey<String>('z.html.insertRule'));
  await tester.ensureVisible(bouton);
  await tester.pumpAndSettle();
  await tester.tap(bouton);
  await tester.pump(const Duration(milliseconds: 16));
}

String _affiche(WidgetTester tester) => tester
    .widget<QuillEditor>(find.byType(QuillEditor).first)
    .controller
    .document
    .toPlainText();

/// Les trois gestes de fermeture.
final Map<String, Future<void> Function(WidgetTester)> _fermetures =
    <String, Future<void> Function(WidgetTester)>{
  'glissement': (WidgetTester t) =>
      t.fling(find.text('EN-TETE'), const Offset(0, 500), 2500),
  'voile': (WidgetTester t) => t.tapAt(const Offset(300, 20)),
  'retour système': (WidgetTester t) async {
    await t.binding.handlePopRoute();
  },
};

Future<void> _reposer(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  for (final MapEntry<String, Future<void> Function(WidgetTester)> voie
      in _fermetures.entries) {
    testWidgets('fermer par ${voie.key} aussitôt après une frappe demande '
        'confirmation, et refuser garde le texte', (WidgetTester tester) async {
      final _Question question = _Question();
      await _ouvrir(tester, question);
      await _saisir(tester, 'Bonjour');
      await voie.value(tester);
      await _reposer(tester);
      expect(question.demandes, 1, reason: 'la saisie serait perdue');
      expect(find.text('EN-TETE'), findsOneWidget);
      expect(_affiche(tester), 'Bonjour\n');
    });
  }

  testWidgets('accepter la confirmation ferme', (WidgetTester tester) async {
    final _Question question = _Question()..reponse = true;
    await _ouvrir(tester, question);
    await _saisir(tester, 'Bonjour');
    await tester.binding.handlePopRoute();
    await _reposer(tester);
    expect(question.demandes, 1);
    expect(find.text('EN-TETE'), findsNothing);
  });

  testWidgets('effacer la saisie rend la fermeture libre',
      (WidgetTester tester) async {
    final _Question question = _Question();
    await _ouvrir(tester, question);
    await _saisir(tester, 'Bonjour');
    await _remplacer(tester, '');
    await _reposer(tester);
    await tester.binding.handlePopRoute();
    await _reposer(tester);
    expect(question.demandes, 0);
    expect(find.text('EN-TETE'), findsNothing);
  });

  testWidgets('enregistrer aussitôt après une frappe envoie le texte affiché',
      (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question());
    await _saisir(tester, 'Bonjour');
    Map<String, Object?>? envoye;
    final ZEditionSubmitController<void> envoi =
        ZEditionSubmitController<void>(
      controller: form,
      fields: const <ZFieldSpec>[_note],
      onSubmit: (Map<String, Object?> valeurs) async {
        envoye = valeurs;
        return const Right<ZFailure, void>(null);
      },
    );
    addTearDown(envoi.dispose);
    await envoi.submit();
    expect(envoye?['note'], '<p>Bonjour</p>');
    await _reposer(tester);
  });

  testWidgets(
      'champ conditionnel masqué aussitôt après une frappe : aucune erreur, et '
      'la saisie est écrite', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(
      tester,
      _Question(),
      champs: const <ZFieldSpec>[
        ZFieldSpec(
          name: 'note',
          type: EditionFieldType.html,
          label: 'Note',
          condition: ZCondition.equals('montrer', true),
        ),
      ],
      valeurs: const <String, Object?>{'note': '', 'montrer': false},
    );
    form.setValue('montrer', true);
    await tester.pump();
    await tester.pump();
    await _saisir(tester, 'Bonjour');
    // Revenu à sa valeur d'origine, ce champ ne rend plus le formulaire
    // modifié : c'est l'écriture du champ démonté qui fera basculer le signal
    // écouté par le garde, resté monté.
    form.setValue('montrer', false);
    await tester.pump(const Duration(milliseconds: 16));
    expect(tester.takeException(), isNull);
    expect(find.byType(QuillEditor), findsNothing);
    await _reposer(tester);
    expect(form.valueOf('note'), '<p>Bonjour</p>');
  });

  testWidgets(
      'le signal bascule une fois pour cent frappes, et l’écriture ne le fait '
      'pas retomber', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question());
    final List<bool> bascules = <bool>[];
    form.hasUnsavedChanges
        .addListener(() => bascules.add(form.hasUnsavedChanges.value));
    await _saisir(tester, 'x');
    for (int i = 2; i <= 100; i++) {
      await _remplacer(tester, 'x' * i);
    }
    expect(bascules, <bool>[true]);
    expect(form.pendingInputNames, <String>['note']);
    expect(form.isDirty.value, isFalse, reason: 'rien n’est encore écrit');
    await _reposer(tester);
    expect(form.valueOf('note'), '<p>${'x' * 100}</p>');
    expect(form.pendingInputNames, isEmpty);
    expect(bascules, <bool>[true]);
  });

  for (final bool ecrit in <bool>[false, true]) {
    testWidgets(
        'reset() pendant la saisie rend aussitôt le texte d’origine, sans '
        'jamais écrire celui qu’il abandonne'
        '${ecrit ? ', même après une première écriture' : ''}',
        (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(
        tester,
        _Question(),
        valeurs: const <String, Object?>{'note': '<p>Origine</p>'},
      );
      if (ecrit) {
        await _saisir(tester, 'Écrit');
        await _reposer(tester);
        expect(form.valueOf('note'), '<p>Écrit</p>');
        await _remplacer(tester, 'Abandonné');
      } else {
        await _saisir(tester, 'Abandonné');
      }
      form.reset();
      await tester.pump();
      expect(_affiche(tester), 'Origine\n');
      await _reposer(tester);
      expect(_affiche(tester), 'Origine\n');
      expect(form.valueOf('note'), '<p>Origine</p>');
      expect(form.hasUnsavedChanges.value, isFalse);
    });
  }

  for (final String origine in <String>['<p>Origine</p>', ' ']) {
    testWidgets('reset() hors foyer retire aussitôt ce qui n’est pas écrit '
        '(« $origine »)', (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question(),
          valeurs: <String, Object?>{'note': origine});
      final String avant = _affiche(tester);
      await _insererFilet(tester);
      expect(_affiche(tester), isNot(avant));
      expect(form.pendingInputNames, <String>['note']);
      form.reset();
      await tester.pump();
      expect(_affiche(tester), avant);
      await _reposer(tester);
      expect(form.valueOf('note'), origine);
      expect(form.hasUnsavedChanges.value, isFalse);
    });
  }

  testWidgets('une valeur chargée hors foyer remplace une insertion en attente, '
      'et son signal', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question());
    await _insererFilet(tester);
    form.reseed(<String, Object?>{'note': '<p>Chargé</p>'});
    await tester.pump();
    expect(_affiche(tester), 'Chargé\n');
    expect(form.hasUnsavedChanges.value, isFalse);
    await _reposer(tester);
    expect(form.valueOf('note'), '<p>Chargé</p>');
  });

  testWidgets('hors formulaire, une valeur reçue pendant la frappe ne remplace '
      'pas le texte envoyé', (WidgetTester tester) async {
    final List<Object?> envoyees = <Object?>[];
    final ZWidgetRegistry registre = ZWidgetRegistry();
    registerZHtmlFields(registre);
    Widget page(String valeur) => MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (BuildContext context) => registre.builderFor('html')(
                context,
                ZFieldWidgetContext(
                    field: _note, value: valeur, onChanged: envoyees.add),
              ),
            ),
          ),
        );
    await tester.pumpWidget(page(''));
    await _saisir(tester, 'Bonjour');
    await tester.pumpWidget(page('<p>Reçu</p>'));
    FocusManager.instance.primaryFocus!.unfocus();
    await _reposer(tester);
    expect(envoyees, <Object?>['<p>Bonjour</p>']);
    expect(_affiche(tester), 'Bonjour\n');
  });

  testWidgets('reprendre sa saisie après un reset() la garde',
      (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question());
    await _saisir(tester, 'Bon');
    form.reset();
    await _remplacer(tester, 'Bonjour');
    expect(form.hasUnsavedChanges.value, isTrue);
    FocusManager.instance.primaryFocus!.unfocus();
    await _reposer(tester);
    expect(_affiche(tester), 'Bonjour\n');
    expect(form.valueOf('note'), '<p>Bonjour</p>');
  });

  testWidgets(
      'une valeur chargée pendant que le champ a le foyer s’affiche quand il le '
      'perd', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question());
    await _saisir(tester, 'Bonjour');
    await _reposer(tester);
    form.reseed(<String, Object?>{'note': '<p>Chargé</p>'});
    await _reposer(tester);
    expect(_affiche(tester), 'Bonjour\n');
    FocusManager.instance.primaryFocus!.unfocus();
    await _reposer(tester);
    expect(_affiche(tester), 'Chargé\n');
    expect(form.valueOf('note'), '<p>Chargé</p>');
    expect(form.hasUnsavedChanges.value, isFalse);
  });

  for (final bool enregistrer in <bool>[true, false]) {
    testWidgets('retaper après un reset() le texte déjà écrit l’écrit à nouveau '
        '(${enregistrer ? 'enregistrer' : 'sortie du champ'})',
        (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question(),
          valeurs: const <String, Object?>{'note': '<p>Origine</p>'});
      await _saisir(tester, 'Version 2');
      await _reposer(tester);
      expect(form.valueOf('note'), '<p>Version 2</p>');
      form.reset();
      await _reposer(tester);
      expect(form.valueOf('note'), '<p>Origine</p>');
      await _remplacer(tester, 'Version 2 b');
      await _remplacer(tester, 'Version 2');
      if (enregistrer) {
        form.commitPendingInputs();
      } else {
        FocusManager.instance.primaryFocus!.unfocus();
      }
      await _reposer(tester);
      expect(_affiche(tester), 'Version 2\n');
      expect(form.valueOf('note'), '<p>Version 2</p>');
    });
  }

  testWidgets('effacer sa saisie après l’arrivée d’une valeur : le champ vide '
      'qu’on voit est celui qui s’écrit', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question());
    await _saisir(tester, 'B');
    form.reseed(const <String, Object?>{'note': '<p>Chargé</p>'});
    await tester.pump(const Duration(milliseconds: 16));
    await _remplacer(tester, '');
    await _reposer(tester);
    FocusManager.instance.primaryFocus!.unfocus();
    await _reposer(tester);
    expect(_affiche(tester), '\n');
    expect(form.valueOf('note'), isNot('<p>Chargé</p>'));
  });
}
