// Glisser la feuille de `presentFormEdition` : aucune saisie perdue en silence.
//
// Un slot (`sheetFrame`, `floatingActionButton`) fait passer la présentation par
// un adaptateur qui enveloppe le présentateur effectif. S'il ne relayait pas
// `ZGuardedSheetDrag`, la confirmation deviendrait inatteignable par ce geste ;
// s'il l'annonçait toujours, un présentateur tiers perdrait la saisie.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_navigation/zcrud_navigation.dart'
    show ZEditionPresentation;
import 'package:zcrud_screen/zcrud_screen.dart';

Future<void> _ouvrirEtSaisir(
  WidgetTester tester,
  ZConfirmDiscard? onConfirmDiscard, {
  required bool avecSlot,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  late BuildContext hote;
  await tester.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (BuildContext context) {
          hote = context;
          return const Scaffold(body: SizedBox.expand());
        },
      ),
    ),
  );
  unawaited(
    presentFormEdition(
      hote,
      title: 'Édition',
      forcedMode: ZEditionPresentation.sheet,
      onConfirmDiscard: onConfirmDiscard,
      // Un bouton flottant n'a pas de place dans une feuille : il ne change
      // rien au rendu, il fait seulement passer par l'adaptateur.
      floatingActionButton: avecSlot ? const SizedBox.shrink() : null,
      fields: const <ZFieldSpec>[
        ZFieldSpec(name: 'titre', type: EditionFieldType.text, label: 'Titre'),
      ],
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(EditableText), 'saisie');
  await tester.pumpAndSettle();
}

Future<void> _glisser(WidgetTester tester) async {
  await tester.fling(find.text('Édition'), const Offset(0, 500), 2000);
  await tester.pumpAndSettle();
}

void main() {
  for (final bool avecSlot in <bool>[false, true]) {
    final String voie = avecSlot ? 'par l\'adaptateur' : 'directe';

    testWidgets('$voie — avec confirmation : question posée, refus respecté',
        (WidgetTester tester) async {
      int questions = 0;
      await _ouvrirEtSaisir(
        tester,
        () async {
          questions++;
          return false;
        },
        avecSlot: avecSlot,
      );
      await _glisser(tester);
      expect(questions, 1);
      expect(find.text('saisie'), findsOneWidget);
    });

    testWidgets('$voie — sans confirmation : le glissement ne ferme pas',
        (WidgetTester tester) async {
      await _ouvrirEtSaisir(tester, null, avecSlot: avecSlot);
      await _glisser(tester);
      expect(find.text('saisie'), findsOneWidget);
    });
  }
}
