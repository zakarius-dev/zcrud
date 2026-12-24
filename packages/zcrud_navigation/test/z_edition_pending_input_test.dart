/// Le chrome d'édition voit une saisie affichée et pas encore écrite : fermer
/// pose la question, « Enregistrer » l'écrit avant d'appeler l'hôte, ou ne
/// l'appelle pas si elle est illisible.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_navigation/zcrud_navigation.dart';

final Finder _saisie = find.byType(EditableText);

/// Ouvre une feuille portant [champ], où [texte] est tapé et pas écrit : par
/// défaut l'étiquette « mer », pas encore ajoutée.
Future<ZFormController> _ouvrir(
  WidgetTester tester, {
  ZFieldSpec champ =
      const ZFieldSpec(name: 'mots', type: EditionFieldType.tags),
  String texte = 'mer',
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
      fields: <ZFieldSpec>[champ],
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
  await tester.enterText(_saisie, texte);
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

  testWidgets('un nombre illisible n’atteint pas `onSubmit`, et le champ dit '
      'pourquoi', (WidgetTester tester) async {
    final List<Object?> recus = <Object?>[];
    await _ouvrir(
      tester,
      champ: const ZFieldSpec(name: 'n', type: EditionFieldType.number),
      texte: '1.2.3',
      onConfirmDiscard: () async => false,
      onSubmit: (ZFormController form) => recus.add(form.valueOf('n')),
    );
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(recus, isEmpty);
    expect(find.text('Invalid number'), findsOneWidget);
    await tester.enterText(_saisie, '12');
    await tester.tap(find.text('Enregistrer'));
    await tester.pump();
    expect(recus, <Object?>[12]);
  });
}
