// Le moteur en mémoire du socle ORDONNE les booléens : `false` avant `true` en
// ordre croissant, l'inverse en décroissant, et une valeur absente reste
// classée (dernière en croissant), jamais retranchée.
//
// Sans cette règle, un `bool` n'étant pas `Comparable`, toutes les lignes
// étaient « égales » et le tri d'une colonne booléenne rendait l'ordre
// d'entrée : un tri sans effet visible.
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _schema = <ZFieldSpec>[
  ZFieldSpec(name: 'actif', type: EditionFieldType.boolean),
];

/// Ordre d'entrée volontairement DÉSORDONNÉ : `true` d'abord, de sorte que
/// « rendre l'ordre d'entrée » ne puisse pas passer pour un tri croissant.
const _rows = <ZListRow>[
  ZListRow(id: 'v1', cells: <String, Object?>{'actif': true}),
  ZListRow(id: 'n', cells: <String, Object?>{'actif': null}),
  ZListRow(id: 'f1', cells: <String, Object?>{'actif': false}),
  ZListRow(id: 'v2', cells: <String, Object?>{'actif': true}),
  ZListRow(id: 'f2', cells: <String, Object?>{'actif': false}),
];

List<String> _idsSortedBy(ZSort sort) => zApplyListRequest(
      _rows,
      ZDataRequest(sorts: <ZSort>[sort]),
      schema: _schema,
    ).rows.map((row) => row.id).toList();

void main() {
  test('croissant : false, puis true, puis la valeur absente (stable)', () {
    expect(
      _idsSortedBy(const ZSort('actif')),
      <String>['f1', 'f2', 'v1', 'v2', 'n'],
    );
  });

  test('décroissant : la valeur absente, puis true, puis false (stable)', () {
    expect(
      _idsSortedBy(const ZSort('actif', ZSortDirection.desc)),
      <String>['n', 'v1', 'v2', 'f1', 'f2'],
    );
  });

  test('le curseur suit le même ordre : la page suivante reprend après '
      'l\'ancre booléenne', () {
    final first = zApplyListRequest(
      _rows,
      const ZDataRequest(sorts: <ZSort>[ZSort('actif')], limit: 2),
      schema: _schema,
    );
    expect(first.rows.map((r) => r.id), <String>['f1', 'f2']);
    final next = zApplyListRequest(
      _rows,
      ZDataRequest(
        sorts: const <ZSort>[ZSort('actif')],
        limit: 2,
        startAfter: first.nextCursor,
      ),
      schema: _schema,
    );
    expect(next.rows.map((r) => r.id), <String>['v1', 'v2']);
  });

  test('les filtres d\'ordre restent sans prise sur un booléen', () {
    // Contre-témoin : la règle est réservée au tri. Un `lt` sur un booléen
    // n'est toujours pas évaluable et ne retient rien.
    final page = zApplyListRequest(
      _rows,
      const ZDataRequest(
        filters: <ZFilter>[ZFilter('actif', ZFilterOp.lt, true)],
      ),
      schema: _schema,
    );
    expect(page.rows, isEmpty);
  });
}
