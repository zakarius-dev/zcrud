// Recherche sur le TEXTE AFFICHÉ et formats de cellule, côté écran assemblé
// (cadrage des correctifs du socle, 2026-12-22, correctif n° 2).
//
// Ce que ces gardes mesurent :
//   (politique) `ZListQueryPolicy.searchSubject` : défaut `rawValue`,
//       `legacySearch()` passe au texte affiché ; le réglage entre dans
//       `==`, `hashCode`, `declaresNothing` et `copyWith` ;
//   (voie items) sous `legacySearch()`, taper « oui » ne laisse que les lignes
//       vraies, un choix se trouve par son libellé, une colonne MASQUÉE reste
//       cherchée ;
//   (voie dépôt) idem, et un dépôt qui SERT la recherche ne reçoit PAS le
//       terme (il pré-filtrerait sur la valeur brute) ;
//   (non-régression) sans déclaration, la recherche compare la valeur brute
//       et le terme part à la source, comme avant ;
//   (seams) un changement des seams d'affichage PENDANT une recherche relit
//       le listing : les lignes retenues suivent le texte peint ;
//   (réévaluation) un libellé de choix renommé relit aussi ; onglet et
//       corbeille compris ; une reconstruction ordinaire ne relit RIEN ;
//   (tuile) la tuile par défaut peint `formatRow` : une colonne monétaire
//       déclarée s'y voit.
//
// Assertions sur ce qui est RENDU et sur les requêtes réellement reçues par
// le dépôt, jamais sur la seule déclaration.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

import 'support/fixtures.dart';

class _Lot extends ZEntity {
  const _Lot({
    required this.id,
    required this.nom,
    required this.actif,
    required this.zone,
    required this.montant,
  });

  @override
  final String? id;
  final String nom;
  final bool actif;
  final String zone;
  final num montant;
}

// 🔴 Clés de choix NON CONFONDABLES avec leurs libellés (`z9` ↔ « Lomé
// Port ») : une recherche restée brute ne peut pas passer pour un libellé
// trouvé.
const _choices = <ZFieldChoice>[
  ZFieldChoice(value: 'z9', label: 'Lomé Port'),
  ZFieldChoice(value: 'k2', label: 'Kara Centre'),
];

const _specs = <ZFieldSpec>[
  ZFieldSpec(name: 'nom', type: EditionFieldType.text, searchable: true),
  ZFieldSpec(name: 'actif', type: EditionFieldType.boolean),
  ZFieldSpec(name: 'zone', type: EditionFieldType.select, choices: _choices),
  ZFieldSpec(name: 'montant', type: EditionFieldType.number),
];

Map<String, Object?> _cells(_Lot lot) => <String, Object?>{
      'nom': lot.nom,
      'actif': lot.actif,
      'zone': lot.zone,
      'montant': lot.montant,
    };

const _seed = <_Lot>[
  _Lot(id: 'a', nom: 'Alpha', actif: true, zone: 'z9', montant: 1500),
  _Lot(id: 'b', nom: 'Bravo', actif: false, zone: 'k2', montant: 20),
];

/// Libellés de booléen français posés par l'application (`ZcrudScope.labels`) :
/// l'arbre de test ne monte pas de delegate `fr` pour `MaterialApp`, et c'est
/// la voie de surcharge que la liste lit (clés `yes` / `no`).
final ZcrudLabels _fr = ZcrudLabels(const <String, String>{
  'yes': 'Oui',
  'no': 'Non',
});

/// `zone` MASQUÉE à l'écran ; `montant` monétaire.
const _columns = ZColumnPolicy(
  forceExclude: <String>{'zone'},
  overrides: <String, ZColumnOverride>{
    'montant': ZColumnOverride(currency: ZCurrencyFormat(fallbackCode: 'XOF')),
  },
);

/// Dépôt qui **sert** la recherche (aucun `ZDelegatesSearch`) : il applique le
/// terme qu'il reçoit, sur la valeur BRUTE, et trace ses requêtes.
class _ServingLotRepo implements ZRepository<_Lot> {
  _ServingLotRepo(this._data);

  final List<_Lot> _data;
  final List<ZDataRequest> requests = <ZDataRequest>[];
  final StreamController<List<_Lot>> _changes =
      StreamController<List<_Lot>>.broadcast();

  ZDataRequest get last => requests.last;

  @override
  Future<ZResult<List<_Lot>>> getAll({ZDataRequest? request}) async {
    final req = request ?? const ZDataRequest();
    requests.add(req);
    final page = zApplyListRequest(
      <ZListRow>[
        for (final lot in _data) ZListRow(id: lot.id!, cells: _cells(lot)),
      ],
      req,
      schema: _specs,
    );
    final byId = <String, _Lot>{for (final lot in _data) lot.id!: lot};
    return Right(<_Lot>[for (final r in page.rows) byId[r.id]!]);
  }

  @override
  Stream<List<_Lot>> watchAll() => _seeded(_data);

  @override
  Stream<List<_Lot>> watch(ZDataRequest request) =>
      _seeded(_data);

  /// Contrat du port : la première émission de chaque abonnement est l'état
  /// courant. Sans cette semence, l'écran prendrait la première mutation pour
  /// elle et ne se relirait pas.
  Stream<List<_Lot>> _seeded(List<_Lot> seed) =>
      Stream<List<_Lot>>.multi((out) {
        out.add(seed);
        final sub = _changes.stream.listen(out.add);
        out.onCancel = sub.cancel;
      });

  @override
  Future<ZResult<_Lot>> getById(String id) async =>
      Left(ZNotFoundFailure('absent', id: id));

  @override
  Future<ZResult<_Lot>> save(_Lot item, {String? collectionId}) async =>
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

ZCrudScreen<_Lot> _screen(
  ZCrudSource<_Lot> source, {
  ZListQueryPolicy query = const ZListQueryPolicy(),
  List<ZFieldSpec> listFields = _specs,
  ZColumnPolicy columnPolicy = _columns,
  List<ZListTab>? tabs,
}) =>
    ZCrudScreen<_Lot>(
      title: 'Lots',
      source: source,
      listFields: listFields,
      cellsOf: _cells,
      columnPolicy: columnPolicy,
      query: query,
      tabs: tabs,
    );

/// Le schéma, RECONSTRUIT à chaque appel comme le ferait un `build` : mêmes
/// textes, instances neuves, et une valeur par défaut sans égalité de valeur —
/// deux champs entiers n'y sont donc jamais égaux. [port] renomme un choix.
List<ZFieldSpec> _specsNeuves({String port = 'Lomé Port'}) => <ZFieldSpec>[
      ZFieldSpec(
        name: 'nom',
        type: EditionFieldType.text,
        searchable: true,
        defaultValue: <String>['neuf'],
      ),
      const ZFieldSpec(name: 'actif', type: EditionFieldType.boolean),
      ZFieldSpec(
        name: 'zone',
        type: EditionFieldType.select,
        choices: <ZFieldChoice>[
          ZFieldChoice(value: 'z9', label: port),
          const ZFieldChoice(value: 'k2', label: 'Kara Centre'),
        ],
      ),
      const ZFieldSpec(name: 'montant', type: EditionFieldType.number),
    ];

/// La politique de colonnes, égale à [_columns] mais jamais identique.
ZColumnPolicy _columnsNeuves() => ZColumnPolicy(
      forceExclude: <String>{'zone'},
      overrides: <String, ZColumnOverride>{
        'montant': const ZColumnOverride(
          currency: ZCurrencyFormat(fallbackCode: 'XOF'),
        ),
      },
    );

/// Monte [screen] sous un scope permissif, avec des libellés éventuels. Même
/// arbre à chaque appel : un second appel met à jour l'écran sans le recréer.
Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  ZcrudLabels? labels,
}) async {
  tester.view.physicalSize = const Size(1600, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: ZcrudScope(
        acl: const ZAllowAllAcl(),
        labels: labels,
        child: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Titres des tuiles rendues, dans l'ordre.
List<String> _rendered(WidgetTester tester) => <String>[
      for (final tile in tester.widgetList<ListTile>(find.byType(ListTile)))
        (tile.title! as Text).data!,
    ];

void main() {
  group('politique — searchSubject', () {
    test('défaut `rawValue` ; legacySearch() compare le texte affiché', () {
      expect(const ZListQueryPolicy().searchSubject, ZSearchSubject.rawValue);
      expect(
        ZListQueryPolicy.sortedBy('nom').searchSubject,
        ZSearchSubject.rawValue,
      );
      const legacy = ZListQueryPolicy.legacySearch();
      expect(legacy.searchSubject, ZSearchSubject.displayedText);
      expect(legacy.searchScope, ZSearchScope.allColumns);
      expect(legacy.searchFolding, ZSearchFolding.diacriticsAndSpaces);
    });

    test('le réglage entre dans ==, hashCode, declaresNothing et copyWith', () {
      const raw = ZListQueryPolicy();
      const shown = ZListQueryPolicy(
        searchSubject: ZSearchSubject.displayedText,
      );
      expect(shown, isNot(equals(raw)));
      expect(shown.hashCode, isNot(equals(raw.hashCode)));
      expect(raw.declaresNothing, isTrue);
      expect(shown.declaresNothing, isFalse);
      expect(
        raw.copyWith(searchSubject: ZSearchSubject.displayedText),
        equals(shown),
      );
      expect(
        shown.copyWith(pageSize: 20).searchSubject,
        ZSearchSubject.displayedText,
        reason: 'copyWith conserve le sujet qu\'on ne touche pas',
      );
    });
  });

  group('voie items — legacySearch()', () {
    testWidgets('« oui » ne laisse que les lignes vraies', (tester) async {
      await _pump(
        tester,
        _screen(
          const ZCrudSource<_Lot>.items(_seed),
          query: const ZListQueryPolicy.legacySearch(),
        ),
        labels: _fr,
      );
      expect(_rendered(tester), <String>['Alpha', 'Bravo']);

      await searchInAppBar(tester, 'oui');
      expect(_rendered(tester), <String>['Alpha']);

      await searchInAppBar(tester, 'non');
      expect(_rendered(tester), <String>['Bravo']);
    });

    testWidgets(
        'un choix se trouve par son libellé, colonne MASQUÉE comprise',
        (tester) async {
      await _pump(
        tester,
        _screen(
          const ZCrudSource<_Lot>.items(_seed),
          query: const ZListQueryPolicy.legacySearch(),
        ),
      );
      // `zone` n'est pas peinte (politique de colonnes) mais reste cherchée.
      expect(find.textContaining('Lomé'), findsNothing);
      await searchInAppBar(tester, 'lome port');
      expect(_rendered(tester), <String>['Alpha']);
      await searchInAppBar(tester, 'z9');
      expect(_rendered(tester), isEmpty, reason: 'la clé n\'est pas affichée');
    });

    testWidgets('sans déclaration : valeur brute, comme avant', (tester) async {
      await _pump(
        tester,
        _screen(
          const ZCrudSource<_Lot>.items(_seed),
          query: const ZListQueryPolicy(searchScope: ZSearchScope.allColumns),
        ),
        labels: _fr,
      );
      await searchInAppBar(tester, 'oui');
      expect(_rendered(tester), isEmpty);
      await searchInAppBar(tester, 'z9');
      expect(_rendered(tester), <String>['Alpha']);
    });
  });

  group('voie dépôt — legacySearch()', () {
    testWidgets(
        '« oui » ne laisse que les lignes vraies, et le dépôt ne reçoit pas '
        'le terme', (tester) async {
      final repo = _ServingLotRepo(_seed);
      addTearDown(repo.dispose);
      await _pump(
        tester,
        _screen(
          ZCrudSource<_Lot>.repository(repo),
          query: const ZListQueryPolicy.legacySearch(),
        ),
        labels: _fr,
      );
      expect(_rendered(tester), <String>['Alpha', 'Bravo']);

      await searchInAppBar(tester, 'oui');
      expect(_rendered(tester), <String>['Alpha']);
      expect(repo.last.search, isNull, reason: 'terme évalué en mémoire');
      expect(repo.last.searchScope, ZSearchScope.allColumns);

      await searchInAppBar(tester, 'lome');
      expect(_rendered(tester), <String>['Alpha']);
      expect(repo.last.search, isNull);
    });

    testWidgets('sans déclaration : le terme part, valeur brute',
        (tester) async {
      final repo = _ServingLotRepo(_seed);
      addTearDown(repo.dispose);
      await _pump(
        tester,
        _screen(
          ZCrudSource<_Lot>.repository(repo),
          query: const ZListQueryPolicy(searchScope: ZSearchScope.allColumns),
        ),
        labels: _fr,
      );
      await searchInAppBar(tester, 'oui');
      expect(_rendered(tester), isEmpty);
      expect(repo.last.search, 'oui');
    });

    testWidgets(
        'seams changés PENDANT la recherche : le listing est relu sur le '
        'nouveau texte affiché', (tester) async {
      final repo = _ServingLotRepo(_seed);
      addTearDown(repo.dispose);
      final screen = _screen(
        ZCrudSource<_Lot>.repository(repo),
        query: const ZListQueryPolicy.legacySearch(),
      );
      await _pump(tester, screen, labels: _fr);
      await searchInAppBar(tester, 'oui');
      expect(_rendered(tester), <String>['Alpha']);

      // L'application renomme le libellé `yes` : la cellule peint désormais
      // « Vrai », et « oui » ne la décrit plus.
      await _pump(
        tester,
        screen,
        labels: ZcrudLabels(const <String, String>{'yes': 'Vrai', 'no': 'Non'}),
      );
      expect(
        _rendered(tester),
        isEmpty,
        reason: 'lignes retenues sur le texte affiché COURANT',
      );

      await searchInAppBar(tester, 'vrai');
      expect(_rendered(tester), <String>['Alpha']);
    });
  });

  group('réévaluation de la recherche affichée', () {
    final vrai = ZcrudLabels(const <String, String>{'yes': 'Vrai', 'no': 'Non'});

    testWidgets('un libellé de CHOIX renommé relit le listing', (tester) async {
      final repo = _ServingLotRepo(_seed);
      addTearDown(repo.dispose);
      Widget screen(String port) => _screen(
            ZCrudSource<_Lot>.repository(repo),
            query: const ZListQueryPolicy.legacySearch(),
            listFields: _specsNeuves(port: port),
          );
      await _pump(tester, screen('Lomé Port'));
      await searchInAppBar(tester, 'lome');
      expect(_rendered(tester), <String>['Alpha']);
      await _pump(tester, screen('Terminal Sud'));
      expect(_rendered(tester), isEmpty);
      await searchInAppBar(tester, 'terminal');
      expect(_rendered(tester), <String>['Alpha']);
    });

    testWidgets('une reconstruction ORDINAIRE ne relit rien : politique et '
        'schéma égaux mais non identiques', (tester) async {
      final repo = _ServingLotRepo(_seed);
      addTearDown(repo.dispose);
      Widget screen() => _screen(
            ZCrudSource<_Lot>.repository(repo),
            query: const ZListQueryPolicy.legacySearch(),
            listFields: _specsNeuves(),
            columnPolicy: _columnsNeuves(),
          );
      await _pump(tester, screen());
      await searchInAppBar(tester, 'lome');
      final reads = repo.requests.length;
      for (var i = 0; i < 3; i++) {
        await _pump(tester, screen());
      }
      expect(repo.requests, hasLength(reads));
      expect(_rendered(tester), <String>['Alpha']);
    });

    testWidgets('recherche sur la valeur BRUTE : un libellé renommé ne relit '
        'rien', (tester) async {
      final repo = _ServingLotRepo(_seed);
      addTearDown(repo.dispose);
      final screen = _screen(ZCrudSource<_Lot>.repository(repo));
      await _pump(tester, screen, labels: _fr);
      await searchInAppBar(tester, 'alpha');
      final reads = repo.requests.length;
      await _pump(tester, screen, labels: vrai);
      expect(repo.requests, hasLength(reads));
      expect(_rendered(tester), <String>['Alpha']);
    });

    testWidgets('l\'onglet qui porte la recherche est relu, et lui seul', (
      tester,
    ) async {
      final repo = _ServingLotRepo(_seed);
      addTearDown(repo.dispose);
      const port = ZFilter('zone', ZFilterOp.eq, 'z9');
      const centre = ZFilter('zone', ZFilterOp.eq, 'k2');
      final screen = _screen(
        ZCrudSource<_Lot>.repository(repo),
        query: const ZListQueryPolicy.legacySearch(),
        tabs: const <ZListTab>[
          ZListTab(labelKey: 'Port', baseFilters: <ZFilter>[port]),
          ZListTab(labelKey: 'Centre', baseFilters: <ZFilter>[centre]),
        ],
      );
      await _pump(tester, screen, labels: _fr);
      for (final tab in <String>['Centre', 'Port']) {
        await tester.tap(find.widgetWithText(Tab, tab));
        await tester.pumpAndSettle();
      }
      await searchInAppBar(tester, 'oui');
      expect(_rendered(tester), <String>['Alpha']);
      int reads(ZFilter f) =>
          repo.requests.where((r) => r.filters.contains(f)).length;
      final centreReads = reads(centre);
      await _pump(tester, screen, labels: vrai);
      expect(_rendered(tester), isEmpty);
      expect(reads(centre), centreReads);
    });

    testWidgets('la corbeille qui porte la recherche est relue', (
      tester,
    ) async {
      final repo = _ServingLotRepo(_seed);
      addTearDown(repo.dispose);
      final screen = _screen(
        ZCrudSource<_Lot>.repository(repo),
        query: const ZListQueryPolicy.legacySearch(),
      );
      await _pump(tester, screen, labels: _fr);
      await openTrashView(tester);
      await searchInAppBar(tester, 'oui');
      expect(_rendered(tester), <String>['Alpha']);
      await _pump(tester, screen, labels: vrai);
      expect(repo.last.deletedScope, ZDeletedScope.deletedOnly);
      expect(_rendered(tester), isEmpty);
    });
  });

  group('tuile par défaut — formatRow', () {
    testWidgets('le TITRE passe lui aussi par le format recevant la ligne', (
      tester,
    ) async {
      await _pump(
        tester,
        _screen(
          const ZCrudSource<_Lot>.items(_seed),
          columnPolicy: ZColumnPolicy(
            overrides: <String, ZColumnOverride>{
              'nom': ZColumnOverride(
                formatWithRow: (raw, row) => '$raw/${row['zone']}',
              ),
            },
          ),
        ),
      );
      expect(_rendered(tester), <String>['Alpha/z9', 'Bravo/k2']);
    });

    testWidgets('une colonne monétaire déclarée se voit dans la tuile',
        (tester) async {
      await _pump(tester, _screen(const ZCrudSource<_Lot>.items(_seed)));
      expect(find.textContaining('1500 XOF'), findsOneWidget);
      expect(find.textContaining('20 XOF'), findsOneWidget);
    });
  });
}
