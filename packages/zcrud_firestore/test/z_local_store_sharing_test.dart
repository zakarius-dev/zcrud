// Partage d'un store local entre plusieurs dépôts, et effacement de la box
// d'un compte.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_firestore/zcrud_firestore.dart';

class _Note extends ZEntity {
  const _Note({this.id, required this.title});

  @override
  final String? id;
  final String title;

  static _Note fromMap(Map<String, dynamic> map) =>
      _Note(id: map['id'] as String?, title: map['title'] as String? ?? '');

  Map<String, dynamic> toMap() => <String, dynamic>{'id': id, 'title': title};
}

Future<void> _settle(String name) async {
  var spins = 0;
  while (Hive.isBoxOpen(name) && spins < 100) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    spins++;
  }
}

void main() {
  late Directory tmp;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('local_store_sharing_test');
    Hive.init(tmp.path);
  });

  tearDown(() async {
    await Hive.close();
    // Un store libéré ferme sa box sans qu'on puisse l'attendre, et Hive
    // retire le fichier de verrou après avoir déclaré la box fermée : on lui
    // laisse finir avant de supprimer le dossier temporaire.
    await Future<void>.delayed(const Duration(milliseconds: 60));
    try {
      if (tmp.existsSync()) tmp.deleteSync(recursive: true);
    } on FileSystemException {
      // Ménage au mieux : le dossier est temporaire.
    }
  });

  ZDeferredScopedLocalStore<_Note> deferred(
    ValueListenable<String?> scope, {
    Future<void>? hold,
  }) => ZDeferredScopedLocalStore<_Note>(
    kind: 'note',
    scope: scope,
    open: (String next) async {
      await hold;
      return HiveZLocalStore.openBox<_Note>(
        kind: 'note',
        scope: next,
        fromMap: _Note.fromMap,
        toMap: (_Note n) => n.toMap(),
      );
    },
  );

  group('ZNonOwningLocalStore', () {
    test('libérer une vue ne ferme pas le store : l\'autre vue lit et écrit '
        'encore', () async {
      final ValueNotifier<String?> scope = ValueNotifier<String?>('account');
      final ZDeferredScopedLocalStore<_Note> store = deferred(scope);
      final ZLocalStore<_Note> first = ZNonOwningLocalStore<_Note>(store);
      final ZLocalStore<_Note> second = ZNonOwningLocalStore<_Note>(store);

      expect((await first.put(const _Note(title: 'a'))).isRight(), isTrue);
      first.dispose();

      final ZResult<_Note> written = await second.put(const _Note(title: 'b'));
      expect(written.isRight(), isTrue, reason: 'le store est resté ouvert');
      final List<_Note> all = (await second.getAll()).getOrElse(() => <_Note>[]);
      expect(all.map((_Note n) => n.title).toSet(), <String>{'a', 'b'});

      second.dispose();
      expect((await store.getAll()).isRight(), isTrue);
      store.dispose();
      await _settle(HiveZLocalStore.boxNameFor('note', scope: 'account'));
      scope.dispose();
    });

    test('témoin : sans la vue, libérer le store le ferme pour tous', () async {
      final ValueNotifier<String?> scope = ValueNotifier<String?>('account');
      final ZDeferredScopedLocalStore<_Note> store = deferred(scope);
      expect((await store.put(const _Note(title: 'a'))).isRight(), isTrue);
      store.dispose();
      expect((await store.put(const _Note(title: 'b'))).isLeft(), isTrue);
      await _settle(HiveZLocalStore.boxNameFor('note', scope: 'account'));
      scope.dispose();
    });

    test('la vue relaie chaque opération au store enveloppé', () async {
      final ValueNotifier<String?> scope = ValueNotifier<String?>('account');
      final ZDeferredScopedLocalStore<_Note> store = deferred(scope);
      final ZLocalStore<_Note> view = ZNonOwningLocalStore<_Note>(store);
      final _Note saved = (await view.put(const _Note(title: 'a'))).getOrElse(
        () => const _Note(title: '?'),
      );
      final String id = saved.id!;
      expect((await view.getById(id)).isRight(), isTrue);
      expect((await view.syncEntries()).getOrElse(() => []), hasLength(1));
      expect((await view.softDelete(id)).isRight(), isTrue);
      expect((await view.getAll()).getOrElse(() => [saved]), isEmpty);
      expect((await view.restore(id)).isRight(), isTrue);
      expect((await view.getAll()).getOrElse(() => []), hasLength(1));
      expect((await view.purge(id)).isRight(), isTrue);
      expect((await store.getAll()).getOrElse(() => [saved]), isEmpty);
      store.dispose();
      await _settle(HiveZLocalStore.boxNameFor('note', scope: 'account'));
      scope.dispose();
    });
  });

  group('ZDeferredScopedLocalStore.deleteScope', () {
    final String name = HiveZLocalStore.boxNameFor('note', scope: 'account');

    test('efface la box d\'un compte quitté : au retour, elle est vide', () async {
      final ValueNotifier<String?> scope = ValueNotifier<String?>('account');
      final ZDeferredScopedLocalStore<_Note> store = deferred(scope);
      await store.put(const _Note(title: 'a'));
      expect(await Hive.boxExists(name), isTrue);

      scope.value = null; // le compte est quitté
      await store.getAll(); // la file du store a relâché la box
      final ZResult<Unit> deleted =
          await ZDeferredScopedLocalStore.deleteScope(
            kind: 'note',
            scope: 'account',
          );
      expect(deleted.isRight(), isTrue);
      expect(await Hive.boxExists(name), isFalse);

      scope.value = 'account';
      expect((await store.getAll()).getOrElse(() => [const _Note(title: 'x')]),
          isEmpty);
      store.dispose();
      await _settle(name);
      scope.dispose();
    });

    test('box encore tenue par un store : échec, rien n\'est effacé', () async {
      final ValueNotifier<String?> scope = ValueNotifier<String?>('account');
      final ZDeferredScopedLocalStore<_Note> store = deferred(scope);
      await store.put(const _Note(title: 'a'));
      final ZResult<Unit> refused =
          await ZDeferredScopedLocalStore.deleteScope(
            kind: 'note',
            scope: 'account',
            timeout: const Duration(milliseconds: 60),
          );
      expect(refused.isLeft(), isTrue);
      expect((await store.getAll()).getOrElse(() => <_Note>[]), hasLength(1));
      store.dispose();
      await _settle(name);
      scope.dispose();
    });

    test('l\'effacement passe DERRIÈRE une ouverture en cours', () async {
      final ValueNotifier<String?> scope = ValueNotifier<String?>('account');
      final Completer<void> hold = Completer<void>();
      final ZDeferredScopedLocalStore<_Note> store = deferred(
        scope,
        hold: hold.future,
      );
      final List<String> order = <String>[];
      final Future<ZResult<_Note>> opening = store
          .put(const _Note(title: 'a'))
          .whenComplete(() => order.add('ouverture'));
      // L'ouverture est en cours (elle attend `hold`) : l'effacement demandé
      // maintenant ne doit pas la doubler.
      await Future<void>.delayed(const Duration(milliseconds: 20));
      final Future<ZResult<Unit>> deleting = ZDeferredScopedLocalStore.deleteScope(
        kind: 'note',
        scope: 'account',
        timeout: const Duration(milliseconds: 80),
      ).whenComplete(() => order.add('effacement'));
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(order, isEmpty);
      hold.complete();
      expect((await opening).isRight(), isTrue);
      await deleting;
      expect(order, <String>['ouverture', 'effacement']);
      // La box est tenue par le store qui vient de l'ouvrir : pas effacée.
      expect((await store.getAll()).getOrElse(() => <_Note>[]), hasLength(1));
      store.dispose();
      await _settle(name);
      scope.dispose();
    });

    test('scope vide refusé ; box absente : succès', () async {
      expect(
        (await ZDeferredScopedLocalStore.deleteScope(kind: 'note', scope: ''))
            .isLeft(),
        isTrue,
      );
      expect(
        (await ZDeferredScopedLocalStore.deleteScope(
          kind: 'note',
          scope: 'jamais-vu',
        )).isRight(),
        isTrue,
      );
    });
  });
}
