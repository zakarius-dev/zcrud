// Renvoi par `ZOfflineFirstBoxRepository` des écritures non parvenues.
//
// Backend : `fake_cloud_firestore` enveloppé d'un enregistreur (il compte les
// `set` du dépôt, les refuse à la demande, sert des instantanés « cache » ou
// « en attente ») + `HiveZLocalStore` réel. Tout passe par le câblage public
// (`sync()`, écoute, `handleCloudSnapshot`).
//
// Les scénarios de boucle plafonnent les réactions simulées (`_maxReactions`) :
// une boucle y rougit par assertion au lieu de figer la suite.
import 'dart:async';
import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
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

typedef _Docs = List<MapEntry<String, Map<String, dynamic>>>;

const int _maxReactions = 20;

/// Firestore enregistreur.
class _Firestore extends FakeFirebaseFirestore {
  /// `id` de chaque `set` demandé par le dépôt, refusé ou non.
  final List<String> writes = <String>[];

  /// `set` dont l'issue n'est pas encore rendue au dépôt.
  int inFlight = 0;

  bool reject = false;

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
    db.inFlight++;
    try {
      await _apply(data, options);
    } finally {
      db.inFlight--;
    }
  }

  Future<void> _apply(Map<String, dynamic> data, SetOptions? options) async {
    if (db.reject) {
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

void main() {
  late Directory tmp;
  late _Firestore db;
  var boxSeq = 0;

  setUp(() {
    tmp = Directory.systemTemp.createTempSync('offline_first_resend_test');
    Hive.init(tmp.path);
    db = _Firestore();
  });

  tearDown(() async {
    await Hive.close();
    if (tmp.existsSync()) tmp.deleteSync(recursive: true);
  });

  Future<HiveZLocalStore<_Note>> openLocal() async => HiveZLocalStore<_Note>(
    box: await Hive.openBox<dynamic>('resend_${boxSeq++}'),
    kind: 'note',
    fromMap: _Note.fromMap,
    toMap: (n) => n.toMap(),
  );

  ZOfflineFirstBoxRepository<_Note> open(
    HiveZLocalStore<_Note> local, {
    bool autoListen = false,
    String? userId,
    Map<String, dynamic> Function(_Note)? encode,
  }) {
    final repo = ZOfflineFirstBoxRepository<_Note>(
      local: local,
      firestore: db,
      resolver: ZFirestorePathResolver(<String, ZFirestorePathRule>{
        'note': const ZFirestorePathRule.flatTopLevel(collection: 'notes'),
      }),
      kind: 'note',
      decode: _Note.fromMap,
      encode: encode ?? (n) => n.toMap(),
      userId: userId,
      autoListen: autoListen,
    );
    addTearDown(repo.dispose);
    return repo;
  }

  /// Un instantané confirmé par le serveur, tel que l'écoute le reçoit.
  Future<void> echo(ZOfflineFirstBoxRepository<_Note> repo) async =>
      repo.handleCloudSnapshot(await db.view(), hasPendingWrites: false);

  /// Le même, suivi de l'attente des envois.
  Future<void> snapshot(ZOfflineFirstBoxRepository<_Note> repo) async {
    await echo(repo);
    await _settle(db);
  }

  Future<void> sync(ZOfflineFirstBoxRepository<_Note> repo) async {
    expect((await repo.sync()).isRight(), isTrue);
    await _settle(db);
  }

  group('renvoi d\'une version locale plus récente', () {
    test('une modification dont l\'envoi a échoué part au sync suivant', () async {
      final repo = open(await openLocal());
      await db.seed('a', 'ancien', at: _old);

      db.reject = true; // l'envoi de la sauvegarde échoue
      expect(
        (await repo.save(const _Note(id: 'a', title: 'modifié'))).isRight(),
        isTrue,
      );
      await _settle(db);
      expect((await db.read('a'))!['title'], 'ancien');

      db.reject = false;
      await sync(repo);

      expect((await db.read('a'))!['title'], 'modifié');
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

      db.reject = false;
      await sync(repo);

      expect((await db.read('a'))!['is_deleted'], isTrue);
    });

    test('l\'écoute renvoie aussi, avec la date locale telle quelle', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);
      await local.applyMerged(_entry('a', 'récent', _new));

      await snapshot(repo);

      final doc = (await db.read('a'))!;
      expect(doc['title'], 'récent');
      expect(doc['updated_at'], _new.toIso8601String());
      expect(db.writes, <String>['a']);
    });

    test('la purge abandonnée propage son tombstone au sync suivant', () async {
      final repo = open(await openLocal());
      await db.seed('a', 'vivant', at: _old);
      await sync(repo);

      db.reject = true;
      expect((await repo.purgeLocalPropagatingTombstone('a')).isRight(), isTrue);
      await _settle(db);

      db.reject = false;
      await sync(repo);

      expect((await db.read('a'))!['is_deleted'], isTrue);
    });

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
        await local.applyMerged(_entry(id, 'récent', _new));
      }

      await sync(repo);
      await snapshot(repo);

      expect(db.writes, <String>['mien']);
    });

    test(
      'un distant sans updated_at est le plus ancien ; deux dates absentes : rien',
      () async {
        final local = await openLocal();
        final repo = open(local);
        await db.seed('datee', 'distant');
        await db.seed('sans', 'distant');
        await local.applyMerged(_entry('datee', 'local', _new));
        await local.applyMerged(_entry('sans', 'local', null));

        await sync(repo);

        expect(db.writes, <String>['datee']);
      },
    );

    test('un document distant illisible n\'est pas réécrit', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.server().doc('a').set(<String, dynamic>{
        'id': 'a',
        'updated_at': _old.toIso8601String(),
        'is_deleted': false,
      });
      await local.applyMerged(_entry('a', 'local', _new));

      await sync(repo);
      await snapshot(repo);

      expect(db.writes, isEmpty);
    });
  });

  group('aucune boucle', () {
    test('aller-retour complet par l\'écoute : un seul envoi', () async {
      final local = await openLocal();
      await db.seed('a', 'ancien', at: _old);
      await local.applyMerged(_entry('a', 'récent', _new));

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
      await local.applyMerged(_entry('a', 'récent', _new));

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
        await local.applyMerged(_entry(form.key, 'local', _new));
      }

      await sync(repo);
      await snapshot(repo);

      expect(db.writes, isEmpty);
    });

    test(
      'serveur qui réécrit updated_at : un seul envoi depuis l\'écoute',
      () async {
        final local = await openLocal();
        await db.seed('a', 'ancien', at: _old);
        await local.applyMerged(_entry('a', 'récent', _new));
        // Une fonction serveur convertit la date en `Timestamp` tronqué à la
        // milliseconde : le local redevient « plus récent » à chaque écho.
        db.onAccept = (id) => db.server().doc(id).set(<String, dynamic>{
          'updated_at': Timestamp.fromMillisecondsSinceEpoch(
            _new.millisecondsSinceEpoch,
          ),
        }, SetOptions(merge: true));

        final repo = open(local, autoListen: true);
        await _settle(db);
        expect(db.writes, <String>['a']);

        // `sync()` est un appel explicite : il renvoie, une fois.
        await sync(repo);
        expect(db.writes, <String>['a', 'a']);
      },
    );

    test(
      'envoi refusé : le retour arrière ne relance pas ; un changement du '
      'serveur ou sync retente',
      () async {
        final local = await openLocal();
        final repo = open(local);
        await db.seed('a', 'ancien', at: _old);
        await local.applyMerged(_entry('a', 'récent', _new));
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
        expect(db.writes, <String>['a', 'a', 'a', 'a']);
        expect((await db.read('a'))!['title'], 'récent');
      },
    );

    test('retour arrière reçu avant l\'échec : pas de boucle non plus', () async {
      final local = await openLocal();
      final repo = open(local);
      await db.seed('a', 'ancien', at: _old);
      await local.applyMerged(_entry('a', 'récent', _new));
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
      await local.applyMerged(_entry('x', 'neuf', _new));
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
      await local.applyMerged(_entry('a', 'récent', _new));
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
      await local.applyMerged(_entry('a', 'récent', _new));
      await local.applyMerged(_entry('x', 'neuf', _new));
      db.fromCache = true;

      await sync(repo);

      expect(db.writes, isEmpty);
    });

    test(
      'écoute servie par le cache : rien, puis tout à l\'instantané du serveur',
      () async {
        final local = await openLocal();
        await db.seed('a', 'ancien', at: _old);
        await local.applyMerged(_entry('a', 'récent', _new));
        await local.applyMerged(_entry('x', 'neuf', _new));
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
        // Suppression en cours d'envoi : l'horodatage serveur se lit `null`.
        await db.server().doc('a').set(<String, dynamic>{
          'id': 'a',
          'title': 'supprimé',
          'updated_at': null,
          'is_deleted': true,
        });
        await db.seed('b', 'ancien', at: _old);
        await local.applyMerged(_entry('a', 'vivant', _new));
        await local.applyMerged(_entry('b', 'récent', _new));
        db.pending.add('a');

        await sync(repo);

        expect(db.writes, <String>['b']);
      },
    );
  });
}
