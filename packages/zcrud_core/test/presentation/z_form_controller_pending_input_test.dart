// Contrat des saisies en attente du `ZFormController` : une saisie affichée et
// pas encore écrite compte parmi les changements non enregistrés, s'écrit à la
// demande et ne survit pas à un `reset()`.
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const ZPendingInput _illisible = ZPendingInput.invalid('illisible');

/// Note chaque valeur prise par [canal].
List<T> _suivre<T>(ValueListenable<T> canal) {
  final List<T> vu = <T>[];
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
        form.setPendingInput('a', champ, ZPendingInput(commit: () {}));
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
        ..setPendingInput('a', champ, _illisible)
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
        ..setPendingInput('a', premier, _illisible)
        ..setPendingInput('a', second, _illisible)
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
        ..setPendingInput('b', 2, _illisible);
      expect(form.commitPendingInputs(), isFalse);
      expect(form.valueOf('a'), 'tapé');
      expect(form.pendingInputNames, <String>['b']);
      expect(form.hasUnsavedChanges.value, isTrue);
      form.setPendingInput('b', 2, null);
      expect(form.commitPendingInputs(), isTrue);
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

    test('names ne juge que les champs cités', () {
      form.setPendingInput('b', 2, _illisible);
      expect(form.commitPendingInputs(names: const <String>['a']), isTrue);
      expect(form.commitPendingInputs(names: const <String>['a', 'b']), isFalse);
    });

    test('ce qu’un champ composé ne peut pas écrire reste en attente', () {
      int ecritures = 0;
      form.setPendingInput('a', 1,
          ZPendingInput(commit: () => ecritures++, error: 'ligne 2 illisible'));
      expect(form.commitPendingInputs(), isFalse);
      expect(ecritures, 1);
      expect(form.pendingInputErrors.value,
          <String, String>{'a': 'ligne 2 illisible'});
    });

    test('une écriture qui échoue est rapportée, garde sa saisie, et n’empêche '
        'pas les autres', () {
      form
        ..setPendingInput(
            'a', 1, ZPendingInput(commit: () => throw StateError('échec')))
        ..setPendingInput(
            'b', 2, ZPendingInput(commit: () => form.setValue('b', 'B')));
      late final bool ecrit;
      final List<Object> erreurs =
          _erreurs(() => ecrit = form.commitPendingInputs());
      expect(erreurs.single, isA<StateError>());
      expect(ecrit, isTrue, reason: 'aucune n’était impossible à écrire');
      expect(form.valueOf('b'), 'B');
      expect(form.pendingInputNames, <String>['a']);
    });

    test('un commit peut retirer son signal, en poser d’autres, ou se remplacer',
        () {
      // Compté, pas `fail` : le contrôleur rapporte une erreur, il ne la lève pas.
      int tardives = 0;
      final Object owner = Object();
      form
        ..setPendingInput('a', owner, ZPendingInput(commit: () {
          form
            ..setValue('a', 'A')
            ..setPendingInput('a', owner, null)
            ..setPendingInput(
                'c', owner, ZPendingInput(commit: () => tardives++));
        }))
        ..setPendingInput('b', owner,
            ZPendingInput(commit: () => form.setPendingInput('b', owner, _illisible)));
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

  group('pendingInputErrors', () {
    tearDown(() => form.dispose());

    test('nomme ce qui ne peut pas être écrit, sans notifier à chaque frappe',
        () {
      final List<Map<String, String>> vu = _suivre(form.pendingInputErrors);
      final Object champ = Object();
      for (int i = 0; i < 100; i++) {
        form.setPendingInput(
            'a', champ, ZPendingInput.invalid('illisible', discard: () {}));
      }
      form
        ..setPendingInput('b', 2, const ZPendingInput.invalid('incomplet'))
        ..setPendingInput('a', champ, ZPendingInput(commit: () {}));
      expect(vu, <Map<String, String>>[
        <String, String>{'a': 'illisible'},
        <String, String>{'a': 'illisible', 'b': 'incomplet'},
        <String, String>{'b': 'incomplet'},
      ]);
      expect(form.isInputPending('a'), isTrue, reason: 'mais peut être écrite');
      expect(() => vu.last['c'] = 'x', throwsUnsupportedError);
    });

    test('deux montages du même champ : le second message prend le relais', () {
      form
        ..setPendingInput('a', 1, _illisible)
        ..setPendingInput('a', 2, const ZPendingInput.invalid('incomplet'));
      expect(form.pendingInputErrors.value, <String, String>{'a': 'illisible'});
      form.setPendingInput('a', 1, null);
      expect(form.pendingInputErrors.value, <String, String>{'a': 'incomplet'});
    });

    test('zValidateFormFields les compte toutes : seul un champ à l’écran '
        'signale', () {
      const List<ZFieldSpec> champs = <ZFieldSpec>[
        ZFieldSpec(
          name: 'a',
          type: EditionFieldType.number,
          validators: <ZValidatorSpec>[ZValidatorSpec.required()],
        ),
        ZFieldSpec(
          name: 'b',
          type: EditionFieldType.number,
          condition: ZCondition.equals('a', 'jamais'),
        ),
      ];
      form
        ..setValue('a', null)
        ..setPendingInput('a', 1, _illisible)
        ..setPendingInput('b', 1, _illisible)
        ..setPendingInput('hors schéma', 1, _illisible);
      expect(
        zValidateFormFields(fields: champs, controller: form),
        <String, String>{
          'a': 'illisible',
          'b': 'illisible',
          'hors schéma': 'illisible',
        },
        reason: 'le message passe avant « requis » ; une condition peut paraître '
            'fausse à qui n’a pas son contexte',
      );
    });
  });

  group('cycle de vie', () {
    test('reset() restaure les tranches, PUIS fait abandonner chaque saisie', () {
      final List<Object?> lus = <Object?>[];
      int ecritures = 0;
      form
        ..setValue('a', 'modifié')
        ..setPendingInput('a', 1,
            ZPendingInput.invalid('illisible',
                discard: () => lus.add(form.valueOf('a'))))
        ..setPendingInput(
            'b',
            2,
            ZPendingInput.invalid('illisible',
                discard: () => throw StateError('échec')))
        ..setPendingInput('c', 3, ZPendingInput(commit: () => ecritures++));
      final List<bool> nonEnregistre = _suivre(form.hasUnsavedChanges);
      final List<Object> erreurs = _erreurs(form.reset);
      expect(lus, <Object?>['écrit']);
      expect(erreurs.single, isA<StateError>());
      expect(ecritures, 0, reason: 'abandonner n’écrit rien');
      expect(form.pendingInputNames, isEmpty);
      expect(form.pendingInputErrors.value, isEmpty);
      expect(nonEnregistre, <bool>[false]);
      form.dispose();
    });

    test('ni reseed() ni markPristine() n’oublient une saisie en attente', () {
      form.setPendingInput('a', 1, _illisible);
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
        ..setPendingInput('b', 1, _illisible)
        ..dispose();
      expect(() => form.setValue('a', 'tard'), returnsNormally);
      expect(() => form.setPendingInput('a', 1, _illisible), returnsNormally);
      expect(() => form.setPendingInput('a', 1, null), returnsNormally);
      expect(form.commitPendingInputs(), isTrue, reason: 'plus rien à refuser');
      expect(form.pendingInputNames, isEmpty);
      expect(ecritures, 0);
    });
  });
}
