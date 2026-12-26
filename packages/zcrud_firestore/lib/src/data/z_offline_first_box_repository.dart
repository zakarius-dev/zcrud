/// Base **offline-first bi-topologie** `ZOfflineFirstBoxRepository<T>` :
/// implémentation du **point d'extension `persist`** du Template Method
/// `ZStudyRepository<T>` — store local **autoritaire**, Firestore
/// **fire-and-forget**, merge **Last-Write-Wins sur `updated_at` HORS-ENTITÉ**,
/// filtrage `hasPendingWrites` des échos locaux, renvoi à la fusion des écritures
/// non parvenues, chemins résolus par [ZFirestorePathResolver] (flat / nested /
/// global).
///
/// Cette base factorise, en une seule implémentation, le motif offline-first
/// répété par une quinzaine de dépôts quasi identiques dans les applications
/// consommatrices — débarrassé du CRUD quasi-réflexif `T.toString()` (banni).
///
/// ## Étend le Template Method (pas `ZSyncableRepository`)
///
/// `extends ZStudyRepository<T>` (kernel) : `save` (concret, `@nonVirtual`) est
/// **hérité** — il appelle `validate(item)` PUIS, **seulement si `Right`**, le
/// [persist] `@protected` implémenté ici. **On ne re-déclare JAMAIS `save`** (un
/// override casserait la garde métier). Un `validate → Left` **bloque** l'écriture
/// bout-en-bout (aucun `put` local, aucun push Firestore).
///
/// ## COMPOSE la couche de stockage local (AD-4), n'en duplique rien
///
/// Le store local ([ZLocalStore], défaut `HiveZLocalStore`) est **injecté** : tout
/// le décodage défensif Hive / `_readEntry` / `_softDeleteInBox` vit **là**, pas
/// ici (aucun `Box` brut re-détenu). Ce dépôt **ajoute** par-dessus : (1) un
/// **listener temps réel** cross-device (`snapshots(includeMetadataChanges:true)`),
/// (2) le **filtrage `hasPendingWrites`** des échos locaux, (3) le **résolveur
/// bi-topologie**, (4) une **merge-key hors-entité** paramétrable pour les entités
/// **sans `T.updatedAt`** (cas `ZMindmap`).
///
/// ## AD-5/AD-11 — isolation backend
///
/// `cloud_firestore` est importé ici mais **aucun** type Firestore
/// (`CollectionReference`/`Query`/`Timestamp`/`DocumentSnapshot`/`WriteBatch`/
/// `FirebaseException`) ne fuit dans une **signature publique** : toutes restent
/// `ZResult<…>` / `Stream<List<T>>` **nues** / `String`. L'injection d'une
/// instance `FirebaseFirestore` et d'un [ZLocalStore] est la SEULE couture.
///
/// ## AD-9/AD-16 — offline-first
///
/// Le **local fait autorité** : lectures et écritures passent d'abord par lui ; le
/// résultat local est renvoyé **dès son succès** (`unawaited` sur la propagation
/// distante — une panne réseau ne casse **jamais** le succès local). Le merge LWW
/// lit `updated_at` **de la méta hors-entité** ([ZSyncMeta]), **jamais** un champ
/// `T.updatedAt` interne. `is_deleted`/`updated_at` vivent **uniquement**
/// dans l'enveloppe stockée, **jamais** dans le corps métier `toMap`.
///
/// ## AD-10 — décodage cloud CONTEXTUALISÉ
///
/// Le décodage des documents cloud (merge, listener, `sync`) passe par la fonction
/// [decode] **threadée au [ZDecodeContext]** (voie `ZcrudRegistry.decode`) : le
/// slot `extension` **typé** (ex. `ZNoteAudio`) et la provenance `source`
/// **survivent** au round-trip cloud→merge→local. Un
/// document corrompu est **écarté + loggé**, jamais un `throw` (AD-10).
library;

// `prefer_initializing_formals` : FAUX POSITIF (champ privé exposé en paramètre
// nommé — `this._x` interdit par Dart). Désactivé au niveau fichier, comme sur
// les autres dépôts offline-first du package.
// ignore_for_file: prefer_initializing_formals

import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart' show mapEquals, visibleForTesting;
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_study_kernel/zcrud_study_kernel.dart';

import 'z_firestore_path_resolver.dart';
import 'z_unsent_writes_store.dart';

/// Journal minimal **neutre** (aucune dépendance backend). Un échec distant
/// best-effort, un document corrompu ou une erreur de listener est **loggé** ici
/// avant d'être avalé/écarté — jamais silencieux (AD-10/AD-11). Même convention
/// de journalisation que les autres dépôts offline-first du package.
typedef ZOfflineFirstBoxLog =
    void Function(String message, {Object? error, StackTrace? stackTrace});

void _noopLog(String message, {Object? error, StackTrace? stackTrace}) {}

/// Envoi décidé par une fusion : la version locale partie, et le rang de la vue
/// serveur à ce moment-là.
class _ZResend {
  _ZResend(this.version, this.serverRank);

  final DateTime? version;
  final int serverRank;
  bool failed = false;
}

/// Base offline-first bi-topologie pour l'agrégat [T].
///
/// **Injection** (aucun singleton — testabilité) :
/// - [local] : le store local **autoritaire** ([ZLocalStore], défaut
///   `HiveZLocalStore`) — source de `_readEntry`/décodage défensif ;
/// - [firestore] : l'instance `FirebaseFirestore` (SEULE couture backend) ;
/// - [resolver] : la table de topologie ([ZFirestorePathResolver]) ;
/// - [kind] : le discriminant de collection (clé de la table de topologie) ;
/// - [decode] : décodage cloud **context-porté** (`registry.decode`) ;
/// - [encode] : sérialisation du corps métier (sans clés réservées) ;
/// - [userId]/[parentId] : contexte de topologie (nested/user-scopé) ;
/// - [isConnected] : couture de connectivité optionnelle (court-circuit `sync`) ;
/// - [logger] : journal neutre optionnel ;
/// - [autoListen] : démarre le listener temps réel à la construction (défaut
///   `true` ; `false` pour piloter la synchro à la main / en test) ;
/// - [isForeign] : entrée qu'une fusion ne doit pas envoyer. Par défaut, celle
///   dont le corps porte un propriétaire (`user_id`, `userId`, `owner_id` ou
///   `ownerId`) différent de [userId].
///
/// ## Renvoi des écritures non parvenues
///
/// Chaque fusion — écoute temps réel ou [sync] — envoie au distant :
///
/// - une entrée **strictement plus récente** que son document distant,
///   suppression comprise, **si sa dernière écriture locale n'a pas été
///   confirmée** par le serveur ;
/// - une entrée **vivante absente** du distant.
///
/// Savoir ce qui n'est pas confirmé demande un store local qui implémente
/// [ZUnsentWritesStore] : `HiveZLocalStore` et les stores de ce paquet qui
/// l'enveloppent. Avec un autre store, seules les entrées absentes partent. Une
/// entrée sans marque — écrite par `applyMerged`, ou enregistrée avant que le
/// store ne tienne ces marques — n'est pas renvoyée si son document existe : la
/// réenregistrer l'envoie.
///
/// La marque est levée quand un envoi aboutit (enregistrement, suppression,
/// restauration ou renvoi), quand le serveur montre la même date que le local,
/// ou quand le local adopte la version du serveur. Une écriture faite pendant un
/// envoi garde sa marque.
///
/// L'arbitrage porte sur `updated_at`, et à date égale rien n'est écrit. La date
/// envoyée est celle de l'entrée locale, et le document distant est remplacé en
/// entier. Une application qui écrit dans la même collection doit donc tenir
/// `updated_at`, sans quoi un envoi en attente peut réécrire sa modification.
///
/// Rien n'est envoyé ni confirmé :
///
/// - d'après un instantané servi par le cache de Firestore ;
/// - d'après un document qui porte des écritures en attente.
///
/// Rien n'est envoyé :
///
/// - sur un document distant illisible, ou sans `updated_at` lisible ;
/// - pour une entrée d'un autre propriétaire (voir [isForeign]).
///
/// Un envoi refusé est silencieux (signalé à [logger]). Chaque appel à [sync]
/// retente tout ce qui reste à envoyer. L'écoute, elle, n'envoie pas deux fois
/// une version acceptée et ne retente une version refusée que lorsque le serveur
/// apporte un changement.
///
/// **Recherche déléguée** : ce dépôt rend le snapshot local **complet** et ne
/// traduit aucun `ZDataRequest` (recherche comprise). Il le **déclare** par le
/// mixin `ZDelegatesSearch` : un listing assemblé au-dessus filtre alors le
/// terme saisi par le moteur du socle, au lieu d'afficher une barre inerte. Le
/// jeu étant déjà lu en entier, cette voie ne coûte aucune lecture de plus.
class ZOfflineFirstBoxRepository<T extends ZEntity> extends ZStudyRepository<T>
    with ZDelegatesSearch<T> {
  /// Construit la base offline-first par **composition** du store local et d'un
  /// accès Firestore résolu par [resolver].
  ZOfflineFirstBoxRepository({
    required ZLocalStore<T> local,
    required FirebaseFirestore firestore,
    required ZFirestorePathResolver resolver,
    required String kind,
    required T Function(Map<String, dynamic> map) decode,
    required Map<String, dynamic> Function(T value) encode,
    String? userId,
    String? parentId,
    Future<bool> Function()? isConnected,
    ZOfflineFirstBoxLog? logger,
    ZClock? clock,
    bool autoListen = true,
    bool Function(T entity)? isForeign,
  }) : _local = local,
       // Même source de temps que le store local, pour que le push
       // distant et l'écriture locale portent une estampille cohérente.
       _clock = clock ?? ZSystemClock.utc,
       _firestore = firestore,
       _resolver = resolver,
       _kind = kind,
       _decode = decode,
       _encode = encode,
       _userId = userId,
       _parentId = parentId,
       _isConnected = isConnected,
       _isForeign = isForeign,
       _log = logger ?? _noopLog {
    if (autoListen) _startListener();
  }

  final ZLocalStore<T> _local;

  /// Source de temps de la clé LWW `updated_at` du push distant.
  final ZClock _clock;
  final FirebaseFirestore _firestore;
  final ZFirestorePathResolver _resolver;
  final String _kind;
  final T Function(Map<String, dynamic> map) _decode;
  final Map<String, dynamic> Function(T value) _encode;
  final String? _userId;
  final String? _parentId;
  final Future<bool> Function()? _isConnected;
  final bool Function(T entity)? _isForeign;
  final ZOfflineFirstBoxLog _log;

  /// Clé snake_case de l'identité logique écrite dans le corps (invariant
  /// clé↔corps).
  static const String _kId = 'id';

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _listenerSub;
  bool _disposed = false;

  /// Dernier envoi décidé par une fusion, par `id`.
  final Map<String, _ZResend> _resends = <String, _ZResend>{};

  /// Dates du dernier instantané serveur vu par l'écoute, et son rang.
  Map<String, DateTime?> _serverView = const <String, DateTime?>{};
  int _serverRank = 0;

  // ───────────────────────── Chemins (résolveur bi-topologie) ────────────────

  /// Résout le chemin de collection du [_kind] pour le contexte courant
  /// ([_userId]/[_parentId]). [collectionIdOverride] (le `collectionId?` du port
  /// `persist`) **remplace** le `parentId` (topologie nested) ; il
  /// est **ignoré** par les topologies flat/global (le résolveur ne le lit pas).
  ZResult<String> _collectionPath({String? collectionIdOverride}) =>
      _resolver.resolveCollection(
        kind: _kind,
        userId: _userId,
        parentId: collectionIdOverride ?? _parentId,
      );

  CollectionReference<Map<String, dynamic>> _collection(String path) =>
      _firestore.collection(path);

  /// Énumère les **identifiants des parents** existants au cloud pour ce `kind`
  /// *nested* (ex. les `folderId` de `users/{uid}/study_folders`).
  ///
  /// ## Le problème que cela résout
  ///
  /// Un repository folder-scopé est figé sur **un** `parentId` : son [sync] ne
  /// couvre que ce dossier. Un hôte multi-dossiers devait donc connaître la liste
  /// des dossiers **avant** de construire ses repos — or sa seule source était le
  /// **store local**. La découverte devenait circulaire : sur un appareil **neuf**
  /// (réinstallation, nouveau téléphone, logout/login) le local est vide ⇒ aucun
  /// dossier découvert ⇒ `sync()` ne parcourt rien ⇒ les données cloud ne
  /// redescendent **jamais**. Et comme `sync()` rend `Right(unit)`, le mode
  /// dégradé est **indiscernable** de « l'utilisateur n'a rien » : succès
  /// silencieux, liste vide, données pourtant intactes au cloud.
  ///
  /// Faute de cette API, un hôte devait interroger `FirebaseFirestore`
  /// **lui-même** — perçant l'isolation backend (AD-5/AD-11) pour une opération
  /// qui relève du repository.
  ///
  /// ## Contrat
  ///
  /// Signature **nue** (AD-5) : aucun type `cloud_firestore` n'apparaît.
  /// `Left(ZDomainFailure)` si le `kind` n'est pas *nested* ou si le `userId`
  /// manque ; `Left(ZServerFailure)` sur panne réseau — **jamais** une liste vide
  /// silencieuse, précisément le mode que cette API existe pour éliminer.
  @override
  Future<ZResult<List<String>>> listParentIds() async {
    final resolved = _resolver.resolveParentCollection(
      kind: _kind,
      userId: _userId,
    );
    final path = resolved.fold<String?>((_) => null, (p) => p);
    if (path == null) {
      return Left<ZFailure, List<String>>(
        resolved.swap().getOrElse(
          () => const ZDomainFailure('chemin parent non résolu'),
        ),
      );
    }
    try {
      final snap = await _collection(path).get();
      return Right<ZFailure, List<String>>(<String>[
        for (final d in snap.docs) d.id,
      ]);
    } on Object catch (e, s) {
      _log(
        'listParentIds a échoué (kind=$_kind, path=$path)',
        error: e,
        stackTrace: s,
      );
      return Left<ZFailure, List<String>>(
        ZServerFailure('Énumération des parents impossible : $e'),
      );
    }
  }

  // ───────────────────────── (Dé)codage cloud (AD-10) ─────────────────

  /// Décodage **DÉFENSIF + CONTEXTUALISÉ** (AD-10) d'un document cloud : injecte
  /// l'`id` du document, normalise `updated_at` (Timestamp→ISO) puis décode par la
  /// voie [_decode] **threadée au [ZDecodeContext]** (l'`extension`/`source` typée
  /// survit). Un document non décodable → `null` (écarté + loggé), jamais un
  /// `throw`.
  T? _decodeCloud(String id, Map<String, dynamic> data) {
    final map = <String, dynamic>{...data, _kId: id};
    _normalizeMetaIso(map);
    try {
      return _decode(map);
    } on Object catch (e, s) {
      _log(
        'document cloud non décodable (kind=$_kind, id=$id) — écarté',
        error: e,
        stackTrace: s,
      );
      return null;
    }
  }

  /// Normalise en String ISO-8601 **TOUT** horodatage lu au format Firestore
  /// natif (`Timestamp`, `DateTime`, forme sérialisée `{_seconds,_nanoseconds}`)
  /// — **pas seulement** la clé LWW.
  ///
  /// ## Pourquoi systématique, et non une liste de clés déclarée
  ///
  /// Restreindre cette normalisation à la seule clé [ZSyncMeta.kUpdatedAt]
  /// laisserait tout AUTRE champ porteur d'un `Timestamp` transmis **brut** à
  /// [_decode] : or les entités `Z*` sont **backend-agnostiques par conception**
  /// (AD-16 — `Timestamp` est confiné à ce package), leur `fromMap` généré ne
  /// sait décoder ni `Timestamp` ni `{_seconds,_nanoseconds}`, et le champ
  /// retomberait silencieusement à **`null`**. Un hôte dont la production écrit
  /// ses dates en `Timestamp` natif perdrait alors la date de TOUS ses
  /// enregistrements, sans erreur ni avertissement.
  ///
  /// Une liste `dateKeys` déclarée par l'hôte aurait été un second inventaire à
  /// tenir juste — et en oublier une clé reproduit exactement la perte. Ici
  /// aucune configuration n'est requise : un `Timestamp` est **sans ambiguïté**
  /// temporel, et le convertir est précisément ce qu'AD-16 exige. Un hôte n'a
  /// aucun usage légitime d'un `Timestamp` brut dans son domaine.
  ///
  /// **Récursif** : un horodatage imbriqué (sous-map / liste) pose le même
  /// problème et est traité de même. **DÉFENSIF (AD-10)** : toute valeur
  /// non-temporelle traverse **intacte**, jamais de `throw`.
  void _normalizeMetaIso(Map<String, dynamic> map) {
    for (final key in map.keys.toList()) {
      map[key] = _normalizeTemporalDeep(map[key]);
    }
  }

  /// Convertit récursivement tout horodatage backend en String ISO-8601.
  /// Retourne la valeur **inchangée** si elle n'est pas temporelle (AD-10).
  Object? _normalizeTemporalDeep(Object? value) {
    // Une String déjà ISO n'est PAS retouchée (idempotence) ; on ne convertit
    // que les formes backend, jamais du texte que l'hôte pourrait avoir voulu.
    if (value is Timestamp || value is DateTime) {
      return _timeFromRaw(value)?.toIso8601String() ?? value;
    }
    if (value is Map) {
      // Forme sérialisée `{_seconds,_nanoseconds}` → horodatage complet.
      if (value['_seconds'] is int) {
        final t = _timeFromRaw(value);
        if (t != null) return t.toIso8601String();
      }
      return <String, dynamic>{
        for (final e in value.entries)
          '${e.key}': _normalizeTemporalDeep(e.value),
      };
    }
    if (value is List) {
      return value.map<Object?>(_normalizeTemporalDeep).toList();
    }
    return value;
  }

  /// Lit un horodatage **tolérant** (AD-10) : `Timestamp` natif, `DateTime`, forme
  /// sérialisée `{_seconds,_nanoseconds}` ou String ISO-8601 → `DateTime` UTC ;
  /// toute autre valeur → `null`. C'est **la** brique de comparaison LWW cloud
  /// brute. Jamais de `throw`.
  DateTime? _timeFromRaw(Object? value) {
    if (value is Timestamp) return value.toDate().toUtc();
    if (value is DateTime) return value.toUtc();
    if (value is String) return DateTime.tryParse(value)?.toUtc();
    if (value is Map) {
      final seconds = value['_seconds'];
      final nanos = value['_nanoseconds'];
      if (seconds is int) {
        final micros =
            seconds * Duration.microsecondsPerSecond +
            (nanos is int ? nanos ~/ 1000 : 0);
        return DateTime.fromMicrosecondsSinceEpoch(micros, isUtc: true);
      }
    }
    return null;
  }

  /// Construit la map d'écriture cloud : `id` + méta ([isoUpdatedAt]/[isDeleted])
  /// PUIS le corps métier — **stripé de ses clés réservées** ([ZSyncMeta.
  /// stripReserved]). Le strip est **LOAD-BEARING** : le corps est
  /// épandu **en dernier**, donc sans strip une clé `updated_at`/`is_deleted`
  /// **fuitée** par [_encode] écraserait la méta autoritaire (merge corrompu).
  /// Aucun `Timestamp` brut : `updated_at` reste ISO-8601 (AD-9).
  Map<String, dynamic> _cloudMap({
    required T entity,
    required String id,
    required String? isoUpdatedAt,
    required bool isDeleted,
  }) => <String, dynamic>{
    _kId: id,
    ZSyncMeta.kUpdatedAt: isoUpdatedAt,
    ZSyncMeta.kIsDeleted: isDeleted,
    // Corps métier épandu EN DERNIER, débarrassé des clés réservées : il ne
    // peut donc PAS clobberer la méta ci-dessus.
    ...ZSyncMeta.stripReserved(_encode(entity)),
  };

  // ───────────────────────── persist offline-first ──────────────────────

  /// Écriture protégée (point d'extension du Template Method) **offline-first** :
  /// (1) `local.put(item)` — **matérialise l'éphémère** (attribution d'`id`
  /// opaque, AD-14) et réécrit `is_deleted:false`/`updated_at=now` ([ZSyncMeta]) ;
  /// (2) renvoie le **résultat local DÈS son succès** ; (3) pousse au Firestore
  /// résolu en **fire-and-forget** (`unawaited`) — un échec distant est **loggé**
  /// puis **avalé** (AD-9), **jamais** propagé.
  ///
  /// **JAMAIS appelé si `validate → Left`** (garanti par le Template Method `save`
  /// hérité) : un rejet métier bloque `put` local ET push.
  ///
  /// [collectionId] (compat port) **remplace** le `parentId` de topologie nested ;
  /// ignoré par les topologies flat/global.
  @override
  Future<ZResult<T>> persist(T item, {String? collectionId}) async {
    final localRes = await _local.put(item);
    return localRes.fold(
      (failure) => Left<ZFailure, T>(failure), // échec local : renvoyé tel quel
      (saved) {
        // AD-9 fire-and-forget STRICT : on rend la main DÈS le succès local, sans
        // attendre la propagation distante (`unawaited`). Attendre le push
        // bloquerait `persist` le temps d'un timeout réseau hors-ligne.
        unawaited(_bestEffortPushFresh(saved, collectionId: collectionId));
        return Right<ZFailure, T>(saved);
      },
    );
  }

  /// Écriture protégée **PRÉSERVANTE** : identique à [persist] mais
  /// le store **fusionne** au lieu d'écraser ([ZLocalStore.putMerged]). Le push
  /// distant reste inchangé — il pousse l'entité fusionnée relue localement.
  ///
  /// **Le push distant, lui, reste un `set` écrasant** : la fusion protège le
  /// document LOCAL (source de vérité offline-first, AD-9). Un autre hôte qui
  /// aurait écrit des clés **uniquement au cloud** sans passer par le store local
  /// n'est pas couvert — cas hors périmètre offline-first (le local fait autorité).
  @override
  Future<ZResult<T>> persistMerging(T item, {String? collectionId}) async {
    final localRes = await _local.putMerged(item);
    return localRes.fold((failure) => Left<ZFailure, T>(failure), (saved) {
      unawaited(_bestEffortPushFresh(saved, collectionId: collectionId));
      return Right<ZFailure, T>(saved);
    });
  }

  /// Pousse [saved] (matérialisé) au Firestore résolu avec une méta **fraîche**
  /// (`updated_at=now`, `is_deleted:false`) — best-effort (échec loggé + avalé).
  /// Un envoi abouti lève la marque de l'écriture envoyée.
  Future<void> _bestEffortPushFresh(T saved, {String? collectionId}) async {
    final id = saved.id;
    if (id == null) return; // défensif : put a matérialisé l'id
    // La date est celle de l'appel, prise avant tout `await` : une suppression
    // faite entre-temps reste plus récente que ce qui part ici.
    final iso = _clock().toIso8601String();
    // La marque est lue AVANT le contenu envoyé : une écriture intercalée en
    // pose une autre, que la confirmation laisse alors en place.
    final mark = await _unsentMarkOf(id);
    final current = mark == null
        ? null
        : (await _local.getById(id)).fold<T?>((_) => null, (value) => value);
    final sent = await _bestEffortSet(
      docId: id,
      map: _cloudMap(
        entity: current ?? saved,
        id: id,
        isoUpdatedAt: iso,
        isDeleted: false,
      ),
      collectionIdOverride: collectionId,
      label: 'persist→push (id=$id)',
    );
    // Contenu non relu (supprimé entre-temps) : rien n'est confirmé.
    if (sent && mark != null && current != null) await _confirmSent(id, mark);
  }

  /// Les marques des écritures locales non confirmées ; aucune quand le store ne
  /// les suit pas, ou ne peut pas les lire.
  Future<Map<String, String>> _unsentMarks() async {
    final res = await zUnsentMarksOf(_local);
    return res.fold((failure) {
      _log('écritures non confirmées illisibles : ${failure.message}');
      return const <String, String>{};
    }, (marks) => marks);
  }

  /// La marque de [id] seule : le coût d'un enregistrement ne doit pas croître
  /// avec la taille de la box.
  Future<String?> _unsentMarkOf(String id) async {
    final res = await zUnsentMarkOf(_local, id);
    return res.fold((failure) {
      _log('écritures non confirmées illisibles : ${failure.message}');
      return null;
    }, (mark) => mark);
  }

  /// Lève la marque [mark] de [id] : cette écriture est au serveur.
  Future<void> _confirmSent(String id, String mark) async {
    final res = await zConfirmSentOn(_local, id, mark);
    res.leftMap(
      (failure) => _log(
        'écriture envoyée non confirmée (id=$id) : ${failure.message}',
      ),
    );
  }

  /// Pousse une [entry] (méta **verbatim** — jamais `now()`) au Firestore résolu —
  /// voie du **renvoi** par la fusion et de la propagation d'un tombstone. Rend
  /// `true` ssi l'écriture a abouti.
  Future<bool> _bestEffortPushEntry(ZSyncEntry<T> entry) async {
    final id = entry.entity.id;
    if (id == null) return false;
    return _bestEffortSet(
      docId: id,
      map: _cloudMap(
        entity: entry.entity,
        id: id,
        isoUpdatedAt: entry.meta.updatedAt?.toIso8601String(),
        isDeleted: entry.meta.isDeleted,
      ),
      collectionIdOverride: null,
      label: 'catch-up→push (id=$id)',
    );
  }

  /// Envoie [entry] depuis une fusion, sauf si elle appartient à un autre
  /// compte. Depuis l'écoute, une même version locale n'est envoyée qu'une fois ;
  /// après un échec, elle repart quand la vue serveur a changé. Un envoi abouti
  /// lève la marque [mark], lue avant [entry].
  void _resend(
    ZSyncEntry<T> entry, {
    required String? mark,
    required bool fromListener,
  }) {
    final id = entry.id;
    if (id == null || _ownedBySomeoneElse(entry.entity)) return;
    final previous = _resends[id];
    // Sans cette retenue, l'écoute boucle : un envoi refusé par les règles rend
    // la vue d'avant, et un serveur qui réécrit `updated_at` avec une date plus
    // ancienne rend le local « plus récent » à chaque écho.
    if (fromListener &&
        previous != null &&
        previous.version == entry.updatedAt &&
        !(previous.failed && previous.serverRank != _serverRank)) {
      return;
    }
    final attempt = _ZResend(entry.updatedAt, _serverRank);
    _resends[id] = attempt;
    unawaited(
      _bestEffortPushEntry(entry).then((sent) async {
        attempt.failed = !sent;
        if (sent && mark != null) await _confirmSent(id, mark);
      }),
    );
  }

  /// Compare les dates d'un instantané serveur à celles du précédent. Le retour
  /// arrière d'un envoi refusé rend la vue d'avant : il ne relance rien.
  void _noteServerView(List<MapEntry<String, Map<String, dynamic>>> docs) {
    final view = <String, DateTime?>{
      for (final doc in docs)
        doc.key: _timeFromRaw(doc.value[ZSyncMeta.kUpdatedAt]),
    };
    if (mapEquals(view, _serverView)) return;
    _serverView = view;
    _serverRank++;
  }

  /// Propage un **tombstone** pour [id] en **AWAITANT** le push et en
  /// **rapportant** son succès.
  ///
  /// Contrairement à [_bestEffortPushEntry], l'échec n'est PAS avalé : purger
  /// l'entrée locale sans savoir si le tombstone a atteint le cloud provoquerait
  /// une **résurrection** au prochain `sync()`. Le succès est donc la condition
  /// de la purge.
  Future<bool> _propagateTombstoneAwaited(String id) async {
    final mark = await _unsentMarkOf(id); // avant le contenu envoyé
    final entries = await _local.syncEntries();
    return entries.fold((_) async => false, (list) async {
      for (final e in list) {
        if (e.id != id) continue;
        final entity = e.entity;
        final entityId = entity.id;
        if (entityId == null) return false;
        final sent = await _setReportingSuccess(
          docId: entityId,
          map: _cloudMap(
            entity: entity,
            id: entityId,
            isoUpdatedAt: e.meta.updatedAt?.toIso8601String(),
            isDeleted: e.meta.isDeleted,
          ),
          label: 'purge→tombstone (id=$id)',
        );
        // La purge peut encore échouer : l'entrée restante n'est plus à envoyer.
        if (sent && mark != null) await _confirmSent(id, mark);
        return sent;
      }
      return false; // entrée introuvable : rien à propager, donc rien à purger
    });
  }

  /// `set` distant **awaité** qui rend `true` ssi l'écriture a réellement abouti.
  Future<bool> _setReportingSuccess({
    required String docId,
    required Map<String, dynamic> map,
    required String label,
  }) async {
    final pathRes = _collectionPath(collectionIdOverride: null);
    return pathRes.fold(
      (failure) async {
        _log(
          'propagation abandonnée ($label) : chemin non résolu — '
          '${failure.message}',
        );
        return false;
      },
      (path) async {
        try {
          await _collection(path).doc(docId).set(map);
          return true;
        } on Object catch (e, s) {
          _log('propagation échouée ($label)', error: e, stackTrace: s);
          return false;
        }
      },
    );
  }

  /// Écriture distante **best-effort** unique : résout le chemin, `set` le doc ;
  /// tout échec (chemin `Left`, `FirebaseException`, exception) est **loggé** puis
  /// **avalé** (AD-9/AD-11) — le local reste autoritaire. Rend `true` ssi
  /// l'écriture a abouti.
  Future<bool> _bestEffortSet({
    required String docId,
    required Map<String, dynamic> map,
    required String? collectionIdOverride,
    required String label,
  }) async {
    final pathRes = _collectionPath(collectionIdOverride: collectionIdOverride);
    return pathRes.fold(
      (failure) async {
        _log(
          'propagation distante best-effort abandonnée ($label) : chemin non '
          'résolu — ${failure.message}',
        );
        return false;
      },
      (path) async {
        try {
          await _collection(path).doc(docId).set(map);
          return true;
        } on Object catch (e, s) {
          _log(
            'propagation distante best-effort échouée ($label)',
            error: e,
            stackTrace: s,
          );
          return false;
        }
      },
    );
  }

  // ───────────────────────── Lectures = LOCAL autoritaire (AD-9) ──────────────

  @override
  Stream<List<T>> watchAll() => _local.watchAll();

  /// Le port [ZLocalStore] n'expose pas de requête filtrée : le [request] n'est
  /// PAS traduit vers le cache (limitation connue, alignée sur les autres dépôts
  /// offline-first du package). Le flux nu complet est renvoyé — jamais un
  /// `Either` (AD-11).
  @override
  Stream<List<T>> watch(ZDataRequest request) {
    _log(
      'ZOfflineFirstBoxRepository: request non traduit vers le cache '
      '(snapshot local complet) [watch] — dette E9',
    );
    return _local.watchAll();
  }

  @override
  Future<ZResult<List<T>>> getAll({ZDataRequest? request}) {
    if (request != null) {
      _log(
        'ZOfflineFirstBoxRepository: request non traduit vers le cache '
        '(snapshot local complet) [getAll] — dette E9',
      );
    }
    return _local.getAll();
  }

  @override
  Future<ZResult<T>> getById(String id) => _local.getById(id);

  @override
  Future<ZResult<int>> count({ZDataRequest? request}) async {
    if (request != null) {
      _log(
        'ZOfflineFirstBoxRepository: request non traduit vers le cache '
        '(snapshot local complet) [count] — dette E9',
      );
    }
    final res = await _local.getAll();
    return res.map((list) => list.length);
  }

  // ───────────────────────── Écritures locales + propagation ──────────────────

  @override
  Future<ZResult<Unit>> softDelete(String id) async {
    final localRes = await _local.softDelete(id);
    localRes.fold(
      (_) {},
      (_) => unawaited(_bestEffortPropagateFromLocal(id, 'softDelete→push')),
    );
    return localRes;
  }

  /// Expose la méta de sync **depuis le PORT** — délègue au store
  /// local, source de vérité offline-first (AD-9). Inclut les tombstones.
  @override
  Future<ZResult<List<ZSyncEntry<T>>>> getAllWithMeta() => _local.syncEntries();

  /// Purge locale APRÈS propagation d'un tombstone.
  ///
  /// Séquence, et l'ordre est la correction :
  /// 1. `softDelete` **local** — crée la méta `is_deleted:true` à propager ;
  /// 2. propagation du tombstone, **AWAITÉE** (contrairement au `softDelete`
  ///    public, fire-and-forget) : sans l'attendre, l'étape 3 retirerait
  ///    l'entrée **avant** que le push ne la lise — le tombstone ne partirait
  ///    jamais et le document **ressusciterait** au `sync()` suivant ;
  /// 3. purge locale **seulement si** la propagation a abouti.
  ///
  /// **Hors-ligne / échec de propagation** : le tombstone local est **CONSERVÉ**
  /// et la purge est **abandonnée** — on retombe exactement sur le comportement
  /// de [softDelete] (l'entrée reste, écartée des lectures, propagée au prochain
  /// `sync()`). C'est un `Right` : la suppression **est** effective des deux
  /// côtés du branchement ; seule l'économie de place est différée. Purger ici
  /// échangerait une entrée résiduelle contre une **résurrection**.
  @override
  Future<ZResult<Unit>> purgeLocalPropagatingTombstone(String id) async {
    final soft = await _local.softDelete(id);
    if (soft.isLeft()) return soft;
    final propagated = await _propagateTombstoneAwaited(id);
    if (!propagated) {
      _log(
        'purgeLocalPropagatingTombstone : propagation non aboutie (id=$id) — '
        'tombstone local CONSERVÉ (purge abandonnée, anti-résurrection)',
      );
      return const Right<ZFailure, Unit>(unit);
    }
    return _local.purge(id);
  }

  @override
  Future<ZResult<Unit>> restore(String id) async {
    final localRes = await _local.restore(id);
    localRes.fold(
      (_) {},
      (_) => unawaited(_bestEffortPropagateFromLocal(id, 'restore→push')),
    );
    return localRes;
  }

  /// Relit l'entrée locale [id] (méta incluse) puis la pousse **verbatim** au
  /// distant (best-effort) — propage un soft-delete (tombstone) ou un restore sans
  /// dériver la méta vers `now()`. Un envoi abouti lève la marque de l'écriture.
  Future<void> _bestEffortPropagateFromLocal(String id, String label) async {
    final mark = await _unsentMarkOf(id); // avant le contenu envoyé
    final entries = await _local.syncEntries();
    await entries.fold((_) async {}, (list) async {
      for (final e in list) {
        if (e.id == id) {
          final sent = await _bestEffortPushEntry(e);
          if (sent && mark != null) await _confirmSent(id, mark);
          return;
        }
      }
    });
  }

  // ───────────────────────── Merge LWW + listener ──────────────────

  /// Merge **Last-Write-Wins** des [cloudDocs] (`id → corps cloud`) avec le
  /// local.
  ///
  /// Pour chaque doc : décodage **contextualisé + défensif** ([_decodeCloud]) ;
  /// comparaison de `updated_at` **hors-entité** — cloud (`_timeFromRaw`) vs local
  /// (`ZSyncEntry.updatedAt`, méta) ; **adoption** (`local.applyMerged`, verbatim
  /// sans `now()`) **ssi** le cloud est **STRICTEMENT plus récent** OU le local est
  /// absent ; **renvoi** du local ([_resend]) **ssi** il est **marqué non
  /// confirmé** et **STRICTEMENT plus récent** ; même date et marque : le serveur
  /// montre la version locale, la marque est levée. Un cloud **sans** horodatage
  /// n'écrase **jamais** un local présent et n'est **jamais** réécrit par lui.
  /// Les locaux **non supprimés** absents du cloud partent aussi.
  ///
  /// [fromCache] suspend les envois et les confirmations, jamais les adoptions.
  /// [pendingIds] (documents portant des écritures en attente) les suspend aussi,
  /// et suspend l'adoption d'une entrée non confirmée : le document n'est alors
  /// que l'écho de sa propre écriture.
  ///
  /// Une panne LOCALE (`syncEntries`/`applyMerged` → `Left`) est une **vraie
  /// erreur** propagée (`Left`) ; le cloud reste best-effort (docs corrompus
  /// ni adoptés ni réécrits).
  Future<ZResult<Unit>> _mergeSnapshotWithLocal(
    List<MapEntry<String, Map<String, dynamic>>> cloudDocs, {
    required bool fromListener,
    required bool fromCache,
    Set<String> pendingIds = const <String>{},
  }) async {
    // Les marques AVANT les entrées : une écriture intercalée en pose une autre,
    // qu'un envoi parti d'ici laisse alors en place.
    final marks = await _unsentMarks();
    final localRes = await _local.syncEntries();
    final localEntries = localRes.fold<List<ZSyncEntry<T>>?>(
      (_) => null,
      (r) => r,
    );
    if (localEntries == null) {
      return localRes.fold(
        (f) => Left<ZFailure, Unit>(f),
        (_) => Right<ZFailure, Unit>(unit), // inatteignable
      );
    }
    final localById = <String, ZSyncEntry<T>>{
      for (final e in localEntries)
        if (e.id != null) e.id!: e,
    };
    final cloudIds = <String>{};
    final adoptions = <String, ZSyncEntry<T>>{};
    // Écritures que le serveur montre : leur marque est à lever.
    final shown = <String, String>{};
    // Un instantané du cache n'établit ni l'absence ni la date d'un document.
    final maySend = !fromCache;
    if (fromListener && maySend) _noteServerView(cloudDocs);

    // Décisions et envois se font d'un seul tenant, sans attente depuis la
    // lecture locale : une purge intercalée ferait repartir une version périmée.
    // Les adoptions, elles, sont appliquées ensuite.
    for (final doc in cloudDocs) {
      final id = doc.key;
      cloudIds.add(id);
      final map = doc.value;
      final entity = _decodeCloud(id, map);
      if (entity == null) continue; // corrompu → écarté + loggé (AD-10)
      // `ZSyncMeta.fromJson` doit lire le map NORMALISÉ : construit sur le map
      // brut, `updatedAt` vaudrait `null` quand le cloud porte un `Timestamp` —
      // et ce `null` serait alors PERSISTÉ. La clé d'arbitrage LWW retomberait
      // donc à vide, exposant les cycles suivants à écraser silencieusement la
      // version la plus récente par la plus ancienne.
      // `_decodeCloud` normalise une COPIE : la normalisation est refaite ici.
      final normalized = <String, dynamic>{...map};
      _normalizeMetaIso(normalized);
      final cloudMeta = ZSyncMeta.fromJson(normalized);
      final cloudTime = _timeFromRaw(normalized[ZSyncMeta.kUpdatedAt]);
      final localEntry = localById[id];
      final localTime = localEntry?.updatedAt;

      // Adopter SSI local absent OU cloud STRICTEMENT plus récent. La clé
      // est TOUJOURS hors-entité (méta) — jamais un `T.updatedAt`. Attention :
      // inverser `isAfter` ferait adopter un cloud plus ANCIEN (régression LWW).
      final mark = marks[id];
      // Écho de l'envoi en attente, daté de l'envoi donc « plus récent » :
      // l'adopter lèverait la marque avant que le serveur ait rien accepté.
      if (mark != null && pendingIds.contains(id)) continue;
      if (localEntry == null ||
          (cloudTime != null &&
              (localTime == null || cloudTime.isAfter(localTime)))) {
        adoptions[id] = ZSyncEntry<T>(entity: entity, meta: cloudMeta);
      } else if (maySend &&
          mark != null &&
          localTime != null &&
          // Un document sans date lisible n'est jamais réécrit : rien ne dit
          // qu'il est plus ancien.
          cloudTime != null &&
          !pendingIds.contains(id)) {
        // Deux bornes : sans la marque, un appareil à l'horloge en avance
        // réécrirait ce qu'un autre a modifié après son envoi ; à date égale
        // rien ne part, sinon une entité sans `==` repartirait à chaque fusion.
        if (localTime.isAfter(cloudTime)) {
          _resend(localEntry, mark: mark, fromListener: fromListener);
        } else {
          shown[id] = mark;
        }
      }
    }

    // Entrées absentes du cloud : seules les non supprimées partent.
    if (maySend) {
      for (final e in localEntries) {
        final id = e.id;
        if (id != null && !e.isDeleted && !cloudIds.contains(id)) {
          _resend(e, mark: marks[id], fromListener: fromListener);
        }
      }
    }

    // Les adoptions d'abord : chaque attente entre la lecture locale et leur
    // application élargit la fenêtre où une version plus récente serait écrasée.
    for (final adoption in adoptions.entries) {
      // Réécrite depuis la lecture : la fusion suivante la réexaminera.
      if (await _unsentMarkOf(adoption.key) != marks[adoption.key]) continue;
      final applied = await _local.applyMerged(adoption.value);
      final failed = applied.fold<ZFailure?>((f) => f, (_) => null);
      if (failed != null) return Left<ZFailure, Unit>(failed);
    }
    for (final seen in shown.entries) {
      await _confirmSent(seen.key, seen.value);
    }
    return Right<ZFailure, Unit>(unit);
  }

  /// Vrai quand l'encodage porte un propriétaire non vide différent de
  /// [_userId]. Une clé absente, un encodage en échec ou un dépôt sans
  /// utilisateur laissent l'entrée partir : le rattrapage historique des
  /// entités sans propriétaire ne change pas.
  bool _ownedBySomeoneElse(T entity) {
    final bool Function(T entity)? custom = _isForeign;
    final bool foreign = custom != null
        ? custom(entity)
        : _defaultForeign(entity);
    if (foreign) {
      _log(
        'catch-up withheld ${entity.id}: owner is not the signed-in user',
      );
    }
    return foreign;
  }

  bool _defaultForeign(T entity) {
    final String? mine = _userId;
    if (mine == null || mine.isEmpty) return false;
    final Map<String, dynamic> map;
    try {
      map = _encode(entity);
    } catch (_) {
      return false;
    }
    const List<String> keys = <String>[
      'user_id',
      'userId',
      'owner_id',
      'ownerId',
    ];
    for (final String key in keys) {
      final Object? value = map[key];
      if (value is String && value.isNotEmpty && value != mine) return true;
    }
    return false;
  }

  /// Traite un lot de documents cloud issus du **listener temps réel** : **skip**
  /// tout écho local non confirmé serveur ([hasPendingWrites] `== true`) —
  /// sinon un merge ré-adopterait la donnée que le local vient de produire. Un
  /// snapshot **confirmé** déclenche le merge LWW. Erreur locale de merge → loggée
  /// (le flux ne throw jamais).
  ///
  /// Résolveur de chemin composé — exposé pour la vérification de CÂBLAGE des
  /// fabriques d'assemblage (ex. `buildFolderScopedStudyRepository`) : un test
  /// peut asserter que la fabrique PUBLIQUE a bien câblé `collection`/
  /// `parentCollection` (le swap au site d'appel de la fabrique rougit alors).
  @visibleForTesting
  ZFirestorePathResolver get resolver => _resolver;

  /// Signature **NEUTRE** (`id → corps`) : aucun type Firestore n'y transite
  /// (AD-5) — le listener extrait les `snap.docs` avant l'appel. Un instantané
  /// [isFromCache] est adopté, mais rien n'est envoyé ni confirmé d'après lui.
  @visibleForTesting
  Future<void> handleCloudSnapshot(
    List<MapEntry<String, Map<String, dynamic>>> cloudDocs, {
    required bool hasPendingWrites,
    bool isFromCache = false,
  }) async {
    if (hasPendingWrites) return; // Sans ce skip, l'écho local re-merge.
    final res = await _mergeSnapshotWithLocal(
      cloudDocs,
      fromListener: true,
      fromCache: isFromCache,
    );
    res.leftMap((f) => _log('merge listener : panne locale — ${f.message}'));
  }

  /// Démarre le listener temps réel `snapshots(includeMetadataChanges:true)` au
  /// chemin résolu. Le chemin non résolu / une erreur de flux est **loggée**
  /// (jamais un `throw` non géré). Idempotent (un seul abonnement).
  void _startListener() {
    if (_listenerSub != null) return;
    final pathRes = _collectionPath();
    pathRes.fold(
      (failure) => _log(
        'listener temps réel non démarré (kind=$_kind) : chemin '
        'non résolu — ${failure.message}',
      ),
      (path) {
        try {
          _listenerSub = _collection(path)
              .snapshots(includeMetadataChanges: true)
              .listen(
                (snap) {
                  unawaited(
                    handleCloudSnapshot(
                      <MapEntry<String, Map<String, dynamic>>>[
                        for (final d in snap.docs) MapEntry(d.id, d.data()),
                      ],
                      hasPendingWrites: snap.metadata.hasPendingWrites,
                      isFromCache: snap.metadata.isFromCache,
                    ),
                  );
                },
                onError: (Object e, StackTrace s) => _log(
                  'listener temps réel en erreur (kind=$_kind)',
                  error: e,
                  stackTrace: s,
                ),
              );
        } on Object catch (e, s) {
          _log(
            'démarrage du listener temps réel en erreur (kind=$_kind)',
            error: e,
            stackTrace: s,
          );
        }
      },
    );
  }

  // ───────────────────────── sync() best-effort one-shot ───────────────

  /// Synchronise **une fois** : pull du snapshot serveur au chemin résolu → merge
  /// LWW cloud→local et envoi de ce qui n'est pas parti (voir « Renvoi des
  /// écritures non parvenues ») → `Right(unit)`. Les envois ne sont pas
  /// attendus. Une réponse servie par le cache de Firestore est adoptée, mais
  /// rien n'est envoyé ni confirmé d'après elle.
  ///
  /// **`Right(unit)` si déconnecté / panne distante** (AD-9) : `isConnected==false`
  /// court-circuite ; une `FirebaseException` (ou un chemin non résolu) est
  /// assimilée à « offline » → `Right(unit)` (loggé), le local **intact**. Une
  /// **panne LOCALE** de merge reste une vraie erreur → `Left` (jamais avalée).
  /// Le *quand*/débounce multi-dépôts reste hors du périmètre de cette méthode
  /// (orchestré en amont).
  @override
  Future<ZResult<Unit>> sync() async {
    final isConnected = _isConnected;
    if (isConnected != null && !await isConnected()) {
      _log('sync: hors-ligne (isConnected=false) — Right(unit) best-effort');
      return Right<ZFailure, Unit>(unit);
    }
    final pathRes = _collectionPath();
    return pathRes.fold(
      (failure) async {
        _log(
          'sync: chemin non résolu — Right(unit) best-effort : '
          '${failure.message}',
        );
        return Right<ZFailure, Unit>(unit);
      },
      (path) async {
        final List<MapEntry<String, Map<String, dynamic>>> docs;
        final bool fromCache;
        final Set<String> pendingIds;
        try {
          final snap = await _collection(path).get();
          docs = <MapEntry<String, Map<String, dynamic>>>[
            for (final d in snap.docs) MapEntry(d.id, d.data()),
          ];
          fromCache = snap.metadata.isFromCache;
          // Un horodatage serveur en attente se lit `null` : sans cette mise à
          // l'écart, le local passerait devant la suppression en cours d'envoi.
          pendingIds = <String>{
            for (final d in snap.docs)
              if (d.metadata.hasPendingWrites) d.id,
          };
        } on FirebaseException catch (e, s) {
          _log(
            'sync: pull distant en échec, assimilé offline → Right(unit) '
            '(kind=$_kind, code=${e.code})',
            error: e,
            stackTrace: s,
          );
          return Right<ZFailure, Unit>(unit);
        } on Object catch (e, s) {
          _log(
            'sync: pull distant en exception, assimilé offline → Right(unit) '
            '(kind=$_kind)',
            error: e,
            stackTrace: s,
          );
          return Right<ZFailure, Unit>(unit);
        }
        // Panne LOCALE de merge → Left (vraie erreur) ; sinon Right(unit).
        return _mergeSnapshotWithLocal(
          docs,
          fromListener: false,
          fromCache: fromCache,
          pendingIds: pendingIds,
        );
      },
    );
  }

  @override
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    final sub = _listenerSub;
    _listenerSub = null;
    if (sub != null) unawaited(sub.cancel());
    _local.dispose();
  }
}
