/// 🔴 **Fermeture par GLISSEMENT d'une feuille** : aucune saisie perdue sans
/// confirmation.
///
/// ## Le fait, mesuré (`material_ui` 1.14, 2026-12-24)
///
/// `ZDiscardGuard` est un `PopScope`, consulté seulement par
/// `Navigator.maybePop`. L'ancien Material de Flutter fermait la feuille
/// glissée par `Navigator.pop` : la saisie était perdue sans question, et le
/// socle coupait le glissement. `material_ui` passe par `maybePop`
/// (`bottom_sheet.dart`, `_handleClosing`) : la coupure est retirée pour
/// `ZAdaptivePresenter`, et reste pour les presenters qui n'annoncent pas
/// `ZGuardedSheetDrag`.
///
/// ## Ce que gardent les volets
///
/// * **DD-1 (tripwire amont)** : sur un montage BRUT, le glissement demande
///   confirmation. S'il **rougit**, `material_ui` a régressé : la coupure du
///   glissement doit revenir dans `ZAdaptivePresenter`.
/// * **DD-2** : avec `chrome` armé d'un `formController`, glisser pose la
///   question ; refuser laisse la feuille montée et la saisie intacte.
/// * **DD-2b** : accepter ferme la feuille — la garde n'est pas une impasse.
/// * **DD-3** : la barrière demande aussi confirmation.
/// * **DD-4** : SANS garde d'abandon, le glissement ferme.
/// * **DD-5** : un presenter qui n'annonce pas `ZGuardedSheetDrag` voit son
///   glissement coupé.
/// * **DD-6** : `isDismissible: false` interdit aussi le glissement.
/// * **DD-7** : garde SANS confirmation — `ZDiscardGuard` laisserait fermer,
///   donc le glissement reste coupé.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_navigation/zcrud_navigation.dart';

ZFormController _dirtyController() {
  final ZFormController c =
      ZFormController(initialValues: const <String, Object?>{'a': 'initial'});
  c.setValue('a', 'saisie-utilisateur');
  return c;
}

Widget _app(VoidCallback onPressed) => MaterialApp(
      localizationsDelegates: const <LocalizationsDelegate<Object?>>[
        ZcrudLocalizationsDelegate(),
      ],
      home: Scaffold(
        body: Center(
          child: ElevatedButton(
            onPressed: onPressed,
            child: const Text('ouvrir'),
          ),
        ),
      ),
    );

/// Présentateur qui sait couper le glissement mais n'annonce pas qu'il est
/// gardé — la situation d'un présentateur tiers, ou de celui de GetX.
class _PresenterNonGarde implements ZFormPresenter, ZImplicitDismissControl {
  const _PresenterNonGarde();

  static const ZAdaptivePresenter _inner = ZAdaptivePresenter();

  @override
  Future<T?> present<T>(
    BuildContext context, {
    required WidgetBuilder builder,
    required ZEditionPresentation mode,
    double? maxWidth,
    double? maxHeight,
    bool useSafeArea = true,
    bool barrierDismissible = true,
  }) =>
      presentWithDismissControl<T>(context, builder: builder, mode: mode);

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
  }) =>
      _inner.presentWithDismissControl<T>(
        context,
        builder: builder,
        mode: mode,
        allowImplicitDismiss: allowImplicitDismiss,
        isDismissible: isDismissible,
        sheetFrame: sheetFrame,
      );
}

/// Ouvre une feuille à la saisie modifiée, sous garde d'abandon.
Future<ZFormController> _ouvrir(
  WidgetTester tester,
  ZConfirmDiscard? onConfirmDiscard, {
  ZFormPresenter? presenter,
  bool isDismissible = true,
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = const Size(400, 800);
  addTearDown(tester.view.reset);
  final ZFormController form = _dirtyController();
  await tester.pumpWidget(_app(() {}));
  unawaited(presentEdition<void>(
    tester.element(find.text('ouvrir')),
    presenter: presenter,
    isDismissible: isDismissible,
    builder: (_) => const SizedBox(height: 300, child: Text('FORMULAIRE')),
    chrome: ZEditionChrome(
      formController: form,
      onConfirmDiscard: onConfirmDiscard,
    ),
  ));
  await tester.pumpAndSettle();
  expect(find.text('FORMULAIRE'), findsOneWidget);
  return form;
}

void main() {
  testWidgets(
      'DD-1 — TRIPWIRE amont : sur un montage BRUT, le glissement demande '
      'confirmation et respecte le refus',
      (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final ZFormController form = _dirtyController();
    addTearDown(form.dispose);
    int confirmations = 0;

    late BuildContext hostContext;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (BuildContext context) {
            hostContext = context;
            return const Scaffold(body: SizedBox.shrink());
          },
        ),
      ),
    );
    unawaited(showModalBottomSheet<void>(
      context: hostContext,
      isScrollControlled: true,
      builder: (_) => ZDiscardGuard(
        controller: form,
        onConfirmDiscard: () async {
          confirmations++;
          return false; // l'utilisateur REFUSE d'abandonner
        },
        child: const SizedBox(height: 300, child: Text('FORMULAIRE')),
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('FORMULAIRE'), findsOneWidget);

    await tester.fling(find.text('FORMULAIRE'), const Offset(0, 500), 2000);
    await tester.pumpAndSettle();

    expect(find.text('FORMULAIRE'), findsOneWidget,
        reason: '🔴 `material_ui` ferme la feuille glissée sans consulter '
            '`PopScope` : la saisie est perdue. Le glissement doit de nouveau '
            'être coupé sous un garde d\'abandon.');
    expect(confirmations, 1,
        reason: '🔴 la feuille reste, mais la question n\'a pas été posée.');
  });

  testWidgets(
      'DD-2 — avec chrome gardé, glisser demande confirmation ; refuser garde '
      'la saisie', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final ZFormController form = _dirtyController();
    addTearDown(form.dispose);
    int confirmations = 0;

    late BuildContext hostContext;
    await tester.pumpWidget(_app(() {}));
    hostContext = tester.element(find.text('ouvrir'));
    unawaited(presentEdition<void>(
      hostContext,
      builder: (_) => const SizedBox(height: 300, child: Text('FORMULAIRE')),
      chrome: ZEditionChrome(
        title: 'Édition',
        formController: form,
        onConfirmDiscard: () async {
          confirmations++;
          return false;
        },
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('FORMULAIRE'), findsOneWidget);

    await tester.fling(find.text('FORMULAIRE'), const Offset(0, 500), 2000);
    await tester.pumpAndSettle();

    expect(find.text('FORMULAIRE'), findsOneWidget,
        reason: '🔴 la feuille s\'est fermée par GLISSEMENT alors qu\'un garde '
            'd\'abandon est armé : la saisie est perdue sans confirmation.');
    expect(form.values['a'], 'saisie-utilisateur',
        reason: '🔴 la saisie a été perdue.');
    expect(confirmations, 1,
        reason: '🔴 la question doit être posée une fois, et une seule.');
  });

  testWidgets('DD-2b — accepter l\'abandon ferme la feuille glissée',
      (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, () async => true);

    await tester.fling(find.text('FORMULAIRE'), const Offset(0, 500), 2000);
    await tester.pumpAndSettle();
    expect(find.text('FORMULAIRE'), findsNothing,
        reason: '🔴 l\'utilisateur a accepté d\'abandonner : la feuille doit '
            'se fermer.');
    form.dispose();
  });

  testWidgets(
      'DD-5 — presenter sans `ZGuardedSheetDrag` : glissement COUPÉ, saisie '
      'préservée', (WidgetTester tester) async {
    int confirmations = 0;
    final ZFormController form = await _ouvrir(
      tester,
      () async {
        confirmations++;
        return false;
      },
      presenter: const _PresenterNonGarde(),
    );

    expect(tester.widget<BottomSheet>(find.byType(BottomSheet)).enableDrag,
        isFalse,
        reason: '🔴 rien ne dit que ce presenter consulte `PopScope` : son '
            'glissement doit rester coupé.');
    await tester.fling(find.text('FORMULAIRE'), const Offset(0, 500), 2000);
    await tester.pumpAndSettle();
    expect(find.text('FORMULAIRE'), findsOneWidget);
    expect(form.values['a'], 'saisie-utilisateur');
    expect(confirmations, 0);
    form.dispose();
  });

  testWidgets(
      'DD-7 — garde sans `onConfirmDiscard` : glissement coupé, saisie '
      'préservée', (WidgetTester tester) async {
    final ZFormController form = await _ouvrir(tester, null);

    await tester.fling(find.text('FORMULAIRE'), const Offset(0, 500), 2000);
    await tester.pumpAndSettle();
    expect(find.text('FORMULAIRE'), findsOneWidget,
        reason: '🔴 personne ne peut poser la question : glisser perdrait la '
            'saisie en silence.');
    expect(form.values['a'], 'saisie-utilisateur');
    form.dispose();
  });

  testWidgets(
      'DD-6 — `isDismissible: false` INTERDIT aussi le glissement, sans '
      'question', (WidgetTester tester) async {
    int confirmations = 0;
    final ZFormController form = await _ouvrir(
      tester,
      () async {
        confirmations++;
        return true;
      },
      isDismissible: false,
    );

    await tester.fling(find.text('FORMULAIRE'), const Offset(0, 500), 2000);
    await tester.pumpAndSettle();
    expect(find.text('FORMULAIRE'), findsOneWidget,
        reason: '🔴 « interdire le renoncement » laisse une sortie implicite.');
    expect(confirmations, 0);
    form.dispose();
  });

  testWidgets(
      'DD-3 — la voie qui HONORE `PopScope` (barrière) reste ouverte',
      (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);
    final ZFormController form = _dirtyController();
    addTearDown(form.dispose);
    int confirmations = 0;

    await tester.pumpWidget(_app(() {}));
    unawaited(presentEdition<void>(
      tester.element(find.text('ouvrir')),
      builder: (_) => const SizedBox(height: 300, child: Text('FORMULAIRE')),
      chrome: ZEditionChrome(
        formController: form,
        onConfirmDiscard: () async {
          confirmations++;
          return false;
        },
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tapAt(const Offset(200, 20)); // barrière, au-dessus
    await tester.pumpAndSettle();
    expect(confirmations, 1,
        reason: '🔴 le tap sur la barrière ne demande plus confirmation : on a '
            'transformé le défaut en impasse.');
    expect(find.text('FORMULAIRE'), findsOneWidget);
  });

  testWidgets(
      'DD-4 — SANS garde d\'abandon, le glissement reste ACTIF (voie par '
      'défaut intacte)', (WidgetTester tester) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(400, 800);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_app(() {}));
    unawaited(presentEdition<void>(
      tester.element(find.text('ouvrir')),
      builder: (_) => const SizedBox(height: 300, child: Text('FORMULAIRE')),
      chrome: const ZEditionChrome(title: 'Édition'),
    ));
    await tester.pumpAndSettle();
    expect(find.text('FORMULAIRE'), findsOneWidget);

    await tester.fling(find.text('FORMULAIRE'), const Offset(0, 500), 2000);
    await tester.pumpAndSettle();
    expect(find.text('FORMULAIRE'), findsNothing,
        reason: '🔴 le glissement a été désactivé alors qu\'AUCUN garde '
            'd\'abandon n\'est armé : régression d\'ergonomie sur la voie par '
            'défaut.');
  });
}
