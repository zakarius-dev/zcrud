// Renvoi par `ZOfflineFirstBoxRepository` des écritures non parvenues, et marque
// d'envoi (`ZUnsentWritesStore`) tenue par les stores locaux.
//
// Backend : `fake_cloud_firestore` enveloppé d'un enregistreur (il compte les
// `set` du dépôt, les refuse ou les retient à la demande, sert des instantanés
// « cache » ou « en attente ») + `HiveZLocalStore` réel. Tout passe par le
// câblage public (`save`, `sync()`, écoute, `handleCloudSnapshot`).
//
// Les scénarios de boucle plafonnent les réactions simulées (`_maxReactions`) :
// une boucle y rougit par assertion au lieu de figer la suite.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter/foundation.dart' show ValueNotifier;
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_firestore/zcrud_firestore.dart';

class _Note extends ZEntity {
  const _Note({this.id, required this.title});

  @override
  final String? id;
  final String title;

  static _Note fromMap(Map<String, dynamic> map) {
    final title = map['title'];
    if (title is! String) throw const FormatException('title');
    return _Note(id: map['id'] as String?, title: title);
  }

  Map<String, dynamic> toMap() => <String, dynamic>{'id': id, 'title': title};
}

/// Entité qui garde dans `extra` toute clé qu'elle ne connaît pas.
class _Loose extends ZEntity {
  const _Loose({this.id, required this.extra});

  @override
  final String? id;
  final Map<String, dynamic> extra;

  static _Loose fromMap(Map<String, dynamic> map) => _Loose(
    id: map['id'] as String?,
    extra: <String, dynamic>{
      for (final e in map.entries)
        if (e.key != 'id' && e.key != 'updated_at' && e.key != 'is_deleted')
          e.key: e.value,
    },
  );

  Map<String, dynamic> toMap() => <String, dynamic>{'id': id, ...extra};
}

/// Un store écrit par une application : le port seul, sans suivi des envois.
class _PlainStore implements ZLocalStore<_Note> {
  _PlainStore(this.inner);

  final ZLocalStore<_Note> inner;

  @override
  Stream<List<_Note>> watchAll() => inner.watchAll();
  @override
  Future<ZResult<List<_Note>>> getAll() => inner.getAll();
  @override
  Future<ZResult<_Note>> getById(String id) => inner.getById(id);
  @override
  Future<ZResult<_Note>> put(_Note item) => inner.put(item);
  @override
  Future<ZResult<_Note>> putMerged(_Note item) => inner.putMerged(item);
  @override
  Future<ZResult<Unit>> softDelete(String id) => inner.softDelete(id);
  @override
  Future<ZResult<Unit>> restore(String id) => inner.restore(id);
  @override
  Future<ZResult<List<ZSyncEntry<_Note>>>> syncEntries() => inner.syncEntries();
  @override
  Future<ZResult<Unit>> applyMerged(ZSyncEntry<_Note> entry) =>
      inner.applyMerged(entry);
  @override
  Future<ZResult<Unit>> purge(String id) => inner.purge(id);
  @override
  Future<ZResult<Unit>> clear() => inner.clear();
  @override
  void dispose() => inner.dispose();
}

/// Store dont la purge échoue.
class _PurgeRefused extends ZNonOwningLocalStore<_Note> {
  _PurgeRefused(super.inner);

  @override
  Future<ZResult<Unit>> purge(String id) async =>
      const Left<ZFailure, Unit>(ZCacheFailure('purge refusée'));
}

/// Store qui exécute [beforeMarks] au moment où le dépôt lit les marques : une
/// écriture de l'application s'intercale entre la marque et le contenu.
class _Interleaving extends ZNonOwningLocalStore<_Note> {
  _Interleaving(super.inner);

  Future<void> Function()? beforeMarks;

  /// Exécuté une fois, juste après la lecture des entrées par une fusion.
  Future<void> Function()? afterEntries;

  @override
  Future<ZResult<List<ZSyncEntry<_Note>>>> syncEntries() async {
    final res = await super.syncEntries();
    final hook = afterEntries;
    afterEntries = null;
    if (hook != null) await hook();
    return res;
  }

  Future<void> _interleave() async {
    final hook = beforeMarks;
    beforeMarks = null;
    if (hook != null) await hook();
  }

  @override
  Future<ZResult<Map<String, String>>> unsentMarks() async {
    await _interleave();
    return super.unsentMarks();
  }

  @override
  Future<ZResult<String?>> unsentMarkOf(String id) async {
    await _interleave();
    return super.unsentMarkOf(id);
  }
}

/// Store qui compte les lectures de toutes les marques.
class _Counting extends ZNonOwningLocalStore<_Note> {
  _Counting(super.inner);

  int allMarksReads = 0;

  @override
  Future<ZResult<Map<String, String>>> unsentMarks() {
    allMarksReads++;
    return super.unsentMarks();
  }
}

typedef _Docs = List<MapEntry<String, Map<String, dynamic>>>;

const int _maxReactions = 20;
const String _markKey = '_zcrud_unsent';

/// Firestore enregistreur.
class _Firestore extends FakeFirebaseFirestore {
  /// `id` de chaque `set` demandé par le dépôt, refusé ou non.
  final List<String> writes = <String>[];

  /// Corps de chaque `set` demandé.
  final List<Map<String, dynamic>> sent = <Map<String, dynamic>>[];

  /// `set` dont l'issue n'est pas encore rendue au dépôt.
  int inFlight = 0;

  bool reject = false;

  /// Retient le prochain `set` jusqu'à sa résolution.
  Completer<void>? hold;

  /// `true` : la réaction au refus passe AVANT que l'échec ne soit rendu.
  bool reactBeforeFailing = false;

  /// Instantanés annoncés comme servis par le cache.
  bool fromCache = false;

  /// Documents annoncés avec une écriture en attente.
  final Set<String> pending = <String>{};

  Future<void> Function()? onReject;
  Future<void> Function(String id)? onAccept;
  int _reactions = 0;

  @override
  CollectionReference<Map<String, dynamic>> collection(String path) =>
      _Collection(this, super.collection(path));

  /// L'état « serveur », hors enregistrement.
  CollectionReference<Map<String, dynamic>> server() => super.collection('notes');

  Future<_Docs> view() async => <MapEntry<String, Map<String, dynamic>>>[
    for (final d in (await server().get()).docs) MapEntry(d.id, d.data()),
  ];

  Future<Map<String, dynamic>?> read(String id) async =>
      (await server().doc(id).get()).data();

  Future<void> seed(
    String id,
    String title, {
    Object? at,
    bool deleted = false,
  }) => server().doc(id).set(<String, dynamic>{
    'id': id,
    'title': title,
    if (at != null) 'updated_at': at is DateTime ? at.toIso8601String() : at,
    'is_deleted': deleted,
  });
}

// ignore: subtype_of_sealed_class
class _Collection implements CollectionReference<Map<String, dynamic>> {
  _Collection(this.db, this.inner);

  final _Firestore db;
  final CollectionReference<Map<String, dynamic>> inner;

  @override
  DocumentReference<Map<String, dynamic>> doc([String? path]) =>
      _Doc(db, inner.doc(path));

  @override
  Future<QuerySnapshot<Map<String, dynamic>>> get([
    GetOptions? options,
  ]) async => _Snapshot(db, await inner.get(options));

  @override
  Stream<QuerySnapshot<Map<String, dynamic>>> snapshots({
    bool includeMetadataChanges = false,
    ListenSource source = ListenSource.defaultSource,
  }) => inner
      .snapshots(includeMetadataChanges: includeMetadataChanges)
      .map((s) => _Snapshot(db, s));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ignore: subtype_of_sealed_class
class _Doc implements DocumentReference<Map<String, dynamic>> {
  _Doc(this.db, this.inner);

  final _Firestore db;
  final DocumentReference<Map<String, dynamic>> inner;

  @override
  String get id => inner.id;

  @override
  Future<void> set(Map<String, dynamic> data, [SetOptions? options]) async {
    db.writes.add(inner.id);
    db.sent.add(Map<String, dynamic>.of(data));
    final reject = db.reject;
    final hold = db.hold;
    db.hold = null;
    db.inFlight++;
    try {
      if (hold != null) await hold.future;
      await _apply(data, options, reject);
    } finally {
      db.inFlight--;
    }
  }

  Future<void> _apply(
    Map<String, dynamic> data,
    SetOptions? options,
    bool reject,
  ) async {
    if (reject) {
      final react = db.onReject;
      if (react != null && db._reactions++ < _maxReactions) {
        if (db.reactBeforeFailing) {
          await react();
        } else {
          // Ordre du SDK : l'échec d'abord, l'instantané ensuite.
          unawaited(
            Future<void>.delayed(const Duration(milliseconds: 5), react),
          );
        }
      }
      throw FirebaseException(
        plugin: 'cloud_firestore',
        code: 'permission-denied',
      );
    }
    await inner.set(data, options);
    final react = db.onAccept;
    if (react != null && db._reactions++ < _maxReactions) await react(inner.id);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Snapshot implements QuerySnapshot<Map<String, dynamic>> {
  _Snapshot(_Firestore db, this.inner)
    : _fromCache = db.fromCache,
      _pending = <String>{...db.pending};

  final QuerySnapshot<Map<String, dynamic>> inner;
  final bool _fromCache;
  final Set<String> _pending;

  @override
  List<QueryDocumentSnapshot<Map<String, dynamic>>> get docs =>
      <QueryDocumentSnapshot<Map<String, dynamic>>>[
        for (final d in inner.docs)
          _QueryDoc(d, _Metadata(_fromCache, _pending.contains(d.id))),
      ];

  @override
  SnapshotMetadata get metadata => _Metadata(_fromCache, _pending.isNotEmpty);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

// ignore: subtype_of_sealed_class
class _QueryDoc implements QueryDocumentSnapshot<Map<String, dynamic>> {
  _QueryDoc(this.inner, this.metadata);

  final QueryDocumentSnapshot<Map<String, dynamic>> inner;

  @override
  final SnapshotMetadata metadata;

  @override
  String get id => inner.id;

  @override
  Map<String, dynamic> data() => inner.data();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Metadata implements SnapshotMetadata {
  _Metadata(this.isFromCache, this.hasPendingWrites);

  @override
  final bool isFromCache;

  @override
  final bool hasPendingWrites;
}

final DateTime _old = DateTime.utc(2020);
final DateTime _new = DateTime.utc(2026, 6, 1, 12, 0, 0, 123, 456);
final DateTime _later = _new.add(const Duration(minutes: 1));

ZSyncEntry<_Note> _entry(
  String id,
  String title,
  DateTime? at, {
  bool deleted = false,
}) => ZSyncEntry<_Note>(
  entity: _Note(id: id, title: title),
  meta: ZSyncMeta(updatedAt: at, isDeleted: deleted),
);

/// Attend que les envois (issue comprise) et les fusions se soient tus.
Future<void> _settle(_Firestore db) async {
  var last = -1;
  var quiet = 0;
  for (var i = 0; i < 200 && quiet < 5; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    quiet = db.writes.length == last && db.inFlight == 0 ? quiet + 1 : 0;
    last = db.writes.length;
  }
}

/// Laisse partir les envois sans attendre ceux qui sont retenus.
Future<void> _tick() =>
    Future<void>.delayed(const Duration(milliseconds: 40));

/// Les `id` que [store] tient pour non confirmés.
Future<Set<String>> _marked(Object store) async =>
    (await (store as ZUnsentWritesStore).unsentMarks())
        .getOrElse(() => fail('unsentMarks'))
        .keys
        .toSet();

Future<String> _markOf(ZUnsentWritesStore store, String id) async =>
    (await store.unsentMarks()).getOrElse(() => fail('unsentMarks'))[id]!;

Map<String, dynamic> _record(String box, String id) =>
    jsonDecode(Hive.box<dynamic>(box).get(id) as String)
        as Map<String, dynamic>;

void main() {
  late Directory tmp;
  late _Firestore db;
  // Horloge partagée par les stores et les dépôts de l'essai.
  late DateTime now;
  var boxSeq = 0;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('offline_first_resend_test');
    Hive.init(tmp.path);
    db = _Firestore();
    now = _new;
  });

  tearDown(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Future<HiveZLocalStore<_Note>> openLocal([String? box]) async =>
      HiveZLocalStore<_Note>(
        box: await Hive.openBox<dynamic>(box ?? 'resend_${boxSeq++}'),
        kind: 'note',
        fromMap: _Note.fromMap,
        toMap: (n) => n.toMap(),
        clock: () => now,
      );

  ZFirestorePathResolver resolver() =>
      ZFirestorePathResolver(<String, ZFirestorePathRule>{
        'note': const ZFirestorePathRule.flatTopLevel(collection: 'notes'),
      });

  ZOfflineFirstBoxRepository<_Note> open(
    ZLocalStore<_Note> local, {
    bool autoListen = false,
    String? userId,
    Map<String, dynamic> Function(_Note)? encode,
  }) {
    final repo = ZOfflineFirstBoxRepository<_Note>(
      local: local,
      firestore: db,
      resolver: resolver(),
      kind: 'note',
      decode: _Note.fromMap,
      encode: encode ?? (n) => n.toMap(),
      userId: userId,
      clock: () => now,
      autoListen: autoListen,
    );
    addTearDown(repo.dispose);
    return repo;
  }

  /// Une écriture locale datée [at], jamais envoyée.
  Future<void> write(
    ZLocalStore<_Note> local,
    String id,
    String title, [
    DateTime? at,
  ]) async {
    now = at ?? _new;
    expect((await local.put(_Note(id: id, title: title))).isRight(), isTrue);
  }

  /// Un instantané confirmé par le serveur, tel que l'écoute le reçoit.
  Future<void> echo(
    ZOfflineFirstBoxRepository<_Note> repo, {
    bool fromCache = false,
  }) async => repo.handleCloudSnapshot(
    await db.view(),
    hasPendingWrites: false,
    isFromCache: fromCache,
  );

  /// Le même, suivi de l'attente des envois.
  Future<void> snapshot(ZOfflineFirstBoxRepository<_Note> repo) async {
    await echo(repo);
    await _settle(db);
  }

  Future<void> sync(ZOfflineFirstBoxRepository<_Note> repo) async {
    expect((await repo.sync()).isRight(), isTrue);
    await _settle(db);
  }

  /// Une sauvegarde refusée par le serveur puis un `sync` : elle part une fois.
  Future<void> resendsThrough(
    ZLocalStore<_Note> store, {
    String id = 'a',
  }) async {
    final repo = open(store);
    await db.seed(id, 'ancien', at: _old);
    db.reject = true;
    expect((await repo.save(_Note(id: id, title: 'modifié'))).isRight(), isTrue);
    await _settle(db);
    expect(await _marked(store), <String>{id});

    db.reject = false;
    await sync(repo);
    expect((await db.read(id))!['title'], 'modifié');
    expect(await _marked(store), isEmpty);
    await sync(repo);
    expect(db.writes, <String>[id, id]);
  }

  group('renvoi d\'une écriture non parvenue', () {
    test('une modification dont l\'envoi a échoué part au sync suivant', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);

      db.reject = true; // l'envoi de la sauvegarde échoue
      expect(
        (await repo.save(const _Note(id: 'a', title: 'modifié'))).isRight(),
        isTrue,
      );
      await _settle(db);
      expect((await db.read('a'))!['title'], 'ancien');
      expect(await _marked(local), <String>{'a'});

      db.reject = false;
      await sync(repo);

      expect((await db.read('a'))!['title'], 'modifié');
      expect(db.writes, <String>['a', 'a']);
      expect(await _marked(local), isEmpty);
      await sync(repo);
      await snapshot(repo);
      expect(db.writes, <String>['a', 'a']);
    });

    test('une suppression dont l\'envoi a échoué part aussi', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'vivant', at: _old);
      await sync(repo); // le local adopte le document

      db.reject = true;
      expect((await repo.softDelete('a')).isRight(), isTrue);
      await _settle(db);
      expect((await db.read('a'))!['is_deleted'], isFalse);
      expect(await _marked(local), <String>{'a'});

      db.reject = false;
      await sync(repo);

      expect((await db.read('a'))!['is_deleted'], isTrue);
      expect(await _marked(local), isEmpty);
    });

    test('une restauration dont l\'envoi a échoué part aussi', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'vivant', at: _old);
      await sync(repo);
      expect((await repo.softDelete('a')).isRight(), isTrue);
      await _settle(db);

      db.reject = true;
      now = _later;
      expect((await repo.restore('a')).isRight(), isTrue);
      await _settle(db);
      expect((await db.read('a'))!['is_deleted'], isTrue);

      db.reject = false;
      await sync(repo);

      expect((await db.read('a'))!['is_deleted'], isFalse);
      expect(await _marked(local), isEmpty);
    });

    test('une écriture préservante (saveMerging) non parvenue part aussi', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);

      db.reject = true;
      expect(
        (await repo.saveMerging(const _Note(id: 'a', title: 'modifié')))
            .isRight(),
        isTrue,
      );
      await _settle(db);
      expect(await _marked(local), <String>{'a'});

      db.reject = false;
      await sync(repo);

      expect((await db.read('a'))!['title'], 'modifié');
    });

    test('l\'écoute renvoie aussi, avec la date locale telle quelle', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);
      await write(local, 'a', 'récent');
      now = _later; // le renvoi ne réestampille pas

      await snapshot(repo);

      final doc = (await db.read('a'))!;
      expect(doc['title'], 'récent');
      expect(doc['updated_at'], _new.toIso8601String());
      expect(db.writes, <String>['a']);
      expect(await _marked(local), isEmpty);
    });

    test('la purge abandonnée propage son tombstone au sync suivant', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'vivant', at: _old);
      await sync(repo);

      db.reject = true;
      expect((await repo.purgeLocalPropagatingTombstone('a')).isRight(), isTrue);
      await _settle(db);

      db.reject = false;
      await sync(repo);

      expect((await db.read('a'))!['is_deleted'], isTrue);
      expect(await _marked(local), isEmpty);
    });

    test('un tombstone parti n\'est plus marqué si la purge échoue', () async {
      final local = await openLocal();
      final repo = open(_PurgeRefused(local));
      await db.seed('a', 'vivant', at: _old);
      await sync(repo);

      expect((await repo.purgeLocalPropagatingTombstone('a')).isLeft(), isTrue);

      expect((await db.read('a'))!['is_deleted'], isTrue);
      expect(await _marked(local), isEmpty);
    });

    test(
      'après un redémarrage : un seul renvoi, la marque levée, puis plus rien',
      () async {
        final before = await openLocal('redemarrage');
        final first = open(before);
        await db.seed('a', 'ancien', at: _old);
        db.reject = true;
        await first.save(const _Note(id: 'a', title: 'modifié'));
        await _settle(db);
        first.dispose();
        await Hive.box<dynamic>('redemarrage').close();
        db.reject = false;

        final local = await openLocal('redemarrage');
        final repo = open(local);
        await sync(repo);

        expect((await db.read('a'))!['title'], 'modifié');
        expect(db.writes, <String>['a', 'a']);
        expect(await _marked(local), isEmpty);
        await sync(repo);
        open(local, autoListen: true);
        await _settle(db);
        expect(db.writes, <String>['a', 'a']);
      },
    );

    test('une entrée d\'un autre compte n\'est pas renvoyée', () async {
      final local = await openLocal();
      final repo = open(
        local,
        userId: 'moi',
        encode: (n) => <String, dynamic>{
          ...n.toMap(),
          'user_id': n.id == 'autre' ? 'lui' : 'moi',
        },
      );
      for (final id in <String>['autre', 'mien']) {
        await db.seed(id, 'ancien', at: _old);
        await write(local, id, 'récent');
      }

      await sync(repo);
      await snapshot(repo);

      expect(db.writes, <String>['mien']);
    });
  });

  group('rien par-dessus le serveur', () {
    test(
      'horloge en avance : après un envoi réussi, la modification d\'un autre '
      'appareil reste',
      () async {
        final local = await openLocal();
        final repo = open(local);
        await db.seed('a', 'ancien', at: _old);
        now = DateTime.utc(2030); // l'appareil A avance
        await repo.save(const _Note(id: 'a', title: 'de A'));
        await _settle(db);
        expect((await db.read('a'))!['title'], 'de A');
        expect(await _marked(local), isEmpty);

        // L'appareil B, à l'heure, modifie ensuite le même document.
        await db.seed('a', 'de B', at: _new);
        await sync(repo);
        await snapshot(repo);
        open(local, autoListen: true);
        await _settle(db);

        expect((await db.read('a'))!['title'], 'de B');
        expect(db.writes, <String>['a']);
      },
    );

    test('un document sans updated_at lisible n\'est jamais réécrit', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('sans', 'distant');
      await db.seed('illisible', 'distant', at: 'hier soir');
      await write(local, 'sans', 'local');
      await write(local, 'illisible', 'local');

      await sync(repo);
      await snapshot(repo);
      open(local, autoListen: true);
      await _settle(db);

      expect(db.writes, isEmpty);
      expect((await db.read('sans'))!['title'], 'distant');
      expect(await _marked(local), <String>{'sans', 'illisible'});
    });

    test('un document distant illisible n\'est pas réécrit', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.server().doc('a').set(<String, dynamic>{
        'id': 'a',
        'updated_at': _old.toIso8601String(),
        'is_deleted': false,
      });
      await write(local, 'a', 'local');

      await sync(repo);
      await snapshot(repo);

      expect(db.writes, isEmpty);
    });

    test(
      'une boîte existante sans marque : aucun renvoi ; réenregistrer envoie',
      () async {
        final box = await Hive.openBox<dynamic>('existante');
        for (final id in <String>['a', 'b']) {
          await box.put(
            id,
            jsonEncode(<String, dynamic>{
              'id': id,
              'title': 'local',
              'updated_at': _new.toIso8601String(),
              'is_deleted': id == 'b',
            }),
          );
          await db.seed(id, 'distant', at: _old);
        }
        final local = await openLocal('existante');
        final repo = open(local);

        await sync(repo);
        await snapshot(repo);

        expect(db.writes, isEmpty);
        expect(await _marked(local), isEmpty);

        now = _later;
        await repo.save(const _Note(id: 'a', title: 'local'));
        await _settle(db);
        expect((await db.read('a'))!['title'], 'local');
      },
    );

    test(
      'un store sans la capacité : aucun renvoi des plus récentes ; les '
      'absentes partent',
      () async {
        final hive = await openLocal();
        final repo = open(_PlainStore(hive));
        await db.seed('a', 'ancien', at: _old);
        db.reject = true;
        await repo.save(const _Note(id: 'a', title: 'modifié'));
        await _settle(db);
        db.reject = false;
        await write(hive, 'x', 'neuf');

        await sync(repo);
        await snapshot(repo);

        expect(db.writes, <String>['a', 'x']);
        expect((await db.read('a'))!['title'], 'ancien');
      },
    );

    test('la version adoptée du serveur n\'est plus marquée', () async {
      final local = await openLocal();
      final repo = open(local);
      await write(local, 'a', 'local', _old);
      await db.seed('a', 'serveur', at: _new);
      await sync(repo);
      expect(await _marked(local), isEmpty);

      // Le serveur revient à une date plus ancienne : rien à y renvoyer.
      await db.seed('a', 'restauré', at: _old);
      await sync(repo);
      await snapshot(repo);

      expect(db.writes, isEmpty);
    });
  });

  group('un enregistrement ne relit pas toute la box', () {
    test('il lit la marque du seul id écrit', () async {
      final store = _Counting(await openLocal());
      final repo = open(store);

      await repo.save(const _Note(id: 'a', title: 'v1'));
      await _settle(db);

      expect(store.allMarksReads, 0);
      expect(await _marked(store), isEmpty);
    });

    test('par une vue « dossier », les fiches décodées ne croissent pas avec la '
        'box', () async {
      var decoded = 0;
      final hive = HiveZLocalStore<_Note>(
        box: await Hive.openBox<dynamic>('cout_${boxSeq++}'),
        kind: 'note',
        fromMap: (map) {
          decoded++;
          return _Note.fromMap(map);
        },
        toMap: (n) => n.toMap(),
        clock: () => now,
      );
      final folder = ZFolderScopedLocalStore<_Note>(
        inner: hive,
        folderId: 'f',
        folderIdOf: (n) => n.id!.split('-').first,
      );
      for (var i = 0; i < 40; i++) {
        await write(hive, 'f-$i', 'titre');
      }
      final repo = open(folder);
      decoded = 0;

      await repo.save(const _Note(id: 'f-neuf', title: 'v1'));
      await _settle(db);

      expect(decoded, lessThan(10));
    });
  });

  group('une fusion n\'efface jamais une écriture non confirmée', () {
    test('sync() avant l\'accusé : l\'écho ne lève pas la marque, et un envoi '
        'refusé repart', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);
      db.reject = true;
      await repo.save(const _Note(id: 'a', title: 'modifié'));
      await _settle(db);

      // Le client montre son écriture en attente, datée de l'envoi.
      await db.seed('a', 'modifié', at: _later);
      db.pending.add('a');
      await sync(repo);
      expect(await _marked(local), <String>{'a'});

      // Le serveur l'a refusée : le client revient à l'ancienne version.
      db.pending.clear();
      await db.seed('a', 'ancien', at: _old);
      db.reject = false;
      await sync(repo);
      expect((await db.read('a'))!['title'], 'modifié');
      expect(await _marked(local), isEmpty);
    });

    test('une saisie faite pendant la fusion n\'est pas écrasée', () async {
      final hive = await openLocal();
      final store = _Interleaving(hive);
      final repo = open(store);
      await db.seed('a', 'distant', at: _later);
      final newer = _later.add(const Duration(minutes: 1));
      store.afterEntries = () => write(hive, 'a', 'saisie', newer);

      await sync(repo);
      expect((await hive.getById('a')).getOrElse(() => fail('a')).title, 'saisie');
      expect(await _marked(hive), <String>{'a'});

      await sync(repo);
      expect((await db.read('a'))!['title'], 'saisie');
      expect(await _marked(hive), isEmpty);
    });

    test('deux instantanés rapprochés : le local finit sur le plus récent',
        () async {
      final local = await openLocal();
      await local.applyMerged(_entry('x', 'x0', _old));
      // `y` : écrite ici, le serveur la montre à la même date (marque à lever).
      await write(local, 'y', 'y', _new);
      final repo = open(local);
      MapEntry<String, Map<String, dynamic>> doc(
        String id,
        String title,
        DateTime at,
      ) => MapEntry(id, <String, dynamic>{
        'id': id,
        'title': title,
        'updated_at': at.toIso8601String(),
        'is_deleted': false,
      });

      final first = repo.handleCloudSnapshot(<MapEntry<String, Map<String, dynamic>>>[
        doc('x', 'x1', _new),
        doc('y', 'y', _new),
      ], hasPendingWrites: false);
      final second = repo.handleCloudSnapshot(<MapEntry<String, Map<String, dynamic>>>[
        doc('x', 'x2', _later),
        doc('y', 'y', _new),
      ], hasPendingWrites: false);
      await first;
      await second;
      await _settle(db);

      expect((await local.getById('x')).getOrElse(() => fail('x')).title, 'x2');
    });
  });

  group('levée de la marque', () {
    test('écho à date égale : marque levée sans envoi', () async {
      final local = await openLocal();
      final repo = open(local);
      await write(local, 'a', 'local');
      await db.seed('a', 'local', at: _new);

      await snapshot(repo);

      expect(db.writes, isEmpty);
      expect(await _marked(local), isEmpty);
    });

    test(
      'écho à date égale venu du cache ou en attente : la marque reste',
      () async {
        final local = await openLocal();
        final repo = open(local);
        await write(local, 'a', 'local');
        await db.seed('a', 'local', at: _new);

        db.fromCache = true;
        await sync(repo);
        await echo(repo, fromCache: true);
        expect(await _marked(local), <String>{'a'});

        db.fromCache = false;
        db.pending.add('a');
        await sync(repo);
        await repo.handleCloudSnapshot(await db.view(), hasPendingWrites: true);
        expect(await _marked(local), <String>{'a'});

        db.pending.clear();
        await sync(repo);
        expect(await _marked(local), isEmpty);
        expect(db.writes, isEmpty);
      },
    );

    test(
      'modification pendant un envoi en vol : la marque reste, la suite part',
      () async {
        final local = await openLocal();
        final repo = open(local);
        final held = db.hold = Completer<void>();
        await repo.save(const _Note(id: 'a', title: 'v1')); // retenu
        await _tick();
        expect(db.writes, <String>['a']);

        db.reject = true;
        now = _later;
        await repo.save(const _Note(id: 'a', title: 'v2')); // refusé
        await _tick();
        held.complete();
        await _settle(db);

        expect((await db.read('a'))!['title'], 'v1');
        expect(await _marked(local), <String>{'a'});
        db.reject = false;
        await sync(repo);
        expect((await db.read('a'))!['title'], 'v2');
        expect(await _marked(local), isEmpty);
      },
    );

    test('modification pendant un renvoi en vol : la marque reste', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);
      await write(local, 'a', 'v1');
      final held = db.hold = Completer<void>();
      expect((await repo.sync()).isRight(), isTrue); // renvoi retenu
      await _tick();

      db.reject = true;
      now = _later;
      await repo.save(const _Note(id: 'a', title: 'v2'));
      await _tick();
      held.complete();
      await _settle(db);

      expect((await db.read('a'))!['title'], 'v1');
      expect(await _marked(local), <String>{'a'});
      db.reject = false;
      await sync(repo);
      expect((await db.read('a'))!['title'], 'v2');
    });

    // Une écriture intercalée entre la lecture de la marque et celle du contenu :
    // la marque lue est la sienne, le contenu envoyé doit l'être aussi.
    test('écriture intercalée à l\'enregistrement : rien n\'est perdu', () async {
      final hive = await openLocal();
      final store = _Interleaving(hive);
      final repo = open(store);
      store.beforeMarks = () => write(hive, 'a', 'v2', _later);

      await repo.save(const _Note(id: 'a', title: 'v1'));
      await _settle(db);

      expect((await db.read('a'))!['title'], 'v2');
      expect(await _marked(hive), isEmpty);
    });

    test(
      'suppression intercalée à l\'enregistrement : elle part au sync suivant',
      () async {
        final hive = await openLocal();
        final store = _Interleaving(hive);
        final repo = open(store);
        store.beforeMarks = () async {
          now = _later;
          await hive.softDelete('a');
        };

        await repo.save(const _Note(id: 'a', title: 'v1'));
        await _settle(db);
        expect((await db.read('a'))!['is_deleted'], isFalse);

        await sync(repo);
        expect((await db.read('a'))!['is_deleted'], isTrue);
        expect(await _marked(hive), isEmpty);
      },
    );

    test('écriture intercalée à la suppression : rien n\'est perdu', () async {
      final hive = await openLocal();
      final store = _Interleaving(hive);
      final repo = open(store);
      await db.seed('a', 'vivant', at: _old);
      await sync(repo);
      store.beforeMarks = () => write(hive, 'a', 'v2', _later);

      await repo.softDelete('a');
      await _settle(db);

      expect((await db.read('a'))!['title'], 'v2');
      expect((await db.read('a'))!['is_deleted'], isFalse);
      expect(await _marked(hive), isEmpty);
    });

    test('écriture intercalée à la fusion : rien n\'est perdu', () async {
      final hive = await openLocal();
      final store = _Interleaving(hive);
      final repo = open(store);
      await db.seed('a', 'ancien', at: _old);
      await write(hive, 'a', 'v1');
      store.beforeMarks = () => write(hive, 'a', 'v2', _later);

      await sync(repo);

      expect((await db.read('a'))!['title'], 'v2');
      expect(await _marked(hive), isEmpty);
    });

    test(
      'confirmSent : une marque périmée ne lève rien ; la levée ne touche ni '
      'updated_at ni is_deleted',
      () async {
        final local = await openLocal('confirme');
        await write(local, 'a', 'v1');
        final stale = await _markOf(local, 'a');
        await write(local, 'a', 'v2'); // même date, autre écriture

        expect((await local.confirmSent('a', stale)).isRight(), isTrue);
        expect(await _marked(local), <String>{'a'});

        await write(local, 'mort', 'supprimée');
        await local.softDelete('mort');
        now = _later; // une levée qui réestampillerait se verrait
        for (final id in <String>['a', 'mort']) {
          final before = _record('confirme', id);
          final mark = await _markOf(local, id);
          expect((await local.confirmSent(id, mark)).isRight(), isTrue);
          expect(_record('confirme', id), before..remove(_markKey));
        }
        expect(await _marked(local), isEmpty);
        expect((await local.confirmSent('absent', stale)).isRight(), isTrue);
      },
    );

    test('la levée d\'une marque ne réémet pas watchAll', () async {
      final local = await openLocal();
      final seen = <List<String>>[];
      final sub = local.watchAll().listen(
        (list) => seen.add(<String>[for (final n in list) n.title]),
      );
      addTearDown(sub.cancel);
      await _tick();
      await write(local, 'a', 'v1');
      await _tick();

      await local.confirmSent('a', await _markOf(local, 'a'));
      await _tick();
      expect(seen, <List<String>>[<String>[], <String>['v1']]);

      await local.softDelete('a');
      await _tick();
      expect(seen.last, isEmpty);
      expect(seen, hasLength(3));
    });
  });

  group('aucune boucle', () {
    test('aller-retour complet par l\'écoute : un seul envoi', () async {
      final local = await openLocal();
      await db.seed('a', 'ancien', at: _old);
      await write(local, 'a', 'récent');

      open(local, autoListen: true);
      await _settle(db);
      // Un autre changement du serveur rejoue la fusion entière.
      await db.seed('z', 'ailleurs', at: _old);
      await _settle(db);

      expect((await db.read('a'))!['title'], 'récent');
      expect(db.writes, <String>['a']);
    });

    test('plusieurs fusions de suite : un seul envoi', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);
      await write(local, 'a', 'récent');

      await sync(repo);
      await sync(repo);
      await snapshot(repo);
      await snapshot(repo);
      await sync(repo);

      expect(db.writes, <String>['a']);
    });

    test('la même date sous une autre forme ne relance rien', () async {
      final local = await openLocal();
      final repo = open(local);
      final micros = _new.microsecondsSinceEpoch;
      final forms = <String, Object>{
        'timestamp': Timestamp.fromDate(_new),
        'serialise': <String, dynamic>{
          '_seconds': micros ~/ Duration.microsecondsPerSecond,
          '_nanoseconds': (micros % Duration.microsecondsPerSecond) * 1000,
        },
        'decalage': '2026-06-01T14:00:00.123456+02:00',
      };
      for (final form in forms.entries) {
        await db.seed(form.key, 'distant', at: form.value);
        await write(local, form.key, 'local');
      }

      await sync(repo);
      await snapshot(repo);

      expect(db.writes, isEmpty);
      expect(await _marked(local), isEmpty);
    });

    test('serveur qui réécrit updated_at : un seul envoi', () async {
      final local = await openLocal();
      await db.seed('a', 'ancien', at: _old);
      await write(local, 'a', 'récent');
      // Une fonction serveur convertit la date en `Timestamp` tronqué à la
      // milliseconde : le local redevient « plus récent » à chaque écho.
      db.onAccept = (id) => db.server().doc(id).set(<String, dynamic>{
        'updated_at': Timestamp.fromMillisecondsSinceEpoch(
          _new.millisecondsSinceEpoch,
        ),
      }, SetOptions(merge: true));

      final repo = open(local, autoListen: true);
      await _settle(db);
      await sync(repo);

      expect(db.writes, <String>['a']);
    });

    test(
      'envoi refusé : le retour arrière ne relance pas ; un changement du '
      'serveur ou sync retente',
      () async {
        final local = await openLocal();
        final repo = open(local);
        await db.seed('a', 'ancien', at: _old);
        await write(local, 'a', 'récent');
        db.reject = true;
        db.onReject = () => echo(repo);

        await snapshot(repo);
        await snapshot(repo);
        expect(db.writes, <String>['a']);

        await db.seed('z', 'ailleurs', at: _old);
        await snapshot(repo);
        expect(db.writes, <String>['a', 'a']);

        await sync(repo);
        expect(db.writes, <String>['a', 'a', 'a']);

        db.reject = false;
        await sync(repo);
        await sync(repo);
        expect(db.writes, <String>['a', 'a', 'a', 'a']);
        expect((await db.read('a'))!['title'], 'récent');
      },
    );

    test('retour arrière reçu avant l\'échec : pas de boucle non plus', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);
      await write(local, 'a', 'récent');
      db
        ..reject = true
        ..reactBeforeFailing = true
        ..onReject = () => echo(repo);

      await snapshot(repo);
      expect(db.writes, <String>['a']);

      await db.seed('z', 'ailleurs', at: _old);
      await snapshot(repo);
      expect(db.writes, <String>['a', 'a']);
    });

    test('création refusée (absente du distant) : pas de boucle', () async {
      final local = await openLocal();
      final repo = open(local);
      await write(local, 'x', 'neuf');
      db.reject = true;
      db.onReject = () => echo(repo);

      await snapshot(repo);

      expect(db.writes, <String>['x']);
    });

    test('deux refus ne se relancent pas l\'un l\'autre', () async {
      final local = await openLocal();
      final repo = open(local);
      for (final id in <String>['a', 'b']) {
        await db.seed(id, 'ancien', at: _old);
      }
      await write(local, 'a', 'récent');
      db.reject = true;
      db.onReject = () => echo(repo);

      await snapshot(repo);
      await repo.save(const _Note(id: 'b', title: 'modifié'));
      await _settle(db);

      // a par la fusion, b par la sauvegarde puis par la fusion suivante.
      expect(db.writes, <String>['a', 'b', 'b']);
    });
  });

  group('jamais d\'après le cache ni par-dessus une écriture en attente', () {
    test('sync servi par le cache : rien n\'est envoyé', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);
      await write(local, 'a', 'récent');
      await write(local, 'x', 'neuf');
      db.fromCache = true;

      await sync(repo);

      expect(db.writes, isEmpty);
    });

    test(
      'écoute servie par le cache : rien, puis tout à l\'instantané du serveur',
      () async {
        final local = await openLocal();
        await db.seed('a', 'ancien', at: _old);
        await write(local, 'a', 'récent');
        await write(local, 'x', 'neuf');
        db.fromCache = true;

        open(local, autoListen: true);
        await _settle(db);
        expect(db.writes, isEmpty);

        db.fromCache = false;
        await db.seed('z', 'ailleurs', at: _old);
        await _settle(db);

        expect(db.writes, unorderedEquals(<String>['a', 'x']));
      },
    );

    test(
      'sync : un document qui porte une écriture en attente n\'est pas réécrit',
      () async {
        final local = await openLocal();
        final repo = open(local);
        await db.seed('a', 'en cours d\'envoi', at: _old);
        await db.seed('b', 'ancien', at: _old);
        await write(local, 'a', 'récent');
        await write(local, 'b', 'récent');
        db.pending.add('a');

        await sync(repo);

        expect(db.writes, <String>['b']);
      },
    );
  });

  group('stores enveloppes : la capacité est relayée', () {
    test('vue non propriétaire', () async {
      await resendsThrough(ZNonOwningLocalStore<_Note>(await openLocal()));
    });

    test('limité à un dossier : seules ses marques', () async {
      final hive = await openLocal();
      final folder = ZFolderScopedLocalStore<_Note>(
        inner: hive,
        folderId: 'f',
        folderIdOf: (n) => n.id!.split('-').first,
      );
      await write(hive, 'g-x', 'ailleurs');
      expect(await _marked(folder), isEmpty);

      await resendsThrough(folder, id: 'f-a');

      expect(await _marked(hive), <String>{'g-x'});
    });

    test('ouverture différée', () async {
      final scope = ValueNotifier<String?>('u1');
      addTearDown(scope.dispose);
      final store = ZDeferredScopedLocalStore<_Note>(
        kind: 'differe',
        scope: scope,
        open: (s) => openLocal('differe_$s'),
      );

      await resendsThrough(store);

      await write(store, 'b', 'non envoyée');
      expect(await _marked(store), <String>{'b'});
      scope.value = null;
      expect(await _marked(store), isEmpty);
    });

    test('autour d\'un store sans la capacité : aucune marque', () async {
      final hive = await openLocal();
      final plain = _PlainStore(hive);
      await write(hive, 'f-a', 'x');
      final scope = ValueNotifier<String?>('u2');
      addTearDown(scope.dispose);
      final wrappers = <ZUnsentWritesStore>[
        ZNonOwningLocalStore<_Note>(plain),
        ZFolderScopedLocalStore<_Note>(
          inner: plain,
          folderId: 'f',
          folderIdOf: (n) => n.id!.split('-').first,
        ),
        ZDeferredScopedLocalStore<_Note>(
          kind: 'sans',
          scope: scope,
          open: (_) async => plain,
        ),
      ];

      final mark = await _markOf(hive, 'f-a');
      for (final wrapper in wrappers) {
        expect(await _marked(wrapper), isEmpty);
        expect((await wrapper.confirmSent('f-a', mark)).isRight(), isTrue);
      }
      expect(await _marked(hive), <String>{'f-a'});
    });
  });

  group('la marque reste dans l\'enregistrement local', () {
    test(
      'absente de l\'entité relue (extra compris), de syncEntries et du '
      'document envoyé',
      () async {
        final box = await Hive.openBox<dynamic>('libre');
        final local = HiveZLocalStore<_Loose>(
          box: box,
          kind: 'note',
          fromMap: _Loose.fromMap,
          toMap: (n) => n.toMap(),
          clock: () => now,
        );
        final repo = ZOfflineFirstBoxRepository<_Loose>(
          local: local,
          firestore: db,
          resolver: resolver(),
          kind: 'note',
          decode: _Loose.fromMap,
          encode: (n) => n.toMap(),
          clock: () => now,
          autoListen: false,
        );
        addTearDown(repo.dispose);
        await db.seed('a', 'ancien', at: _old);
        const extra = <String, dynamic>{'title': 't'};

        db.reject = true;
        final saved = await repo.save(const _Loose(id: 'a', extra: extra));
        await _settle(db);
        // La marque est bien là : ce qui suit ne passe pas à vide.
        expect(_record('libre', 'a'), contains(_markKey));
        expect(saved.getOrElse(() => fail('save')).extra, extra);
        final entry = (await local.syncEntries())
            .getOrElse(() => fail('syncEntries'))
            .single;
        expect(entry.entity.extra, extra);
        expect(
          (await local.getById('a')).getOrElse(() => fail('getById')).extra,
          extra,
        );
        expect((await local.watchAll().first).single.extra, extra);

        db.reject = false;
        expect((await repo.sync()).isRight(), isTrue);
        await _settle(db);

        expect(db.sent, hasLength(2));
        for (final body in db.sent) {
          expect(body, isNot(contains(_markKey)));
        }
        expect(await db.read('a'), isNot(contains(_markKey)));
      },
    );

    test('la migration vers la box d\'un compte conserve les marques', () async {
      final source = await HiveZLocalStore.openBox<_Note>(
        kind: 'mig',
        fromMap: _Note.fromMap,
        toMap: (n) => n.toMap(),
        clock: () => now,
      );
      await write(source, 'a', 'hors ligne');
      await source.applyMerged(_entry('b', 'du serveur', _new));
      expect(await _marked(source), <String>{'a'});

      final report = await HiveZLocalStore.adoptUnscopedReport<_Note>(
        kind: 'mig',
        scope: 'u1',
        isMine: (_) => true,
        fromMap: _Note.fromMap,
        toMap: (n) => n.toMap(),
      );
      expect(report.getOrElse(() => fail('adopt')).moved, 2);

      final target = await HiveZLocalStore.openBox<_Note>(
        kind: 'mig',
        scope: 'u1',
        fromMap: _Note.fromMap,
        toMap: (n) => n.toMap(),
        clock: () => now,
      );
      expect(await _marked(target), <String>{'a'});

      await db.seed('a', 'ancien', at: _old);
      await db.seed('b', 'ancien', at: _old);
      await sync(open(target));

      expect(db.writes, <String>['a']);
      expect((await db.read('a'))!['title'], 'hors ligne');
    });
  });
}
