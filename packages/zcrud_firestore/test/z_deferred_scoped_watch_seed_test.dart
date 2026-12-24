// Le flux de `ZDeferredScopedLocalStore` dit TOUJOURS l'état courant à
// l'abonnement — contenu, liste vide, ou erreur quand il est inconnu.
//
// Défaut tenu à distance : sans scope avec `unsignedReadsAreEmpty: false`, ou
// quand l'ouverture échouait, le flux se taisait. Un listing prenait alors la
// première vraie émission (la box ouverte à la connexion) pour l'état qu'il
// avait déjà lu, l'ignorait, et restait en erreur après la connexion.
@TestOn('vm')
library;

import 'dart:async';
import 'dart:io';

import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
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

  static _Note fromMap(Map<String, dynamic> map) => _Note(
    id: map['id'] as String?,
    title: map['title'] as String? ?? '',
  );

  Map<String, dynamic> toMap() => <String, dynamic>{'id': id, 'title': title};
}

const List<ZFieldSpec> _schema = <ZFieldSpec>[
  ZFieldSpec(name: 'title', type: EditionFieldType.text, searchable: true),
];

Future<ZLocalStore<_Note>> _openBox(String scope) =>
    HiveZLocalStore.openBox<_Note>(
      kind: 'note',
      scope: scope,
      fromMap: _Note.fromMap,
      toMap: (_Note n) => n.toMap(),
    );

/// Attend [condition], au plus deux secondes.
Future<void> _until(bool Function() condition) async {
  for (var i = 0; i < 200 && !condition(); i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

Future<void> _boxClosed() => _until(
  () => !Hive.isBoxOpen(HiveZLocalStore.boxNameFor('note', scope: 'account')),
);

/// Laisse passer ce qui serait émis en trop.
Future<void> _quiet() =>
    Future<void>.delayed(const Duration(milliseconds: 80));

void main() {
  late Directory tmp;
  late ValueNotifier<String?> scope;

  /// Ce que le flux a rendu, dans l'ordre : titres, ou type de l'erreur.
  late List<Object> events;

  setUp(() async {
    tmp = Directory.systemTemp.createTempSync('deferred_watch_test');
    Hive.init(tmp.path);
    scope = ValueNotifier<String?>(null);
    events = <Object>[];
    // Un contenu qui PRÉEXISTE à la connexion.
    final ZLocalStore<_Note> box = await _openBox('account');
    await box.put(const _Note(id: 'a', title: 'alpha'));
    box.dispose();
    await _boxClosed();
  });

  tearDown(() async {
    scope.dispose();
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  ZDeferredScopedLocalStore<_Note> deferred({
    required bool unsignedReadsAreEmpty,
    Future<ZLocalStore<_Note>> Function(String scope) open = _openBox,
  }) {
    final ZDeferredScopedLocalStore<_Note> store =
        ZDeferredScopedLocalStore<_Note>(
          kind: 'note',
          scope: scope,
          unsignedReadsAreEmpty: unsignedReadsAreEmpty,
          open: open,
        );
    addTearDown(() async {
      store.dispose();
      // La fermeture d'une box finit après l'appel : le dossier ne se
      // supprime qu'ensuite.
      await _boxClosed();
    });
    return store;
  }

  void record(ZLocalStore<_Note> store) {
    final StreamSubscription<List<_Note>> sub = store.watchAll().listen(
      (List<_Note> notes) =>
          events.add(<String>[for (final _Note n in notes) n.title]),
      onError: (Object error) => events.add(error.runtimeType),
    );
    addTearDown(sub.cancel);
  }

  group('première émission', () {
    test('sans scope, contenu INCONNU : l\'erreur que rendrait getAll, puis le '
        'contenu à la connexion', () async {
      final ZLocalStore<_Note> store = deferred(unsignedReadsAreEmpty: false);
      record(store);
      await _until(() => events.isNotEmpty);
      expect(events, <Object>[ZDomainFailure]);

      scope.value = 'account';
      await _until(() => events.length > 1);
      expect(events, <Object>[
        ZDomainFailure,
        <String>['alpha'],
      ]);
    });

    test('ouverture en ÉCHEC : l\'erreur, même quand l\'absence de scope vaut '
        'une liste vide', () async {
      scope.value = 'account';
      final ZLocalStore<_Note> store = deferred(
        unsignedReadsAreEmpty: true,
        open: (String _) async => throw StateError('disk'),
      );
      record(store);
      await _until(() => events.isNotEmpty);
      expect(events, <Object>[ZCacheFailure]);
    });

    test('CONTRE-TÉMOIN : sans scope, la liste vide', () async {
      record(deferred(unsignedReadsAreEmpty: true));
      await _until(() => events.isNotEmpty);
      await _quiet();
      expect(events, <Object>[<String>[]]);
    });
  });

  test('quitter un scope dont l\'ouverture a échoué rend la lecture vide, pas '
      'l\'échec de l\'ancien scope', () async {
    scope.value = 'account';
    final ZLocalStore<_Note> store = deferred(
      unsignedReadsAreEmpty: true,
      open: (String _) async => throw StateError('disk'),
    );
    record(store);
    await _until(() => events.isNotEmpty);
    scope.value = null;
    await _until(() => events.length > 1);
    expect(events, <Object>[ZCacheFailure, <String>[]]);
    expect((await store.getAll()).isRight(), isTrue);
  });

  test('deux changements de scope de suite : l\'état courant n\'est émis '
      'qu\'UNE fois, chaque mutation aussi', () async {
    final ZLocalStore<_Note> store = deferred(unsignedReadsAreEmpty: false);
    scope.value = 'other';
    record(store);
    scope.value = 'account';
    await _until(() => events.isNotEmpty);
    await _quiet();
    expect(events, <Object>[
      <String>['alpha'],
    ]);

    await store.put(const _Note(id: 'b', title: 'bravo'));
    await _until(() => events.length > 1);
    await _quiet();
    expect(events, hasLength(2));
  });

  group('de bout en bout : un listing ouvert AVANT la connexion', () {
    ZListController<_Note> listing(ZLocalStore<_Note> store) {
      final ZOfflineFirstRepository<_Note> repository =
          ZOfflineFirstRepository<_Note>(
            local: store,
            remote: FirestoreZRemoteStore<_Note>(
              repository: FirebaseZRepositoryImpl<_Note>(
                firestore: FakeFirebaseFirestore(),
                collectionPath: 'notes',
                kind: 'note',
                fromMap: _Note.fromMap,
                toMap: (_Note n) => n.toMap(),
              ),
            ),
          );
      final ZListController<_Note> controller = ZListController<_Note>(
        repository: repository,
        schema: _schema,
        mode: ZListPaginationMode.inMemory,
        toRow: (_Note n) => ZListRow(
          id: n.id!,
          cells: <String, Object?>{'title': n.title},
        ),
        mutationScope: ZListMutationScope.query,
      );
      addTearDown(controller.dispose);
      return controller;
    }

    List<Object?>? titles(ZListController<_Note> controller) =>
        switch (controller.state.value) {
          ZListReady(:final List<ZListRow> rows) => <Object?>[
            for (final ZListRow row in rows) row.cells['title'],
          ],
          _ => null,
        };

    test('en erreur sans scope, il montre le contenu dès la connexion, sans '
        'aucun geste, puis suit les mutations', () async {
      final ZLocalStore<_Note> store = deferred(unsignedReadsAreEmpty: false);
      final ZListController<_Note> controller = listing(store);
      await _until(() => controller.state.value is ZListError);
      await _quiet();
      expect(controller.state.value, isA<ZListError>());

      scope.value = 'account';
      await _until(() => titles(controller) != null);
      expect(titles(controller), <String>['alpha']);

      await store.put(const _Note(id: 'b', title: 'bravo'));
      await _until(() => titles(controller)?.length == 2);
      expect(titles(controller), unorderedEquals(<String>['alpha', 'bravo']));
    });

    test('ouverture en échec, puis un autre scope : le contenu paraît',
        () async {
      scope.value = 'broken';
      final ZLocalStore<_Note> store = deferred(
        unsignedReadsAreEmpty: true,
        open: (String name) => name == 'broken'
            ? Future<ZLocalStore<_Note>>.error(StateError('disk'))
            : _openBox(name),
      );
      final ZListController<_Note> controller = listing(store);
      await _until(() => controller.state.value is ZListError);
      await _quiet();
      scope.value = 'account';
      await _until(() => titles(controller) != null);
      expect(titles(controller), <String>['alpha']);
    });
  });
}
