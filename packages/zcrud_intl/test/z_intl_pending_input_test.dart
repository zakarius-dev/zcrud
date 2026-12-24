/// Devise, téléphone, adresse, région : ce qui est affiché et pas écrit dans la
/// tranche n'est jamais perdu en silence.
@TestOn('vm')
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_intl/zcrud_intl.dart';

const ZFieldSpec _prix =
    ZFieldSpec(name: 'prix', type: EditionFieldType.custom, label: 'Prix');

const ZFieldSpec _telephone = ZFieldSpec(
    name: 'telephone', type: EditionFieldType.phoneNumber, label: 'Téléphone');

const ZFieldSpec _adresse = ZFieldSpec(
    name: 'adresse', type: EditionFieldType.address, label: 'Adresse');

const ZFieldSpec _region = ZFieldSpec(
    name: 'region',
    type: EditionFieldType.custom,
    widgetKind: 'region',
    label: 'Région');

final Finder _montant = find.byKey(const Key('z-currency-amount'));

class _Question {
  int demandes = 0;

  Future<bool> call() async {
    demandes++;
    return false;
  }
}

/// Ouvre une feuille gardée portant un vrai `DynamicEdition`.
Future<ZFormController> _ouvrir(
  WidgetTester tester,
  _Question question, {
  ZFieldSpec champ = _prix,
  Object? valeur,
  bool montant = true,
  ValueNotifier<ThemeData>? theme,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(800, 1000);
  addTearDown(tester.view.reset);
  final ZFormController form =
      ZFormController(initialValues: <String, Object?>{champ.name: valeur});
  addTearDown(form.dispose);
  final ZWidgetRegistry registre = ZWidgetRegistry()
    ..register(
      'custom',
      ZCurrencyField.builder(
        showAmount: montant,
        catalog: ZCurrencyCatalog.fromList(const <ZCurrencyInfo>[
          ZCurrencyInfo(code: 'XOF', name: 'Franc CFA', symbol: 'CFA'),
          ZCurrencyInfo(code: 'EUR', name: 'Euro', symbol: '€'),
        ]),
      ),
    )
    ..register('phoneNumber', ZPhoneFieldWidget.builder(defaultIsoCode: 'TG'))
    ..register(
      'address',
      ZAddressFieldWidget.builder(
        catalog: ZCountryCatalog.fromList(const <ZCountryInfo>[
          ZCountryInfo(isoCode: 'TG', name: 'Togo', dialCode: '+228'),
        ]),
      ),
    )
    ..register('region', ZStateField.builder());
  await tester.pumpWidget(ZcrudScope(
    widgetRegistry: registre,
    child: ValueListenableBuilder<ThemeData>(
      valueListenable: theme ?? ValueNotifier<ThemeData>(ThemeData()),
      builder: (_, ThemeData donnees, _) => MaterialApp(
        theme: donnees,
        themeAnimationDuration: Duration.zero,
        home: const Scaffold(body: Text('ACCUEIL')),
      ),
    ),
  ));
  unawaited(showModalBottomSheet<void>(
    context: tester.element(find.text('ACCUEIL')),
    isScrollControlled: true,
    builder: (_) => ZDiscardGuard(
      controller: form,
      onConfirmDiscard: question.call,
      child: SizedBox(
        height: 700,
        child: Column(
          children: <Widget>[
            const SizedBox(height: 40, child: Text('EN-TETE')),
            Expanded(
              child: DynamicEdition(
                  controller: form, fields: <ZFieldSpec>[champ]),
            ),
          ],
        ),
      ),
    ),
  ));
  await tester.pumpAndSettle();
  expect(find.text('EN-TETE'), findsOneWidget);
  return form;
}

String _affiche(WidgetTester tester) =>
    tester.widget<TextField>(_montant).controller!.text;

void _quitter() => FocusManager.instance.primaryFocus?.unfocus();

Future<void> _choisir(WidgetTester tester, String devise) async {
  await tester.tap(find.byKey(const Key('z-currency-trigger')));
  await tester.pumpAndSettle();
  await tester.tap(find.text(devise).last);
  await tester.pumpAndSettle();
}

final Map<String, Future<void> Function(WidgetTester)> _fermetures =
    <String, Future<void> Function(WidgetTester)>{
  'glissement': (WidgetTester t) =>
      t.fling(find.text('EN-TETE'), const Offset(0, 500), 2500),
  'voile': (WidgetTester t) => t.tapAt(const Offset(400, 20)),
  'retour système': (WidgetTester t) async {
    await t.binding.handlePopRoute();
  },
};

Future<void> _reposer(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  group('montant illisible', () {
    for (final MapEntry<String, Future<void> Function(WidgetTester)> geste
        in _fermetures.entries) {
      testWidgets('fermer par ${geste.key} demande confirmation, et refuser '
          'garde le texte', (WidgetTester tester) async {
        final _Question question = _Question();
        await _ouvrir(tester, question);
        await tester.enterText(_montant, '12,5');
        await tester.pump();
        await geste.value(tester);
        await _reposer(tester);
        expect(question.demandes, 1, reason: 'le montant serait perdu');
        expect(_affiche(tester), '12,5');
      });
    }

    testWidgets('effacé, il rend la fermeture libre',
        (WidgetTester tester) async {
      final _Question question = _Question();
      await _ouvrir(tester, question);
      await tester.enterText(_montant, '12,5');
      await tester.enterText(_montant, '');
      await tester.pump();
      await tester.binding.handlePopRoute();
      await _reposer(tester);
      expect(question.demandes, 0);
      expect(find.text('EN-TETE'), findsNothing);
    });

    testWidgets('hors foyer, une reconstruction le garde',
        (WidgetTester tester) async {
      final ValueNotifier<ThemeData> theme =
          ValueNotifier<ThemeData>(ThemeData());
      addTearDown(theme.dispose);
      await _ouvrir(tester, _Question(), theme: theme);
      await tester.enterText(_montant, '12,5');
      _quitter();
      await tester.pump();
      theme.value = ThemeData.dark();
      await tester.pumpAndSettle();
      expect(_affiche(tester), '12,5');
    });

    testWidgets('choisir une devise ensuite le garde, et le signale toujours',
        (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question());
      await tester.enterText(_montant, '12,5');
      _quitter();
      await tester.pump();
      await _choisir(tester, 'Euro');
      expect(_affiche(tester), '12,5');
      expect(form.valueOf('prix'), const ZMoney(currencyCode: 'EUR'));
      expect(form.pendingInputNames, <String>['prix']);
      await tester.enterText(_montant, '12.5');
      expect(form.valueOf('prix'),
          const ZMoney(currencyCode: 'EUR', amount: 12.5));
      expect(form.pendingInputNames, isEmpty);
    });

    testWidgets('il retient l’enregistrement, et le champ dit pourquoi',
        (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question(),
          valeur: const ZMoney(currencyCode: 'XOF', amount: 30));
      await tester.enterText(_montant, '12,5');
      expect(form.commitPendingInputs(), isFalse);
      form.revealErrors();
      await tester.pump();
      expect(find.text('Invalid number'), findsOneWidget);
      expect(_affiche(tester), '12,5');
      await tester.enterText(_montant, '12.5');
      await tester.pump();
      expect(form.commitPendingInputs(), isTrue);
      expect(find.text('Invalid number'), findsNothing);
    });

    testWidgets('remplacer un montant écrit par un montant illisible ne passe '
        'jamais par « enregistré »', (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question());
      await tester.enterText(_montant, '12');
      final List<bool> bascules = <bool>[];
      form.hasUnsavedChanges
          .addListener(() => bascules.add(form.hasUnsavedChanges.value));
      await tester.enterText(_montant, '12,');
      expect(form.valueOf('prix'), isNull);
      await tester.enterText(_montant, '125');
      expect(form.valueOf('prix'), const ZMoney(amount: 125));
      expect(bascules, isEmpty);
    });

    testWidgets('reset() pendant la saisie rend aussitôt le montant d’origine',
        (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question(),
          valeur: const ZMoney(currencyCode: 'XOF', amount: 30));
      await tester.enterText(_montant, '12,5');
      await tester.pump();
      form.reset();
      expect(_affiche(tester), '30');
      await _reposer(tester);
      expect(_affiche(tester), '30');
      expect(form.valueOf('prix'),
          const ZMoney(currencyCode: 'XOF', amount: 30));
      expect(form.hasUnsavedChanges.value, isFalse);
    });

    testWidgets('verrouillé pendant la saisie, le champ ne garde pas un montant '
        'que plus personne ne peut corriger', (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(
        tester,
        _Question(),
        champ: ZFieldSpec(
          name: 'prix',
          type: EditionFieldType.custom,
          label: 'Prix',
          derivedFrom: ZDerivation(
            sources: const <String>['mode'],
            overwrite: ZDerivationOverwrite.always,
            readOnly: (Map<String, Object?> v) => v['mode'] == 'verrou',
          ),
        ),
        valeur: const ZMoney(currencyCode: 'XOF', amount: 30),
      );
      await tester.enterText(_montant, '12,5');
      await tester.pump();
      form.setValue('mode', 'verrou');
      await _reposer(tester);
      expect(_affiche(tester), '');
      expect(form.commitPendingInputs(), isTrue);
    });

    testWidgets('reprendre sa saisie après un reset() la garde',
        (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question());
      await tester.enterText(_montant, '12,5');
      form.reset();
      await tester.enterText(_montant, '12,50');
      _quitter();
      await _reposer(tester);
      expect(_affiche(tester), '12,50');
      expect(form.pendingInputNames, <String>['prix']);
    });

    testWidgets('reset() hors foyer retire aussitôt le texte',
        (WidgetTester tester) async {
      final ZFormController form = await _ouvrir(tester, _Question());
      await tester.enterText(_montant, '12,5');
      _quitter();
      await tester.pump();
      form.reset();
      await tester.pump();
      expect(_affiche(tester), '');
      expect(form.hasUnsavedChanges.value, isFalse);
    });

    testWidgets('contrôle remplacé par un autre dans le même champ : son signal '
        'part avec lui', (WidgetTester tester) async {
      final List<ZPendingInput?> signaux = <ZPendingInput?>[];
      Widget page(Widget champ) =>
          MaterialApp(home: Scaffold(body: Material(child: champ)));
      await tester.pumpWidget(page(ZCurrencyField(
        ctx: ZFieldWidgetContext(
          field: _prix,
          value: null,
          onChanged: (_) {},
          setPendingInput: signaux.add,
        ),
        catalog: ZCurrencyCatalog.fromList(const <ZCurrencyInfo>[]),
        showAmount: true,
      )));
      await tester.enterText(_montant, '12,5');
      expect(signaux.last, isNotNull);
      expect(signaux.last!.commit, isNull);
      await tester.pumpWidget(page(const SizedBox()));
      expect(signaux.last, isNull);
    });
  });

  testWidgets('une valeur chargée pendant la saisie s’affiche à la sortie du '
      'champ, devise comprise', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question());
    await tester.enterText(_montant, '12');
    form.reseed(const <String, Object?>{
      'prix': ZMoney(currencyCode: 'EUR', amount: 30),
    });
    await tester.pump();
    expect(_affiche(tester), '12');
    _quitter();
    await _reposer(tester);
    expect(_affiche(tester), '30');
    expect(find.text('Euro'), findsOneWidget);
    expect(form.hasUnsavedChanges.value, isFalse);
  });

  testWidgets('reset() rend aussi la devise d’origine',
      (WidgetTester tester) async {
    final ZFormController form =
        await _ouvrir(tester, _Question(), montant: false);
    await _choisir(tester, 'Euro');
    expect(form.valueOf('prix'), 'EUR');
    form.reset();
    await tester.pumpAndSettle();
    expect(form.valueOf('prix'), isNull);
    expect(find.text('Euro'), findsNothing);
  });

  testWidgets('montant masqué : choisir une devise n’y laisse aucune saisie en '
      'attente', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question(),
        montant: false, valeur: const ZMoney(currencyCode: 'XOF', amount: 30));
    await _choisir(tester, 'Euro');
    expect(form.valueOf('prix'), 'EUR');
    expect(form.pendingInputNames, isEmpty);
  });

  group('téléphone : l’indicatif suit la valeur', () {
    final Finder numero = find.byType(EditableText).first;
    String affiche(WidgetTester tester) =>
        tester.widget<EditableText>(numero).controller.text;

    Future<void> choisirFrance(WidgetTester tester) async {
      await tester.tap(find.byKey(const Key('intl_dropdown_key')));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.byKey(const Key('intl_search_input_key')), 'France');
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('intl_country_FR_key')));
      await tester.pumpAndSettle();
      expect(find.textContaining('+33'), findsOneWidget);
    }

    for (final bool foyer in <bool>[false, true]) {
      testWidgets('un numéro étranger chargé '
          '${foyer ? 'pendant la saisie' : 'hors foyer'}',
          (WidgetTester tester) async {
        final ZFormController form =
            await _ouvrir(tester, _Question(), champ: _telephone);
        expect(find.textContaining('+228'), findsOneWidget);
        if (foyer) await tester.enterText(numero, '90');
        form.reseed(const <String, Object?>{'telephone': '+33612345678'});
        await tester.pumpAndSettle();
        _quitter();
        await _reposer(tester);
        expect(find.textContaining('+33'), findsOneWidget);
        expect(find.textContaining('+228'), findsNothing);
        expect(affiche(tester), '612345678');
        await tester.enterText(numero, '612345679');
        await tester.pumpAndSettle();
        expect(form.valueOf('telephone'), '+33612345679');
      });
    }

    for (final String? origine in <String?>['+22890112233', null]) {
      testWidgets('reset() après un changement de pays (origine $origine)',
          (WidgetTester tester) async {
        final ZFormController form = await _ouvrir(tester, _Question(),
            champ: _telephone, valeur: origine);
        await choisirFrance(tester);
        await tester.enterText(numero, '612345678');
        await tester.pumpAndSettle();
        expect(form.valueOf('telephone'), '+33612345678');
        _quitter();
        await tester.pump();
        form.reset();
        await tester.pumpAndSettle();
        expect(find.textContaining('+228'), findsOneWidget);
        expect(find.textContaining('+33'), findsNothing);
        expect(affiche(tester), origine == null ? '' : '90112233');
        expect(form.hasUnsavedChanges.value, isFalse);
        await tester.enterText(numero, '90112234');
        await tester.pumpAndSettle();
        expect(form.valueOf('telephone'), '+22890112234');
      });
    }
  });

  testWidgets('un numéro stocké avec des espaces n’est pas modifié par la seule '
      'ouverture', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, _Question(),
        champ: _telephone, valeur: '+228 90 11 22 33');
    await _reposer(tester);
    expect(form.hasUnsavedChanges.value, isFalse);
    await tester.enterText(find.byType(EditableText).first, '90112234');
    await tester.pumpAndSettle();
    expect(form.valueOf('telephone'), '+22890112234');
  });

  testWidgets('téléphone : chaque frappe est écrite, même un numéro partiel',
      (WidgetTester tester) async {
    final _Question question = _Question();
    final ZFormController form =
        await _ouvrir(tester, question, champ: _telephone);
    final Finder numero = find.byType(EditableText);
    await tester.enterText(numero, '9');
    expect(form.valueOf('telephone'), '+2289');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await _reposer(tester);
    expect(question.demandes, 1);
  });

  for (final (ZFieldSpec champ, String debut, String suite, Object? ecrite)
      in <(ZFieldSpec, String, String, Object?)>[
    (_telephone, '90', '90 1', '+228901'),
    (_adresse, '12 rue', '12 rue Ama', const ZPostalAddress(line1: '12 rue Ama')),
    (_region, 'Mari', 'Maritime', 'Maritime'),
  ]) {
    group('${champ.name} : la valeur change pendant la saisie', () {
      final Finder texte = find.byType(EditableText).first;
      String affiche(WidgetTester tester) =>
          tester.widget<EditableText>(texte).controller.text;

      testWidgets('reset() : le texte reste, puis part à la sortie du champ',
          (WidgetTester tester) async {
        final ZFormController form =
            await _ouvrir(tester, _Question(), champ: champ);
        await tester.enterText(texte, debut);
        await tester.pump();
        form.reset();
        await tester.pump();
        expect(affiche(tester), debut);
        _quitter();
        await _reposer(tester);
        expect(affiche(tester), '');
        expect(form.valueOf(champ.name), isNull);
        expect(form.hasUnsavedChanges.value, isFalse);
      });

      testWidgets('reprendre sa saisie ensuite la garde',
          (WidgetTester tester) async {
        final ZFormController form =
            await _ouvrir(tester, _Question(), champ: champ);
        await tester.enterText(texte, debut);
        await tester.pump();
        form.reset();
        await tester.pump();
        await tester.enterText(texte, suite);
        _quitter();
        await _reposer(tester);
        expect(affiche(tester), suite);
        expect(form.valueOf(champ.name), ecrite);
      });
    });
  }

  testWidgets('reset() rend aussi le pays d’origine d’une adresse',
      (WidgetTester tester) async {
    final ZFormController form =
        await _ouvrir(tester, _Question(), champ: _adresse);
    form.setValue('adresse', const ZPostalAddress(countryCode: 'TG'));
    await tester.pumpAndSettle();
    expect(find.text('Togo'), findsOneWidget);
    form.reset();
    await tester.pumpAndSettle();
    expect(find.text('Togo'), findsNothing);
  });
}
