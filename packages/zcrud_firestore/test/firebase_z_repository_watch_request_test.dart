// `FirebaseZRepositoryImpl.watch(request)` est un flux BORNÉ à sa requête.
//
// C'est ce flux qu'écoute un listing du socle pour savoir qu'il doit se relire
// (portée `ZListMutationScope.query`) : écouter la requête de la liste plutôt
// que la collection entière n'a de valeur que si l'adaptateur traduit bien la
// requête du flux. Ces gardes tiennent :
//   * le flux ne rend que les documents du filtre ET de la portée de
//     suppression demandés ;
//   * un écouteur filtré n'émet pas quand un document HORS filtre est écrit, et
//     émet quand un document ENTRE dans le filtre.
//
// Réserve sur la seconde garde : elle repose sur le dédoublonnage par contenu
// du double `fake_cloud_firestore` (version verrouillée 4.3.0) — un écouteur
// dont le résultat ne change pas ne ré-émet pas. Un contre-témoin sans filtre,
// soumis aux mêmes écritures, prouve que son silence n'est pas celui d'un
// double muet ; et la garde rougit quand le flux perd sa requête (mutation du
// site de construction de la requête du flux).
import 'package:fake_cloud_firestore/fake_cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_firestore/zcrud_firestore.dart';

class _Note extends ZEntity {
  const _Note({this.id, required this.title, required this.cat});

  @override
  final String? id;
  final String title;
  final String cat;

  static _Note fromMap(Map<String, dynamic> map) => _Note(
        id: map['id'] as String?,
        title: map['title'] as String,
        cat: map['cat'] as String,
      );

  Map<String, dynamic> toMap() => <String, dynamic>{
        if (id != null) 'id': id,
        'title': title,
        'cat': cat,
      };
}

const String _kPath = 'notes';
const _catA = ZFilter('cat', ZFilterOp.eq, 'A');

FirebaseZRepositoryImpl<_Note> _repo(FakeFirebaseFirestore fs) =>
    FirebaseZRepositoryImpl<_Note>(
      firestore: fs,
      collectionPath: _kPath,
      kind: 'note',
      fromMap: _Note.fromMap,
      toMap: (n) => n.toMap(),
    );

/// Écrit un document BRUT (contourne l'encodeur), portée de suppression
/// explicite — exactement la forme qu'écrit l'adaptateur.
Future<void> _put(
  FakeFirebaseFirestore fs,
  String id, {
  required String cat,
  bool isDeleted = false,
}) =>
    fs.collection(_kPath).doc(id).set(<String, dynamic>{
      'id': id,
      'title': 'note $id',
      'cat': cat,
      'is_deleted': isDeleted,
    });

List<String> _ids(List<_Note> notes) =>
    <String>[for (final n in notes) n.id!]..sort();

/// Laisse passer les émissions asynchrones du double.
Future<void> _settle() =>
    Future<void>.delayed(const Duration(milliseconds: 20));

void main() {
  test('watch(request) ne rend que les documents du filtre et de la portée',
      () async {
    final fs = FakeFirebaseFirestore();
    await _put(fs, 'a1', cat: 'A');
    await _put(fs, 'a2', cat: 'A');
    await _put(fs, 'b1', cat: 'B');
    await _put(fs, 'ad', cat: 'A', isDeleted: true);
    await _put(fs, 'bd', cat: 'B', isDeleted: true);
    final repo = _repo(fs);
    addTearDown(repo.dispose);

    final alive =
        await repo.watch(const ZDataRequest(filters: <ZFilter>[_catA])).first;
    expect(_ids(alive), <String>['a1', 'a2'],
        reason: 'ni la catégorie B, ni les supprimés');

    final trash = await repo
        .watch(
          const ZDataRequest(
            filters: <ZFilter>[_catA],
            deletedScope: ZDeletedScope.deletedOnly,
          ),
        )
        .first;
    expect(_ids(trash), <String>['ad'],
        reason: 'les supprimés de la catégorie A, et eux seuls');
  });

  test(
      'un écouteur filtré n\'émet pas pour une écriture hors filtre, et émet '
      'quand un document entre dans le filtre', () async {
    final fs = FakeFirebaseFirestore();
    await _put(fs, 'a1', cat: 'A');
    await _put(fs, 'b1', cat: 'B');
    final repo = _repo(fs);
    addTearDown(repo.dispose);

    final events = <List<_Note>>[];
    final sub = repo
        .watch(const ZDataRequest(filters: <ZFilter>[_catA]))
        .listen(events.add);
    addTearDown(sub.cancel);
    // CONTRE-TÉMOIN : le même flux SANS filtre, sur les mêmes écritures. S'il
    // n'émettait pas lui non plus, le silence de l'écouteur filtré ne
    // prouverait rien (un double qui n'émettrait jamais passerait la garde).
    final unfiltered = <List<_Note>>[];
    final witness = repo.watch(const ZDataRequest()).listen(unfiltered.add);
    addTearDown(witness.cancel);
    await _settle();
    expect(events, hasLength(1), reason: 'état courant à l\'abonnement');
    expect(_ids(events.single), <String>['a1']);
    expect(unfiltered, hasLength(1));

    // Écritures HORS du filtre : un nouveau document B, un B modifié.
    await _put(fs, 'b2', cat: 'B');
    await fs.collection(_kPath).doc('b1').update(<String, dynamic>{
      'title': 'note b1 modifiée',
    });
    await _settle();
    expect(unfiltered.length, greaterThan(1),
        reason: 'contre-témoin : sans filtre, ces écritures sont signalées');
    expect(events, hasLength(1),
        reason: 'une écriture hors du filtre ne doit rien signaler');

    // Un document ENTRE dans le filtre par une modification.
    await fs.collection(_kPath).doc('b1').update(<String, dynamic>{
      'cat': 'A',
    });
    await _settle();
    expect(events, hasLength(2),
        reason: 'un document qui entre dans le filtre doit être signalé');
    expect(_ids(events.last), <String>['a1', 'b1']);
  });
}
