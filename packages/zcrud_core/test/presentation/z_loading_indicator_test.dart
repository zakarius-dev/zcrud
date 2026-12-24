// Indicateur de chargement remplaçable par l'hôte : le défaut reste le cercle
// Material à la géométrie de chaque site, et le constructeur déclaré sur le
// scope le remplace partout, sans perdre l'annonce de chargement.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../support/fake_app_file_resolver.dart';

const Key _hostKey = ValueKey<String>('hostLoadingIndicator');

/// Constructeur d'hôte : un widget reconnaissable, qui consigne les gabarits
/// qu'on lui demande.
ZLoadingIndicatorBuilder _host(List<ZLoadingIndicatorSize> seen) =>
    (BuildContext context, ZLoadingIndicatorSize size) {
      seen.add(size);
      return const ColoredBox(key: _hostKey, color: Color(0xFF000000));
    };

Widget _app(Widget body, {ZLoadingIndicatorBuilder? builder, bool scope = true}) =>
    MaterialApp(
      home: scope
          ? ZcrudScope(
              loadingIndicatorBuilder: builder,
              child: Scaffold(body: body),
            )
          : Scaffold(body: body),
    );

CircularProgressIndicator _circle(WidgetTester tester) =>
    tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );

ZFieldSpec _fileField(String name) => ZFieldSpec(
      name: name,
      type: EditionFieldType.document,
      label: 'Pièces',
      multiple: true,
      config: const FileFieldConfig(
        allowedSources: <ZFileSource>[ZFileSource.filePicker],
      ),
    );

void main() {
  group('ZLoadingIndicator', () {
    testWidgets('sans scope : cercle Material, épaisseur par défaut',
        (tester) async {
      await tester.pumpWidget(_app(const ZLoadingIndicator(), scope: false));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(
        _circle(tester).strokeWidth,
        const CircularProgressIndicator().strokeWidth,
      );
    });

    testWidgets('scope sans constructeur : cercle, `strokeWidth` respecté',
        (tester) async {
      await tester.pumpWidget(_app(
        const ZLoadingIndicator(
          size: ZLoadingIndicatorSize.inline,
          strokeWidth: 2,
        ),
      ));
      expect(_circle(tester).strokeWidth, 2);
    });

    testWidgets('constructeur déclaré : il remplace le cercle et reçoit le gabarit',
        (tester) async {
      final seen = <ZLoadingIndicatorSize>[];
      await tester.pumpWidget(_app(
        const Column(children: <Widget>[
          SizedBox(width: 40, height: 40, child: ZLoadingIndicator()),
          SizedBox(
            width: 20,
            height: 20,
            child: ZLoadingIndicator(
              size: ZLoadingIndicatorSize.inline,
              strokeWidth: 2,
            ),
          ),
        ]),
        builder: _host(seen),
      ));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(_hostKey), findsNWidgets(2));
      expect(seen, <ZLoadingIndicatorSize>[
        ZLoadingIndicatorSize.page,
        ZLoadingIndicatorSize.inline,
      ]);
    });

    testWidgets('changer de constructeur à chaud reconstruit les indicateurs',
        (tester) async {
      final first = <ZLoadingIndicatorSize>[];
      final second = <ZLoadingIndicatorSize>[];
      await tester.pumpWidget(
        _app(const ZLoadingIndicator(), builder: _host(first)),
      );
      expect(first, hasLength(1));
      await tester.pumpWidget(
        _app(const ZLoadingIndicator(), builder: _host(second)),
      );
      expect(second, hasLength(1));
      // Retirer le constructeur rend le cercle.
      await tester.pumpWidget(_app(const ZLoadingIndicator()));
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byKey(_hostKey), findsNothing);
    });
  });

  group('sites du cœur', () {
    Future<Completer<ZResult<Unit>>> pumpSubmit(
      WidgetTester tester, {
      ZLoadingIndicatorBuilder? builder,
    }) async {
      const fields = <ZFieldSpec>[
        ZFieldSpec(name: 'a', type: EditionFieldType.text),
      ];
      final controller = ZFormController(
        initialValues: const <String, Object?>{'a': 'ok'},
        visibleFields: const <String>['a'],
      );
      addTearDown(controller.dispose);
      final gate = Completer<ZResult<Unit>>();
      final submit = ZEditionSubmitController<Unit>(
        controller: controller,
        fields: fields,
        onSubmit: (values) => gate.future,
      );
      addTearDown(submit.dispose);
      await tester.pumpWidget(_app(
        ZSubmitButton<Unit>(controller: submit, label: 'Enregistrer'),
        builder: builder,
      ));
      await tester.tap(find.byType(FilledButton));
      await tester.pump();
      return gate;
    }

    testWidgets('bouton de soumission, défaut : cercle 20×20, trait de 2',
        (tester) async {
      await pumpSubmit(tester);
      expect(_circle(tester).strokeWidth, 2);
      expect(
        tester.getSize(find.byType(CircularProgressIndicator)),
        const Size(20, 20),
      );
    });

    testWidgets('bouton de soumission, hôte : son indicateur, en ligne, 20×20',
        (tester) async {
      final seen = <ZLoadingIndicatorSize>[];
      await pumpSubmit(tester, builder: _host(seen));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(seen, contains(ZLoadingIndicatorSize.inline));
      expect(seen, isNot(contains(ZLoadingIndicatorSize.page)));
      expect(tester.getSize(find.byKey(_hostKey)), const Size(20, 20));
      // Le bouton reste désactivé pendant la soumission.
      expect(
        tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
        isNull,
      );
    });

    testWidgets('liste en chargement, hôte : son indicateur, gabarit page, '
        'annonce de chargement conservée', (tester) async {
      final handle = tester.ensureSemantics();
      final seen = <ZLoadingIndicatorSize>[];
      await tester.pumpWidget(_app(
        const DynamicList(
          fields: <ZFieldSpec>[
            ZFieldSpec(name: 'name', type: EditionFieldType.text),
          ],
          state: ZListLoading(),
        ),
        builder: _host(seen),
      ));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(_hostKey), findsOneWidget);
      expect(seen, <ZLoadingIndicatorSize>[ZLoadingIndicatorSize.page]);
      final Semantics live = tester.widget<Semantics>(
        find.byKey(const ValueKey<String>('zListLoading')),
      );
      expect(live.properties.liveRegion, isTrue);
      expect(live.properties.label, isNotEmpty);
      handle.dispose();
    });

    Future<FakeAppFileResolver> pumpResolving(
      WidgetTester tester, {
      ZLoadingIndicatorBuilder? builder,
    }) async {
      final controller = ZFormController(
        initialValues: const <String, Object?>{
          'docs': <Object>['ref-1'],
        },
        visibleFields: const <String>['docs'],
      );
      addTearDown(controller.dispose);
      final resolver = FakeAppFileResolver(
        failure: FakeResolveFailure.deferred,
      );
      await tester.pumpWidget(MaterialApp(
        home: ZcrudScope(
          appFileResolver: resolver,
          loadingIndicatorBuilder: builder,
          child: Scaffold(
            body: DynamicEdition(
              controller: controller,
              fields: <ZFieldSpec>[_fileField('docs')],
            ),
          ),
        ),
      ));
      await tester.pump();
      return resolver;
    }

    testWidgets('champ fichier, référence en résolution, défaut : cercle '
        '20×20, trait de 2', (tester) async {
      final resolver = await pumpResolving(tester);
      expect(_circle(tester).strokeWidth, 2);
      expect(
        tester.getSize(find.byType(CircularProgressIndicator)),
        const Size(20, 20),
      );
      resolver.completeDeferred();
      await tester.pump();
    });

    testWidgets('champ fichier, référence en résolution, hôte : son '
        'indicateur, en ligne, 20×20', (tester) async {
      final seen = <ZLoadingIndicatorSize>[];
      final resolver = await pumpResolving(tester, builder: _host(seen));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(seen, isNotEmpty);
      expect(seen.toSet(), <ZLoadingIndicatorSize>{
        ZLoadingIndicatorSize.inline,
      });
      expect(tester.getSize(find.byKey(_hostKey)), const Size(20, 20));
      resolver.completeDeferred();
      await tester.pump();
    });

    Future<void> pumpUploading(
      WidgetTester tester, {
      ZLoadingIndicatorBuilder? builder,
    }) async {
      final controller = ZFormController(
        initialValues: const <String, Object?>{
          'docs': <Object>[
            AppFile(
              name: 'rapport.pdf',
              localPath: '/tmp/rapport.pdf',
              uploadState: ZAppFileUploadState.uploading,
            ),
          ],
        },
        visibleFields: const <String>['docs'],
      );
      addTearDown(controller.dispose);
      await tester.pumpWidget(_app(
        DynamicEdition(
          controller: controller,
          fields: <ZFieldSpec>[_fileField('docs')],
        ),
        builder: builder,
      ));
      await tester.pump();
    }

    testWidgets('champ fichier, envoi en cours, défaut : cercle 16×16, '
        'trait de 2', (tester) async {
      await pumpUploading(tester);
      expect(_circle(tester).strokeWidth, 2);
      expect(
        tester.getSize(find.byType(CircularProgressIndicator)),
        const Size(16, 16),
      );
    });

    testWidgets('champ fichier, envoi en cours, hôte : son indicateur, en '
        'ligne, 16×16', (tester) async {
      final seen = <ZLoadingIndicatorSize>[];
      await pumpUploading(tester, builder: _host(seen));
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(seen.toSet(), <ZLoadingIndicatorSize>{
        ZLoadingIndicatorSize.inline,
      });
      expect(tester.getSize(find.byKey(_hostKey)), const Size(16, 16));
    });
  });
}
