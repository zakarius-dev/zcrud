// Une ligne que rien ne permettra plus de corriger ni de retirer est jugée par
// la boîte d'ajout, avant d'être acceptée : sinon l'enregistrement de la fiche
// la refuserait sans issue. Partout ailleurs, la boîte se comporte comme avant.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _libelle = ZFieldSpec(
  name: 'libelle',
  type: EditionFieldType.text,
  label: 'Libellé',
  validators: <ZValidatorSpec>[ZValidatorSpec.required(errorText: 'libellé requis')],
);

const _numero = ZFieldSpec(
  name: 'numero',
  type: EditionFieldType.text,
  label: 'Numéro',
  validators: <ZValidatorSpec>[ZValidatorSpec.required(errorText: 'numéro requis')],
);

const _refus = 'Please correct before saving:';

class _Only implements ZAcl {
  const _Only(this.allowed);
  final Set<ZCrudAction> allowed;
  @override
  bool can(ZCrudAction action, {ZEntity? target, String? collectionId}) =>
      allowed.contains(action);
}

const _creer = _Only(<ZCrudAction>{ZCrudAction.create, ZCrudAction.view});

ZFieldSpec _lignes({
  List<ZFieldSpec> items = const <ZFieldSpec>[_libelle],
  ZSubItemFormPresentation presentation = ZSubItemFormPresentation.dialog,
  List<ZSubListItemTemplate> templates = const <ZSubListItemTemplate>[],
  bool edit = true,
  bool delete = true,
}) => ZFieldSpec(
  name: 'lignes',
  type: EditionFieldType.subItems,
  label: 'Lignes',
  config: ZSubListConfig(
    itemFields: items,
    itemFormPresentation: presentation,
    creationTemplates: templates,
    showEditAction: edit,
    showDeleteAction: delete,
  ),
);

Future<ZFormController> _pump(
  WidgetTester tester,
  ZFieldSpec field, {
  ZAcl acl = _creer,
  ZSubListSeamRegistry? seams,
}) async {
  tester.view.physicalSize = const Size(1000, 1600);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final controller = ZFormController(
    initialValues: <String, Object?>{'lignes': null},
    visibleFields: <String>['lignes'],
  );
  addTearDown(controller.dispose);
  await tester.pumpWidget(
    MaterialApp(
      home: ZcrudScope(
        acl: acl,
        subListSeamRegistry: seams,
        child: Scaffold(
          body: DynamicEdition(
            controller: controller,
            fields: <ZFieldSpec>[field],
          ),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return controller;
}

Future<void> _add(WidgetTester tester) async {
  await tester.tap(find.byIcon(Icons.add));
  await tester.pumpAndSettle();
}

Future<void> _save(WidgetTester tester) async {
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}

Finder _input(String label) => find.ancestor(
  of: find.textContaining(label, findRichText: true),
  matching: find.byType(TextFormField),
);

List<Object?> _rows(ZFormController controller) =>
    (controller.valueOf('lignes') as List<Object?>?) ?? const <Object?>[];

/// Le formulaire d'une ligne est ouvert.
Finder get _form => find.text('Save');

/// Texte saisi dans le champ dont le libellé est [label].
String _texte(WidgetTester tester, String label) => tester
    .widget<EditableText>(
      find.descendant(of: _input(label), matching: find.byType(EditableText)),
    )
    .controller
    .text;

void main() {
  for (final presentation in ZSubItemFormPresentation.values) {
    testWidgets('${presentation.name} : la ligne invalide est refusée à l\'ajout', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final controller = await _pump(
        tester,
        _lignes(presentation: presentation),
      );
      await _add(tester);
      await _save(tester);

      expect(_rows(controller), isEmpty);
      expect(_form, findsOneWidget);
      expect(
        find.text('$_refus\nLignes, row 1: Libellé (libellé requis)'),
        findsOneWidget,
      );
      // L'erreur est aussi montrée sur le champ.
      expect(find.text('libellé requis'), findsOneWidget);
      final said = tester.getSemantics(find.textContaining(_refus));
      expect(said.flagsCollection.isLiveRegion, isTrue);
      expect(tester.takeException(), isNull);

      await tester.enterText(_input('Libellé'), 'Une');
      await _save(tester);
      expect(_form, findsNothing);
      expect(_rows(controller), <Object?>[
        <String, Object?>{'libelle': 'Une'},
      ]);
      semantics.dispose();
    });
  }

  testWidgets('modifiable ou supprimable : la boîte se comporte comme avant', (
    tester,
  ) async {
    for (final rights in <ZCrudAction>[ZCrudAction.update, ZCrudAction.delete]) {
      final controller = await _pump(
        tester,
        _lignes(),
        acl: _Only(<ZCrudAction>{ZCrudAction.create, rights}),
      );
      await _add(tester);
      await _save(tester);
      expect(_form, findsNothing, reason: rights.name);
      expect(_rows(controller), hasLength(1), reason: rights.name);
      await tester.pumpWidget(const SizedBox.shrink());
    }
  });

  testWidgets('actions masquées par la configuration : la ligne est jugée', (
    tester,
  ) async {
    final controller = await _pump(
      tester,
      _lignes(edit: false, delete: false),
      acl: const ZAllowAllAcl(),
    );
    await _add(tester);
    await _save(tester);
    expect(_form, findsOneWidget);
    expect(_rows(controller), isEmpty);
  });

  testWidgets('ce que la boîte ne permet pas de saisir n\'est pas exigé', (
    tester,
  ) async {
    const piece = ZFieldSpec(
      name: 'piece',
      type: EditionFieldType.file,
      label: 'Pièce',
      validators: <ZValidatorSpec>[ZValidatorSpec.required(errorText: 'pièce requise')],
    );
    final controller = await _pump(
      tester,
      _lignes(items: const <ZFieldSpec>[_libelle, piece]),
    );
    await _add(tester);
    await tester.enterText(_input('Libellé'), 'Une');
    await _save(tester);

    expect(_form, findsNothing);
    expect(_rows(controller), hasLength(1));
  });

  testWidgets('sous-liste imbriquée : sa ligne invalide est nommée', (
    tester,
  ) async {
    const details = ZFieldSpec(
      name: 'details',
      type: EditionFieldType.subItems,
      label: 'Détails',
      config: ZSubListConfig(
        itemFields: <ZFieldSpec>[_numero],
        displayMode: ZSubListDisplayMode.inline,
      ),
    );
    final controller = await _pump(
      tester,
      _lignes(items: const <ZFieldSpec>[_libelle, details]),
    );
    await _add(tester);
    await tester.enterText(_input('Libellé'), 'Une');
    await tester.tap(find.byIcon(Icons.add).last);
    await tester.pumpAndSettle();
    await _save(tester);

    expect(_rows(controller), isEmpty);
    expect(
      find.text('$_refus\nLignes, row 1, Détails, row 1: Numéro (numéro requis)'),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
    await tester.enterText(_input('Numéro'), '12');
    await _save(tester);
    expect(_rows(controller), hasLength(1));
  });

  testWidgets('sous-schéma lisant les lignes : jugé avec la ligne ajoutée', (
    tester,
  ) async {
    final seams = ZSubListSeamRegistry()
      ..register(
        'lignes',
        ZSubListSeams(
          subSchemaResolver: (parent) {
            final rows = parent('lignes');
            return <ZFieldSpec>[
              _libelle,
              if (rows is List &&
                  rows.any((r) => r is Map && r['libelle'] == 'lot'))
                _numero,
            ];
          },
        ),
      );
    final controller = await _pump(tester, _lignes(), seams: seams);
    await _add(tester);
    await tester.enterText(_input('Libellé'), 'lot');
    await _save(tester);

    // La ligne « lot » exige un numéro : elle n'entre pas, et le refus le
    // nomme. La boîte montre alors ce champ, sans quoi la ligne ne pourrait
    // plus entrer : le refus nommerait un champ absent de l'écran.
    // Ce qui est déjà saisi reste à l'écran.
    expect(_rows(controller), isEmpty);
    expect(
      find.text('$_refus\nLignes, row 1: Numéro (numéro requis)'),
      findsOneWidget,
    );
    expect(_texte(tester, 'Libellé'), 'lot');
    expect(_input('Numéro'), findsOneWidget);
    await tester.enterText(_input('Numéro'), '12');
    await _save(tester);
    expect(_form, findsNothing);
    expect(_rows(controller), <Object?>[
      <String, Object?>{'libelle': 'lot', 'numero': '12'},
    ]);
  });

  testWidgets('motif exigé à partir de la deuxième ligne : la boîte le montre '
      'au refus', (tester) async {
    const motif = ZFieldSpec(
      name: 'motif',
      type: EditionFieldType.text,
      label: 'Motif',
      validators: <ZValidatorSpec>[
        ZValidatorSpec.required(errorText: 'motif requis'),
      ],
    );
    final seams = ZSubListSeamRegistry()
      ..register(
        'lignes',
        ZSubListSeams(
          subSchemaResolver: (parent) {
            final rows = parent('lignes');
            return <ZFieldSpec>[
              _libelle,
              if (rows is List && rows.length >= 2) motif,
            ];
          },
        ),
      );
    final controller = await _pump(tester, _lignes(), seams: seams);
    await _add(tester);
    await tester.enterText(_input('Libellé'), 'a');
    await _save(tester);
    expect(_rows(controller), hasLength(1));

    // La deuxième ligne fait naître `motif` : la boîte, ouverte avant, ne le
    // montrait pas. Le refus le nomme, et il doit être à l'écran.
    await _add(tester);
    await tester.enterText(_input('Libellé'), 'b');
    await _save(tester);
    expect(_rows(controller), hasLength(1));
    expect(
      find.text('$_refus\nLignes, row 2: Motif (motif requis)'),
      findsOneWidget,
    );
    await tester.enterText(_input('Motif'), 'x');
    await _save(tester);
    expect(_form, findsNothing);
    expect(_rows(controller), <Object?>[
      <String, Object?>{'libelle': 'a'},
      <String, Object?>{'libelle': 'b', 'motif': 'x'},
    ]);
  });

  group('gabarit sans formulaire', () {
    const vide = ZSubListItemTemplate(labelKey: 'vide', opensForm: false);
    const rempli = ZSubListItemTemplate(
      labelKey: 'rempli',
      opensForm: false,
      defaults: <String, Object?>{'libelle': 'Prêt'},
    );

    Future<void> pick(WidgetTester tester, String entry) async {
      await tester.tap(find.byIcon(Icons.add));
      await tester.pumpAndSettle();
      await tester.tap(find.text(entry));
      await tester.pumpAndSettle();
    }

    testWidgets('graine invalide et définitive : la boîte la fait compléter', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        _lignes(templates: const <ZSubListItemTemplate>[vide, rempli]),
      );
      await pick(tester, 'vide');

      expect(_rows(controller), isEmpty);
      expect(
        find.text('$_refus\nLignes, row 1: Libellé (libellé requis)'),
        findsOneWidget,
      );
      await tester.enterText(_input('Libellé'), 'Une');
      await _save(tester);
      expect(_rows(controller), hasLength(1));

      // Valide : ajoutée d'un geste, sans boîte.
      await pick(tester, 'rempli');
      expect(_form, findsNothing);
      expect(_rows(controller), hasLength(2));
    });

    testWidgets('graine refusée pour un champ que la boîte ne rend pas : il paraît à l\'ouverture', (
      tester,
    ) async {
      const lot = ZSubListItemTemplate(
        labelKey: 'lot',
        opensForm: false,
        defaults: <String, Object?>{'libelle': 'lot'},
      );
      // Le sous-schéma exige Numéro dès qu'une ligne « lot » est dans la liste,
      // candidate comprise : au montage, aucune ligne n'en porte — la boîte ne
      // rend que Libellé. C'est le refus de la graine qui le réclame.
      final seams = ZSubListSeamRegistry()
        ..register(
          'lignes',
          ZSubListSeams(
            subSchemaResolver: (parent) {
              final rows = parent('lignes');
              return <ZFieldSpec>[
                _libelle,
                if (rows is List &&
                    rows.any((r) => r is Map && r['libelle'] == 'lot'))
                  _numero,
              ];
            },
          ),
        );
      final controller = await _pump(
        tester,
        _lignes(templates: const <ZSubListItemTemplate>[lot]),
        seams: seams,
      );
      await pick(tester, 'lot');

      // Le refus nomme Numéro, que la boîte ne rendait pas : elle le montre
      // d'emblée, sans quoi la graine ne pourrait pas être complétée.
      expect(_input('Numéro'), findsOneWidget);
      expect(_rows(controller), isEmpty);
      await tester.enterText(_input('Numéro'), '12');
      await _save(tester);
      expect(_rows(controller), <Object?>[
        <String, Object?>{'libelle': 'lot', 'numero': '12'},
      ]);
    });

    testWidgets('graine invalide mais corrigible : ajoutée comme avant', (
      tester,
    ) async {
      final controller = await _pump(
        tester,
        _lignes(templates: const <ZSubListItemTemplate>[vide]),
        acl: const ZAllowAllAcl(),
      );
      await pick(tester, 'vide');
      expect(_form, findsNothing);
      expect(_rows(controller), hasLength(1));
    });

    testWidgets('avec un crochet : c\'est lui qui remplit la ligne', (
      tester,
    ) async {
      final seams = ZSubListSeamRegistry()
        ..register(
          'lignes',
          ZSubListSeams(
            onCrud: (request) async => const ZSubItemCrudOutcome.replace(
              <String, dynamic>{'libelle': 'Importée'},
            ),
          ),
        );
      final controller = await _pump(
        tester,
        _lignes(templates: const <ZSubListItemTemplate>[vide]),
        seams: seams,
      );
      await pick(tester, 'vide');
      expect(_form, findsNothing);
      expect(_rows(controller), <Object?>[
        <String, Object?>{'libelle': 'Importée'},
      ]);
    });
  });
}
