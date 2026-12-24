// Recherche sur le TEXTE AFFICHÉ (cadrage des correctifs du socle,
// 2026-12-22, correctif n° 2, volet A).
//
// Le défaut fermé ici : la recherche comparait la valeur BRUTE de chaque
// cellule. Chercher « oui » ne trouvait pas une cellule `true` affichée
// « Oui », et un choix se cherchait par sa clé technique, jamais par le
// libellé que l'utilisateur lit.
//
// Ce que ces gardes mesurent :
//   (moteur) `zMatchesSearch` / `zApplyListRequest` en `displayedText` :
//            « oui » trouve `true`, un choix se trouve par son libellé, une
//            colonne MASQUÉE reste cherchée ; en `rawValue`, rien de cela ;
//            sans résolveur, ou résolveur qui lève, repli sur le brut ;
//   (résolveur) `zListDisplayText` rend le texte de `formatRow` (monnaie
//            comprise), colonnes non rendues comprises ;
//   (contrôleur) un dépôt qui SERT la recherche reçoit la requête SANS terme
//            ni limite, et les lignes rendues sont celles du texte affiché.
//
// 🔴 Valeurs NON CONFONDABLES avec leurs libellés (`z9` ↔ « Lomé Port ») :
// une comparaison restée brute ne peut pas passer pour un libellé trouvé.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _choices = <ZFieldChoice>[
  ZFieldChoice(value: 'z9', label: 'Lomé Port'),
  ZFieldChoice(value: 'k2', label: 'Kara Centre'),
];

const _schema = <ZFieldSpec>[
  ZFieldSpec(name: 'nom', type: EditionFieldType.text, searchable: true),
  ZFieldSpec(name: 'actif', type: EditionFieldType.boolean),
  ZFieldSpec(name: 'zone', type: EditionFieldType.select, choices: _choices),
  ZFieldSpec(name: 'montant', type: EditionFieldType.number),
];

/// Politique de colonnes de l'écran : `zone` est MASQUÉE (exclue du rendu) et
/// `montant` est monétaire.
const _policy = ZColumnPolicy(
  forceExclude: <String>{'zone'},
  overrides: <String, ZColumnOverride>{
    'montant': ZColumnOverride(
      currency: ZCurrencyFormat(fallbackCode: 'XOF'),
    ),
  },
);

const _fr = ZListFormat(trueLabel: 'Oui', falseLabel: 'Non');

final ZListDisplayText _display =
    zListDisplayText(_schema, policy: _policy, formatting: _fr);

const _rows = <ZListRow>[
  ZListRow(
    id: 'a',
    cells: <String, Object?>{
      'nom': 'Alpha',
      'actif': true,
      'zone': 'z9',
      'montant': 1500,
    },
  ),
  ZListRow(
    id: 'b',
    cells: <String, Object?>{
      'nom': 'Bravo',
      'actif': false,
      'zone': 'k2',
      'montant': 20,
    },
  ),
];

List<String> _ids(Iterable<ZListRow> rows) => <String>[for (final r in rows) r.id];

List<String> _matching(
  String term, {
  ZSearchSubject subject = ZSearchSubject.displayedText,
  ZListDisplayText? displayText,
}) =>
    <String>[
      for (final row in _rows)
        if (zMatchesSearch(
          row,
          term,
          schema: _schema,
          scope: ZSearchScope.allColumns,
          subject: subject,
          displayText: displayText,
        ))
          row.id,
    ];

void main() {
  group('moteur — zMatchesSearch', () {
    test('displayedText : « oui » trouve `true`, « non » trouve `false`', () {
      expect(_matching('oui', displayText: _display), <String>['a']);
      expect(_matching('NON', displayText: _display), <String>['b']);
    });

    // Séquences d'échappement, jamais le caractère lui-même : à l'œil, rien ne
    // distingue un blanc insécable d'une espace.
    for (final (name, space) in <(String, String)>[
      ('U+00A0', '\u00A0'),
      ('U+202F', '\u202F'),
      ('U+2009', '\u2009'),
      ('U+0085', '\u0085'),
      ('U+3000', '\u3000'),
    ]) {
      test('displayedText : $name vaut l\'espace du clavier, des deux côtés',
          () {
        String grouped(ZFieldSpec field, ZListRow row) =>
            field.name == 'montant' ? '1${space}500${space}000' : '';
        String plain(ZFieldSpec field, ZListRow row) =>
            field.name == 'montant' ? '1 500 000' : '';
        expect(_matching('1 500 000', displayText: grouped), hasLength(2));
        expect(_matching('1${space}500', displayText: plain), hasLength(2),
            reason: 'un terme collé depuis la liste se trouve aussi');
        expect(_matching('1500', displayText: grouped), isEmpty,
            reason: 'un blanc reste un blanc : il n\'est pas supprimé');
      });
    }

    test('rawValue : un blanc insécable stocké n\'est PAS unifié', () {
      const row = ZListRow(
        id: 'n',
        cells: <String, Object?>{'nom': 'Lot\u00A07'},
      );
      bool matches(String term) =>
          zMatchesSearch(row, term, schema: _schema, displayText: _display);
      expect(matches('lot 7'), isFalse);
      expect(matches('lot\u00A07'), isTrue);
    });

    test('displayedText : un choix se trouve par son LIBELLÉ', () {
      expect(_matching('lome', displayText: _display), <String>['a']);
      expect(_matching('kara', displayText: _display), <String>['b']);
      expect(
        _matching('z9', displayText: _display),
        isEmpty,
        reason: 'la clé technique n\'est pas ce que l\'utilisateur lit',
      );
    });

    test('displayedText : une colonne MASQUÉE reste cherchée', () {
      // `zone` est exclue du rendu par la politique : son texte affiché est
      // pourtant celui qu'elle aurait, et elle reste dans le domaine.
      expect(
        deriveColumns(_schema, policy: _policy).map((c) => c.name),
        isNot(contains('zone')),
      );
      expect(_matching('centre', displayText: _display), <String>['b']);
    });

    test('rawValue (défaut) : rien de cela, la clé et `true` seulement', () {
      expect(
        _matching('oui', subject: ZSearchSubject.rawValue, displayText: _display),
        isEmpty,
      );
      expect(
        _matching('lome', subject: ZSearchSubject.rawValue, displayText: _display),
        isEmpty,
      );
      expect(
        _matching('z9', subject: ZSearchSubject.rawValue, displayText: _display),
        <String>['a'],
      );
      expect(
        zMatchesSearch(_rows.first, 'true',
            schema: _schema, scope: ZSearchScope.allColumns),
        isTrue,
        reason: 'paramètres omis = comportement historique',
      );
    });

    test('displayedText SANS résolveur : repli sur la valeur brute', () {
      expect(_matching('oui'), isEmpty);
      expect(_matching('z9'), <String>['a']);
    });

    test('résolveur qui LÈVE : repli sur le brut, aucune exception (AD-10)',
        () {
      String boom(ZFieldSpec field, ZListRow row) =>
          throw StateError('formateur en panne');
      expect(() => _matching('z9', displayText: boom), returnsNormally);
      expect(_matching('z9', displayText: boom), <String>['a']);
    });
  });

  group('moteur — zApplyListRequest', () {
    test('le sujet et le résolveur atteignent la recherche', () {
      final page = zApplyListRequest(
        _rows,
        const ZDataRequest(search: 'oui', searchScope: ZSearchScope.allColumns),
        schema: _schema,
        subject: ZSearchSubject.displayedText,
        displayText: _display,
      );
      expect(_ids(page.rows), <String>['a']);
      final raw = zApplyListRequest(
        _rows,
        const ZDataRequest(search: 'oui', searchScope: ZSearchScope.allColumns),
        schema: _schema,
        displayText: _display,
      );
      expect(raw.rows, isEmpty, reason: 'sujet par défaut : la valeur brute');
    });
  });

  group('résolveur — zListDisplayText', () {
    test('rend le texte de formatRow (monnaie comprise)', () {
      expect(_display(_schema[3], _rows.first), '1500 XOF');
      expect(_display(_schema[1], _rows.first), 'Oui');
      expect(_display(_schema[2], _rows.first), 'Lomé Port');
      // La monnaie se cherche donc par son code, comme elle se lit.
      expect(_matching('xof', displayText: _display), <String>['a', 'b']);
    });

    test('un champ inconnu du schéma reçoit le formateur de son type', () {
      const extra = ZFieldSpec(name: 'ouvert', type: EditionFieldType.boolean);
      const row = ZListRow(id: 'x', cells: <String, Object?>{'ouvert': true});
      expect(_display(extra, row), 'Oui');
    });
  });

  group('contrôleur — la source ne reçoit jamais le terme', () {
    test(
        'dépôt qui SERT la recherche : requête SANS terme ni limite, lignes '
        'du texte affiché', () async {
      final repo = _ServingRepo(_items);
      final controller = ZListController<_Item>(
        repository: repo,
        toRow: _toRow,
        schema: _schema,
        pageSize: 10,
        searchScope: ZSearchScope.allColumns,
        searchSubject: ZSearchSubject.displayedText,
        displayText: _display,
      );
      addTearDown(controller.dispose);
      addTearDown(repo.dispose);
      await pumpEventQueue();
      expect(repo.last.limit, 10, reason: 'sans terme : voie curseur');

      controller.setSearch('oui');
      await pumpEventQueue();

      expect(repo.last.search, isNull, reason: 'le terme ne part pas');
      expect(repo.last.limit, isNull, reason: 'jeu entier, cherché en mémoire');
      expect(repo.last.searchScope, ZSearchScope.allColumns);
      expect(_ids(_ready(controller)), <String>['a']);

      controller.setSearch('lome');
      await pumpEventQueue();
      expect(repo.last.search, isNull);
      expect(_ids(_ready(controller)), <String>['a']);

      controller.setSearch('');
      await pumpEventQueue();
      expect(repo.last.limit, 10, reason: 'terme effacé : retour au curseur');
      expect(_ids(_ready(controller)), <String>['a', 'b']);
    });

    test('rawValue (défaut) : le terme part, comportement historique',
        () async {
      final repo = _ServingRepo(_items);
      final controller = ZListController<_Item>(
        repository: repo,
        toRow: _toRow,
        schema: _schema,
        pageSize: 10,
        searchScope: ZSearchScope.allColumns,
        displayText: _display,
      );
      addTearDown(controller.dispose);
      addTearDown(repo.dispose);
      await pumpEventQueue();

      controller.setSearch('oui');
      await pumpEventQueue();

      expect(repo.last.search, 'oui');
      expect(repo.last.limit, 10);
      expect(controller.state.value, isA<ZListNoResults>());
    });

    test('displayedText SANS résolveur : repli complet sur le brut', () async {
      final repo = _ServingRepo(_items);
      final controller = ZListController<_Item>(
        repository: repo,
        toRow: _toRow,
        schema: _schema,
        pageSize: 10,
        searchScope: ZSearchScope.allColumns,
        searchSubject: ZSearchSubject.displayedText,
      );
      addTearDown(controller.dispose);
      addTearDown(repo.dispose);
      await pumpEventQueue();

      controller.setSearch('z9');
      await pumpEventQueue();

      expect(repo.last.search, 'z9');
      expect(_ids(_ready(controller)), <String>['a']);
    });
  });
}

List<ZListRow> _ready(ZListController<_Item> controller) {
  final state = controller.state.value;
  expect(state, isA<ZListReady>(), reason: 'état : $state');
  return (state as ZListReady).rows;
}

class _Item extends ZEntity {
  const _Item(this._id, this.nom, this.actif, this.zone, this.montant);
  final String _id;
  final String nom;
  final bool actif;
  final String zone;
  final num montant;

  @override
  String? get id => _id;
}

const _items = <_Item>[
  _Item('a', 'Alpha', true, 'z9', 1500),
  _Item('b', 'Bravo', false, 'k2', 20),
];

ZListRow _toRow(_Item it) => ZListRow(
      id: it.id!,
      cells: <String, Object?>{
        'nom': it.nom,
        'actif': it.actif,
        'zone': it.zone,
        'montant': it.montant,
      },
    );

/// Dépôt qui **sert** la recherche (aucun `ZDelegatesSearch`) : il applique
/// tout ce que la requête porte — terme compris, sur la valeur BRUTE — et
/// trace les requêtes reçues.
class _ServingRepo implements ZRepository<_Item> {
  _ServingRepo(this._data);

  final List<_Item> _data;
  final List<ZDataRequest> requests = <ZDataRequest>[];
  final StreamController<List<_Item>> _changes =
      StreamController<List<_Item>>.broadcast();

  ZDataRequest get last => requests.last;

  @override
  Future<ZResult<List<_Item>>> getAll({ZDataRequest? request}) async {
    final req = request ?? const ZDataRequest();
    requests.add(req);
    final page = zApplyListRequest(
      <ZListRow>[for (final it in _data) _toRow(it)],
      req,
      schema: _schema,
    );
    final byId = <String, _Item>{for (final it in _data) it.id!: it};
    return Right(<_Item>[for (final r in page.rows) byId[r.id]!]);
  }

  @override
  Stream<List<_Item>> watchAll() => _changes.stream;

  @override
  Stream<List<_Item>> watch(ZDataRequest request) => _changes.stream;

  @override
  Future<ZResult<_Item>> getById(String id) async =>
      Left(ZNotFoundFailure('absent', id: id));

  @override
  Future<ZResult<_Item>> save(_Item item, {String? collectionId}) async =>
      Right(item);

  @override
  Future<ZResult<Unit>> softDelete(String id) async => const Right(unit);

  @override
  Future<ZResult<Unit>> restore(String id) async => const Right(unit);

  @override
  Future<ZResult<int>> count({ZDataRequest? request}) async =>
      Right(_data.length);

  @override
  void dispose() => unawaited(_changes.close());
}
