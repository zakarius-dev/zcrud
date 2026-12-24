/// Le chrome d'édition voit une saisie affichée et pas encore écrite : fermer la
/// demande, « Enregistrer » l'écrit avant d'appeler l'hôte.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_navigation/zcrud_navigation.dart';

final Finder _saisie = find.byType(EditableText);

/// Ouvre une feuille portant un champ d'étiquettes, « mer » tapé et non ajouté.
Future<ZFormController> _ouvrir(
  WidgetTester tester, {
  required ZConfirmDiscard onConfirmDiscard,
  void Function(ZFormController form)? onSubmit,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(500, 900);
  addTearDown(tester.view.reset);
  final ZFormController form = ZFormController();
  addTearDown(form.dispose);
  await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('ACCUEIL'))));
  unawaited(presentEdition<void>(
    tester.element(find.text('ACCUEIL')),
    forcedMode: ZEditionPresentation.sheet,
    builder: (_) => DynamicEdition(
      controller: form,
      shrinkWrap: true,
      fields: const <ZFieldSpec>[
        ZFieldSpec(name: 'mots', type: EditionFieldType.tags),
      ],
    ),
    chrome: ZEditionChrome(
      title: 'EN-TETE',
      submitLabel: 'Enregistrer',
      formController: form,
      onConfirmDiscard: onConfirmDiscard,
      onSubmit: onSubmit == null ? null : () => onSubmit(form),
    ),
  ));
  await tester.pumpAndSettle();
  await tester.enterText(_saisie, 'mer');
  await tester.pump();
  return form;
}

void main() {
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
      int demandes = 0;
      bool reponse = false;
      await _ouvrir(tester, onConfirmDiscard: () async {
        demandes++;
        return reponse;
      });
      await geste.value(tester);
      await tester.pumpAndSettle();
      expect(demandes, 1);
      expect(tester.widget<EditableText>(_saisie).controller.text, 'mer');
      reponse = true;
      await geste.value(tester);
      await tester.pumpAndSettle();
      expect(demandes, 2);
      expect(find.text('EN-TETE'), findsNothing);
    });
  }

  testWidgets('effacer la saisie rend la fermeture libre',
      (WidgetTester tester) async {
    int demandes = 0;
    await _ouvrir(tester, onConfirmDiscard: () async {
      demandes++;
      return false;
    });
    await tester.enterText(_saisie, '');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(demandes, 0);
    expect(find.text('EN-TETE'), findsNothing);
  });

  testWidgets('un hôte qui lit la valeur dans `onSubmit` reçoit la saisie',
      (WidgetTester tester) async {
    Object? recu;
    await _ouvrir(
      tester,
      onConfirmDiscard: () async => false,
      onSubmit: (ZFormController form) => recu = form.valueOf('mots'),
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(recu, <String>['mer']);
  });
}
