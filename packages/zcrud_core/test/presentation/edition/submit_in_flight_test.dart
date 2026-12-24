// Ce qui est tapé pendant qu'un enregistrement est en cours n'est pas enregistré :
// le formulaire doit encore le dire modifié quand l'enregistrement réussit.
import 'dart:async';

import 'package:dartz/dartz.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

void main() {
  late ZFormController form;
  late Completer<ZResult<String>> enVol;
  late ZEditionSubmitController<String> envoi;
  Map<String, Object?>? envoye;

  setUp(() {
    form = ZFormController(initialValues: <String, Object?>{'nom': 'avant', 'ville': 'Lomé'});
    enVol = Completer<ZResult<String>>();
    envoi = ZEditionSubmitController<String>(
      controller: form,
      fields: const <ZFieldSpec>[
        ZFieldSpec(name: 'nom', type: EditionFieldType.text, label: 'Nom'),
        ZFieldSpec(name: 'ville', type: EditionFieldType.text, label: 'Ville'),
      ],
      onSubmit: (values) {
        envoye = values;
        return enVol.future;
      },
    );
  });

  test('tapé pendant l\'envoi : reste modifié après le succès', () async {
    form.setValue('nom', 'envoyé');
    final resultat = envoi.submit();
    form.setValue('nom', 'tapé pendant');
    enVol.complete(const Right<ZFailure, String>('ok'));
    await resultat;
    expect(envoye!['nom'], 'envoyé');
    expect(form.valueOf('nom'), 'tapé pendant');
    expect(form.isDirty.value, isTrue, reason: 'jamais enregistré, donc encore à enregistrer');
    expect(form.baselineValueOf('nom'), 'envoyé');
    expect(form.isTouched('nom'), isTrue);
  });

  test('retrait de fichier pendant l\'envoi : encore en attente', () async {
    form.recordRemovedFile('nom', 'a.pdf');
    final resultat = envoi.submit();
    form.recordRemovedFile('nom', 'b.pdf');
    enVol.complete(const Right<ZFailure, String>('ok'));
    await resultat;
    expect(form.removedFilesOf('nom'), <Object>['b.pdf']);
  });

  test('défaut amorcé pendant l\'envoi : ce n\'est pas une modification', () async {
    final resultat = envoi.submit();
    form.seedDefaultValue('pays', 'TG');
    enVol.complete(const Right<ZFailure, String>('ok'));
    await resultat;
    expect(form.valueOf('pays'), 'TG');
    expect(form.isDirty.value, isFalse);
  });

  test('rien changé pendant l\'envoi : tout est enregistré', () async {
    form
      ..setValue('nom', 'envoyé')
      ..recordRemovedFile('nom', 'a.pdf');
    final resultat = envoi.submit();
    enVol.complete(const Right<ZFailure, String>('ok'));
    await resultat;
    expect(form.isDirty.value, isFalse);
    expect(form.hasUnsavedChanges.value, isFalse);
    expect(form.isTouched('nom'), isFalse);
    expect(form.removedFilesOf('nom'), isEmpty);
  });
}
