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
}) => ZCrudScreen<Item>(
  title: 'Items',
  source: ZCrudSource<Item>.repository(
    repo ?? FakeItemRepo(const <Item>[Item(id: 'i1', name: 'Alpha')]),
  ),
  registry: buildItemRegistry(),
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
}) async {
  tester.view.physicalSize = const Size(1600, 1200);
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

void main() {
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

    testWidgets('champ de registre servi et fichier avec sélecteur : exigés', (
      tester,
    ) async {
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
            _required('piece', EditionFieldType.file),
          ],
        ),
        scope: (child) => ZcrudScope(
          acl: const ZAllowAllAcl(),
          widgetRegistry: widgets,
          filePicker: _NoPicker(),
          child: child,
        ),
      );
      await _openCreate(tester);
      await tester.enterText(_field('name'), 'Beta');
      await _tap(tester, _save);

      expect(writes.names, isEmpty);
      expect(find.text('lieu requis'), findsOneWidget);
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
