// Ce qui est tapé pendant qu'un enregistrement est en cours n'est pas enregistré :
// le formulaire doit encore le dire modifié quand l'enregistrement réussit.
import 'dart:async';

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

  group('réponse du serveur écrite par `reseed` dans onSubmit', () {
    /// Tape, envoie, laisse [pendant] agir, puis la réponse recharge l'identifiant
    /// créé et le nom normalisé.
    Future<void> enregistrer({void Function()? pendant}) async {
      form.setValue('nom', ' envoyé ');
      final resultat = envoi.submit();
      pendant?.call();
      form.reseed(const <String, Object?>{'id': 'srv-1', 'nom': 'envoyé'});
      enVol.complete(const Right<ZFailure, String>('ok'));
      await resultat;
    }

    test('le formulaire est enregistré', () async {
      await enregistrer();
      expect(form.isDirty.value, isFalse);
      expect(form.baselineValueOf('nom'), 'envoyé');
      form.reset();
      expect(form.valueOf('id'), 'srv-1', reason: 'sinon un second envoi recrée');
    });

    test('ce qui a été tapé ailleurs reste à enregistrer', () async {
      await enregistrer(pendant: () => form.setValue('ville', 'Kara'));
      expect(form.isDirty.value, isTrue);
      expect(form.baselineValueOf('ville'), 'Lomé');
      expect(form.baselineValueOf('id'), 'srv-1');
      form.setValue('ville', 'Lomé');
      expect(form.isDirty.value, isFalse);
    });

    test('retapé après la réponse : l’original est celui du serveur', () async {
      form.setValue('nom', ' envoyé ');
      final resultat = envoi.submit();
      form
        ..reseed(const <String, Object?>{'nom': 'envoyé'})
        ..setValue('nom', 'retapé');
      enVol.complete(const Right<ZFailure, String>('ok'));
      await resultat;
      expect(form.isDirty.value, isTrue);
      expect(form.baselineValueOf('nom'), 'envoyé');
    });

    test('un `reseed` d’avant l’envoi ne compte pas pour une réponse', () async {
      form
        ..reseed(const <String, Object?>{'nom': 'chargé'})
        ..setValue('nom', 'envoyé');
      final resultat = envoi.submit();
      enVol.complete(const Right<ZFailure, String>('ok'));
      await resultat;
      expect(form.baselineValueOf('nom'), 'envoyé');
      expect(form.isDirty.value, isFalse);
    });
  });

  test('une valeur calculée arrivée après la lecture n’est pas enregistrée',
      () async {
    form.setValue('nom', 'envoyé');
    final resultat = envoi.submit();
    form.setValue('ville', 'calculée', derived: true);
    enVol.complete(const Right<ZFailure, String>('ok'));
    await resultat;
    expect(envoye!['ville'], 'Lomé');
    expect(form.isDirty.value, isTrue);
  });

  test('`reset()` pendant l’envoi : l’écran n’est plus ce qui est enregistré',
      () async {
    form.setValue('nom', 'envoyé');
    final resultat = envoi.submit();
    form.reset();
    enVol.complete(const Right<ZFailure, String>('ok'));
    await resultat;
    expect(form.valueOf('nom'), 'avant');
    expect(form.isDirty.value, isTrue);
  });

  test('snapshot() : la voie d’un hôte qui enregistre lui-même', () async {
    form.setValue('nom', 'envoyé');
    final ZFormSnapshot lu = form.snapshot();
    form.setValue('nom', 'tapé pendant');
    form.markPristine(saved: lu);
    expect(lu.values['nom'], 'envoyé');
    expect(form.isDirty.value, isTrue);
    form.setValue('nom', 'envoyé');
    expect(form.isDirty.value, isFalse);
  });
}
