// Ex æquo du moteur en mémoire (`zApplyListRequest`).
//
// Le tri les gardait dans l'ordre d'ENTRÉE quand le saut curseur les départage
// par `id` : dès que ces deux ordres diffèrent, une page perdait ou répétait
// des lignes. Les `id` sont donc ici en ordre INVERSE de l'entrée, sur un
// booléen — la colonne où presque tout est ex æquo.
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _schema = <ZFieldSpec>[
  ZFieldSpec(name: 'actif', type: EditionFieldType.boolean),
];

const _rows = <ZListRow>[
  ZListRow(id: 'e', cells: <String, Object?>{'actif': true}),
  ZListRow(id: 'd', cells: <String, Object?>{'actif': false}),
  ZListRow(id: 'c', cells: <String, Object?>{'actif': true}),
  ZListRow(id: 'b', cells: <String, Object?>{'actif': true}),
  ZListRow(id: 'a', cells: <String, Object?>{'actif': true}),
];

List<String> _ids(ZListPage page) => <String>[for (final r in page.rows) r.id];

void main() {
  for (final direction in ZSortDirection.values) {
    test('${direction.name} : les pages couvrent le jeu, sans perte ni doublon',
        () {
      final request =
          ZDataRequest(sorts: <ZSort>[ZSort('actif', direction)], limit: 2);
      final pages = <List<String>>[];
      ZCursor? cursor;
      do {
        final page = zApplyListRequest(
          _rows,
          request.copyWith(startAfter: cursor),
          schema: _schema,
        );
        pages.add(_ids(page));
        cursor = page.nextCursor;
      } while (cursor != null && pages.length < 10);

      expect(
        pages,
        direction == ZSortDirection.asc
            ? <List<String>>[
                <String>['d', 'a'],
                <String>['b', 'c'],
                <String>['e'],
              ]
            : <List<String>>[
                <String>['a', 'b'],
                <String>['c', 'e'],
                <String>['d'],
              ],
      );
    });
  }

  test('hors pagination : stabilité, l\'ordre d\'entrée des ex æquo est gardé',
      () {
    final page = zApplyListRequest(
      _rows,
      const ZDataRequest(sorts: <ZSort>[ZSort('actif')]),
      schema: _schema,
    );
    expect(_ids(page), <String>['d', 'e', 'c', 'b', 'a']);
  });

  test('sans clé de tri : la pagination garde l\'ordre d\'entrée', () {
    final first = zApplyListRequest(
      _rows,
      const ZDataRequest(limit: 3),
      schema: _schema,
    );
    final second = zApplyListRequest(
      _rows,
      ZDataRequest(limit: 3, startAfter: first.nextCursor),
      schema: _schema,
    );
    expect(<String>[..._ids(first), ..._ids(second)],
        <String>['e', 'd', 'c', 'b', 'a']);
  });
}
