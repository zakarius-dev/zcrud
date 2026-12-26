/// Adaptateur **Hive** concret du port neutre `ZLocalStore<T>`.
///
/// Store LOCAL **source de vérité** offline-first (invariant AD-9). Réplique
/// côté cache les mêmes garanties que l'adaptateur Firestore : invariant
/// **corps `id`** toujours écrit, visibilité `is_deleted` **cohérente**
/// get/getAll/watch, décodage **défensif** (invariant AD-10, un corrompu
/// parmi N → N-1), soft-delete **hors-entité** (`ZSyncMeta`), erreurs
/// enveloppées en `Left(ZCacheFailure)` (invariant AD-11, jamais de
/// `catch(_){}`).
///
/// **Isolation (invariant AD-5, CRUCIAL)** : `package:hive` est importé
/// **uniquement** ici. Aucun type Hive (`Box`, `HiveObject`, `HiveInterface`,
/// `BoxEvent`, `HiveError`) ne fuit dans une **signature publique de
/// méthode** — toutes restent `ZResult<…>` / `Stream<List<T>>` **nues**.
/// L'injection d'une [Box] au constructeur (ou l'ouverture via [openBox]) est
/// la SEULE couture (voulue) vers le backend — exactement comme l'adaptateur
/// Firestore injecte `FirebaseFirestore`.
///
/// **Stockage JSON sans `TypeAdapter`** : chaque entité est persistée comme
/// **JSON** (`jsonEncode` de la map codée) keyée par son `id` — pas de codegen
/// Hive. Le décodage relit la chaîne, la reparse et route par la voie défensive.
///
/// **Périmètre** : ce fichier porte le store local et son port. Le **merge
/// Last-Write-Wins** sur `updatedAt`, la cascade bornée ≤ 450 et
/// l'orchestrateur de synchronisation/débounce vivent dans les autres
/// fichiers de ce paquet — aucune méthode `sync()`/`merge()` ici. La
/// suppression locale est un **soft-delete** (drapeau), jamais une purge
/// physique ([clear] est une maintenance distincte du chemin de suppression
/// métier).
library;

// `prefer_initializing_formals` est un FAUX POSITIF ici : les champs de config
// sont **privés** et exposés en paramètres **nommés**. Dart interdit un formal
// d'initialisation nommé privé (`this._x`) — l'assignation en liste
// d'initialisation est la SEULE forme possible. Désactivé au niveau fichier
// pour garder `analyze` à zéro info (gate melos fatal-infos).
// ignore_for_file: prefer_initializing_formals

import 'dart:async';
import 'dart:convert';
import 'dart:math' show Random;

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:hive/hive.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'z_unsent_writes_store.dart';

/// Journal minimal **neutre** de l'adaptateur (type public sans dépendance
/// Hive). Une entrée non décodable ou une erreur de flux est **loggée** ici puis
/// écartée (invariant AD-10) — jamais avalée silencieusement. Miroir de
/// `ZFirestoreLog` (aucun port `ZLogger` n'existe dans `zcrud_core` — hors
/// périmètre).
typedef ZLocalStoreLog =
    void Function(String message, {Object? error, StackTrace? stackTrace});

void _noopLog(String message, {Object? error, StackTrace? stackTrace}) {}

/// Compte-rendu d'une reprise de la box non cloisonnée par
/// `HiveZLocalStore.adoptUnscopedReport`.
class ZAdoptUnscopedReport {
  /// Construit un compte-rendu.
  const ZAdoptUnscopedReport({
    this.moved = 0,
    this.superseded = 0,
    this.left = 0,
  });

  /// Entrées du compte copiées dans sa box, puis retirées de la box d'origine.
  final int moved;

  /// Entrées du compte que sa box portait déjà à une date au moins aussi
  /// récente : non recopiées, et retirées de la box d'origine.
  final int superseded;

  /// Entrées encore présentes dans la box d'origine à la fin de la reprise :
  /// celles d'un autre propriétaire, celles sans propriétaire établi, et
  /// celles pour lesquelles le prédicat a levé.
  final int left;

  @override
  bool operator ==(Object other) =>
      other is ZAdoptUnscopedReport &&
      other.moved == moved &&
      other.superseded == superseded &&
      other.left == left;

  @override
  int get hashCode => Object.hash(moved, superseded, left);

  @override
  String toString() =>
      'ZAdoptUnscopedReport(moved: $moved, superseded: $superseded, left: $left)';
}

/// Adaptateur Hive de [ZLocalStore] pour l'agrégat [T].
///
/// **Injection** (pas de singleton statique — testabilité) : la [Box] Hive (ou
/// [openBox] en prod), le [kind], le couple (dé)sérialisation typé
/// (`fromMap`/`toMap`), une voie de décodage **défensive** optionnelle
/// (`fromMapSafe`, ex. `ZModelAdapter.fromMapSafe`), un [ZLocalStoreLog]
/// optionnel, une fabrique d'`id` opaque optionnelle (matérialisation de
/// l'éphémère, AD-14).
///
/// ## Écritures non confirmées
///
/// Le store implémente [ZUnsentWritesStore] : [put], [putMerged], [softDelete] et
/// [restore] marquent l'entrée ; [applyMerged] lève la marque ; [purge] et
/// [clear] l'emportent avec l'entrée. La marque est rangée dans l'enregistrement
/// sous la clé réservée `_zcrud_unsent` : ni l'entité relue (`extra` compris), ni
/// `updated_at`/`is_deleted`, ni un document envoyé ne la voient.
class HiveZLocalStore<T extends ZEntity> extends ZLocalStore<T>
    implements ZUnsentWritesStore {
  /// Construit l'adaptateur à partir d'une [Box] déjà ouverte (couture DI —
  /// injectée en test ; fournie par [openBox] en prod).
  HiveZLocalStore({
    required Box<dynamic> box,
    required String kind,
    required T Function(Map<String, dynamic> map) fromMap,
    required Map<String, dynamic> Function(T value) toMap,
    T? Function(Map<String, dynamic> map)? fromMapSafe,
    String Function()? idFactory,
    ZLocalStoreLog? logger,
    ZClock? clock,
    bool ownsBox = false,
  }) : _box = box,
       _kind = kind,
       _fromMap = fromMap,
       _toMap = toMap,
       _fromMapSafe = fromMapSafe,
       _idFactory = idFactory ?? _defaultIdFactory,
       _log = logger ?? _noopLog,
       // Source de temps de la clé LWW. Défaut = horloge système.
       // Un hôte peut injecter une horloge corrigée.
       _clock = clock ?? ZSystemClock.utc,
       _ownsBox = ownsBox;

  /// Ouvre (ou réutilise) la box du [kind] via Hive puis construit l'adaptateur
  /// **sans** exposer de type Hive. Prod : `Hive.initFlutter()` (app) doit avoir
  /// été appelé au préalable. La box ainsi ouverte est **possédée** ([dispose]
  /// la ferme).
  static Future<HiveZLocalStore<T>> openBox<T extends ZEntity>({
    required String kind,
    required T Function(Map<String, dynamic> map) fromMap,
    required Map<String, dynamic> Function(T value) toMap,
    T? Function(Map<String, dynamic> map)? fromMapSafe,
    String Function()? idFactory,
    ZLocalStoreLog? logger,
    ZClock? clock,
    String? scope,
  }) async {
    final box = await Hive.openBox<dynamic>(boxNameFor(kind, scope: scope));
    return HiveZLocalStore<T>(
      box: box,
      kind: kind,
      fromMap: fromMap,
      toMap: toMap,
      fromMapSafe: fromMapSafe,
      idFactory: idFactory,
      logger: logger,
      clock: clock,
      ownsBox: true,
    );
  }

  /// Nom de box dérivé du [kind].
  ///
  /// [scope] nul ou vide conserve `zcrud_$kind`. Un scope déjà composé de
  /// minuscules, chiffres, `_`, `-` et `~`, et qui ne commence pas par `zenc`,
  /// ouvre `zcrud_${kind}__$scope`. Tout autre scope (majuscules, séparateurs
  /// de chemin) est encodé en hexadécimal préfixé `zenc` : Hive met les noms
  /// de box en minuscules, et un nom doit rester un nom de fichier. Deux
  /// scopes qui ne diffèrent que par la casse n'ouvrent donc pas la même box.
  static String boxNameFor(String kind, {String? scope}) {
    if (scope == null || scope.isEmpty) return 'zcrud_$kind';
    if (_scopePassthrough.hasMatch(scope) && !scope.startsWith('zenc')) {
      return 'zcrud_${kind}__$scope';
    }
    final StringBuffer hex = StringBuffer();
    for (final int byte in utf8.encode(scope)) {
      hex.write(byte.toRadixString(16).padLeft(2, '0'));
    }
    return 'zcrud_${kind}__zenc$hex';
  }

  static final RegExp _scopePassthrough = RegExp(r'^[a-z0-9_~-]+$');

  /// Copie dans la box [scope] les entrées de la box non cloisonnée pour
  /// lesquelles [isMine] est vrai, puis les retire de la box d'origine.
  ///
  /// [isMine] doit rendre faux lorsqu'aucun propriétaire n'est établi :
  /// adopter une entrée sans preuve la donnerait au compte courant. La
  /// preuve qui vit dans une autre box n'est pas touchée. L'entrée est reprise
  /// telle quelle : `updated_at` n'est pas réestampillé, et une écriture non
  /// confirmée ([ZUnsentWritesStore]) reste à envoyer. Les entrées refusées
  /// restent dans la box d'origine.
  ///
  /// Une entrée du compte que la box [scope] porte déjà, à une date au moins
  /// aussi récente, n'est pas recopiée : ce doublon dépassé est **retiré** de
  /// la box d'origine.
  ///
  /// Rend le nombre d'entrées déplacées. Pour savoir aussi combien de doublons
  /// ont été retirés et ce qu'il reste dans la box d'origine, appeler
  /// [adoptUnscopedReport].
  static Future<ZResult<int>> adoptUnscoped<T extends ZEntity>({
    required String kind,
    required String scope,
    required bool Function(T entity) isMine,
    required T Function(Map<String, dynamic> map) fromMap,
    required Map<String, dynamic> Function(T value) toMap,
    T? Function(Map<String, dynamic> map)? fromMapSafe,
    String Function()? idFactory,
  }) async {
    final ZResult<ZAdoptUnscopedReport> report = await adoptUnscopedReport<T>(
      kind: kind,
      scope: scope,
      isMine: isMine,
      fromMap: fromMap,
      toMap: toMap,
      fromMapSafe: fromMapSafe,
      idFactory: idFactory,
    );
    return report.map((ZAdoptUnscopedReport r) => r.moved);
  }

  /// Fait la même reprise que [adoptUnscoped] et en rend le **compte-rendu** :
  /// entrées déplacées, doublons dépassés retirés, entrées restées dans la box
  /// d'origine.
  ///
  /// `left` distingue « rien à reprendre » de « des entrées sont restées » :
  /// c'est sur lui qu'une purge de la box d'origine se décide.
  static Future<ZResult<ZAdoptUnscopedReport>>
  adoptUnscopedReport<T extends ZEntity>({
    required String kind,
    required String scope,
    required bool Function(T entity) isMine,
    required T Function(Map<String, dynamic> map) fromMap,
    required Map<String, dynamic> Function(T value) toMap,
    T? Function(Map<String, dynamic> map)? fromMapSafe,
    String Function()? idFactory,
  }) async {
    if (scope.isEmpty) {
      return const Left<ZFailure, ZAdoptUnscopedReport>(
        ZDomainFailure('adoptUnscoped requires a non-empty scope'),
      );
    }
    final String sourceName = boxNameFor(kind);
    if (!Hive.isBoxOpen(sourceName) && !await Hive.boxExists(sourceName)) {
      return const Right<ZFailure, ZAdoptUnscopedReport>(
        ZAdoptUnscopedReport(),
      );
    }
    final bool sourceWasOpen = Hive.isBoxOpen(sourceName);
    final HiveZLocalStore<T> source = sourceWasOpen
        ? HiveZLocalStore<T>(
            box: Hive.box<dynamic>(sourceName),
            kind: kind,
            fromMap: fromMap,
            toMap: toMap,
            fromMapSafe: fromMapSafe,
            idFactory: idFactory,
          )
        : await HiveZLocalStore.openBox<T>(
            kind: kind,
            fromMap: fromMap,
            toMap: toMap,
            fromMapSafe: fromMapSafe,
            idFactory: idFactory,
          );
    final String targetName = boxNameFor(kind, scope: scope);
    final bool targetWasOpen = Hive.isBoxOpen(targetName);
    final HiveZLocalStore<T> target = targetWasOpen
        ? HiveZLocalStore<T>(
            box: Hive.box<dynamic>(targetName),
            kind: kind,
            fromMap: fromMap,
            toMap: toMap,
            fromMapSafe: fromMapSafe,
            idFactory: idFactory,
          )
        : await HiveZLocalStore.openBox<T>(
            kind: kind,
            scope: scope,
            fromMap: fromMap,
            toMap: toMap,
            fromMapSafe: fromMapSafe,
            idFactory: idFactory,
          );
    try {
      final ZResult<List<ZSyncEntry<T>>> listed = await source.syncEntries();
      final ZResult<List<ZSyncEntry<T>>> held = await target.syncEntries();
      final ZFailure? listedFailure = listed.fold(
        (ZFailure f) => f,
        (_) => null,
      );
      if (listedFailure != null) {
        return Left<ZFailure, ZAdoptUnscopedReport>(listedFailure);
      }
      final ZFailure? heldFailure = held.fold((ZFailure f) => f, (_) => null);
      if (heldFailure != null) {
        return Left<ZFailure, ZAdoptUnscopedReport>(heldFailure);
      }
      final Map<String, ZSyncEntry<T>> current = <String, ZSyncEntry<T>>{
        for (final ZSyncEntry<T> entry in held.getOrElse(
          () => <ZSyncEntry<T>>[],
        ))
          if (entry.id != null) entry.id!: entry,
      };
      final List<ZSyncEntry<T>> candidates = listed.getOrElse(
        () => <ZSyncEntry<T>>[],
      );
      int moved = 0;
      int superseded = 0;
      // Ce qui a quitté la box d'origine : c'est ce compte, et lui seul, qui
      // donne ce qu'il y reste.
      int removed = 0;
      for (final ZSyncEntry<T> entry in candidates) {
        bool mine;
        try {
          mine = isMine(entry.entity);
        } catch (_) {
          continue;
        }
        if (!mine) continue;
        final String? id = entry.id;
        final ZSyncEntry<T>? existing = id == null ? null : current[id];
        final DateTime? incoming = entry.meta.updatedAt;
        final DateTime? present = existing?.meta.updatedAt;
        if (present != null && incoming != null && !incoming.isAfter(present)) {
          // Doublon DÉPASSÉ : la box du compte porte déjà cette entrée, à une
          // date au moins aussi récente. Elle est à ce compte et ne sera
          // jamais déplacée ; la laisser, c'est la retrouver à chaque reprise.
          if (id != null) {
            await source.purge(id);
            removed++;
          }
          superseded++;
          continue;
        }
        final ZResult<Unit> written = await target._writeEntry(
          entry,
          // La marque suit l'entrée : ce qui n'était pas parti reste à envoyer.
          mark: id == null ? null : source._markOf(id),
        );
        final ZFailure? failure = written.fold(
          (ZFailure f) => f,
          (Unit _) => null,
        );
        if (failure != null) {
          return Left<ZFailure, ZAdoptUnscopedReport>(failure);
        }
        if (id != null) {
          await source.purge(id);
          removed++;
        }
        moved++;
      }
      return Right<ZFailure, ZAdoptUnscopedReport>(
        ZAdoptUnscopedReport(
          moved: moved,
          superseded: superseded,
          left: candidates.length - removed,
        ),
      );
    } finally {
      if (!sourceWasOpen) {
        source.dispose();
        await source.closedForTest;
      }
      if (!targetWasOpen) {
        target.dispose();
        await target.closedForTest;
      }
    }
  }

  final Box<dynamic> _box;
  final String _kind;
  final T Function(Map<String, dynamic> map) _fromMap;
  final Map<String, dynamic> Function(T value) _toMap;
  final T? Function(Map<String, dynamic> map)? _fromMapSafe;
  final String Function() _idFactory;
  final ZLocalStoreLog _log;

  /// Source de temps de la clé LWW `updated_at`.
  final ZClock _clock;
  final bool _ownsBox;

  /// Clé snake_case du drapeau de soft-delete (`ZSyncMeta`, hors-entité).
  /// Alias de la définition machine unique.
  static const String _kIsDeleted = ZSyncMeta.kIsDeleted;

  /// Clé snake_case de l'horodatage LWW (`ZSyncMeta`, ISO-8601).
  /// Alias de la définition machine unique.
  ///
  /// **Immunité structurelle au Timestamp legacy** : ce store
  /// persiste du **JSON** (`jsonEncode`/`jsonDecode`) — un `Timestamp` Firestore
  /// n'y est pas représentable (`jsonEncode` lèverait). Toute valeur relue de la
  /// box est donc un scalaire JSON, et `updated_at` y est **toujours** une String
  /// ISO-8601 écrite par [_encode]/[applyMerged]/[_setDeletedFlag]. La
  /// normalisation `Timestamp → ISO` est **inutile ici** ; elle vit
  /// dans l'adapter Firestore (`firebase_z_repository_impl.dart` `_inject`), seul
  /// chemin exposé aux documents legacy.
  static const String _kUpdatedAt = ZSyncMeta.kUpdatedAt;

  /// Clé logique d'identité écrite dans le corps (invariant clé↔corps).
  static const String _kId = 'id';

  /// Clé réservée de l'enregistrement : marque d'une écriture non confirmée.
  static const String _kUnsent = '_zcrud_unsent';

  static final Random _random = Random();

  /// Fabrique d'`id` opaque par défaut (matérialisation de l'éphémère, AD-14) —
  /// aucun couplage à un paquet `uuid` (out-degree du graphe inchangé).
  static String _defaultIdFactory() {
    final now = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
    final rand = _random.nextInt(0x7fffffff).toRadixString(36);
    return '$now-$rand';
  }

  // Unique par écriture : c'est ce qui distingue la version envoyée de celle
  // écrite pendant l'envoi, même quand les deux portent la même date.
  static String _newMark() => _defaultIdFactory();

  // Écritures qui ne font que lever une marque, par clé : les flux les ignorent.
  final Map<Object?, String> _markOnlyWrites = <Object?, String>{};

  final List<StreamController<List<T>>> _controllers =
      <StreamController<List<T>>>[];
  final List<StreamSubscription<BoxEvent>> _subs =
      <StreamSubscription<BoxEvent>>[];

  bool _disposed = false;

  /// Future de fermeture de la box **possédée**, capturé par [dispose] pour être
  /// **observable EN TEST** uniquement (le contrat de port [dispose] reste
  /// `void` — fermeture fire-and-forget). `null` tant que [dispose] n'a pas
  /// fermé une box possédée. Permet aux tests de synchroniser leur `tearDown`
  /// sur la fin RÉELLE de la fermeture (au lieu d'un délai fixe fragile).
  Future<void>? _closing;

  /// (Test-only) Future de fin de fermeture de la box possédée — voir [_closing].
  @visibleForTesting
  Future<void>? get closedForTest => _closing;

  /// (Test-only) Nombre d'abonnements `box.watch()` encore VIVANTS — prouve
  /// qu'un `onCancel` libère bien la souscription source (anti-fuite).
  @visibleForTesting
  int get activeSourceSubscriptions => _subs.length;

  /// (Test-only) Nombre de `StreamController` de flux encore alloués (anti-fuite).
  @visibleForTesting
  int get activeStreamControllers => _controllers.length;

  // ───────────────────────── (Dé)codage ─────────────────────────────────────

  /// Encode [value] + fusionne les métadonnées `ZSyncMeta` (updated_at ISO-8601,
  /// is_deleted=false) + écrit **toujours** le corps `id` (invariant clé↔corps) +
  /// pose une nouvelle marque d'écriture non confirmée.
  /// Jamais de `DateTime`/`Timestamp` brut (AD-5) : ISO-8601.
  ///
  /// **`put` RESSUSCITE un soft-deleté (cohérent avec [_encode] ci-dessus) :**
  /// `is_deleted` est réécrit **inconditionnellement** à `false`. Re-`put` d'une
  /// entité précédemment soft-deletée la **rend de nouveau visible** (invariant
  /// « save ⇒ vivant »). Le merge Last-Write-Wins sur `updated_at` (préservation
  /// des écritures concurrentes) reste la responsabilité de la couche de
  /// synchronisation offline-first (hors de ce fichier).
  Map<String, dynamic> _encode(T value, String id) {
    final map = Map<String, dynamic>.of(_toMap(value));
    map[_kId] = id;
    final meta = ZSyncMeta(updatedAt: _clock(), isDeleted: false).toJson();
    map[_kUpdatedAt] = meta[_kUpdatedAt];
    map[_kIsDeleted] = false;
    map[_kUnsent] = _newMark();
    return map;
  }

  /// Reparse **défensif** de l'entrée brute Hive en map. Une valeur non-`String`
  /// (type inattendu), un JSON illisible (tronqué) ou un JSON non-objet →
  /// `null` (écarté + loggé, AD-10), jamais de `throw` propagé. L'`id` de clé est
  /// (ré)injecté dans le corps.
  Map<String, dynamic>? _rawMap(String id, Object? stored) {
    if (stored is! String) {
      _log('entrée Hive non-String (kind=$_kind, id=$id) — écartée');
      return null;
    }
    Object? decoded;
    try {
      decoded = jsonDecode(stored);
    } on FormatException catch (e, s) {
      _log(
        'entrée Hive JSON illisible (kind=$_kind, id=$id) — écartée',
        error: e,
        stackTrace: s,
      );
      return null;
    }
    if (decoded is! Map<String, dynamic>) {
      _log('entrée Hive JSON non-objet (kind=$_kind, id=$id) — écartée');
      return null;
    }
    decoded[_kId] = id;
    return decoded;
  }

  /// Décodage **DÉFENSIF** (AD-10) : `fromMapSafe` s'il existe, sinon enveloppe
  /// locale de `fromMap`. Une map non décodable (champ manquant, enum inconnu,
  /// type inattendu) → `null` (écarté + loggé), jamais de `throw`.
  T? _decodeEntity(String id, Map<String, dynamic> stored) {
    // La marque appartient à l'enregistrement : un `fromMap` qui garde les clés
    // inconnues (`extra`) l'emporterait avec l'entité, jusqu'au serveur.
    final map = stored.containsKey(_kUnsent)
        ? (Map<String, dynamic>.of(stored)..remove(_kUnsent))
        : stored;
    final safe = _fromMapSafe;
    if (safe != null) {
      final decoded = safe(map);
      if (decoded == null) {
        _log('entrée non décodable (kind=$_kind, id=$id) — écartée');
      }
      return decoded;
    }
    try {
      return _fromMap(map);
    } on Object catch (e, s) {
      _log(
        'entrée non décodable (kind=$_kind, id=$id) — écartée',
        error: e,
        stackTrace: s,
      );
      return null;
    }
  }

  /// Une entrée est **VISIBLE** ssi `is_deleted == false` — sémantique appliquée
  /// de façon **COHÉRENTE** sur getById / getAll / watchAll. Un
  /// `is_deleted` **ABSENT** (entrée non-zcrud-native) OU `== true` (soft-deleted)
  /// est traité comme **non visible** sur TOUS les chemins (aucune divergence).
  bool _isVisible(Map<String, dynamic> map) => map[_kIsDeleted] == false;

  /// Lit une entrée : corrompue OU non visible → `null` ; sinon l'entité décodée.
  T? _readVisible(String id, Object? stored) {
    final map = _rawMap(id, stored);
    if (map == null) return null;
    if (!_isVisible(map)) return null;
    return _decodeEntity(id, map);
  }

  /// Instantané des visibles décodés, **tri stable par `id`** (ordre total).
  List<T> _snapshot() {
    final out = <T>[];
    for (final key in _box.keys) {
      final id = key.toString();
      final entity = _readVisible(id, _box.get(key));
      if (entity != null) out.add(entity);
    }
    out.sort((a, b) => (a.id ?? '').compareTo(b.id ?? ''));
    return out;
  }

  // ───────────────────────── Enveloppe d'erreurs (AD-11) ─────────────────────

  /// Enveloppe **unique** : un `ZFailure` levé volontairement est repropagé ;
  /// une `HiveError` (box fermée/corrompue, I/O) ou toute autre erreur d'accès →
  /// `Left(ZCacheFailure)` (le local est un **cache**). **JAMAIS** de `catch(_){}`.
  Future<ZResult<R>> _guard<R>(Future<ZResult<R>> Function() body) async {
    try {
      return await body();
    } on ZFailure catch (f) {
      return Left<ZFailure, R>(f);
    } on HiveError catch (e, s) {
      _log('HiveError (kind=$_kind)', error: e, stackTrace: s);
      return Left<ZFailure, R>(ZCacheFailure(e.message));
    } on Object catch (e, s) {
      _log('erreur cache inattendue (kind=$_kind)', error: e, stackTrace: s);
      return Left<ZFailure, R>(ZCacheFailure(e.toString()));
    }
  }

  /// Mappe une erreur brute en [ZFailure] pour la voie **FLUX** (miroir [_guard]).
  ZFailure _toFailure(Object e) {
    if (e is ZFailure) return e;
    if (e is HiveError) return ZCacheFailure(e.message);
    return ZCacheFailure(e.toString());
  }

  // ───────────────────────── Lectures ──────────────────────────

  @override
  Stream<List<T>> watchAll() {
    late final StreamController<List<T>> controller;
    // L'abonnement source `box.watch()` est capturé pour être ANNULÉ
    // à l'annulation du flux (`onCancel`) — pas seulement au `dispose()`. Sans
    // cela, chaque `watchAll()` empilerait un contrôleur + un abonnement vivants
    // (fuite non bornée sur un store à longue durée de vie).
    StreamSubscription<BoxEvent>? sub;
    controller = StreamController<List<T>>(
      onListen: () {
        try {
          controller.add(_snapshot()); // seed immédiat
          sub = _box.watch().listen(
            (event) {
              // La levée d'une marque ne change rien de ce que le flux rend.
              final markOnly = _markOnlyWrites[event.key];
              if (markOnly != null && identical(markOnly, event.value)) return;
              // Une exception DANS le callback (ex. `_snapshot()` sur box
              // fermée en cours de flux) est routée vers le canal d'erreur —
              // miroir du `onError` — au lieu de devenir une erreur asynchrone
              // non gérée qui contournerait le stream.
              try {
                controller.add(_snapshot());
              } on Object catch (e, s) {
                _log(
                  'événement hive en erreur (kind=$_kind)',
                  error: e,
                  stackTrace: s,
                );
                controller.addError(_toFailure(e));
              }
            },
            onError: (Object e, StackTrace s) {
              _log(
                'flux hive en erreur (kind=$_kind)',
                error: e,
                stackTrace: s,
              );
              controller.addError(_toFailure(e));
            },
          );
          _subs.add(sub!);
        } on Object catch (e, s) {
          _log(
            'construction du flux hive en erreur (kind=$_kind)',
            error: e,
            stackTrace: s,
          );
          controller.addError(_toFailure(e));
        }
      },
      onCancel: () async {
        // Libère la souscription source + le contrôleur dès que le
        // consommateur annule (ex. `.first`, changement d'écran) — sans attendre
        // `dispose()`. Idempotent avec `dispose()` (retraits sur listes).
        _controllers.remove(controller);
        final s = sub;
        sub = null;
        if (s != null) {
          _subs.remove(s);
          await s.cancel();
        }
        if (!controller.isClosed) await controller.close();
      },
    );
    _controllers.add(controller);
    return controller.stream;
  }

  @override
  Future<ZResult<List<T>>> getAll() =>
      _guard(() async => Right<ZFailure, List<T>>(_snapshot()));

  @override
  Future<ZResult<T>> getById(String id) => _guard(() async {
    if (!_box.containsKey(id)) {
      return Left<ZFailure, T>(
        ZNotFoundFailure('Entité introuvable', id: id, entity: _kind),
      );
    }
    final map = _rawMap(id, _box.get(id));
    if (map == null) {
      return Left<ZFailure, T>(
        ZNotFoundFailure('Entrée corrompue', id: id, entity: _kind),
      );
    }
    if (!_isVisible(map)) {
      return Left<ZFailure, T>(
        ZNotFoundFailure(
          map[_kIsDeleted] == true
              ? 'Entité soft-deleted'
              : 'Entité non visible (is_deleted absent — hors invariant '
                    'zcrud-native)',
          id: id,
          entity: _kind,
        ),
      );
    }
    final entity = _decodeEntity(id, map);
    if (entity == null) {
      return Left<ZFailure, T>(
        ZNotFoundFailure('Entrée corrompue', id: id, entity: _kind),
      );
    }
    return Right<ZFailure, T>(entity);
  });

  // ───────────────────────── Sync offline-first ───────────────────────

  /// **Voie de lecture de SYNCHRONISATION** : renvoie **toutes** les
  /// entrées **y compris soft-deletées** (tombstones), chacune appariée à son
  /// [ZSyncMeta]. **NE PASSE PAS** par [_isVisible] (contraste voulu avec
  /// [getAll], qui exclut les tombstones — indispensable au merge LWW pour
  /// propager une suppression). Décodage **défensif** (AD-10) : une entrée
  /// corrompue/non décodable est **écartée + loggée**, jamais un `throw`. Tri
  /// stable par `id` (ordre total). Erreur d'accès → `Left(ZCacheFailure)`.
  @override
  Future<ZResult<List<ZSyncEntry<T>>>> syncEntries() => _guard(() async {
    final out = <ZSyncEntry<T>>[];
    for (final key in _box.keys) {
      final id = key.toString();
      final map = _rawMap(id, _box.get(key));
      if (map == null) continue; // corrompu → écarté + loggé par _rawMap
      final entity = _decodeEntity(id, map);
      if (entity == null) continue; // non décodable → écarté (AD-10)
      out.add(ZSyncEntry<T>(entity: entity, meta: ZSyncMeta.fromJson(map)));
    }
    out.sort((a, b) => (a.id ?? '').compareTo(b.id ?? ''));
    return Right<ZFailure, List<ZSyncEntry<T>>>(out);
  });

  /// **Écriture PRÉSERVANT la méta** : écrit l'entité **et** son
  /// [ZSyncMeta] **verbatim** — `updated_at`/`is_deleted` **conservés tels quels**
  /// (jamais `now()`, contrairement à [put]). RÉSERVÉ à l'application d'un
  /// résultat de merge (défaire l'estampille `now()` casserait le LWW). Le corps
  /// porte **toujours** son `id` (invariant clé↔corps). Écrire une [entry]
  /// `isDeleted:true` **propage un tombstone**. `box.watch()` réémet le flux.
  @override
  Future<ZResult<Unit>> applyMerged(ZSyncEntry<T> entry) =>
      _writeEntry(entry, mark: null);

  /// Écrit [entry] et sa méta verbatim, avec la marque [mark] (`null` : la
  /// version vient du serveur, rien à envoyer).
  Future<ZResult<Unit>> _writeEntry(
    ZSyncEntry<T> entry, {
    required String? mark,
  }) => _guard(() async {
    final id = entry.entity.id;
    if (id == null) {
      return Left<ZFailure, Unit>(
        ZDomainFailure(
          'applyMerged requiert une entité matérialisée (id non-null) '
          '(kind=$_kind)',
        ),
      );
    }
    final map = Map<String, dynamic>.of(_toMap(entry.entity));
    map[_kId] = id; // invariant clé↔corps
    final meta = entry.meta.toJson();
    map[_kUpdatedAt] = meta[_kUpdatedAt]; // verbatim (peut être null)
    map[_kIsDeleted] = entry.meta.isDeleted; // verbatim (tombstone possible)
    map.remove(_kUnsent);
    if (mark != null) map[_kUnsent] = mark;
    await _box.put(id, jsonEncode(map));
    return Right<ZFailure, Unit>(unit);
  });

  // ───────────────────────── Envois non confirmés ────────────────────────

  String? _markOf(String id) {
    final mark = _rawMap(id, _box.get(id))?[_kUnsent];
    return mark is String ? mark : null;
  }

  @override
  Future<ZResult<Map<String, String>>> unsentMarks() => _guard(() async {
    final marks = <String, String>{};
    for (final key in _box.keys) {
      final stored = _box.get(key);
      // Seules les entrées qui citent la clé sont décodées.
      if (stored is! String || !stored.contains(_kUnsent)) continue;
      final id = key.toString();
      final mark = _rawMap(id, stored)?[_kUnsent];
      if (mark is String) marks[id] = mark;
    }
    return Right<ZFailure, Map<String, String>>(marks);
  });

  @override
  Future<ZResult<String?>> unsentMarkOf(String id) =>
      _guard(() async => Right<ZFailure, String?>(_markOf(id)));

  @override
  Future<ZResult<Unit>> confirmSent(String id, String mark) => _guard(() async {
    if (!_box.containsKey(id)) return const Right<ZFailure, Unit>(unit);
    final map = _rawMap(id, _box.get(id));
    // Réécrite depuis la lecture de [mark] : sa nouvelle marque reste.
    if (map == null || map[_kUnsent] != mark) {
      return const Right<ZFailure, Unit>(unit);
    }
    map.remove(_kUnsent);
    final next = jsonEncode(map);
    _markOnlyWrites[id] = next;
    await _box.put(id, next);
    // Les événements sont partis avant que l'écriture ne rende la main.
    if (identical(_markOnlyWrites[id], next)) _markOnlyWrites.remove(id);
    return const Right<ZFailure, Unit>(unit);
  });

  // ───────────────────────── Écritures ─────────────────────────────

  /// Persiste [item] (écrasement JSON total keyé par son `id`) puis relit
  /// l'entrée pour un round-trip fidèle. Note : re-`put` d'une entité
  /// soft-deletée la **RESSUSCITE** (`is_deleted` forcé à `false` par [_encode]
  /// — cohérent avec [putMerged], qui préserve le merge LWW).
  @override
  Future<ZResult<T>> put(T item) => _guard(() async {
    // Matérialisation de l'éphémère (AD-14, invariant porté par le store).
    // Consulter `isEphemeral`, pas `id == null` : une entité
    // dont l'`id` est NON-NULLABLE (ex. `ZMindmap`, `isEphemeral =>
    // id.isEmpty`) n'est jamais `null` — le test direct la déclarerait à
    // tort matérialisée et écrirait un document de clé VIDE.
    final id = item.isEphemeral ? _idFactory() : item.id!;
    final map = _encode(item, id);
    await _box.put(id, jsonEncode(map));

    // Round-trip fidèle : relecture + re-décodage de l'entrée persistée.
    final reread = _rawMap(id, _box.get(id));
    final decoded = reread == null ? null : _decodeEntity(id, reread);
    if (decoded == null) {
      return Left<ZFailure, T>(
        ZDomainFailure('Entité écrite mais non re-décodable (kind=$_kind)'),
      );
    }
    return Right<ZFailure, T>(decoded);
  });

  /// Écriture PRÉSERVANTE : fusionne la map de [item] PAR-DESSUS le
  /// document brut existant. Une clé présente en base mais absente de [item]
  /// (autre hôte, champ hors-codegen non relu) **survit**.
  ///
  /// Le merge est fait sur la **map brute** stockée — seule couche qui voit les
  /// clés non mappées : décoder en `T` puis ré-encoder les perdrait, sauf
  /// celles que `extra` a capturées. On lit donc le JSON brut et on superpose
  /// `{...existant, ...encodé}` : l'encodé (donc [item] + méta fraîche) gagne
  /// par clé, l'existant-seul survit. Absent en base ⇒ création (= [put]).
  @override
  Future<ZResult<T>> putMerged(T item) => _guard(() async {
    // Consulter `isEphemeral`, pas `id == null` : une entité
    // dont l'`id` est NON-NULLABLE (ex. `ZMindmap`, `isEphemeral =>
    // id.isEmpty`) n'est jamais `null` — le test direct la déclarerait à
    // tort matérialisée et écrirait un document de clé VIDE.
    final id = item.isEphemeral ? _idFactory() : item.id!;
    final encoded = _encode(item, id);
    final existing = _rawMap(id, _box.get(id));
    final merged = existing == null
        ? encoded
        : <String, dynamic>{...existing, ...encoded};
    await _box.put(id, jsonEncode(merged));

    final reread = _rawMap(id, _box.get(id));
    final decoded = reread == null ? null : _decodeEntity(id, reread);
    if (decoded == null) {
      return Left<ZFailure, T>(
        ZDomainFailure('Entité fusionnée mais non re-décodable (kind=$_kind)'),
      );
    }
    return Right<ZFailure, T>(decoded);
  });

  @override
  Future<ZResult<Unit>> softDelete(String id) =>
      _setDeletedFlag(id, deleted: true);

  @override
  Future<ZResult<Unit>> restore(String id) =>
      _setDeletedFlag(id, deleted: false);

  /// Purge physique par identité : `box.delete(id)`, **sans**
  /// tombstone. Idempotent — purger un `id` absent est un succès.
  @override
  Future<ZResult<Unit>> purge(String id) => _guard(() async {
    await _box.delete(id);
    return Right<ZFailure, Unit>(unit);
  });

  /// Bascule `is_deleted` **hors-entité** (aucun champ métier touché), réécrit
  /// `updated_at` (ISO-8601) et marque l'écriture comme non confirmée. `id`
  /// absent → `Left(ZNotFoundFailure)`. **Jamais** de `box.delete` (soft-delete par drapeau — la propagation distante est
  /// portée par la couche de synchronisation offline-first).
  Future<ZResult<Unit>> _setDeletedFlag(String id, {required bool deleted}) =>
      _guard(() async {
        if (!_box.containsKey(id)) {
          return Left<ZFailure, Unit>(
            ZNotFoundFailure('Entité introuvable', id: id, entity: _kind),
          );
        }
        final map = _rawMap(id, _box.get(id));
        if (map == null) {
          return Left<ZFailure, Unit>(
            ZNotFoundFailure('Entrée corrompue', id: id, entity: _kind),
          );
        }
        map[_kIsDeleted] = deleted;
        map[_kUpdatedAt] = _clock().toIso8601String();
        map[_kUnsent] = _newMark();
        await _box.put(id, jsonEncode(map));
        return Right<ZFailure, Unit>(unit);
      });

  @override
  Future<ZResult<Unit>> clear() => _guard(() async {
    await _box.clear();
    return Right<ZFailure, Unit>(unit);
  });

  /// Libère TOUTES les ressources restantes : annule les abonnements `box.watch()`
  /// et ferme les `StreamController` encore vivants (ceux dont le flux a déjà été
  /// annulé se sont auto-libérés via `onCancel`), puis ferme la box si
  /// elle est **possédée** ([_ownsBox], ouverte par [openBox]).
  ///
  /// **Fermeture NON attendable (fire-and-forget) :** le contrat de port
  /// [dispose] est `void` ; la fermeture de la box possédée (`_box.close()`,
  /// asynchrone) est donc lancée sans être attendue. Le Future correspondant est
  /// néanmoins capturé dans [closedForTest] pour permettre à un test de
  /// synchroniser son `tearDown`/`Hive.close()` sur la fin RÉELLE de la
  /// fermeture (au lieu d'un délai fixe fragile). En prod, l'app dispose au
  /// shutdown : l'absence d'attente est sans conséquence.
  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
    for (final controller in _controllers) {
      unawaited(controller.close());
    }
    _controllers.clear();
    if (_ownsBox) {
      _closing = _box.close();
      unawaited(_closing!);
    }
  }
}
