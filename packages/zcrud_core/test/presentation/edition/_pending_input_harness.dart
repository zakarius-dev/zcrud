/// Harnais des saisies **affichées mais pas encore écrites** : un vrai
/// formulaire dans une vraie feuille gardée, et les trois façons de la fermer.
library;

import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

/// Confirmation d'abandon : compte les demandes, rend [reponse].
class Question {
  int demandes = 0;
  bool reponse = false;

  Future<bool> call() async {
    demandes++;
    return reponse;
  }
}

/// Ouvre une feuille gardée portant [corps] (défaut : un `DynamicEdition` de
/// [champs]) au-dessus d'un écran d'accueil.
Future<ZFormController> ouvrirFeuille(
  WidgetTester tester,
  Question question, {
  List<ZFieldSpec> champs = const <ZFieldSpec>[],
  Map<String, Object?> valeurs = const <String, Object?>{},
  ZWidgetRegistry? registre,
  Widget Function(ZFormController form)? corps,
  Size taille = const Size(800, 1000),
}) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = taille;
  addTearDown(tester.view.reset);
  final ZFormController form = ZFormController(initialValues: valeurs);
  addTearDown(form.dispose);
  await tester.pumpWidget(ZcrudScope(
    widgetRegistry: registre,
    acl: const ZAllowAllAcl(),
    child: const MaterialApp(home: Scaffold(body: Text('ACCUEIL'))),
  ));
  unawaited(showModalBottomSheet<void>(
    context: tester.element(find.text('ACCUEIL')),
    isScrollControlled: true,
    builder: (_) => ZDiscardGuard(
      controller: form,
      onConfirmDiscard: question.call,
      child: SizedBox(
        height: taille.height - 300,
        child: Column(
          children: <Widget>[
            const SizedBox(height: 40, child: Text('EN-TETE')),
            Expanded(
              child: corps?.call(form) ??
                  DynamicEdition(controller: form, fields: champs),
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

/// Les trois voies de fermeture d'une feuille.
final Map<String, Future<void> Function(WidgetTester)> fermetures =
    <String, Future<void> Function(WidgetTester)>{
  'glissement': (WidgetTester t) =>
      t.fling(find.text('EN-TETE'), const Offset(0, 500), 2500),
  'voile': (WidgetTester t) => t.tapAt(const Offset(400, 20)),
  'retour système': retourSysteme,
};

Future<void> retourSysteme(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
}

/// Laisse finir animations et rappels différés.
Future<void> reposer(WidgetTester tester) async {
  await tester.pump(const Duration(seconds: 1));
  await tester.pump(const Duration(seconds: 1));
}

/// Enregistre [form] par la voie standard ; rend l'envoi, `null` si refusé.
Future<Map<String, Object?>?> enregistrer(
  ZFormController form,
  List<ZFieldSpec> champs,
) async {
  Map<String, Object?>? envoi;
  final ZEditionSubmitController<void> soumission =
      ZEditionSubmitController<void>(
    controller: form,
    fields: champs,
    onSubmit: (Map<String, Object?> valeurs) async {
      envoi = valeurs;
      return const Right<ZFailure, void>(null);
    },
  );
  await soumission.submit();
  soumission.dispose();
  return envoi;
}
