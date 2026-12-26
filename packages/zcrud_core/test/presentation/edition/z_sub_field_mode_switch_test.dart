// Un sous-champ dont la spécification change sous le même nom (lecture seule
// posée ou levée, type qui change) est rendu selon sa NOUVELLE spécification,
// dans une sous-liste en ligne comme dans un item dynamique. Une fiche de
// lecture gardée à la place laisse aucune saisie : une exigence qui s'applique
// alors bloque l'enregistrement sans issue.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _genre = ZFieldSpec(
  name: 'genre',
  label: 'Genre',
  type: EditionFieldType.text,
);
const _nature = ZFieldSpec(
  name: 'nature',
  label: 'Nature',
  type: EditionFieldType.text,
);
const _prix = ZFieldSpec(
  name: 'prix',
  label: 'Prix',
  type: EditionFieldType.text,
  validators: <ZValidatorSpec>[
    ZValidatorSpec.required(errorText: 'prix requis'),
  ],
);

const _bloc = ZFieldSpec(
  name: 'bloc',
  label: 'Bloc',
  type: EditionFieldType.dynamicItem,
  config: ZSubListConfig(itemFields: <ZFieldSpec>[_genre, _prix]),
);

const _lignes = ZFieldSpec(
  name: 'lignes',
  label: 'Lignes',
  type: EditionFieldType.subItems,
  config: ZSubListConfig(
    itemFields: <ZFieldSpec>[_prix],
    displayMode: ZSubListDisplayMode.inline,
  ),
);

/// `prix` est une fiche au forfait, saisissable sinon : même nom, autre spec.
List<ZFieldSpec> _selonGenre(Map<String, dynamic> etat) => <ZFieldSpec>[
  _genre,
  _prix.copyWith(readOnly: etat['genre'] == 'forfait'),
];

/// `prix` est masqué sous « masque », et saisi comme un nombre sinon.
List<ZFieldSpec> _selonTypeBloc(Map<String, dynamic> etat) => <ZFieldSpec>[
  _genre,
  _prix.copyWith(
    type: etat['genre'] == 'masque'
        ? EditionFieldType.hidden
        : EditionFieldType.number,
  ),
];

Widget _host(Widget child, {ZSubListSeamRegistry? seams}) => MaterialApp(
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

Future<ZFormController> _pumpBloc(
  WidgetTester tester,
  Map<String, Object?> item,
  List<ZFieldSpec> Function(Map<String, dynamic>) resolver,
) async {
  final controller = ZFormController(
    initialValues: <String, Object?>{'bloc': item},
    visibleFields: <String>['bloc'],
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    _host(
      DynamicEdition(controller: controller, fields: const <ZFieldSpec>[_bloc]),
      seams: ZSubListSeamRegistry()
        ..register('bloc', ZSubListSeams(itemFieldsResolver: resolver)),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<ZFormController> _pumpLignes(
  WidgetTester tester,
  Map<String, Object?> initial,
  ZSubListSeams seams,
) async {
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
        fields: const <ZFieldSpec>[_nature, _lignes],
      ),
      seams: ZSubListSeamRegistry()..register('lignes', seams),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

void main() {
  testWidgets('item dynamique : un sous-champ verrouillé puis levé redevient '
      'une saisie, la valeur gardée', (tester) async {
    final controller = await _pumpBloc(
      tester,
      <String, Object?>{'genre': 'forfait', 'prix': '5'},
      _selonGenre,
    );
    expect(_input('Prix'), findsNothing, reason: 'au forfait : une fiche');

    await tester.enterText(_input('Genre'), 'unitaire');
    await tester.pumpAndSettle();

    expect(_input('Prix'), findsOneWidget);
    expect(_texte(tester, 'Prix'), '5');
    await tester.enterText(_input('Prix'), '7');
    await tester.pumpAndSettle();
    expect((controller.valueOf('bloc') as Map)['prix'], '7');
    expect(tester.takeException(), isNull);
  });

  testWidgets('item dynamique : un sous-champ dont le type change est rendu '
      'dans son nouveau type', (tester) async {
    final controller = await _pumpBloc(
      tester,
      <String, Object?>{'genre': 'masque'},
      _selonTypeBloc,
    );
    expect(_input('Prix'), findsNothing, reason: 'masqué');

    await tester.enterText(_input('Genre'), 'nombre');
    await tester.pumpAndSettle();

    expect(_input('Prix'), findsOneWidget);
    await tester.enterText(_input('Prix'), '7');
    await tester.pumpAndSettle();
    expect('${(controller.valueOf('bloc') as Map)['prix']}', '7');
    expect(tester.takeException(), isNull);
  });

  testWidgets('sous-liste en ligne : un sous-champ verrouillé puis levé '
      'redevient une saisie, la valeur gardée', (tester) async {
    final controller = await _pumpLignes(
      tester,
      <String, Object?>{
        'nature': 'forfait',
        'lignes': <Object?>[
          <String, Object?>{'prix': '5'},
        ],
      },
      ZSubListSeams(
        subSchemaResolver: (parent) => <ZFieldSpec>[
          _prix.copyWith(readOnly: parent('nature') == 'forfait'),
        ],
      ),
    );
    expect(_input('Prix'), findsNothing, reason: 'au forfait : une fiche');

    await tester.enterText(_input('Nature'), 'unitaire');
    await tester.pumpAndSettle();

    expect(_input('Prix'), findsOneWidget);
    expect(_texte(tester, 'Prix'), '5');
    await tester.enterText(_input('Prix'), '7');
    await tester.pumpAndSettle();
    expect(
      controller.valueOf('lignes'),
      <Object?>[
        <String, Object?>{'prix': '7'},
      ],
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('sous-liste en ligne : un sous-champ dont le type change est '
      'rendu dans son nouveau type', (tester) async {
    await _pumpLignes(
      tester,
      <String, Object?>{
        'nature': 'masque',
        'lignes': <Object?>[<String, Object?>{}],
      },
      ZSubListSeams(
        subSchemaResolver: (parent) => <ZFieldSpec>[
          _prix.copyWith(
            type: parent('nature') == 'masque'
                ? EditionFieldType.hidden
                : EditionFieldType.number,
          ),
        ],
      ),
    );
    expect(_input('Prix'), findsNothing, reason: 'masqué');

    await tester.enterText(_input('Nature'), 'nombre');
    await tester.pumpAndSettle();

    expect(_input('Prix'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
