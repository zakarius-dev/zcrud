// Formulaire DÉRIVÉ de `ZCrudScreen` : il n'enregistre pas une valeur que
// l'usager peut corriger tant qu'elle est invalide, et il ne perd pas une
// saisie sans le demander, quelle que soit la voie de fermeture.
import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_navigation/zcrud_navigation.dart';
import 'package:zcrud_screen/zcrud_screen.dart';
import 'package:zcrud_ui_kit/zcrud_ui_kit.dart';

import 'support/fixtures.dart';

const String _nameRequired = 'Nom requis';
const String _question = 'Discard your unsaved changes?';

const ZFieldSpec _name = ZFieldSpec(
  name: 'name',
  type: EditionFieldType.text,
  validators: <ZValidatorSpec>[
    ZValidatorSpec.required(errorText: _nameRequired),
  ],
);

const List<ZFieldSpec> _specs = <ZFieldSpec>[
  ZFieldSpec(name: 'id', type: EditionFieldType.text, isId: true),
  _name,
  ZFieldSpec(name: 'qty', type: EditionFieldType.integer),
];

ZFieldSpec _required(
  String name,
  EditionFieldType type, {
  bool readOnly = false,
  ZCondition? condition,
  ZDerivation? derivedFrom,
  ZFieldConfig? config,
}) => ZFieldSpec(
  name: name,
  type: type,
  readOnly: readOnly,
  condition: condition,
  derivedFrom: derivedFrom,
  config: config,
  validators: <ZValidatorSpec>[
    ZValidatorSpec.required(errorText: '$name requis'),
  ],
);

final Finder _create = find.byKey(const ValueKey('zCrudCreate'));
final Finder _title = find.byKey(const ValueKey('zCrudFormTitle'));
final Finder _save = find.byKey(const ValueKey('zCrudFormSave'));
final Finder _cancel = find.byKey(const ValueKey('zCrudFormCancel'));
final Finder _close = find.byKey(const ValueKey('zCrudFormClose'));
final Finder _asked = find.byType(ZConfirmDialog);

Finder _field(String name) => find.descendant(
  of: find.byKey(ValueKey<String>(name)),
  matching: find.byType(EditableText),
);

/// Les noms enregistrés, dans l'ordre : la voie de sauvegarde observée.
class _Writes {
  final List<String> names = <String>[];

  /// Posé : l'écriture reste en cours tant qu'il n'est pas complété.
  Completer<void>? gate;

  /// Posé : l'écriture échoue.
  bool fail = false;

  Future<void> call(Item item) async {
    if (fail) throw StateError('refus du serveur');
    names.add(item.name);
    await gate?.future;
  }
}

ZCrudScreen<Item> _screen(
  _Writes writes, {
  FakeItemRepo? repo,
  List<ZFieldSpec> fields = _specs,
  ZPresentationPolicy policy = const ZPresentationPolicy(),
  ZCrudBeforeSubmit<Item>? beforeSubmit,
  ZScreenMode mode = ZScreenMode.full,
  ZAcl acl = const ZAllowAllAcl(),
  ZcrudRegistry? registry,
}) => ZCrudScreen<Item>(
  title: 'Items',
  source: ZCrudSource<Item>.repository(
    repo ?? FakeItemRepo(const <Item>[Item(id: 'i1', name: 'Alpha')]),
  ),
  registry: registry ?? buildItemRegistry(),
  acl: acl,
  formFields: fields,
  policy: policy,
  onSave: writes.call,
  beforeSubmit: beforeSubmit,
  mode: mode,
);

ZPresentationPolicy _always(ZEditionPresentation mode) =>
    ZPresentationPolicy.from(
      (_, {ZFormWeight formWeight = ZFormWeight.light}) => mode,
    );

/// Le scope est posé AU-DESSUS du navigateur : le formulaire, poussé dans une
/// route, le voit comme dans une application.
Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  ZcrudScope Function(Widget child)? scope,
  ZFormPresenter? presenter,
  Size size = const Size(1600, 1200),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, app) {
        final Widget scoped =
            scope?.call(app!) ??
            ZcrudScope(acl: const ZAllowAllAcl(), child: app!);
        return presenter == null
            ? scoped
            : ZFormPresenterScope(presenter: presenter, child: scoped);
      },
      home: home,
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _openCreate(WidgetTester tester) async {
  await tester.tap(_create);
  await tester.pumpAndSettle();
  expect(_title, findsOneWidget);
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

/// Une feuille dont le glissement ferme par `Navigator.pop`, sans consulter le
/// garde : le comportement de la feuille de GetX.
class _PopDragPresenter implements ZFormPresenter, ZImplicitDismissControl {
  /// Ce que la présentation a demandé pour le glissement, à chaque ouverture.
  final List<bool> drags = <bool>[];

  @override
  Future<T?> present<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    required ZEditionPresentation mode,
    double? maxWidth,
    double? maxHeight,
    bool useSafeArea = true,
    bool barrierDismissible = true,
  }) => presentWithDismissControl<T>(context, builder: builder, mode: mode);

  @override
  Future<T?> presentWithDismissControl<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    required ZEditionPresentation mode,
    double? maxWidth,
    double? maxHeight,
    bool useSafeArea = true,
    bool barrierDismissible = true,
    bool allowImplicitDismiss = true,
    bool isDismissible = true,
    ZSheetFrameSpec? sheetFrame,
  }) {
    drags.add(allowImplicitDismiss);
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      enableDrag: false,
      builder: (sheetContext) => !allowImplicitDismiss
          ? Builder(builder: builder)
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onVerticalDragEnd: (_) => Navigator.of(sheetContext).pop(),
              child: Builder(builder: builder),
            ),
    );
  }
}

/// Glisse la feuille vers le bas par son titre.
Future<void> _drag(WidgetTester tester) async {
  await tester.fling(_title, const Offset(0, 700), 2000);
  await tester.pumpAndSettle();
}

class _NoPicker implements ZFilePicker {
  @override
  Future<List<AppFile>> pick({
    required ZFileSource source,
    required FileFieldConfig config,
  }) async => const <AppFile>[];
}

const String _refused = 'Please correct before saving:';

/// Le message de refus affiché près des boutons, s'il l'est.
String? _message(WidgetTester tester) {
  final found = find.byKey(const ValueKey('zCrudFormError'));
  return found.evaluate().isEmpty ? null : tester.widget<Text>(found).data;
}

/// Par son libellé, qu'un champ obligatoire suit d'un astérisque.
Finder _input(String label) => find.ancestor(
  of: find.textContaining(label, findRichText: true),
  matching: find.byType(TextFormField),
);

/// Une fiche existante qui porte en plus les valeurs [extra] (lignes, pièce) :
/// l'entité de test ne les connaît pas, le registre les lui ajoute.
ZcrudRegistry _registryWith(Map<String, Object?> extra) {
  final registry = ZcrudRegistry();
  registry.register<Item>(
    'item',
    fromMap: (map) => Item(
      id: map['id'] as String?,
      name: (map['name'] as String?) ?? '',
    ),
    toMap: (item) => <String, dynamic>{
      'id': item.id,
      'name': item.name,
      if (item.id != null) ...extra,
    },
    fieldSpecs: itemSpecs,
  );
  return registry;
}

Future<void> _openEdit(WidgetTester tester) async {
  await _tap(tester, find.byIcon(Icons.edit_outlined).first);
  expect(_title, findsOneWidget);
}

const ZFieldSpec _libelle = ZFieldSpec(
  name: 'libelle',
  label: 'Libellé',
  type: EditionFieldType.text,
  validators: <ZValidatorSpec>[
    ZValidatorSpec.required(errorText: 'libellé requis'),
  ],
);

ZFieldSpec _lines({
  ZSubListDisplayMode mode = ZSubListDisplayMode.inline,
  List<ZFieldSpec> items = const <ZFieldSpec>[_libelle],
  ZDerivation? derivedFrom,
  bool required = false,
}) => ZFieldSpec(
  name: 'lignes',
  label: 'Lignes',
  type: EditionFieldType.subItems,
  derivedFrom: derivedFrom,
  config: ZSubListConfig(
    itemFields: items,
    displayMode: mode,
    summaryFields: const <String>['libelle'],
  ),
  validators: <ZValidatorSpec>[
    if (required) const ZValidatorSpec.required(errorText: 'lignes requis'),
  ],
);

ZFieldSpec _block({ZDerivation? derivedFrom, bool required = false}) =>
    ZFieldSpec(
      name: 'bloc',
      label: 'Bloc',
      type: EditionFieldType.dynamicItem,
      derivedFrom: derivedFrom,
      config: const ZSubListConfig(itemFields: <ZFieldSpec>[_libelle]),
      validators: <ZValidatorSpec>[
        if (required) const ZValidatorSpec.required(errorText: 'bloc requis'),
      ],
    );

/// Verrouille le champ quoi qu'il arrive.
final ZDerivation _locked = ZDerivation(
  sources: const <String>['name'],
  overwrite: ZDerivationOverwrite.ifPristine,
  readOnly: (_) => true,
);

void main() {
  group('sous-champs des lignes', () {
    testWidgets('en ligne : une ligne ajoutée sans saisie retient l\'envoi', (
      tester,
    ) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(writes, fields: <ZFieldSpec>[_name, _lines()]),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, find.text('Add item'));
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(
        _message(tester),
        '$_refused\nLignes, row 1: Libellé (libellé requis)',
      );

      await tester.enterText(_input('Libellé'), 'une');
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);
    });

    testWidgets('compacte : la boîte accepte la ligne vide, la fiche non', (
      tester,
    ) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _lines(mode: ZSubListDisplayMode.compact),
          ],
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, find.byTooltip('Add item'));
      await _tap(tester, find.widgetWithText(TextButton, 'Save'));
      expect(_input('Libellé'), findsNothing, reason: 'boîte refermée');
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(
        _message(tester),
        '$_refused\nLignes, row 1: Libellé (libellé requis)',
      );

      await _tap(tester, find.byIcon(Icons.edit));
      await tester.enterText(_input('Libellé'), 'une');
      await _tap(tester, find.widgetWithText(TextButton, 'Save'));
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);
    });

    testWidgets('dynamicItem : absent il ne retient rien, commencé si', (
      tester,
    ) async {
      final writes = _Writes();
      await _pump(tester, _screen(writes, fields: <ZFieldSpec>[_name, _block()]));
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);

      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Gamma');
      await _tap(tester, find.text('Add item'));
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);
      expect(_message(tester), '$_refused\nBloc: Libellé (libellé requis)');

      await tester.enterText(_input('Libellé'), 'un');
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta', 'Gamma']);
    });

    testWidgets('sous-liste imbriquée : la ligne profonde est désignée', (
      tester,
    ) async {
      final writes = _Writes();
      const details = ZFieldSpec(
        name: 'details',
        label: 'Détails',
        type: EditionFieldType.subItems,
        config: ZSubListConfig(itemFields: <ZFieldSpec>[_libelle]),
      );
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _lines(items: const <ZFieldSpec>[_libelle, details]),
          ],
          registry: _registryWith(<String, Object?>{
            'lignes': <Map<String, dynamic>>[
              <String, dynamic>{
                'libelle': 'une',
                'details': <Map<String, dynamic>>[
                  <String, dynamic>{'libelle': 'a'},
                  <String, dynamic>{'libelle': ''},
                ],
              },
            ],
          }),
        ),
      );
      await _openEdit(tester);
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(
        _message(tester),
        '$_refused\nLignes, row 1, Détails, row 2: Libellé (libellé requis)',
      );
    });

    testWidgets('condition de ligne, lecture seule et champ caché : écartés', (
      tester,
    ) async {
      final writes = _Writes();
      final items = <ZFieldSpec>[
        const ZFieldSpec(
          name: 'genre',
          label: 'Genre',
          type: EditionFieldType.text,
        ),
        _required(
          'motif',
          EditionFieldType.text,
          condition: const ZCondition.equals('genre', 'autre'),
        ),
        _required('code', EditionFieldType.text, readOnly: true),
        _required('cache', EditionFieldType.hidden),
      ];
      await _pump(
        tester,
        _screen(writes, fields: <ZFieldSpec>[_name, _lines(items: items)]),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, find.text('Add item'));
      await tester.enterText(_input('Genre'), 'autre');
      await _tap(tester, _save);
      expect(writes.names, isEmpty);
      expect(_message(tester), '$_refused\nLignes, row 1: motif (motif requis)');

      await tester.enterText(_input('Genre'), 'simple');
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);
    });

    testWidgets('compacte : une ligne incorrigible et intacte est laissée', (
      tester,
    ) async {
      Future<List<String>> saveWith(ZAcl acl) async {
        final writes = _Writes();
        await _pump(
          tester,
          _screen(
            writes,
            fields: <ZFieldSpec>[
              _name,
              _lines(mode: ZSubListDisplayMode.compact),
            ],
            registry: _registryWith(<String, Object?>{
              'lignes': <Map<String, dynamic>>[
                <String, dynamic>{'libelle': ''},
              ],
            }),
          ),
          scope: (child) => ZcrudScope(acl: acl, child: child),
        );
        await _openEdit(tester);
        await _tap(tester, _save);
        await tester.pumpWidget(const SizedBox.shrink());
        return writes.names;
      }

      expect(
        await saveWith(
          const DenyAcl(<ZCrudAction>{ZCrudAction.update, ZCrudAction.delete}),
        ),
        <String>['Alpha'],
      );
      expect(await saveWith(const ZAllowAllAcl()), isEmpty);
    });

    testWidgets('compacte : pouvoir supprimer n\'est pas pouvoir corriger', (
      tester,
    ) async {
      // Sous-liste obligatoire, une ligne ancienne invalide : ni modifiable ni
      // remplaçable. La supprimer viderait la sous-liste, obligatoire.
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _lines(mode: ZSubListDisplayMode.compact, required: true),
          ],
          registry: _registryWith(<String, Object?>{
            'lignes': <Map<String, dynamic>>[
              <String, dynamic>{'libelle': ''},
            ],
          }),
        ),
        scope: (child) => ZcrudScope(
          acl: const DenyAcl(<ZCrudAction>{
            ZCrudAction.update,
            ZCrudAction.create,
          }),
          child: child,
        ),
      );
      await _openEdit(tester);
      expect(find.byIcon(Icons.delete_outline), findsWidgets);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);

      expect(writes.names, <String>['Beta'], reason: '${_message(tester)}');
    });

    testWidgets('sous-schéma résolu : les sous-champs rendus sont exigés', (
      tester,
    ) async {
      final writes = _Writes();
      final seams = ZSubListSeamRegistry()
        ..register(
          'lignes',
          ZSubListSeams(
            subSchemaResolver: (parent) => <ZFieldSpec>[
              _libelle,
              if (parent('name') == 'Beta')
                _required('ref', EditionFieldType.text),
            ],
          ),
        );
      await _pump(
        tester,
        _screen(writes, fields: <ZFieldSpec>[_name, _lines()]),
        scope: (child) => ZcrudScope(
          acl: const ZAllowAllAcl(),
          subListSeamRegistry: seams,
          child: child,
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await tester.pumpAndSettle();
      await _tap(tester, find.text('Add item'));
      await tester.enterText(_input('Libellé'), 'une');
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(_message(tester), '$_refused\nLignes, row 1: ref (ref requis)');

      await tester.enterText(_field('name'), 'Gamma');
      await tester.pumpAndSettle();
      await _tap(tester, _save);
      expect(writes.names, <String>['Gamma']);
    });

    testWidgets('dynamicItem : le sous-champ que la saisie exige est à l\'écran', (
      tester,
    ) async {
      const genre = ZFieldSpec(
        name: 'genre',
        label: 'Genre',
        type: EditionFieldType.text,
      );
      const a = ZFieldSpec(
        name: 'a',
        label: 'Champ A',
        type: EditionFieldType.text,
        validators: <ZValidatorSpec>[
          ZValidatorSpec.required(errorText: 'a requis'),
        ],
      );
      const b = ZFieldSpec(
        name: 'b',
        label: 'Champ B',
        type: EditionFieldType.text,
        validators: <ZValidatorSpec>[
          ZValidatorSpec.required(errorText: 'b requis'),
        ],
      );
      final writes = _Writes();
      final seams = ZSubListSeamRegistry()
        ..register(
          'bloc',
          ZSubListSeams(
            itemFieldsResolver: (state) => <ZFieldSpec>[
              genre,
              state['genre'] == 'b' ? b : a,
            ],
          ),
        );
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            ZFieldSpec(
              name: 'bloc',
              label: 'Bloc',
              type: EditionFieldType.dynamicItem,
              config: ZSubListConfig(itemFields: <ZFieldSpec>[genre, a, b]),
            ),
          ],
        ),
        scope: (child) => ZcrudScope(
          acl: const ZAllowAllAcl(),
          subListSeamRegistry: seams,
          child: child,
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, find.text('Add item'));
      await tester.enterText(_input('Genre'), 'b');
      await tester.pumpAndSettle();
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(_message(tester), '$_refused\nBloc: Champ B (b requis)');
      // Ce que le refus nomme est à l'écran.
      await tester.enterText(_input('Champ B'), 'oui');
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);
    });

    testWidgets('sous-schéma lisant les lignes : le refus montre ce qu\'il nomme', (
      tester,
    ) async {
      final writes = _Writes();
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
                  _required('numero', EditionFieldType.text),
              ];
            },
          ),
        );
      await _pump(
        tester,
        _screen(writes, fields: <ZFieldSpec>[_name, _lines()]),
        scope: (child) => ZcrudScope(
          acl: const ZAllowAllAcl(),
          subListSeamRegistry: seams,
          child: child,
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, find.text('Add item'));
      await tester.enterText(_input('Libellé'), 'lot');
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(_message(tester), '$_refused\nLignes, row 1: numero (numero requis)');
      await tester.enterText(_input('numero'), '12');
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);
    });

    testWidgets('sous-liste imbriquée : le refus à la racine l\'atteint', (
      tester,
    ) async {
      final writes = _Writes();
      final seams = ZSubListSeamRegistry()
        ..register(
          'details',
          ZSubListSeams(
            subSchemaResolver: (parent) {
              final rows = parent('details');
              return <ZFieldSpec>[
                _libelle,
                if (rows is List &&
                    rows.any((r) => r is Map && r['libelle'] == 'lot'))
                  _required('numero', EditionFieldType.text),
              ];
            },
          ),
        );
      const details = ZFieldSpec(
        name: 'details',
        label: 'Détails',
        type: EditionFieldType.subItems,
        config: ZSubListConfig(
          itemFields: <ZFieldSpec>[_libelle],
          displayMode: ZSubListDisplayMode.inline,
        ),
      );
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _lines(items: const <ZFieldSpec>[details]),
          ],
          registry: _registryWith(<String, Object?>{
            'lignes': <Map<String, dynamic>>[
              <String, dynamic>{
                'details': <Map<String, dynamic>>[
                  <String, dynamic>{'libelle': 'une'},
                ],
              },
            ],
          }),
        ),
        scope: (child) => ZcrudScope(
          acl: const ZAllowAllAcl(),
          subListSeamRegistry: seams,
          child: child,
        ),
      );
      await _openEdit(tester);
      await tester.enterText(_input('Libellé'), 'lot');
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(
        _message(tester),
        '$_refused\nLignes, row 1, Détails, row 1: numero (numero requis)',
      );
      await tester.enterText(_input('numero'), '12');
      await _tap(tester, _save);
      expect(writes.names, <String>['Alpha']);
    });

    testWidgets('lecture seule dérivée : les collections restent exigées', (
      tester,
    ) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _lines(derivedFrom: _locked, required: true),
            _block(derivedFrom: _locked, required: true),
          ],
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);
      expect(writes.names, isEmpty);
      expect(_message(tester), '$_refused\nLignes\nBloc');

      // Elles restent modifiables : l'usager peut répondre à l'exigence.
      await _tap(tester, find.text('Add item').first);
      await _tap(tester, find.text('Add item').last);
      await _tap(tester, _save);
      expect(writes.names, isEmpty);
      expect(
        _message(tester),
        '$_refused\nLignes, row 1: Libellé (libellé requis)'
        '\nBloc: Libellé (libellé requis)',
      );
      await tester.enterText(_input('Libellé').first, 'une');
      await tester.enterText(_input('Libellé').last, 'un');
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);
    });
  });

  group('ce que l\'usager a vidé reste exigé', () {
    Future<_Writes> pumpRow(WidgetTester tester) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _lines(mode: ZSubListDisplayMode.compact, required: true),
          ],
          registry: _registryWith(<String, Object?>{
            'lignes': <Map<String, dynamic>>[
              <String, dynamic>{'libelle': 'une'},
            ],
          }),
        ),
        scope: (child) => ZcrudScope(
          acl: const DenyAcl(<ZCrudAction>{ZCrudAction.create}),
          child: child,
        ),
      );
      await _openEdit(tester);
      return writes;
    }

    testWidgets('ligne retirée sans droit d\'ajouter', (tester) async {
      final writes = await pumpRow(tester);
      await _tap(tester, find.byIcon(Icons.delete_outline).last);
      await _tap(tester, find.widgetWithText(TextButton, 'Delete'));
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(_message(tester), '$_refused\nLignes');
    });

    testWidgets('ligne laissée : la fiche s\'enregistre', (tester) async {
      final writes = await pumpRow(tester);
      await _tap(tester, _save);
      expect(writes.names, <String>['Alpha']);
    });

    testWidgets('fichier retiré sans sélecteur', (tester) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _required('piece', EditionFieldType.file),
          ],
          registry: _registryWith(<String, Object?>{
            'piece': const AppFile(id: 'f1', name: 'contrat.pdf'),
          }),
        ),
      );
      await _openEdit(tester);
      await _tap(tester, find.byTooltip('Remove file'));
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(find.text('piece requis'), findsOneWidget);
    });

    testWidgets('champ vidé puis verrouillé par une dérivation', (
      tester,
    ) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _required(
              'code',
              EditionFieldType.text,
              derivedFrom: ZDerivation(
                sources: const <String>['name'],
                overwrite: ZDerivationOverwrite.ifPristine,
                readOnly: (values) => values['name'] == 'verrou',
              ),
            ),
          ],
          registry: _registryWith(<String, Object?>{'code': 'X1'}),
        ),
      );
      await _openEdit(tester);
      await tester.enterText(_field('code'), '');
      await tester.enterText(_field('name'), 'verrou');
      await tester.pumpAndSettle();
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(find.text('code requis'), findsOneWidget);
    });
  });

  group('refus visible', () {
    testWidgets('le message nomme les champs, suit la correction, puis part', (
      tester,
    ) async {
      final writes = _Writes()..gate = Completer<void>();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _required('a', EditionFieldType.text),
            _required('b', EditionFieldType.text),
          ],
        ),
      );
      await _openCreate(tester);
      await _tap(tester, _save);
      expect(_message(tester), '$_refused\nname\na\nb');
      expect(
        find.ancestor(
          of: find.byKey(const ValueKey('zCrudFormError')),
          matching: find.byWidgetPredicate(
            (w) => w is Semantics && (w.properties.liveRegion ?? false),
          ),
        ),
        findsOneWidget,
        reason: 'le refus est annoncé',
      );

      await tester.enterText(_field('name'), 'Beta');
      await tester.enterText(_field('a'), 'x');
      await _tap(tester, _save);
      expect(_message(tester), '$_refused\nb');

      await tester.enterText(_field('b'), 'y');
      await tester.tap(_save);
      await tester.pump();
      expect(_message(tester), isNull);
      writes.gate!.complete();
      await tester.pumpAndSettle();
      expect(writes.names, <String>['Beta']);
    });

    testWidgets('au-delà de cinq entrées, le reste est compté', (tester) async {
      await _pump(
        tester,
        _screen(
          _Writes(),
          fields: <ZFieldSpec>[
            for (var i = 1; i <= 7; i++)
              _required('c$i', EditionFieldType.text),
          ],
        ),
      );
      await _openCreate(tester);
      await _tap(tester, _save);
      expect(_message(tester), '$_refused\nc1\nc2\nc3\nc4\nc5\n… (+2)');
    });

    testWidgets('champ fautif jamais construit : il est amené à l\'écran', (
      tester,
    ) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            for (var i = 0; i < 30; i++)
              ZFieldSpec(name: 'f$i', type: EditionFieldType.text),
            _required('dernier', EditionFieldType.text),
          ],
        ),
        size: const Size(400, 700),
      );
      await _openCreate(tester);
      expect(
        find.byKey(const ValueKey<String>('dernier')),
        findsNothing,
        reason: 'témoin : hors écran, le champ n\'est pas construit',
      );
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(_message(tester), '$_refused\ndernier');
      expect(find.text('dernier requis').hitTestable(), findsOneWidget);
    });

    for (final mode in <ZEditionPresentation>[
      ZEditionPresentation.dialog,
      ZEditionPresentation.sheet,
      ZEditionPresentation.page,
    ]) {
      testWidgets('${mode.name}, petit écran et clavier : le refus laisse voir '
          'les champs', (tester) async {
        final writes = _Writes();
        await _pump(
          tester,
          _screen(
            writes,
            fields: <ZFieldSpec>[
              _name,
              for (var i = 0; i < 20; i++)
                ZFieldSpec(name: 'f$i', type: EditionFieldType.text),
              for (var i = 1; i <= 6; i++)
                _required(
                  'un libellé assez long pour passer à la ligne $i',
                  EditionFieldType.text,
                ),
            ],
            policy: _always(mode),
          ),
          size: const Size(360, 640),
        );
        await _openCreate(tester);
        await tester.enterText(_field('name'), 'Beta');
        tester.view.viewInsets = const FakeViewPadding(bottom: 300);
        await tester.pumpAndSettle();
        expect(tester.testTextInput.isVisible, isTrue, reason: 'témoin');

        await _tap(tester, _save);

        expect(tester.takeException(), isNull, reason: 'aucun débordement');
        expect(writes.names, isEmpty);
        expect(tester.testTextInput.isVisible, isFalse, reason: 'focus retiré');
        final fields = tester.getRect(find.byType(DynamicEdition));
        expect(fields.height, greaterThan(0));
        const first = 'un libellé assez long pour passer à la ligne 1';
        expect(
          fields.contains(
            tester.getTopLeft(find.byKey(const ValueKey<String>(first))),
          ),
          isTrue,
          reason: 'le premier champ fautif est amené dans la liste',
        );
        final message = find.byKey(const ValueKey('zCrudFormError'));
        final box = find.ancestor(
          of: message,
          matching: find.byType(SingleChildScrollView),
        );
        expect(tester.getSize(box.first).height, lessThanOrEqualTo(96));
        final announced = tester.getSemantics(message);
        expect(announced.flagsCollection.isLiveRegion, isTrue);
        expect(
          announced.label,
          allOf(contains(_refused), contains('passer à la ligne 5')),
          reason: 'le refus est annoncé en entier',
        );
        // Le focus retiré, l'appareil ferme son clavier : l'erreur se lit.
        tester.view.viewInsets = FakeViewPadding.zero;
        await tester.pumpAndSettle();
        final shown = tester.getRect(find.byType(DynamicEdition));
        final faulty = tester.getRect(
          find.byKey(const ValueKey<String>(first)),
        );
        expect(
          shown.top <= faulty.top && faulty.bottom <= shown.bottom,
          isTrue,
          reason: 'le champ fautif se lit en entier : $faulty dans $shown',
        );
        expect(find.text('$first requis'), findsOneWidget);
      });
    }

    testWidgets('champ fautif laissé derrière soi : la liste y revient', (
      tester,
    ) async {
      await _pump(
        tester,
        _screen(
          _Writes(),
          fields: <ZFieldSpec>[
            _name,
            for (var i = 0; i < 30; i++)
              ZFieldSpec(name: 'f$i', type: EditionFieldType.text),
          ],
        ),
        size: const Size(400, 700),
      );
      await _openCreate(tester);
      await tester.drag(
        find.byKey(const ValueKey<String>('f5')),
        const Offset(0, -5000),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey<String>('name')), findsNothing);

      await _tap(tester, _save);
      expect(find.text(_nameRequired).hitTestable(), findsOneWidget);
    });
  });

  group('sous-schéma dérivé à l\'ouverture', () {
    Future<void> pumpDerived(WidgetTester tester) async {
      final seams = ZSubListSeamRegistry()
        ..register(
          'lignes',
          // Une autre forme que la déclaration : la sous-liste republie.
          ZSubListSeams(
            subSchemaResolver: (parent) => const <ZFieldSpec>[
              ZFieldSpec(name: 'ref', type: EditionFieldType.text),
              _libelle,
            ],
          ),
        );
      // Sous-liste obligatoire : son champ juge la tranche que la republication
      // écrit, et ne supporte pas d'être réveillé pendant sa construction.
      await _pump(
        tester,
        _screen(
          _Writes(),
          fields: <ZFieldSpec>[_name, _lines(required: true)],
          registry: _registryWith(<String, Object?>{
            'lignes': <Map<String, dynamic>>[
              <String, dynamic>{'libelle': 'une'},
            ],
          }),
        ),
        scope: (child) => ZcrudScope(
          acl: const ZAllowAllAcl(),
          subListSeamRegistry: seams,
          child: child,
        ),
      );
      await _openEdit(tester);
    }

    testWidgets('fiche intacte : ni exception, ni question', (tester) async {
      await pumpDerived(tester);
      expect(tester.takeException(), isNull);
      await _tap(tester, _cancel);
      expect(_asked, findsNothing);
      expect(_title, findsNothing);
    });

    testWidgets('saisie d\'une ligne : la fermer la demande', (tester) async {
      await pumpDerived(tester);
      await tester.enterText(_input('ref'), 'R1');
      await tester.pumpAndSettle();
      await _tap(tester, _cancel);
      expect(_asked, findsOneWidget);
    });
  });

  group('enregistrement', () {
    testWidgets('champ obligatoire vide : rien n\'est écrit, et il est dit', (
      tester,
    ) async {
      final writes = _Writes();
      await _pump(tester, _screen(writes));
      await _openCreate(tester);
      expect(find.text(_nameRequired), findsNothing);

      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(find.text(_nameRequired), findsOneWidget);
      expect(_title, findsOneWidget);
    });

    testWidgets('après correction, un seul enregistrement', (tester) async {
      final writes = _Writes();
      await _pump(tester, _screen(writes));
      await _openCreate(tester);
      await _tap(tester, _save);
      expect(writes.names, isEmpty);

      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);

      expect(writes.names, <String>['Beta']);
      expect(_title, findsNothing);
      expect(_asked, findsNothing);
    });

    testWidgets('champ masqué par une condition : ignoré tant qu\'il l\'est', (
      tester,
    ) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _required(
              'detail',
              EditionFieldType.text,
              condition: const ZCondition.equals('name', 'pro'),
            ),
          ],
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'pro');
      await tester.pumpAndSettle();
      await _tap(tester, _save);
      expect(writes.names, isEmpty, reason: 'visible et vide : il retient');
      expect(find.text('detail requis'), findsOneWidget);

      await tester.enterText(_field('name'), 'Beta');
      await tester.pumpAndSettle();
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);
    });

    testWidgets('champs que l\'usager ne peut pas corriger : aucun ne retient', (
      tester,
    ) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _required('cache', EditionFieldType.hidden),
            _required('lecture', EditionFieldType.text, readOnly: true),
            // Types servis par un registre, ici absent ; fichier sans sélecteur.
            _required('lieu', EditionFieldType.location),
            _required('libre', EditionFieldType.widget),
            _required('piece', EditionFieldType.file),
            _required('etapes', EditionFieldType.stepper),
            _required(
              'gele',
              EditionFieldType.text,
              derivedFrom: ZDerivation(
                sources: const <String>['name'],
                overwrite: ZDerivationOverwrite.ifPristine,
                readOnly: (_) => true,
              ),
            ),
            _required(
              'absent',
              EditionFieldType.text,
              derivedFrom: ZDerivation(
                sources: const <String>['name'],
                overwrite: ZDerivationOverwrite.ifPristine,
                visible: (_) => false,
              ),
            ),
          ],
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);

      expect(writes.names, <String>['Beta']);
      expect(_title, findsNothing);
    });

    testWidgets('champ de registre servi : exigé', (tester) async {
      final writes = _Writes();
      final widgets = ZWidgetRegistry()
        ..register('location', (context, ctx) => const Text('carte'));
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _required('lieu', EditionFieldType.location),
          ],
        ),
        scope: (child) => ZcrudScope(
          acl: const ZAllowAllAcl(),
          widgetRegistry: widgets,
          child: child,
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(find.text('lieu requis'), findsOneWidget);
    });

    testWidgets('fichier avec sélecteur : exigé', (tester) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(
          writes,
          fields: <ZFieldSpec>[
            _name,
            _required('piece', EditionFieldType.file),
          ],
        ),
        scope: (child) => ZcrudScope(
          acl: const ZAllowAllAcl(),
          filePicker: _NoPicker(),
          child: child,
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(find.text('piece requis'), findsOneWidget);
    });

    testWidgets('sous-liste vide : exigée là seulement où l\'on peut ajouter', (
      tester,
    ) async {
      final lines = _required(
        'lignes',
        EditionFieldType.subItems,
        config: const ZSubListConfig(
          itemFields: <ZFieldSpec>[
            ZFieldSpec(name: 'libelle', type: EditionFieldType.text),
          ],
        ),
      );
      Future<List<String>> saveWith(ZAcl acl) async {
        final writes = _Writes();
        await _pump(
          tester,
          _screen(writes, fields: <ZFieldSpec>[_name, lines]),
          scope: (child) => ZcrudScope(acl: acl, child: child),
        );
        await _openCreate(tester);
        await tester.enterText(_field('name'), 'Beta');
        await _tap(tester, _save);
        await tester.pumpWidget(const SizedBox.shrink());
        return writes.names;
      }

      expect(await saveWith(const ZDenyAllAcl()), <String>['Beta']);
      expect(await saveWith(const ZAllowAllAcl()), isEmpty);
    });

    testWidgets(
      'beforeSubmit : appelé sur une saisie valide seulement, et ce qu\'il '
      'remplit n\'est pas exigé',
      (tester) async {
        final writes = _Writes();
        var calls = 0;
        await _pump(
          tester,
          _screen(
            writes,
            fields: <ZFieldSpec>[
              _name,
              _required('slug', EditionFieldType.text, readOnly: true),
              _required('rang', EditionFieldType.hidden),
            ],
            beforeSubmit: (values, original) {
              calls++;
              return <String, Object?>{...values, 'slug': 's', 'rang': '1'};
            },
          ),
        );
        await _openCreate(tester);
        await _tap(tester, _save);
        expect(calls, 0);
        expect(writes.names, isEmpty);

        await tester.enterText(_field('name'), 'Beta');
        await _tap(tester, _save);
        expect(calls, 1);
        expect(writes.names, <String>['Beta']);
      },
    );

    testWidgets('en page, le formulaire se monte et enregistre', (tester) async {
      final writes = _Writes();
      await _pump(
        tester,
        _screen(writes, policy: _always(ZEditionPresentation.page)),
      );
      await _tap(tester, _create);
      expect(tester.takeException(), isNull);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);
      expect(writes.names, <String>['Beta']);
      expect(_create, findsOneWidget);
    });
  });

  group('fermeture', () {
    final Map<String, Future<void> Function(WidgetTester)> gestures =
        <String, Future<void> Function(WidgetTester)>{
          'bouton Annuler': (tester) => _tap(tester, _cancel),
          'retour système': (tester) async {
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
          },
          'tap sur la barrière': (tester) async {
            await tester.tapAt(const Offset(10, 10));
            await tester.pumpAndSettle();
          },
          'touche Échap': (tester) async {
            await tester.sendKeyEvent(LogicalKeyboardKey.escape);
            await tester.pumpAndSettle();
          },
          'glissement de la feuille': _drag,
        };
    const Map<ZEditionPresentation, List<String>> routes =
        <ZEditionPresentation, List<String>>{
          ZEditionPresentation.dialog: <String>[
            'bouton Annuler',
            'retour système',
            'tap sur la barrière',
            'touche Échap',
          ],
          ZEditionPresentation.sheet: <String>[
            'bouton Annuler',
            'retour système',
            'tap sur la barrière',
            'touche Échap',
            'glissement de la feuille',
          ],
          ZEditionPresentation.page: <String>[
            'bouton Annuler',
            'retour système',
          ],
        };

    for (final MapEntry(key: mode, value: names) in routes.entries) {
      for (final name in names) {
        testWidgets('${mode.name}, $name : la saisie n\'est pas perdue', (
          tester,
        ) async {
          final leave = gestures[name]!;
          final writes = _Writes();
          await _pump(tester, _screen(writes, policy: _always(mode)));

          // Sans changement : on sort sans question.
          await _openCreate(tester);
          await tester.tap(_field('name'));
          await tester.pumpAndSettle();
          await leave(tester);
          expect(_asked, findsNothing);
          expect(_title, findsNothing);

          // Avec un changement : la question, et « non » garde la saisie.
          await _openCreate(tester);
          await tester.enterText(_field('name'), 'Beta');
          await tester.pumpAndSettle();
          await leave(tester);
          expect(_asked, findsOneWidget);
          expect(find.text(_question), findsOneWidget);
          await _tap(tester, find.text('Keep editing'));
          expect(_asked, findsNothing);
          expect(_title, findsOneWidget);
          expect(find.text('Beta'), findsOneWidget);

          // « oui » ferme, sans rien écrire.
          await leave(tester);
          await _tap(tester, find.text('Discard'));
          expect(_title, findsNothing);
          expect(_create, findsOneWidget);
          expect(writes.names, isEmpty);
        });
      }
    }

    testWidgets('glissement non gardé par le présentateur : il est coupé', (
      tester,
    ) async {
      final presenter = _PopDragPresenter();
      await _pump(
        tester,
        _screen(_Writes(), policy: _always(ZEditionPresentation.sheet)),
        presenter: presenter,
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _drag(tester);

      expect(presenter.drags, <bool>[false]);
      expect(_title, findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
    });

    testWidgets('une consultation sans édition garde son glissement', (
      tester,
    ) async {
      final presenter = _PopDragPresenter();
      await _pump(
        tester,
        _screen(
          _Writes(),
          policy: _always(ZEditionPresentation.sheet),
          mode: ZScreenMode.details,
          acl: const DenyAcl(<ZCrudAction>{ZCrudAction.update}),
        ),
        presenter: presenter,
      );
      await _tap(tester, find.byIcon(Icons.visibility_outlined).first);
      await _drag(tester);

      expect(presenter.drags, <bool>[true]);
      expect(_title, findsNothing);
    });

    testWidgets('fiche passée en édition : son glissement était déjà coupé', (
      tester,
    ) async {
      final presenter = _PopDragPresenter();
      await _pump(
        tester,
        _screen(
          _Writes(),
          policy: _always(ZEditionPresentation.sheet),
          mode: ZScreenMode.details,
        ),
        presenter: presenter,
      );
      await _tap(tester, find.byIcon(Icons.visibility_outlined).first);
      // La surface ne se rouvre pas pour passer en édition : la présentation
      // est arrêtée à l'ouverture.
      expect(presenter.drags, <bool>[false]);
      await ZCrudEditionScope.maybeOf(tester.element(_title))!.onEdit!();
      await tester.pumpAndSettle();
      await tester.enterText(_field('name'), 'Beta');
      await _drag(tester);

      expect(_title, findsOneWidget);
      expect(find.text('Beta'), findsOneWidget);
    });

    testWidgets('une fiche passée en édition demande à son tour', (
      tester,
    ) async {
      await _pump(tester, _screen(_Writes(), mode: ZScreenMode.details));
      await _tap(tester, find.byIcon(Icons.visibility_outlined).first);
      await _tap(tester, _close);
      expect(_asked, findsNothing);
      expect(_title, findsNothing);

      await _tap(tester, find.byIcon(Icons.visibility_outlined).first);
      await ZCrudEditionScope.maybeOf(tester.element(_title))!.onEdit!();
      await tester.pumpAndSettle();
      await tester.enterText(_field('name'), 'Beta');
      await tester.pumpAndSettle();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      expect(_asked, findsOneWidget);
      await _tap(tester, find.text('Discard'));
      expect(_title, findsNothing);
    });

    testWidgets('écriture refusée : la saisie reste, et fermer la demande', (
      tester,
    ) async {
      final writes = _Writes()..fail = true;
      await _pump(tester, _screen(writes));
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);
      expect(find.byKey(const ValueKey('zCrudFormError')), findsOneWidget);

      await _tap(tester, _cancel);
      expect(_asked, findsOneWidget);
    });

    testWidgets('écriture achevée pendant la question : tout se referme', (
      tester,
    ) async {
      final writes = _Writes()..gate = Completer<void>();
      await _pump(tester, _screen(writes));
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await tester.tap(_save);
      await tester.pump();
      await _tap(tester, _cancel);
      expect(_asked, findsOneWidget);

      writes.gate!.complete();
      await tester.pumpAndSettle();

      expect(_asked, findsNothing);
      expect(_title, findsNothing);
      expect(_create, findsOneWidget);
      expect(writes.names, <String>['Beta']);
    });

    testWidgets('écriture achevée pendant la fermeture : l\'écran reste', (
      tester,
    ) async {
      final writes = _Writes()..gate = Completer<void>();
      await _pump(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => _screen(writes)),
            ),
            child: const Text('ouvrir'),
          ),
        ),
      );
      await _tap(tester, find.text('ouvrir'));
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await tester.tap(_save);
      await tester.pump();
      // La fermeture est demandée et confirmée, puis l'écriture s'achève
      // PENDANT la transition : la surface est encore montée.
      await tester.tap(_cancel);
      await tester.pump();
      if (_asked.evaluate().isNotEmpty) {
        await tester.pumpAndSettle();
        await tester.tap(find.text('Discard'));
        await tester.pump();
      }
      expect(_title, findsOneWidget, reason: 'la transition est en cours');

      writes.gate!.complete();
      await tester.pumpAndSettle();

      expect(_title, findsNothing);
      expect(_create, findsOneWidget, reason: 'l\'écran n\'est pas refermé');
    });
  });
}
