import 'package:zcrud_core/zcrud_core.dart';

import 'z_unsent_writes_store.dart';

/// Vue **non propriétaire** d'un store local : elle fait tout ce que fait le
/// store qu'elle enveloppe, sauf le fermer.
///
/// Un dépôt libère le store local qu'on lui donne. Quand un même store sert
/// plusieurs dépôts — le dépôt d'un type et ses dépôts par dossier, par
/// exemple —, le premier dépôt libéré fermerait le store sous les autres.
/// Donner à chaque dépôt une vue de ce type laisse le store ouvert : il est
/// fermé une seule fois, par celui qui l'a créé.
///
/// ```dart
/// final store = ZDeferredScopedLocalStore<Note>(…);       // possédé ici
/// final repoA = buildRepository(local: ZNonOwningLocalStore(store));
/// final repoB = buildRepository(local: ZNonOwningLocalStore(store));
/// // …
/// repoA.dispose();   // le store reste ouvert pour repoB
/// store.dispose();   // fermeture réelle, une fois
/// ```
///
/// Quand le store enveloppé implémente [ZUnsentWritesStore], sa capacité est
/// relayée.
class ZNonOwningLocalStore<T extends ZEntity>
    implements ZLocalStore<T>, ZUnsentWritesStore {
  /// Enveloppe [inner], dont la fermeture reste à la charge de l'appelant.
  const ZNonOwningLocalStore(this.inner);

  /// Le store enveloppé.
  final ZLocalStore<T> inner;

  @override
  Stream<List<T>> watchAll() => inner.watchAll();

  @override
  Future<ZResult<List<T>>> getAll() => inner.getAll();

  @override
  Future<ZResult<T>> getById(String id) => inner.getById(id);

  @override
  Future<ZResult<T>> put(T item) => inner.put(item);

  @override
  Future<ZResult<T>> putMerged(T item) => inner.putMerged(item);

  @override
  Future<ZResult<Unit>> softDelete(String id) => inner.softDelete(id);

  @override
  Future<ZResult<Unit>> restore(String id) => inner.restore(id);

  @override
  Future<ZResult<List<ZSyncEntry<T>>>> syncEntries() => inner.syncEntries();

  @override
  Future<ZResult<Unit>> applyMerged(ZSyncEntry<T> entry) =>
      inner.applyMerged(entry);

  @override
  Future<ZResult<Map<String, String>>> unsentMarks() => zUnsentMarksOf(inner);

  @override
  Future<ZResult<String?>> unsentMarkOf(String id) => zUnsentMarkOf(inner, id);

  @override
  Future<ZResult<Unit>> confirmSent(String id, String mark) =>
      zConfirmSentOn(inner, id, mark);

  @override
  Future<ZResult<Unit>> purge(String id) => inner.purge(id);

  @override
  Future<ZResult<Unit>> clear() => inner.clear();

  /// Sans effet : le store enveloppé reste ouvert.
  @override
  void dispose() {}
}
