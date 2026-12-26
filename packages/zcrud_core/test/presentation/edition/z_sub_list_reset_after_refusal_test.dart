// `reset()` après un refus abandonne la saisie d'une sous-liste : la valeur et
// la baseline reviennent à l'ouverture. Le refus relit le sous-schéma ; cette
// relecture ne doit pas réécrire, comme une valeur saisie, l'agrégat des lignes
// que le reset vient de défaire.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _libelle = ZFieldSpec(
  name: 'libelle',
  label: 'Libellé',
  type: EditionFieldType.text,
);
const _numero = ZFieldSpec(
  name: 'numero',
  label: 'Numéro',
  type: EditionFieldType.text,
  validators: <ZValidatorSpec>[ZValidatorSpec.required(errorText: 'numéro requis')],
);
const _nature = ZFieldSpec(
  name: 'nature',
  label: 'Nature',
  type: EditionFieldType.text,
);

const _lignes = ZFieldSpec(
  name: 'lignes',
  label: 'Lignes',
  type: EditionFieldType.subItems,
  config: ZSubListConfig(
    itemFields: <ZFieldSpec>[_libelle],
    displayMode: ZSubListDisplayMode.inline,
  ),
);

/// Le sous-schéma LIT LES LIGNES : `numero` n'existe que si une ligne vaut « lot ».
List<ZFieldSpec> _selonLignes(ZValueOf parent) {
  final rows = parent('lignes');
  return <ZFieldSpec>[
    _libelle,
    if (rows is List && rows.any((r) => r is Map && r['libelle'] == 'lot'))
      _numero,
  ];
}

/// Le sous-schéma LIT UNE TRANCHE SŒUR, déclarée après la sous-liste.
List<ZFieldSpec> _selonNature(ZValueOf parent) => <ZFieldSpec>[
  _libelle,
  if (parent('nature') == 'lot') _numero,
];

Widget _host(Widget child, ZSubListSeamRegistry seams) => MaterialApp(
  home: ZcrudScope(
    subListSeamRegistry: seams,
    child: Scaffold(body: child),
  ),
);

// Libellé suivi d'un `*` (champ exigé) : texte enrichi, d'où `findRichText`.
Finder _input(String label) => find.ancestor(
  of: find.textContaining(label, findRichText: true),
  matching: find.byType(TextFormField),
);

String _texte(WidgetTester tester, String label) => tester
    .widget<EditableText>(
      find.descendant(of: _input(label), matching: find.byType(EditableText)),
    )
    .controller
    .text;

Future<ZFormController> _pump(
  WidgetTester tester, {
  required Map<String, Object?> initial,
  required ZSubListSeams seams,
  List<ZFieldSpec> autres = const <ZFieldSpec>[],
}) async {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = ZFormController(
    initialValues: initial,
    visibleFields: initial.keys.toList(growable: false),
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    _host(
      DynamicEdition(
        controller: controller,
        fields: <ZFieldSpec>[...autres, _lignes],
      ),
      ZSubListSeamRegistry()..register('lignes', seams),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('reset() après un refus rend la valeur et la baseline d\'ouverture '
      '(le sous-schéma lit les lignes)', (tester) async {
    final controller = await _pump(
      tester,
      initial: <String, Object?>{
        'lignes': <Object?>[
          <String, Object?>{'libelle': 'a'},
        ],
      },
      seams: const ZSubListSeams(subSchemaResolver: _selonLignes),
    );

    await tester.enterText(_input('Libellé'), 'lot');
    await tester.pumpAndSettle();
    // L'enregistrement est refusé : comme l'hôte, on écrit d'abord les saisies
    // affichées, puis on révèle — la révélation relit le sous-schéma.
    controller.commitPendingInputs();
    controller.revealErrors();
    await tester.pumpAndSettle();
    expect(_input('Numéro'), findsOneWidget, reason: 'le refus le fait voir');

    controller.reset();
    await tester.pumpAndSettle();

    expect(controller.valueOf('lignes'), <Object?>[
      <String, Object?>{'libelle': 'a'},
    ]);
    expect(controller.baselineValueOf('lignes'), <Object?>[
      <String, Object?>{'libelle': 'a'},
    ]);
    expect(controller.isDirty.value, isFalse);
    expect(_texte(tester, 'Libellé'), 'a');
    expect(_input('Numéro'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  // La relecture vient de l'abonnement à la TRANCHE SŒUR du parent, qui se
  // déclenche pendant la boucle de remise à zéro, et non de l'écouteur de
  // révélation. Elle ne doit pas réécrire l'agrégat des lignes d'avant le reset.
  testWidgets('reset() après un refus rend la valeur d\'ouverture '
      '(le sous-schéma lit une tranche sœur)', (tester) async {
    final controller = await _pump(
      tester,
      initial: <String, Object?>{
        // La sous-liste est déclarée AVANT sa tranche sœur : c'est l'ordre de
        // remise à zéro du reset.
        'lignes': <Object?>[
          <String, Object?>{'libelle': 'a'},
        ],
        'nature': 'x',
      },
      seams: const ZSubListSeams(subSchemaResolver: _selonNature),
      autres: const <ZFieldSpec>[_nature],
    );

    await tester.enterText(_input('Nature'), 'lot');
    await tester.pumpAndSettle();
    expect(_input('Numéro'), findsOneWidget);
    await tester.enterText(_input('Libellé'), 'b');
    await tester.pumpAndSettle();
    controller.commitPendingInputs();
    controller.revealErrors();
    await tester.pumpAndSettle();

    controller.reset();
    await tester.pumpAndSettle();

    // Le changement de `nature` a réécrit la baseline SANS saisie : une liste
    // intacte prend la forme de son sous-schéma (`normalizeValue`), donc `numero`
    // à null. Le reset restaure cet état propre ; la saisie abandonnée ('b') ne
    // doit plus y figurer.
    expect(controller.valueOf('lignes'), <Object?>[
      <String, Object?>{'libelle': 'a', 'numero': null},
    ]);
    expect(controller.baselineValueOf('lignes'), <Object?>[
      <String, Object?>{'libelle': 'a', 'numero': null},
    ]);
    expect(controller.valueOf('nature'), 'x');
    expect(controller.isDirty.value, isFalse);
    expect(_texte(tester, 'Libellé'), 'a');
    expect(tester.takeException(), isNull);
  });

  // Chargement d'un enregistrement (`reseed`) : `lignes` est rechargée AVANT sa
  // tranche sœur, dont le changement fait relire le sous-schéma de la sous-liste
  // encore montée. Sa saisie d'avant le chargement ne doit pas revenir.
  testWidgets('reseed() (chargement) : la relecture de la tranche sœur ne '
      'réécrit pas la saisie d\'avant le chargement', (tester) async {
    final controller = await _pump(
      tester,
      initial: <String, Object?>{
        'lignes': <Object?>[
          <String, Object?>{'libelle': 'a'},
        ],
        'nature': 'x',
      },
      seams: const ZSubListSeams(subSchemaResolver: _selonNature),
      autres: const <ZFieldSpec>[_nature],
    );

    await tester.enterText(_input('Libellé'), 'b');
    await tester.pumpAndSettle();
    controller.commitPendingInputs();
    await tester.pumpAndSettle();
    expect(controller.valueOf('lignes'), <Object?>[
      <String, Object?>{'libelle': 'b'},
    ], reason: 'précondition : la saisie est écrite dans la valeur');

    // `nature` passe à « lot » : le sous-schéma gagne `numero`, donc la relecture
    // se déclenche pendant le chargement.
    controller.reseed(<String, Object?>{
      'lignes': <Object?>[
        <String, Object?>{'libelle': 'serveur'},
      ],
      'nature': 'lot',
    });
    await tester.pumpAndSettle();

    final lignes = controller.valueOf('lignes')! as List<Object?>;
    expect((lignes.single! as Map<String, Object?>)['libelle'], 'serveur',
        reason: 'la saisie abandonnée ne doit pas revenir');
    expect(controller.baselineValueOf('lignes'), controller.valueOf('lignes'));
    expect(controller.isDirty.value, isFalse);
    expect(_texte(tester, 'Libellé'), 'serveur');
    expect(tester.takeException(), isNull);
  });
}
