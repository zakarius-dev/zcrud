// Contrat des saisies en attente du `ZFormController` : une saisie affichée et
// pas encore écrite compte parmi les changements non enregistrés, s'écrit à la
// demande et ne survit pas à un `reset()`.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

/// Note chaque valeur prise par [canal].
List<bool> _suivre(ValueListenable<bool> canal) {
  final List<bool> vu = <bool>[];
  canal.addListener(() => vu.add(canal.value));
  return vu;
}

/// Exécute [action], qui ne doit pas lever, en recueillant les erreurs
/// rapportées à Flutter.
List<Object> _erreurs(void Function() action) {
  final List<Object> vues = <Object>[];
  final FlutterExceptionHandler? avant = FlutterError.onError;
  FlutterError.onError =
      (FlutterErrorDetails details) => vues.add(details.exception);
  try {
    expect(action, returnsNormally);
  } finally {
    FlutterError.onError = avant;
  }
  return vues;
}

void main() {
  late ZFormController form;
  setUp(() => form = ZFormController(
      initialValues: const <String, Object?>{'a': 'écrit', 'b': null}));

  group('signal', () {
    tearDown(() => form.dispose());

    test('une saisie en attente compte parmi les changements non enregistrés, '
        'sans toucher à isDirty', () {
      final List<bool> attente = _suivre(form.hasPendingInput);
      final List<bool> nonEnregistre = _suivre(form.hasUnsavedChanges);
      final List<bool> modifie = _suivre(form.isDirty);
      int tranche = 0;
      form.fieldListenable('a').addListener(() => tranche++);

      final Object champ = Object();
      for (int i = 0; i < 100; i++) {
        form.setPendingInput('a', champ, const ZPendingInput());
      }
      expect(form.isInputPending('a'), isTrue);
      expect(form.isInputPending('b'), isFalse);
      expect(form.pendingInputNames, <String>['a']);
      form.setPendingInput('a', champ, null);
      form.setPendingInput('a', champ, null);

      expect(attente, <bool>[true, false], reason: 'une bascule par sens');
      expect(nonEnregistre, <bool>[true, false]);
      expect(modifie, isEmpty);
      expect(tranche, 0);
      expect(form.pendingInputNames, isEmpty);
    });

    test('écrire la tranche avant de retirer le signal ne repasse jamais par '
        '« enregistré »', () {
      final Object champ = Object();
      final List<bool> nonEnregistre = _suivre(form.hasUnsavedChanges);
      form
        ..setPendingInput('a', champ, const ZPendingInput())
        ..setValue('a', 'nouveau')
        ..setPendingInput('a', champ, null);
      expect(nonEnregistre, <bool>[true]);
      form.setValue('a', 'écrit');
      expect(nonEnregistre, <bool>[true, false]);
    });

    test('deux montages du même champ ne s’effacent pas l’un l’autre', () {
      final Object premier = Object();
      final Object second = Object();
      form
        ..setPendingInput('a', premier, const ZPendingInput())
        ..setPendingInput('a', second, const ZPendingInput())
        ..setPendingInput('a', premier, null);
      expect(form.isInputPending('a'), isTrue);
      expect(form.hasUnsavedChanges.value, isTrue);
      form.setPendingInput('a', second, null);
      expect(form.isInputPending('a'), isFalse);
      expect(form.hasUnsavedChanges.value, isFalse);
    });

    test('pendingInputNames ne se modifie pas de l’extérieur', () {
      expect(() => form.pendingInputNames.add('a'), throwsUnsupportedError);
    });
  });

  group('commitPendingInputs', () {
    tearDown(() => form.dispose());

    test('écrit ce qui peut l’être et laisse en attente le reste', () {
      form
        ..setPendingInput('a', 1,
            ZPendingInput(commit: () => form.setValue('a', 'tapé')))
        ..setPendingInput('b', 2, const ZPendingInput());
      form.commitPendingInputs();
      expect(form.valueOf('a'), 'tapé');
      expect(form.pendingInputNames, <String>['b']);
      expect(form.hasUnsavedChanges.value, isTrue);
    });

    test('names n’écrit que les champs cités', () {
      form
        ..setPendingInput(
            'a', 1, ZPendingInput(commit: () => form.setValue('a', 'A')))
        ..setPendingInput(
            'b', 2, ZPendingInput(commit: () => form.setValue('b', 'B')));
      form.commitPendingInputs(names: const <String>['b', 'inconnu']);
      expect(form.valueOf('a'), 'écrit');
      expect(form.valueOf('b'), 'B');
      expect(form.pendingInputNames, <String>['a']);
    });

    test('une écriture qui échoue est rapportée, garde sa saisie, et n’empêche '
        'pas les autres', () {
      form
        ..setPendingInput(
            'a', 1, ZPendingInput(commit: () => throw StateError('échec')))
        ..setPendingInput(
            'b', 2, ZPendingInput(commit: () => form.setValue('b', 'B')));
      final List<Object> erreurs = _erreurs(form.commitPendingInputs);
      expect(erreurs.single, isA<StateError>());
      expect(form.valueOf('b'), 'B');
      expect(form.pendingInputNames, <String>['a']);
    });

    test('un commit peut retirer son signal, en poser d’autres, ou se remplacer',
        () {
      // Compté, pas `fail` : le contrôleur rapporte une erreur, il ne la lève pas.
      int tardives = 0;
      final Object owner = Object();
      const ZPendingInput incomplete = ZPendingInput();
      form
        ..setPendingInput('a', owner, ZPendingInput(commit: () {
          form
            ..setValue('a', 'A')
            ..setPendingInput('a', owner, null)
            ..setPendingInput(
                'c', owner, ZPendingInput(commit: () => tardives++));
        }))
        ..setPendingInput('b', owner,
            ZPendingInput(commit: () => form.setPendingInput('b', owner, incomplete)));
      form.commitPendingInputs();
      expect(form.valueOf('a'), 'A');
      expect(form.pendingInputNames, unorderedEquals(<String>['b', 'c']));
      expect(tardives, 0,
          reason: 'signalée pendant l’écriture, elle attend la suivante');
    });

    test('une saisie retirée par l’écriture d’une autre n’est plus écrite', () {
      int ecritures = 0;
      form
        ..setPendingInput(
            'a', 1, ZPendingInput(commit: () => form.setPendingInput('b', 2, null)))
        ..setPendingInput('b', 2, ZPendingInput(commit: () => ecritures++));
      form.commitPendingInputs();
      expect(form.pendingInputNames, isEmpty);
      expect(ecritures, 0);
    });
  });

  group('cycle de vie', () {
    test('reset() restaure les tranches, PUIS fait abandonner chaque saisie', () {
      final List<Object?> lus = <Object?>[];
      int ecritures = 0;
      form
        ..setValue('a', 'modifié')
        ..setPendingInput('a', 1,
            ZPendingInput(discard: () => lus.add(form.valueOf('a'))))
        ..setPendingInput(
            'b', 2, ZPendingInput(discard: () => throw StateError('échec')))
        ..setPendingInput('c', 3, ZPendingInput(commit: () => ecritures++));
      final List<bool> nonEnregistre = _suivre(form.hasUnsavedChanges);
      final List<Object> erreurs = _erreurs(form.reset);
      expect(lus, <Object?>['écrit']);
      expect(erreurs.single, isA<StateError>());
      expect(ecritures, 0, reason: 'abandonner n’écrit rien');
      expect(form.pendingInputNames, isEmpty);
      expect(nonEnregistre, <bool>[false]);
      form.dispose();
    });

    test('ni reseed() ni markPristine() n’oublient une saisie en attente', () {
      form.setPendingInput('a', 1, const ZPendingInput());
      form
        ..setValue('b', 'B')
        ..markPristine();
      expect(form.isDirty.value, isFalse);
      expect(form.hasUnsavedChanges.value, isTrue);
      form.reseed(const <String, Object?>{'a': 'rechargé'});
      expect(form.pendingInputNames, <String>['a']);
      expect(form.hasUnsavedChanges.value, isTrue);
      form.dispose();
    });

    test('après dispose(), toute écriture tardive est sans effet', () {
      int ecritures = 0;
      form
        ..setPendingInput('a', 1, ZPendingInput(commit: () => ecritures++))
        ..dispose();
      expect(() => form.setValue('a', 'tard'), returnsNormally);
      expect(() => form.setPendingInput('a', 1, const ZPendingInput()),
          returnsNormally);
      expect(() => form.setPendingInput('a', 1, null), returnsNormally);
      expect(form.commitPendingInputs, returnsNormally);
      expect(form.pendingInputNames, isEmpty);
      expect(ecritures, 0);
    });
  });
}
