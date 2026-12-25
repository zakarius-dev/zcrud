/// Capacité **facultative** d'un `ZLocalStore` : savoir quelles écritures locales
/// le serveur n'a pas confirmées.
library;

import 'package:zcrud_core/zcrud_core.dart';

/// Suivi des écritures locales que le serveur n'a pas confirmées.
///
/// Un [ZLocalStore] qui l'implémente permet à `ZOfflineFirstBoxRepository` de
/// renvoyer, à la fusion, une entrée locale plus récente que son document distant
/// et jamais partie. Sans cette capacité, seules les entrées absentes du distant
/// sont envoyées.
///
/// `HiveZLocalStore` l'implémente. Les stores de ce paquet qui enveloppent un
/// autre store relaient la capacité de celui-ci, et ne rapportent aucune marque
/// quand il ne l'a pas.
///
/// ## Contrat d'une implémentation
///
/// - une écriture de l'utilisateur ([ZLocalStore.put], [ZLocalStore.putMerged],
///   [ZLocalStore.softDelete], [ZLocalStore.restore]) **marque** l'entrée, d'une
///   marque différente à chaque écriture ;
/// - [ZLocalStore.applyMerged] **lève** la marque : la version écrite vient du
///   serveur ;
/// - [ZLocalStore.purge] et [ZLocalStore.clear] emportent la marque avec
///   l'entrée ;
/// - la marque n'appartient ni à l'entité (`extra` compris) ni à [ZSyncMeta] : la
///   lever ne change rien d'autre, `updated_at` compris.
abstract interface class ZUnsentWritesStore {
  /// La marque de chaque entrée dont la dernière écriture locale n'est pas
  /// confirmée, par `id`, tombstones compris.
  Future<ZResult<Map<String, String>>> unsentMarks();

  /// La marque de l'entrée [id], tombstone compris, ou `null` si elle n'en porte
  /// pas ou n'existe pas.
  ///
  /// Lecture ciblée, à implémenter sans parcourir les autres entrées : le dépôt
  /// l'appelle à chaque enregistrement.
  Future<ZResult<String?>> unsentMarkOf(String id);

  /// Lève la marque de [id] **si elle vaut encore** [mark].
  ///
  /// Une entrée réécrite depuis la lecture de [mark] garde sa nouvelle marque.
  /// Une entrée absente ou déjà levée est un succès.
  Future<ZResult<Unit>> confirmSent(String id, String mark);
}

/// Les marques de [store] ; aucune s'il ne suit pas les envois. Relais interne,
/// non exporté par le baril.
Future<ZResult<Map<String, String>>> zUnsentMarksOf(Object store) =>
    store is ZUnsentWritesStore
    ? store.unsentMarks()
    : Future<ZResult<Map<String, String>>>.value(
        Right<ZFailure, Map<String, String>>(<String, String>{}),
      );

/// La marque de [id] ; aucune si [store] ne suit pas les envois. Relais interne,
/// non exporté par le baril.
Future<ZResult<String?>> zUnsentMarkOf(Object store, String id) =>
    store is ZUnsentWritesStore
    ? store.unsentMarkOf(id)
    : Future<ZResult<String?>>.value(const Right<ZFailure, String?>(null));

/// Relaie [ZUnsentWritesStore.confirmSent] ; sans effet sur un store qui ne suit
/// pas les envois. Relais interne, non exporté par le baril.
Future<ZResult<Unit>> zConfirmSentOn(Object store, String id, String mark) =>
    store is ZUnsentWritesStore
    ? store.confirmSent(id, mark)
    : Future<ZResult<Unit>>.value(const Right<ZFailure, Unit>(unit));
