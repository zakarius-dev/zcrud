// Gardes de la demande COMPOSÉE, de la requête AFFICHÉE et de la semence
// TARDIVE de `ZListController`.
//
//   * `setQuery` : recherche, filtres et tri changent ensemble pour UNE lecture
//     et UN ré-abonnement — les deux se comptent, une lecture seule ne dirait
//     rien d'une écoute déplacée trois fois ;
//   * `displayedRequest` : la requête à laquelle répondent les lignes en place,
//     qui change avec la RÉPONSE et reste égale à elle-même sous une mutation,
//     un rafraîchissement, une page suivante ;
//   * une semence arrivée APRÈS la réponse, et qui en diffère, porte une
//     mutation que rien d'autre n'annoncera : une relecture, une seule. Égale à
//     la réponse, ou incomparable, elle ne coûte rien.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _schema = <ZFieldSpec>[
  ZFieldSpec(name: 'name', type: EditionFieldType.text, searchable: true),
  ZFieldSpec(name: 'cat', type: EditionFieldType.text),
];

// SANS égalité de valeur, à dessein : la comparaison d'une semence ne peut pas
// reposer sur celle de l'entité.
class _Item implements ZEntity {
  _Item(this.id, this.name, this.cat);
  @override
  final String id;
  final String name;
  final String cat;
  @override
  bool get isEphemeral => false;
}

ZListRow _toRow(_Item it) => ZListRow(
      id: it.id,
      cells: <String, Object?>{'name': it.name, 'cat': it.cat},
    );

const _catA = ZFilter('cat', ZFilterOp.eq, 'A');
const _notX = ZFilter('name', ZFilterOp.neq, 'x');
const _asc = ZSort('name');
const _desc = ZSort('name', ZSortDirection.desc);

/// Dépôt dont la lecture et l'écoute répondent à la MÊME requête, avec des
/// entités neuves à chaque réponse. La semence peut être RETENUE.
class _Repo implements ZRepository<_Item> {
  _Repo({this.lateSeed = false, this.hold = false});

  final bool lateSeed;
  bool hold;
  final Map<String, (String, String)> items = <String, (String, String)>{
    'a1': ('Alpha', 'A'),
    'a2': ('Alfred', 'A'),
    'a3': ('Amédée', 'A'),
    'b1': ('Beta', 'B'),
  };

  final List<ZDataRequest> reads = <ZDataRequest>[];
  final List<ZDataRequest> watches = <ZDataRequest>[];
  final List<StreamController<List<_Item>>> _out =
      <StreamController<List<_Item>>>[];
  final List<Completer<void>> _held = <Completer<void>>[];

  List<_Item> _answer(ZDataRequest request) => <_Item>[
        for (final row in zApplyListRequest(
          <ZListRow>[
            for (final MapEntry(:key, :value) in items.entries)
              _toRow(_Item(key, value.$1, value.$2)),
          ],
          request,
          schema: _schema,
        ).rows)
          _Item(row.id, row.cells['name']! as String,
              row.cells['cat']! as String),
      ];

  /// Émet l'état courant dans le i-ᵉ flux : la semence, ou une mutation.
  void emit(int i) => _out[i].add(_answer(watches[i]));

  void release() => _held.removeAt(0).complete();

  @override
  Stream<List<_Item>> watch(ZDataRequest request) {
    final index = watches.length;
    watches.add(request);
    final out = StreamController<List<_Item>>(
      onListen: () {
        if (!lateSeed) emit(index);
      },
    );
    _out.add(out);
    return out.stream;
  }

  @override
  Stream<List<_Item>> watchAll() => watch(const ZDataRequest());

  @override
  Future<ZResult<List<_Item>>> getAll({ZDataRequest? request}) async {
    final asked = request ?? const ZDataRequest();
    reads.add(asked);
    if (hold) {
      final gate = Completer<void>();
      _held.add(gate);
      await gate.future;
    }
    return Right(_answer(asked));
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _DelegatingRepo extends _Repo with ZDelegatesSearch<_Item> {
  _DelegatingRepo({super.lateSeed});
}

ZListController<_Item> _controller(
  _Repo repo, {
  ZListPaginationMode mode = ZListPaginationMode.backendCursor,
  ZListMutationScope mutationScope = ZListMutationScope.query,
  int? pageSize,
  bool Function(_Item)? itemFilter,
}) {
  final controller = ZListController<_Item>(
    repository: repo,
    toRow: _toRow,
    schema: _schema,
    mode: mode,
    pageSize: pageSize,
    baseFilters: const <ZFilter>[_catA],
    itemFilter: itemFilter,
    mutationScope: mutationScope,
  );
  addTearDown(controller.dispose);
  return controller;
}

List<String> _ids(ZListController<_Item> controller) => <String>[
      for (final row in (controller.state.value as ZListReady).rows) row.id,
    ];

void main() {
  group('setQuery', () {
    test('recherche, filtres et tri ensemble : UNE lecture, UN ré-abonnement',
        () async {
      final repo = _Repo();
      // Paginé par la source : la recherche ET les filtres déplacent chacun
      // l'écoute. Séparés, ils l'ouvriraient deux fois.
      final controller = _controller(repo, pageSize: 2);
      await pumpEventQueue();
      expect((repo.reads.length, repo.watches.length), (1, 1));

      controller.setQuery(
        search: 'al',
        filters: const <ZFilter>[_notX],
        sorts: const <ZSort>[_desc],
      );
      await pumpEventQueue();

      expect((repo.reads.length, repo.watches.length), (2, 2));
      expect(repo.reads.last.search, 'al');
      expect(repo.reads.last.filters, <ZFilter>[_catA, _notX]);
      expect(repo.reads.last.sorts, <ZSort>[_desc]);
      expect(controller.sorts, <ZSort>[_desc]);
      expect(_ids(controller), <String>['a1', 'a2']);
    });

    test('un argument omis ne change rien ; une valeur vide efface', () async {
      final repo = _Repo();
      final controller = _controller(repo)
        ..setQuery(
          search: 'al',
          filters: const <ZFilter>[_notX],
          sorts: const <ZSort>[_desc],
        );
      await pumpEventQueue();

      controller.setQuery(search: '');
      await pumpEventQueue();
      expect(repo.reads.last.search, '');
      expect(repo.reads.last.filters, <ZFilter>[_catA, _notX]);
      expect(repo.reads.last.sorts, <ZSort>[_desc]);

      controller.setQuery(filters: const <ZFilter>[], sorts: const <ZSort>[]);
      await pumpEventQueue();
      expect(repo.reads.last.filters, <ZFilter>[_catA]);
      expect(repo.reads.last.sorts, isEmpty);

      final before = repo.reads.length;
      controller.setQuery();
      await pumpEventQueue();
      expect(repo.reads, hasLength(before), reason: 'rien n\'est demandé');
    });

    test('le tri seul, sur un jeu déjà lu, ne relit pas', () async {
      final repo = _Repo();
      final controller =
          _controller(repo, mode: ZListPaginationMode.inMemory);
      await pumpEventQueue();
      controller.setQuery(sorts: const <ZSort>[_desc]);
      expect(_ids(controller), <String>['a3', 'a1', 'a2']);
      await pumpEventQueue();
      expect((repo.reads.length, repo.watches.length), (1, 1));
    });

    test('les filtres sont copiés : modifier la liste après coup ne change '
        'rien', () async {
      final repo = _Repo();
      final controller = _controller(repo);
      final values = <String>['Alpha'];
      final filters = <ZFilter>[ZFilter('name', ZFilterOp.isIn, values)];
      controller.setQuery(filters: filters);
      await pumpEventQueue();
      values.add('Alfred');
      filters.clear();
      await controller.refresh();
      expect(_ids(controller), <String>['a1']);
    });
  });

  group('autoStart: false', () {
    test('naît au repos ; la première demande est la première lecture, et la '
        'seule écoute', () async {
      final repo = _Repo();
      final controller = ZListController<_Item>(
        repository: repo,
        toRow: _toRow,
        schema: _schema,
        pageSize: 2,
        mutationScope: ZListMutationScope.query,
        autoStart: false,
      );
      addTearDown(controller.dispose);
      await pumpEventQueue();
      expect((repo.reads.length, repo.watches.length), (0, 0));
      expect(controller.state.value, isA<ZListLoading>());

      controller.setQuery(
        search: 'al',
        filters: const <ZFilter>[_notX],
        sorts: const <ZSort>[_desc],
      );
      await pumpEventQueue();
      expect((repo.reads.length, repo.watches.length), (1, 1));
      expect(repo.reads.single.search, 'al');
      expect(_ids(controller), <String>['a1', 'a2']);

      repo.emit(0);
      await pumpEventQueue();
      expect(repo.reads, hasLength(2), reason: 'l\'écoute est vivante');
    });
  });

  group('displayedRequest', () {
    test('null avant la première réponse, puis suit la RÉPONSE et non la '
        'demande', () async {
      final repo = _Repo(hold: true);
      final controller = _controller(repo);
      expect(controller.displayedRequest, isNull);
      repo.release();
      await pumpEventQueue();
      final first = controller.displayedRequest!;
      expect(first.filters, <ZFilter>[_catA]);

      controller.setSearch('al');
      await pumpEventQueue();
      expect(controller.displayedRequest, first,
          reason: 'les lignes en place répondent encore à la requête d\'avant');

      late ZDataRequest? seenByListener;
      controller.state.addListener(
        () => seenByListener = controller.displayedRequest,
      );
      repo.release();
      await pumpEventQueue();
      expect(controller.displayedRequest!.search, 'al');
      expect(seenByListener!.search, 'al',
          reason: 'à jour AVANT la notification des lignes');
    });

    for (final mode in ZListPaginationMode.values) {
      test('${mode.name} : égale sous mutation, refresh() et page suivante ; '
          'différente après chaque mutateur', () async {
        final repo = _Repo();
        final controller = _controller(repo, mode: mode, pageSize: 2);
        await pumpEventQueue();
        final first = controller.displayedRequest!;

        repo.items['a1'] = ('Zoé', 'A');
        repo.emit(0);
        await pumpEventQueue();
        await controller.refresh();
        await controller.loadMore();
        expect(_ids(controller), hasLength(3), reason: 'page suivante chargée');
        expect(controller.displayedRequest, first);

        final seen = <ZDataRequest>{first};
        for (final change in <void Function()>[
          () => controller.setSort(const <ZSort>[_asc]),
          () => controller.setFilters(const <ZFilter>[_notX]),
          () => controller.setSearch('al'),
        ]) {
          change();
          await pumpEventQueue();
          expect(seen.add(controller.displayedRequest!), isTrue);
        }
      });
    }

    test('un terme effacé et un terme jamais saisi sont la même demande',
        () async {
      final controller = _controller(_Repo());
      await pumpEventQueue();
      final first = controller.displayedRequest;
      controller.setSearch('  ');
      await pumpEventQueue();
      expect(controller.displayedRequest, first);
    });
  });

  group('semence arrivée APRÈS la réponse', () {
    for (final (label, mode) in <(String, ZListPaginationMode)>[
      ('voie curseur', ZListPaginationMode.backendCursor),
      ('voie mémoire', ZListPaginationMode.inMemory),
    ]) {
      for (final (change, mutate) in <(String, void Function(_Repo))>[
        ('modification', (repo) => repo.items['a1'] = ('Zoé', 'A')),
        ('création', (repo) => repo.items['a4'] = ('Zoé', 'A')),
        ('suppression', (repo) => repo.items.remove('a1')),
      ]) {
        test('$label, $change entre les deux : UNE relecture, et l\'écran '
            'montre la mutation', () async {
          final repo = _Repo(lateSeed: true);
          final controller = _controller(repo, mode: mode);
          await pumpEventQueue();
          expect(repo.reads, hasLength(1));

          mutate(repo);
          repo.emit(0);
          await pumpEventQueue();

          expect(repo.reads, hasLength(2));
          expect(
            <Object?>[
              for (final row in (controller.state.value as ZListReady).rows)
                row.cells['name'],
            ],
            <String>[for (final it in repo._answer(repo.reads.last)) it.name],
          );
        });
      }

      test('$label, rien entre les deux : aucune relecture ; la mutation '
          'suivante en vaut une', () async {
        final repo = _Repo(lateSeed: true);
        final controller = _controller(
          repo,
          mode: mode,
          // Un post-filtre d'écran s'applique aux deux côtés de la comparaison.
          itemFilter: mode == ZListPaginationMode.inMemory
              ? (it) => it.id != 'a2'
              : null,
        );
        await pumpEventQueue();
        repo.emit(0);
        await pumpEventQueue();
        expect(repo.reads, hasLength(1));

        repo.items['a1'] = ('Zoé', 'A');
        repo.emit(0);
        await pumpEventQueue();
        expect(repo.reads, hasLength(2));
        expect(controller.state.value, isA<ZListReady>());
      });
    }

    test('terme effacé : la semence de l\'écoute revenue se compare encore',
        () async {
      final repo = _Repo(lateSeed: true);
      final controller = _controller(repo)..setSearch('al');
      await pumpEventQueue();
      controller.setSearch('');
      await pumpEventQueue();
      final before = repo.reads.length;
      repo.items['a1'] = ('Zoé', 'A');
      repo.emit(repo.watches.length - 1);
      await pumpEventQueue();
      expect(repo.reads, hasLength(before + 1));
    });

    test('INCOMPARABLE, aucune relecture : recherche servie par la source, '
        'écoute de la collection', () async {
      final searched = _Repo(lateSeed: true);
      _controller(searched).setSearch('alp');
      await pumpEventQueue();
      expect(searched.reads.last.search, 'alp');
      final before = searched.reads.length;
      searched.emit(searched.watches.length - 1);
      await pumpEventQueue();
      expect(searched.reads, hasLength(before));

      final collection = _Repo(lateSeed: true);
      _controller(collection, mutationScope: ZListMutationScope.collection);
      await pumpEventQueue();
      collection.emit(0);
      await pumpEventQueue();
      expect(collection.reads, hasLength(1));
    });

    test('une recherche DÉLÉGUÉE au socle ne coûte pas de relecture',
        () async {
      final repo = _DelegatingRepo(lateSeed: true);
      final controller = _controller(repo)..setSearch('alp');
      await pumpEventQueue();
      final before = repo.reads.length;
      repo.emit(repo.watches.length - 1);
      await pumpEventQueue();
      expect(repo.reads, hasLength(before));
      expect(_ids(controller), <String>['a1']);
    });
  });
}
