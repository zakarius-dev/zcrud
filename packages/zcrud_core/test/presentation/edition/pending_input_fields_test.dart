/// Champs du cœur dont une saisie peut rester **affichée sans être écrite** :
/// nombre invalide, étiquette tapée et non validée, et les mêmes dans une
/// sous-liste, un élément dynamique ou une étape.
@TestOn('vm')
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '_pending_input_harness.dart';

const ZFieldSpec _montant =
    ZFieldSpec(name: 'montant', type: EditionFieldType.number, label: 'Montant');

const ZFieldSpec _etiquettes =
    ZFieldSpec(name: 'mots', type: EditionFieldType.tags, label: 'Mots-clés');

const ZFieldSpec _lignes = ZFieldSpec(
  name: 'lignes',
  type: EditionFieldType.subItems,
  label: 'Lignes',
  config: ZSubListConfig(
    itemFields: <ZFieldSpec>[_etiquettes],
    displayMode: ZSubListDisplayMode.inline,
  ),
);

const ZFieldSpec _fiche = ZFieldSpec(
  name: 'fiche',
  type: EditionFieldType.dynamicItem,
  label: 'Fiche',
  config: ZSubListConfig(itemFields: <ZFieldSpec>[_etiquettes]),
);

/// Champ de saisie d'une étiquette (celui qui précède le bouton d'ajout).
Finder get _ajout => find.descendant(
      of: find.byType(ZTagsFieldWidget),
      matching: find.byType(TextField),
    );

String _texte(WidgetTester tester, Finder champ) =>
    tester.widget<TextField>(champ).controller!.text;

void main() {
  /// Un cas = un champ, sa graine, son contrôle de saisie et un texte qui
  /// s'affiche sans s'écrire.
  final Map<String,
          (ZFieldSpec, Map<String, Object?>, Finder Function(), String)> cas =
      <String, (ZFieldSpec, Map<String, Object?>, Finder Function(), String)>{
    'nombre invalide': (
      _montant,
      <String, Object?>{'montant': null},
      () => find.byType(TextField),
      '1.2.3',
    ),
    'étiquette non validée': (
      _etiquettes,
      <String, Object?>{'mots': null},
      () => _ajout,
      'urgent',
    ),
    'étiquette dans une sous-liste': (
      _lignes,
      <String, Object?>{
        'lignes': <Map<String, dynamic>>[
          <String, dynamic>{'mots': null},
        ],
      },
      () => _ajout,
      'urgent',
    ),
    'étiquette dans un élément dynamique': (
      _fiche,
      <String, Object?>{
        'fiche': <String, dynamic>{'mots': null},
      },
      () => _ajout,
      'urgent',
    ),
  };

  for (final MapEntry<String,
          (ZFieldSpec, Map<String, Object?>, Finder Function(), String)> e
      in cas.entries) {
    final (
      ZFieldSpec champ,
      Map<String, Object?> graine,
      Finder Function() saisie,
      String texte
    ) = e.value;
    group(e.key, () {
      for (final MapEntry<String, Future<void> Function(WidgetTester)> geste
          in fermetures.entries) {
        testWidgets('fermer par ${geste.key} demande confirmation, et refuser '
            'garde le texte', (WidgetTester tester) async {
          final Question question = Question();
          await ouvrirFeuille(tester, question,
              champs: <ZFieldSpec>[champ], valeurs: graine);
          await tester.enterText(saisie(), texte);
          await tester.pump();
          await geste.value(tester);
          await reposer(tester);
          expect(question.demandes, 1, reason: 'la saisie serait perdue');
          expect(find.text('EN-TETE'), findsOneWidget);
          expect(_texte(tester, saisie()), texte);
        });
      }

      testWidgets('accepter la confirmation ferme',
          (WidgetTester tester) async {
        final Question question = Question()..reponse = true;
        await ouvrirFeuille(tester, question,
            champs: <ZFieldSpec>[champ], valeurs: graine);
        await tester.enterText(saisie(), texte);
        await tester.pump();
        await retourSysteme(tester);
        await reposer(tester);
        expect(question.demandes, 1);
        expect(find.text('EN-TETE'), findsNothing);
      });

      testWidgets('effacer la saisie rend la fermeture libre',
          (WidgetTester tester) async {
        final Question question = Question();
        await ouvrirFeuille(tester, question,
            champs: <ZFieldSpec>[champ], valeurs: graine);
        await tester.enterText(saisie(), texte);
        await tester.pump();
        await tester.enterText(saisie(), '');
        await tester.pump();
        await retourSysteme(tester);
        await reposer(tester);
        expect(question.demandes, 0);
        expect(find.text('EN-TETE'), findsNothing);
      });
    });
  }

  testWidgets('un nombre illisible reste à la sortie du champ, et la fermeture '
      'demande confirmation', (WidgetTester tester) async {
    final Question question = Question();
    await ouvrirFeuille(tester, question,
        champs: const <ZFieldSpec>[_montant],
        valeurs: const <String, Object?>{'montant': null});
    await tester.enterText(find.byType(TextField), '1.2.3');
    await tester.pump();
    FocusManager.instance.primaryFocus!.unfocus();
    await tester.pump();
    expect(_texte(tester, find.byType(TextField)), '1.2.3');
    await retourSysteme(tester);
    await reposer(tester);
    expect(question.demandes, 1);
    expect(find.text('EN-TETE'), findsOneWidget);
  });

  testWidgets('enregistrer ajoute l’étiquette tapée, par la règle du bouton',
      (WidgetTester tester) async {
    final ZFormController form = await ouvrirFeuille(tester, Question(),
        champs: const <ZFieldSpec>[_etiquettes],
        valeurs: const <String, Object?>{
          'mots': <String>['ancien'],
        });
    await tester.enterText(_ajout, '  urgent ');
    await tester.pump();
    final Map<String, Object?>? envoi =
        await enregistrer(form, const <ZFieldSpec>[_etiquettes]);
    expect(envoi?['mots'], <String>['ancien', 'urgent']);
    await tester.pump();
    expect(_texte(tester, _ajout), '');
    // Déjà présente : rien n'est ajouté, la saisie est vidée.
    await tester.enterText(_ajout, 'urgent');
    await tester.pump();
    final Map<String, Object?>? second =
        await enregistrer(form, const <ZFieldSpec>[_etiquettes]);
    expect(second?['mots'], <String>['ancien', 'urgent']);
  });

  testWidgets('valider l’étiquette par le bouton retire son signal',
      (WidgetTester tester) async {
    final ZFormController form = await ouvrirFeuille(tester, Question(),
        champs: const <ZFieldSpec>[_etiquettes],
        valeurs: const <String, Object?>{'mots': null});
    await tester.enterText(_ajout, 'urgent');
    await tester.pump();
    expect(form.pendingInputNames, <String>['mots']);
    await tester.tap(find.byIcon(Icons.add));
    await tester.pump();
    expect(form.valueOf('mots'), <String>['urgent']);
    expect(form.pendingInputNames, isEmpty);
  });

  testWidgets('enregistrer un formulaire ajoute l’étiquette tapée dans une '
      'sous-liste', (WidgetTester tester) async {
    final ZFormController form = await ouvrirFeuille(tester, Question(),
        champs: const <ZFieldSpec>[_lignes],
        valeurs: <String, Object?>{
          'lignes': <Map<String, dynamic>>[
            <String, dynamic>{'mots': null},
          ],
        });
    await tester.enterText(_ajout, 'urgent');
    await tester.pump();
    final Map<String, Object?>? envoi =
        await enregistrer(form, const <ZFieldSpec>[_lignes]);
    expect(envoi?['lignes'], <Map<String, dynamic>>[
      <String, dynamic>{
        'mots': <String>['urgent'],
      },
    ]);
  });

  testWidgets('enregistrer un formulaire ajoute l’étiquette tapée dans un '
      'élément dynamique', (WidgetTester tester) async {
    final ZFormController form = await ouvrirFeuille(tester, Question(),
        champs: const <ZFieldSpec>[_fiche],
        valeurs: <String, Object?>{
          'fiche': <String, dynamic>{'mots': null},
        });
    await tester.enterText(_ajout, 'urgent');
    await tester.pump();
    final Map<String, Object?>? envoi =
        await enregistrer(form, const <ZFieldSpec>[_fiche]);
    expect(envoi?['fiche'], <String, dynamic>{
      'mots': <String>['urgent'],
    });
  });

  testWidgets('l’apparition d’un message d’erreur garde l’étiquette en cours',
      (WidgetTester tester) async {
    const ZFieldSpec requis = ZFieldSpec(
      name: 'mots',
      type: EditionFieldType.tags,
      label: 'Mots-clés',
      validators: <ZValidatorSpec>[ZValidatorSpec.required()],
    );
    final ZFormController form = await ouvrirFeuille(tester, Question(),
        champs: const <ZFieldSpec>[requis],
        valeurs: const <String, Object?>{'mots': null});
    await tester.enterText(_ajout, 'urgent');
    await tester.pump();
    form.revealErrors();
    await tester.pump();
    expect(_texte(tester, _ajout), 'urgent');
    expect(tester.widget<TextField>(_ajout).focusNode!.hasFocus, isTrue,
        reason: 'le foyer reste au champ');
  });

  testWidgets('hors foyer, le défilement garde l’étiquette en cours',
      (WidgetTester tester) async {
    await ouvrirFeuille(tester, Question(), champs: <ZFieldSpec>[
      _etiquettes,
      for (int i = 0; i < 40; i++)
        ZFieldSpec(name: 'v$i', type: EditionFieldType.text, label: 'V$i'),
    ]);
    await tester.enterText(_ajout, 'urgent');
    FocusManager.instance.primaryFocus!.unfocus();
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
    expect(_texte(tester, _ajout), 'urgent');
  });
}
