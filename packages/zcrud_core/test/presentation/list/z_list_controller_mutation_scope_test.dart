// Gardes du SIGNAL DE MUTATION de `ZListController` (`ZListMutationScope`).
//
// Le contrôleur écoute un flux du dépôt pour savoir qu'il doit se relire. Ces
// gardes tiennent ce qu'il écoute, et à quel prix :
//   * portée `query` : `watch(requête de première lecture)`, JAMAIS `watchAll`
//     — la requête porte le socle de filtres, ni curseur ni terme de recherche,
//     tri et limite en voie curseur, ni l'un ni l'autre en voie mémoire ;
//   * portées `collection` et `none`, et `watchMutations: true` seul = `query` ;
//   * la SEMENCE de chaque abonnement (l'état courant, promis par le port)
//     n'est pas une mutation : aucune relecture, à l'ouverture comme après un
//     déplacement de l'écoute ;
//   * ré-abonnement SANS TROU au changement de filtres (le nouveau flux est
//     écouté avant que l'ancien ne soit annulé) ; une recherche élargit
//     l'écoute au jeu filtré à son ouverture, puis plus à chaque frappe ;
//   * fusion SANS minuterie : cinq signaux reçus pendant une lecture en vol ne
//     produisent qu'UNE relecture, au retour de celle-ci ;
//   * une erreur du flux est absorbée, l'état affiché conservé ; l'écoute
//     perdue (erreur, fin, `watch` qui lève) est rouverte au prochain
//     rafraîchissement ou changement de requête ;
//   * `dispose()` annule l'écoute en cours.
//
// Angle mort des doubles ordinaires : ils rendent le même flux pour `watch` et
// `watchAll` et ignorent la requête — une suite entièrement verte n'y voit pas
// le bornage. Le dépôt ESPION ci-dessous compte les souscriptions, mémorise
// chaque requête, rend un flux distinct par appel et SÈME l'état courant à
// chaque abonnement, comme les adaptateurs réels.
import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart';

const _schema = <ZFieldSpec>[
  ZFieldSpec(name: 'name', type: EditionFieldType.text, searchable: true),
  ZFieldSpec(name: 'cat', type: EditionFieldType.text),
];

class _Item implements ZEntity {
  const _Item(this._id, this.name, this.cat);
  final String _id;
  final String name;
  final String cat;
  @override
  String? get id => _id;
  @override
  bool get isEphemeral => false;
}

ZListRow _toRow(_Item it) => ZListRow(
      id: it.id!,
      cells: <String, Object?>{'name': it.name, 'cat': it.cat},
    );

const _seed = <_Item>[
  _Item('a1', 'Alpha', 'A'),
  _Item('a2', 'Alfred', 'A'),
  _Item('a3', 'Amédée', 'A'),
  _Item('b1', 'Beta', 'B'),
];

const _catA = ZFilter('cat', ZFilterOp.eq, 'A');
const _byName = ZSort('name');

/// Dépôt ESPION : compte les souscriptions, mémorise les requêtes reçues par
/// `watch` et `getAll`, rend un flux DISTINCT par appel (comme un adaptateur
/// réel) et journalise l'ordre des ouvertures et annulations d'écoute.
///
/// [hold] retient chaque `getAll` jusqu'à [release] : c'est ce qui rend une
/// lecture « en vol » observable.
class _SpyRepo implements ZRepository<_Item> {
  _SpyRepo({this.hold = false});

  final bool hold;
  final List<_Item> items = List<_Item>.of(_seed);

  int watchAllCalls = 0;
  final List<ZDataRequest> watchRequests = <ZDataRequest>[];
  final List<ZDataRequest> getAllRequests = <ZDataRequest>[];

  /// Journal ordonné : `watch#i:listen`, `watch#i:cancel`, `watchAll#i:…`.
  final List<String> log = <String>[];

  final List<StreamController<List<_Item>>> _watch =
      <StreamController<List<_Item>>>[];
  final List<StreamController<List<_Item>>> _watchAll =
      <StreamController<List<_Item>>>[];
  final Map<int, Completer<ZResult<List<_Item>>>> _held =
      <int, Completer<ZResult<List<_Item>>>>{};

  /// `true` : tout `watch` / `watchAll` LÈVE au lieu de rendre un flux.
  bool throwOnWatch = false;

  StreamController<List<_Item>> _journaled(String name) {
    late final StreamController<List<_Item>> controller;
    return controller = StreamController<List<_Item>>(
      onListen: () {
        log.add('$name:listen');
        controller.add(List<_Item>.of(items)); // semence : l'état courant
      },
      onCancel: () => log.add('$name:cancel'),
    );
  }

  @override
  Stream<List<_Item>> watch(ZDataRequest request) {
    if (throwOnWatch) throw StateError('watch hors contrat');
    final controller = _journaled('watch#${watchRequests.length}');
    watchRequests.add(request);
    _watch.add(controller);
    return controller.stream;
  }

  @override
  Stream<List<_Item>> watchAll() {
    if (throwOnWatch) throw StateError('watchAll hors contrat');
    final controller = _journaled('watchAll#$watchAllCalls');
    watchAllCalls++;
    _watchAll.add(controller);
    return controller.stream;
  }

  /// Pousse un signal dans le flux rendu par le i-ᵉ `watch`.
  void signal(int i) => _watch[i].add(const <_Item>[]);

  /// Pousse un signal dans le flux rendu par le i-ᵉ `watchAll`.
  void signalAll(int i) => _watchAll[i].add(const <_Item>[]);

  /// Pousse une ERREUR dans le flux rendu par le i-ᵉ `watch`.
  void fail(int i) => _watch[i].addError(StateError('flux en panne'));

  /// TERMINE le flux rendu par le i-ᵉ `watch`.
  void end(int i) => unawaited(_watch[i].close());

  List<_Item> _answer(ZDataRequest request) {
    final rows = <ZListRow>[for (final it in items) _toRow(it)];
    final page = zApplyListRequest(rows, request, schema: _schema);
    final byId = <String, _Item>{for (final it in items) it.id!: it};
    return <_Item>[for (final r in page.rows) byId[r.id]!];
  }

  /// Libère la i-ᵉ lecture retenue.
  void release(int i) =>
      _held.remove(i)!.complete(Right(_answer(getAllRequests[i])));

  @override
  Future<ZResult<List<_Item>>> getAll({ZDataRequest? request}) {
    final req = request ?? const ZDataRequest();
    final index = getAllRequests.length;
    getAllRequests.add(req);
    if (!hold) return Future.value(Right(_answer(req)));
    final completer = Completer<ZResult<List<_Item>>>();
    _held[index] = completer;
    return completer.future;
  }

  @override
  Future<ZResult<_Item>> getById(String id) async =>
      Left(ZNotFoundFailure('n/a', id: id));
  @override
  Future<ZResult<_Item>> save(_Item item, {String? collectionId}) async =>
      Right(item);
  @override
  Future<ZResult<Unit>> softDelete(String id) async => const Right(unit);
  @override
  Future<ZResult<Unit>> restore(String id) async => const Right(unit);
  @override
  Future<ZResult<int>> count({ZDataRequest? request}) async =>
      Right(items.length);
  @override
  void dispose() {}
}

/// Le même espion, déclarant DÉLÉGUER la recherche au socle (le cas d'une
/// source documentaire) : une recherche y fait passer la LECTURE en mémoire.
class _DelegatingSpyRepo extends _SpyRepo with ZDelegatesSearch<_Item> {}

ZListController<_Item> _controller(
  _SpyRepo repo, {
  int? pageSize,
  ZListPaginationMode mode = ZListPaginationMode.backendCursor,
  List<ZFilter> baseFilters = const <ZFilter>[_catA],
  List<ZSort> initialSorts = const <ZSort>[],
  bool watchMutations = false,
  ZListMutationScope? mutationScope = ZListMutationScope.query,
  bool Function(_Item)? itemFilter,
  List<ZFilterGroup> baseFilterGroups = const <ZFilterGroup>[],
}) {
  final controller = ZListController<_Item>(
    repository: repo,
    toRow: _toRow,
    schema: _schema,
    pageSize: pageSize,
    mode: mode,
    baseFilters: baseFilters,
    initialSorts: initialSorts,
    watchMutations: watchMutations,
    mutationScope: mutationScope,
    itemFilter: itemFilter,
    baseFilterGroups: baseFilterGroups,
  );
  addTearDown(controller.dispose);
  return controller;
}

void main() {
  group('portée query — ce que le listing écoute', () {
    test('watch reçoit le socle de filtres ; watchAll n\'est jamais appelé',
        () async {
      final repo = _SpyRepo();
      final controller = _controller(repo);
      await pumpEventQueue();

      expect(repo.watchAllCalls, 0,
          reason: 'la portée bornée ne doit JAMAIS écouter la collection');
      expect(repo.watchRequests, hasLength(1));
      expect(repo.watchRequests.single.filters, <ZFilter>[_catA],
          reason: 'le signal doit porter le socle de filtres de la liste');
      expect(repo.watchRequests.single.deletedScope, ZDeletedScope.aliveOnly);
      expect(repo.log, <String>['watch#0:listen']);
      expect(controller.state.value, isA<ZListReady>());

      // Un filtre demandé s'ajoute au socle, dans le même ordre que la lecture.
      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();
      expect(repo.watchAllCalls, 0);
      expect(repo.watchRequests.last.filters, <ZFilter>[
        _catA,
        const ZFilter('name', ZFilterOp.eq, 'x'),
      ]);
    });

    test('voie curseur : la requête du signal EST celle de la première '
        'lecture — tri et limite compris, sans curseur', () async {
      final repo = _SpyRepo();
      final controller = _controller(
        repo,
        pageSize: 2,
        initialSorts: const <ZSort>[_byName],
      );
      await pumpEventQueue();

      final first = repo.getAllRequests.first;
      expect(first.limit, 2);
      expect(repo.watchRequests.single, first,
          reason: 'même filtres, même tri, même limite que la première page');

      // Une page suivante ne déplace pas l'écoute.
      await controller.loadMore();
      await pumpEventQueue();

      expect(repo.getAllRequests.any((r) => r.startAfter != null), isTrue,
          reason: 'la page suivante a bien été lue');
      expect(repo.watchRequests, hasLength(1),
          reason: 'le curseur ne rouvre pas une écoute');
      expect(repo.watchRequests.single.startAfter, isNull);
    });

    test('voie curseur : un tri servi par la source DÉPLACE l\'écoute sur la '
        'nouvelle première page', () async {
      final repo = _SpyRepo();
      final controller = _controller(
        repo,
        pageSize: 2,
        initialSorts: const <ZSort>[_byName],
      );
      await pumpEventQueue();

      const desc = ZSort('name', ZSortDirection.desc);
      controller.setSort(const <ZSort>[desc]);
      await pumpEventQueue();

      expect(repo.watchRequests, hasLength(2));
      expect(repo.watchRequests.last.sorts, const <ZSort>[desc]);
      expect(repo.watchRequests.last, repo.getAllRequests.last,
          reason: 'l\'écoute suit la première page RÉELLEMENT lue');
      expect(repo.log, contains('watch#0:cancel'));
    });

    test('post-filtre ou disjonction : le jeu est lu entier, l\'écoute porte '
        'les filtres sans tri ni limite', () async {
      const group = ZFilterGroup.any(<ZFilter>[
        ZFilter('name', ZFilterOp.eq, 'Alpha'),
        ZFilter('name', ZFilterOp.isNull),
      ]);
      final byPredicate = _SpyRepo();
      _controller(
        byPredicate,
        pageSize: 2,
        initialSorts: const <ZSort>[_byName],
        itemFilter: (item) => item.name != 'Alpha',
      );
      final byGroup = _SpyRepo();
      _controller(
        byGroup,
        pageSize: 2,
        initialSorts: const <ZSort>[_byName],
        baseFilterGroups: const <ZFilterGroup>[group],
      );
      await pumpEventQueue();

      for (final repo in <_SpyRepo>[byPredicate, byGroup]) {
        final watched = repo.watchRequests.single;
        expect(watched.filters, <ZFilter>[_catA]);
        expect(watched.sorts, isEmpty);
        expect(watched.limit, isNull);
        expect(watched, repo.getAllRequests.single,
            reason: 'on écoute ce qu\'on lit');
      }
      expect(byGroup.watchRequests.single.filterGroups,
          const <ZFilterGroup>[group],
          reason: 'la disjonction voyage : une source qui la sert borne mieux');
    });

    test('voie mémoire : le signal écoute les filtres, sans tri ni limite ; '
        'un tri ne déplace pas l\'écoute', () async {
      final repo = _SpyRepo();
      final controller = _controller(
        repo,
        pageSize: 2,
        mode: ZListPaginationMode.inMemory,
        initialSorts: const <ZSort>[_byName],
      );
      await pumpEventQueue();

      final watched = repo.watchRequests.single;
      expect(watched.filters, <ZFilter>[_catA]);
      expect(watched.sorts, isEmpty,
          reason: 'la voie mémoire lit le jeu sans tri : elle écoute de même');
      expect(watched.limit, isNull,
          reason: 'la voie mémoire lit le jeu entier : elle écoute de même');
      expect(watched, repo.getAllRequests.first,
          reason: 'c\'est la requête que la voie mémoire envoie à la source');

      controller.setSort(const <ZSort>[ZSort('name', ZSortDirection.desc)]);
      await pumpEventQueue();
      expect(repo.watchRequests, hasLength(1),
          reason: 'un tri ordonné en mémoire ne change rien à la source');
    });
  });

  group('résolution de la portée', () {
    test('collection écoute watchAll, une fois, et jamais watch', () async {
      final repo = _SpyRepo();
      final controller =
          _controller(repo, mutationScope: ZListMutationScope.collection);
      await pumpEventQueue();
      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();

      expect(repo.watchAllCalls, 1);
      expect(repo.watchRequests, isEmpty);

      final reads = repo.getAllRequests.length;
      repo.signalAll(0);
      await pumpEventQueue();
      expect(repo.getAllRequests.length, reads + 1,
          reason: 'un signal de la collection relance la liste');
    });

    test('none n\'écoute rien, même avec watchMutations: true', () async {
      final repo = _SpyRepo();
      _controller(
        repo,
        watchMutations: true,
        mutationScope: ZListMutationScope.none,
      );
      await pumpEventQueue();

      expect(repo.watchAllCalls, 0);
      expect(repo.watchRequests, isEmpty,
          reason: 'la portée déclarée l\'emporte sur watchMutations');
    });

    test('watchMutations: true sans portée vaut query ; rien de déclaré vaut '
        'none', () async {
      final legacy = _SpyRepo();
      _controller(legacy, watchMutations: true, mutationScope: null);
      final silent = _SpyRepo();
      _controller(silent, mutationScope: null);
      await pumpEventQueue();

      expect(legacy.watchAllCalls, 0);
      expect(legacy.watchRequests, hasLength(1));
      expect(legacy.watchRequests.single.filters, <ZFilter>[_catA]);

      expect(silent.watchAllCalls, 0);
      expect(silent.watchRequests, isEmpty);
    });
  });

  group('ré-abonnement', () {
    test('setFilters ouvre la nouvelle écoute AVANT d\'annuler l\'ancienne ; '
        'seule la nouvelle signale', () async {
      final repo = _SpyRepo();
      final controller = _controller(repo);
      await pumpEventQueue();

      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();

      expect(repo.watchRequests, hasLength(2));
      expect(repo.log, <String>[
        'watch#0:listen',
        'watch#1:listen',
        'watch#0:cancel',
      ], reason: 'aucun intervalle sans écoute pendant le ré-abonnement');

      final reads = repo.getAllRequests.length;
      repo.signal(1);
      await pumpEventQueue();
      expect(repo.getAllRequests.length, reads + 1);
      expect(repo.getAllRequests.last.filters, repo.watchRequests[1].filters,
          reason: 'la relance lit ce que la nouvelle écoute surveille');
    });

    test('les mêmes filtres redemandés ne rouvrent pas d\'écoute', () async {
      final repo = _SpyRepo();
      final controller = _controller(repo);
      await pumpEventQueue();

      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();
      // Liste NEUVE, contenu identique : l'égalité est de valeur.
      controller.setFilters(<ZFilter>[const ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();

      expect(repo.watchRequests, hasLength(2));
    });

    // Les résultats d'une recherche sortent de n'importe quelle page : écouter
    // la première page NON cherchée laissait muette une mutation sur une ligne
    // à l'écran. L'écoute s'élargit donc — une fois, pas à chaque frappe.
    for (final (label, make) in <(String, _SpyRepo Function())>[
      ('la source sert la recherche', _SpyRepo.new),
      ('le dépôt délègue la recherche', _DelegatingSpyRepo.new),
    ]) {
      test('$label : la recherche élargit l\'écoute au jeu filtré, une seule '
          'fois ; l\'effacer rend la première page', () async {
        final repo = make();
        final controller = _controller(
          repo,
          pageSize: 2,
          initialSorts: const <ZSort>[_byName],
        );
        await pumpEventQueue();
        final firstPage = repo.watchRequests.single;
        expect(firstPage.limit, 2);

        for (final term in <String>['A', 'Al', 'Alp']) {
          controller.setSearch(term);
          await pumpEventQueue();
        }
        expect(repo.watchRequests, hasLength(2),
            reason: 'trois frappes, un seul déplacement');
        final searching = repo.watchRequests.last;
        expect(searching.limit, isNull);
        expect(searching.sorts, isEmpty);
        expect(searching.filters, <ZFilter>[_catA]);
        expect(searching.search, isNull,
            reason: 'le terme ne part jamais dans l\'écoute');

        final reads = repo.getAllRequests.length;
        repo.signal(1);
        await pumpEventQueue();
        expect(repo.getAllRequests.length, reads + 1,
            reason: 'une mutation pendant la recherche relit');

        controller.setSearch('');
        await pumpEventQueue();
        expect(repo.watchRequests, hasLength(3));
        expect(repo.watchRequests.last, firstPage);
      });
    }

    test('modifier en place la liste passée à setFilters ne change ni ce qui '
        'est lu, ni ce qui est écouté ; la repasser déplace les deux', () async {
      final repo = _SpyRepo();
      final controller = _controller(repo);
      await pumpEventQueue();
      final names = <String>['Alpha'];
      final filters = <ZFilter>[ZFilter('name', ZFilterOp.isIn, names)];
      controller.setFilters(filters);
      await pumpEventQueue();

      names.add('Alfred');
      filters.add(const ZFilter('name', ZFilterOp.neq, 'x'));
      await controller.refresh();
      const applied = <ZFilter>[
        _catA,
        ZFilter('name', ZFilterOp.isIn, <String>['Alpha']),
      ];
      expect(repo.getAllRequests.last.filters, applied,
          reason: 'la lecture porte les filtres tels qu\'ils ont été demandés');
      expect(repo.watchRequests.last.filters, applied);
      expect(repo.getAllRequests.last.filters.last.value, isA<List<String>>(),
          reason: 'le type de la liste d\'origine est gardé');

      controller.setFilters(filters);
      await pumpEventQueue();
      expect(repo.watchRequests, hasLength(3),
          reason: 'la liste modifiée puis repassée est bien une AUTRE requête');
      expect(repo.watchRequests.last.filters, repo.getAllRequests.last.filters);
      expect(repo.watchRequests.last.filters, hasLength(3));
    });

    test('dispose annule l\'écoute en cours, y compris après un '
        'ré-abonnement', () async {
      final repo = _SpyRepo();
      final controller = ZListController<_Item>(
        repository: repo,
        toRow: _toRow,
        schema: _schema,
        baseFilters: const <ZFilter>[_catA],
        mutationScope: ZListMutationScope.query,
      );
      await pumpEventQueue();
      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'x')]);
      await pumpEventQueue();

      controller.dispose();
      await pumpEventQueue();

      expect(repo.log, contains('watch#1:cancel'),
          reason: 'un contrôleur libéré ne doit plus rien écouter');
    });
  });

  group('semence — l\'état courant n\'est pas une mutation', () {
    test('ouverture, setFilters, setSort en voie curseur : UNE lecture chacun ; '
        'une vraie mutation en ajoute une', () async {
      final repo = _SpyRepo();
      final controller = _controller(
        repo,
        pageSize: 2,
        initialSorts: const <ZSort>[_byName],
      );
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(1), reason: 'ouverture');

      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.neq, 'x')]);
      await pumpEventQueue();
      expect(repo.watchRequests, hasLength(2), reason: 'l\'écoute a suivi');
      expect(repo.getAllRequests, hasLength(2), reason: 'setFilters');

      controller.setSort(const <ZSort>[ZSort('name', ZSortDirection.desc)]);
      await pumpEventQueue();
      expect(repo.watchRequests, hasLength(3), reason: 'l\'écoute a suivi');
      expect(repo.getAllRequests, hasLength(3), reason: 'setSort');

      repo.signal(2);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(4), reason: 'une vraie mutation');
    });

    test('portée collection : l\'ouverture ne lit qu\'une fois', () async {
      final repo = _SpyRepo();
      _controller(repo, mutationScope: ZListMutationScope.collection);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(1));
    });

    test('une semence qui arrive PENDANT la première lecture ne la redouble '
        'pas', () async {
      final repo = _SpyRepo(hold: true);
      final controller = _controller(repo);
      await pumpEventQueue(); // la semence est passée, la lecture est en vol
      repo.release(0);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(1));
      expect(controller.state.value, isA<ZListReady>());
    });
  });

  group('fusion des signaux, sans minuterie', () {
    test('cinq signaux pendant une lecture en vol : UNE seule relecture, à son '
        'retour', () async {
      final repo = _SpyRepo(hold: true);
      final controller = _controller(repo);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(1), reason: 'première lecture');

      for (var i = 0; i < 5; i++) {
        repo.signal(0);
      }
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(1),
          reason: 'aucune lecture de plus tant que la première est en vol');

      repo.release(0);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(2),
          reason: 'les cinq signaux ne valent qu\'UNE relecture');

      repo.release(1);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(2));
      expect(controller.state.value, isA<ZListReady>());
      expect((controller.state.value as ZListReady).rows, hasLength(3));

      // Au repos, un signal relance AUSSITÔT : aucune temporisation.
      repo.signal(0);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(3),
          reason: 'un signal au repos relit sans attendre une minuterie');
      repo.release(2);
      await pumpEventQueue();
      expect(controller.state.value, isA<ZListReady>());
    });
  });

  group('erreur du flux', () {
    test('absorbée : ni erreur non interceptée, ni état détruit ; l\'écoute '
        'continue', () async {
      final repo = _SpyRepo();
      final uncaught = <Object>[];
      late ZListController<_Item> controller;
      // L'abonnement est pris dans CETTE zone : une erreur que le contrôleur
      // n'intercepterait pas y serait remise, au lieu de faire échouer le test
      // hors de toute assertion.
      runZonedGuarded(() {
        controller = _controller(repo);
      }, (error, _) => uncaught.add(error));
      await pumpEventQueue();
      final shown = controller.state.value;
      expect(shown, isA<ZListReady>());
      final reads = repo.getAllRequests.length;

      repo.fail(0);
      await pumpEventQueue();

      expect(uncaught, isEmpty,
          reason: 'une erreur du flux de signal ne doit pas remonter');
      expect(controller.state.value, same(shown),
          reason: 'l\'état affiché est conservé');
      expect(repo.getAllRequests.length, reads,
          reason: 'une erreur n\'est pas un signal');

      repo.signal(0);
      await pumpEventQueue();
      expect(repo.getAllRequests.length, reads + 1,
          reason: 'le signal qui suit l\'erreur relance la liste');

      await controller.refresh();
      expect(repo.watchRequests, hasLength(1),
          reason: 'un flux qui émet encore est vivant : rien à rouvrir');
    });
  });

  group('écoute perdue', () {
    for (final (label, lose) in <(String, void Function(_SpyRepo, int))>[
      ('erreur', (repo, i) => repo.fail(i)),
      ('fin du flux', (repo, i) => repo.end(i)),
    ]) {
      test('$label : rouverte par refresh(), et la nouvelle écoute signale',
          () async {
        final repo = _SpyRepo();
        final controller = _controller(repo);
        await pumpEventQueue();
        lose(repo, 0);
        await pumpEventQueue();
        expect(repo.watchRequests, hasLength(1),
            reason: 'jamais rouverte d\'elle-même : pas de boucle sur une '
                'source en panne');

        await controller.refresh();
        await pumpEventQueue();
        expect(repo.watchRequests, hasLength(2));
        final reads = repo.getAllRequests.length;
        expect(reads, 2, reason: 'la semence de la réouverture ne relit pas');

        repo.signal(1);
        await pumpEventQueue();
        expect(repo.getAllRequests, hasLength(reads + 1));

        await controller.refresh();
        expect(repo.watchRequests, hasLength(2),
            reason: 'une écoute vivante n\'est pas rouverte');
      });

      test('$label : rouverte par un changement de requête qui ne déplace pas '
          'le périmètre', () async {
        final repo = _SpyRepo();
        final controller = _controller(repo);
        await pumpEventQueue();
        lose(repo, 0);
        await pumpEventQueue();

        controller.setSearch('Al');
        await pumpEventQueue();
        expect(repo.watchRequests, hasLength(2));
        expect(repo.watchRequests.last, repo.watchRequests.first);
      });
    }

    test('portée collection : rouverte aussi', () async {
      final repo = _SpyRepo();
      final controller =
          _controller(repo, mutationScope: ZListMutationScope.collection);
      await pumpEventQueue();
      await repo._watchAll[0].close();
      await controller.refresh();
      expect(repo.watchAllCalls, 2);
    });

    test('un watch qui LÈVE ne fait lever ni le constructeur ni setFilters, et '
        'la lecture part quand même', () async {
      final repo = _SpyRepo()..throwOnWatch = true;
      late ZListController<_Item> controller;
      expect(() => controller = _controller(repo), returnsNormally);
      await pumpEventQueue();
      expect(controller.state.value, isA<ZListReady>());

      expect(
        () => controller.setFilters(
          const <ZFilter>[ZFilter('name', ZFilterOp.eq, 'Alpha')],
        ),
        returnsNormally,
      );
      await pumpEventQueue();
      expect((controller.state.value as ZListReady).rows, hasLength(1));

      repo.throwOnWatch = false;
      await controller.refresh();
      expect(repo.watchRequests, hasLength(1),
          reason: 'l\'écoute s\'ouvre au premier rafraîchissement qui le peut');
    });

    test('un watch qui lève au ré-abonnement garde l\'écoute précédente, puis '
        'la remplace', () async {
      final repo = _SpyRepo();
      final controller = _controller(repo);
      await pumpEventQueue();
      repo.throwOnWatch = true;
      controller.setFilters(const <ZFilter>[ZFilter('name', ZFilterOp.neq, 'x')]);
      await pumpEventQueue();
      expect(repo.log, isNot(contains('watch#0:cancel')),
          reason: 'rien ne la remplace : l\'annuler rendrait le listing sourd');
      final reads = repo.getAllRequests.length;
      repo.signal(0);
      await pumpEventQueue();
      expect(repo.getAllRequests, hasLength(reads + 1));

      repo.throwOnWatch = false;
      await controller.refresh();
      await pumpEventQueue();
      expect(repo.watchRequests, hasLength(2));
      expect(repo.log, contains('watch#0:cancel'));
    });
  });

  group('ZSubListScreen', () {
    Widget host(
      _SpyRepo repo, {
      bool watchMutations = false,
      ZListMutationScope? mutationScope,
    }) =>
        MaterialApp(
          home: Scaffold(
            body: ZcrudScope(
              acl: const ZAllowAllAcl(),
              child: ZSubListScreen<_Item>(
                repository: repo,
                parentField: 'cat',
                parentId: 'A',
                toRow: _toRow,
                schema: _schema,
                layout: ZListBuilderLayout(
                  itemBuilder: (context, row, columns) =>
                      Text('${row.cells['name']}'),
                ),
                showSearch: false,
                watchMutations: watchMutations,
                mutationScope: mutationScope,
              ),
            ),
          ),
        );

    testWidgets('par défaut, la sous-liste n\'écoute rien', (tester) async {
      final repo = _SpyRepo();
      await tester.pumpWidget(host(repo));
      await tester.pumpAndSettle();

      expect(find.text('Alpha'), findsOneWidget);
      expect(repo.watchAllCalls, 0);
      expect(repo.watchRequests, isEmpty);
    });

    testWidgets('watchMutations: true écoute la seule relation', (tester) async {
      final repo = _SpyRepo();
      await tester.pumpWidget(host(repo, watchMutations: true));
      await tester.pumpAndSettle();

      expect(repo.watchAllCalls, 0);
      expect(repo.watchRequests, hasLength(1));
      expect(repo.watchRequests.single.filters, <ZFilter>[_catA]);
    });

    testWidgets('mutationScope: collection écoute tous les parents confondus',
        (tester) async {
      final repo = _SpyRepo();
      await tester.pumpWidget(
        host(repo, mutationScope: ZListMutationScope.collection),
      );
      await tester.pumpAndSettle();
      expect(repo.watchAllCalls, 1);
      expect(repo.watchRequests, isEmpty);

      final reads = repo.getAllRequests.length;
      repo.signalAll(0);
      await tester.pumpAndSettle();
      expect(repo.getAllRequests, hasLength(reads + 1));
    });

    testWidgets('mutationScope: none l\'emporte sur watchMutations: true',
        (tester) async {
      final repo = _SpyRepo();
      await tester.pumpWidget(
        host(
          repo,
          watchMutations: true,
          mutationScope: ZListMutationScope.none,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Alpha'), findsOneWidget);
      expect(repo.watchAllCalls, 0);
      expect(repo.watchRequests, isEmpty);
    });
  });
}
