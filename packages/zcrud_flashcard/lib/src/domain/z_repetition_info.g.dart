// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'z_repetition_info.dart';

// **************************************************************************
// ZcrudModelGenerator
// **************************************************************************

/// Sentinelle « argument non fourni » du `copyWith` généré (reset-null).
const Object? _$undefined = _ZUndefined();

/// Clé de SONDE de la garde d'extensibilité : n'est le nom persisté d'AUCUN
/// champ de schéma, ni une clé réservée (`ZSyncMeta`), ni `source`/`extension`.
const String _$zExtraProbeKey = 'zz__zcrud_extra_probe__';

/// **GARDE EXÉCUTOIRE d'extensibilité** (invariant AD-4) — émise dans le `register…`
/// de toute classe `ZExtensible`.
///
/// ## Ce qu'il fait, et pourquoi il existe
///
/// Il **OBSERVE le POUVOIR** du couple (`fromMap`, `toMap`) au lieu de faire
/// confiance à sa forme : il décode une sonde portant une clé **inconnue du
/// schéma**, puis la ré-encode, et exige que la clé **survive au round-trip
/// COMPLET** — exactement le cycle lecture → écriture d'un store câblé sur
/// `registry.decode`/`registry.encode` (`FirebaseZRepositoryImpl.fromRegistry`).
///
/// Les **DEUX** jambes sont vérifiées, parce que la destruction peut venir de
/// l'une **ou** de l'autre :
///   - **(entrée)** `fromMap` amnésique — délègue à `_$XxxFromMap` (la factory
///     du CODEGEN, qui ne connaît QUE les champs `@ZcrudField`) ou « oublie »
///     `extra:` en recopiant les champs ⇒ `extra` reste VIDE ;
///   - **(sortie)** `toMap` amnésique — n'étale pas `...extra` ⇒ ce qui avait été
///     préservé au décodage n'est **jamais réémis**. Attention : le `toMap()` **généré**
///     (extension `XxxZcrud`) n'étale PAS `extra` : une entité `ZExtensible` qui
///     ne définit pas son propre `toMap()` d'instance tombe dans ce cas.
///
/// Le contrat de **BUILD** vérifie une signature et refuse la délégation nue ; il
/// ne peut pas prouver qu'un corps ré-écrit à la main préserve `extra`. **Ce
/// garde-ci le prouve**, à l'enregistrement, une fois par kind. C'est le seul
/// filet qui suive les packages **PUBLIÉS** : un consommateur externe a le
/// générateur, mais **pas** le harnais `tool/reserved_keys_gate`.
///
/// ## Pourquoi il n'est PAS sous `assert`
///
/// Un `assert` s'évapore en release : le filet disparaîtrait précisément là où la
/// perte de données est définitive. Aucune dégradation silencieuse (R6).
void _$zRequireExtraPreserved<T>(
  String className,
  T Function(Map<String, dynamic> map) fromMap,
  Map<String, dynamic> Function(T value) toMap,
  Map<String, dynamic> Function(T value) extraOf,
) {
  final T decoded;
  try {
    decoded = fromMap(<String, dynamic>{_$zExtraProbeKey: true});
  } catch (error) {
    throw StateError(
      'zcrud/DW-ES14-1 : `$className.fromMap` a LEVÉ sur une map de sonde. '
      'Le décodage doit être DÉFENSIF (AD-10) : un champ absent ou corrompu ne '
      'fait JAMAIS échouer le parent. Erreur : $error',
    );
  }

  // Jambe (entrée) — `fromMap` peuple-t-il `extra` ?
  if (extraOf(decoded)[_$zExtraProbeKey] != true) {
    throw StateError(
      'zcrud/DW-ES14-1 (AD-4) : `$className` est `ZExtensible`, mais son '
      'décodeur de domaine `$className.fromMap` NE PEUPLE PAS `extra` — la clé '
      'hors-schéma de la sonde a été DÉTRUITE au DÉCODAGE.\n'
      'Conséquence si ce registrar était utilisé (registry.decode / '
      'FirebaseZRepositoryImpl.fromRegistry) : TOUTE clé métier inconnue du '
      'schéma serait effacée à chaque cycle lecture -> écriture. IRRÉVERSIBLE.\n'
      'CAUSE la plus fréquente : `factory $className.fromMap(map) => '
      '_\$${className}FromMap(map);` — la factory du CODEGEN ne connaît que les '
      'champs @ZcrudField.\n'
      'GESTE : recopier les champs depuis `_\$${className}FromMap(map)` PUIS '
      'passer `extra: _extraFrom(map)` (clés non réservées de la map). Patron de '
      'référence : `ZFlashcard.fromMap` / `ZStudyFolder.fromMap`.',
    );
  }

  // Jambe (sortie) — `toMap` réémet-il `extra` ?
  final Map<String, dynamic> encoded;
  try {
    encoded = toMap(decoded);
  } catch (error) {
    throw StateError(
      'zcrud/DW-ES14-1 : `$className.toMap()` a LEVÉ sur une entité décodée '
      'depuis une map de sonde. Erreur : $error',
    );
  }
  if (encoded[_$zExtraProbeKey] != true) {
    throw StateError(
      'zcrud/DW-ES14-1 (AD-4) : `$className.fromMap` préserve bien `extra`, '
      'mais `$className.toMap()` NE LE RÉÉMET PAS — la clé hors-schéma est '
      'DÉTRUITE à l\'ENCODAGE. Le round-trip d\'un store est donc amnésique '
      'malgré un décodage correct.\n'
      'CAUSE la plus fréquente : l\'entité s\'appuie sur le `toMap()` GÉNÉRÉ '
      '(extension `${className}Zcrud`), qui n\'émet QUE les champs @ZcrudField '
      'et n\'étale PAS `extra`.\n'
      'GESTE : déclarer un `toMap()` d\'INSTANCE qui étale l\'échappatoire — '
      '`Map<String, dynamic> toMap() => {...extra, ...${className}Zcrud(this).toMap()};` '
      '(patron `ZFlashcard.toMap` / `ZStudyFolder.toMap`).',
    );
  }
}

class _ZUndefined {
  const _ZUndefined();
}

int? _$asInt(Object? v) {
  if (v is int) return v;
  if (v is String) return int.tryParse(v);
  // `toInt()` lève sur NaN et sur l'infini : valeur illisible (AD-10).
  if (v is num) return v.isFinite ? v.toInt() : null;
  return null;
}

double? _$asDouble(Object? v) {
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}

num? _$asNum(Object? v) {
  if (v is num) return v;
  if (v is String) return num.tryParse(v);
  return null;
}

DateTime? _$asDateTime(Object? v) {
  if (v is DateTime) return v;
  if (v is String) return DateTime.tryParse(v);
  return null;
}

/// Décode défensivement une plage `ZDateRange` (AD-10) : une plage déjà typée
/// est rendue telle quelle ; sinon délègue à `ZDateRange.fromJsonSafe` — `null`
/// sur TOUTE anomalie (non-map, clé absente, valeur non-`String`, date non-ISO,
/// `start > end`), jamais de throw. Le parent survit toujours (champ corrompu →
/// `null`).
ZDateRange? _$asDateRange(Object? v) =>
    v is ZDateRange ? v : ZDateRange.fromJsonSafe(v);

T? _$enumFromName<T extends Enum>(List<T> values, Object? name) {
  if (name is! String) return null;
  for (final value in values) {
    if (value.name == name) return value;
  }
  return null;
}

/// Coerce défensive vers `Map<String, dynamic>` (AD-10) : `null` si [v] n'est
/// pas une Map ; sinon convertit toute clé en `String` (`Map<dynamic, dynamic>`
/// forgée / Hive) SANS jamais throw — un sous-objet à clés non-`String` ne casse
/// donc JAMAIS le parent (repli `null`).
Map<String, dynamic>? _$asStringMap(Object? v) {
  if (v is Map<String, dynamic>) return v;
  if (v is Map) {
    try {
      return <String, dynamic>{for (final e in v.entries) '${e.key}': e.value};
    } catch (_) {
      return null;
    }
  }
  return null;
}

/// Décode défensivement un sous-modèle (AD-10) : coerce [v] en
/// `Map<String, dynamic>` puis délègue à [fromMap]. Toute anomalie (non-map,
/// clés non-`String`, `fromMap` qui throw) retombe sur `null` — le parent
/// survit toujours (sous-objet = `null`, filtrable en liste via `whereType`).
T? _$decodeModel<T>(Object? v, T Function(Map<String, dynamic>) fromMap) {
  final m = _$asStringMap(v);
  if (m == null) return null;
  try {
    return fromMap(m);
  } catch (_) {
    return null;
  }
}

ZRepetitionInfo _$ZRepetitionInfoFromMap(Map<String, dynamic> map) =>
    ZRepetitionInfo(
      flashcardId: map['flashcard_id'] is String
          ? map['flashcard_id'] as String
          : '',
      folderId: map['folder_id'] is String ? map['folder_id'] as String : '',
      interval: _$asInt(map['interval']) ?? 0,
      repetitions: _$asInt(map['repetitions']) ?? 0,
      easeFactor: _$asDouble(map['ease_factor']) ?? 2.5,
      nextReviewDate: _$asDateTime(map['next_review_date']),
      learnedAt: _$asDateTime(map['learned_at']),
      lastQuality: _$asInt(map['last_quality']),
    );

extension ZRepetitionInfoZcrud on ZRepetitionInfo {
  /// Sérialise vers la map persistée (snake_case, enum camelCase, ISO-8601).
  Map<String, dynamic> toMap() => <String, dynamic>{
    'flashcard_id': this.flashcardId,
    'folder_id': this.folderId,
    'interval': this.interval,
    'repetitions': this.repetitions,
    'ease_factor': this.easeFactor,
    'next_review_date': this.nextReviewDate?.toIso8601String(),
    'learned_at': this.learnedAt?.toIso8601String(),
    'last_quality': this.lastQuality,
  };

  /// Copie avec sentinelle : un argument omis préserve la valeur, `null` explicite la remet à `null`.
  ZRepetitionInfo copyWith({
    Object? flashcardId = _$undefined,
    Object? folderId = _$undefined,
    Object? interval = _$undefined,
    Object? repetitions = _$undefined,
    Object? easeFactor = _$undefined,
    Object? nextReviewDate = _$undefined,
    Object? learnedAt = _$undefined,
    Object? lastQuality = _$undefined,
  }) => ZRepetitionInfo(
    flashcardId: identical(flashcardId, _$undefined)
        ? this.flashcardId
        : flashcardId as String,
    folderId: identical(folderId, _$undefined)
        ? this.folderId
        : folderId as String,
    interval: identical(interval, _$undefined)
        ? this.interval
        : interval as int,
    repetitions: identical(repetitions, _$undefined)
        ? this.repetitions
        : repetitions as int,
    easeFactor: identical(easeFactor, _$undefined)
        ? this.easeFactor
        : easeFactor as double,
    nextReviewDate: identical(nextReviewDate, _$undefined)
        ? this.nextReviewDate
        : nextReviewDate as DateTime?,
    learnedAt: identical(learnedAt, _$undefined)
        ? this.learnedAt
        : learnedAt as DateTime?,
    lastQuality: identical(lastQuality, _$undefined)
        ? this.lastQuality
        : lastQuality as int?,
  );
}

/// `toMap()`/`copyWith()` de `ZRepetitionInfo` en MEMBRES D'INSTANCE.
///
/// À appliquer (`class ZRepetitionInfo … with _$ZRepetitionInfoZcrud`) quand un membre
/// d'extension ne suffit pas : un membre d'extension ne satisfait jamais un
/// membre abstrait hérité et reste invisible à un appel fait à travers un type
/// de base. Corps identiques à ceux de l'extension `ZRepetitionInfoZcrud` : la map
/// produite ne change pas. Les champs déclarés par la classe deviennent alors
/// des `@override` des getters ci-dessous.
mixin _$ZRepetitionInfoZcrud {
  String get flashcardId;
  String get folderId;
  int get interval;
  int get repetitions;
  double get easeFactor;
  DateTime? get nextReviewDate;
  DateTime? get learnedAt;
  int? get lastQuality;

  /// Sérialise vers la map persistée (snake_case, enum camelCase, ISO-8601).
  Map<String, dynamic> toMap() => <String, dynamic>{
    'flashcard_id': this.flashcardId,
    'folder_id': this.folderId,
    'interval': this.interval,
    'repetitions': this.repetitions,
    'ease_factor': this.easeFactor,
    'next_review_date': this.nextReviewDate?.toIso8601String(),
    'learned_at': this.learnedAt?.toIso8601String(),
    'last_quality': this.lastQuality,
  };

  /// Copie avec sentinelle : un argument omis préserve la valeur, `null` explicite la remet à `null`.
  ZRepetitionInfo copyWith({
    Object? flashcardId = _$undefined,
    Object? folderId = _$undefined,
    Object? interval = _$undefined,
    Object? repetitions = _$undefined,
    Object? easeFactor = _$undefined,
    Object? nextReviewDate = _$undefined,
    Object? learnedAt = _$undefined,
    Object? lastQuality = _$undefined,
  }) => ZRepetitionInfo(
    flashcardId: identical(flashcardId, _$undefined)
        ? this.flashcardId
        : flashcardId as String,
    folderId: identical(folderId, _$undefined)
        ? this.folderId
        : folderId as String,
    interval: identical(interval, _$undefined)
        ? this.interval
        : interval as int,
    repetitions: identical(repetitions, _$undefined)
        ? this.repetitions
        : repetitions as int,
    easeFactor: identical(easeFactor, _$undefined)
        ? this.easeFactor
        : easeFactor as double,
    nextReviewDate: identical(nextReviewDate, _$undefined)
        ? this.nextReviewDate
        : nextReviewDate as DateTime?,
    learnedAt: identical(learnedAt, _$undefined)
        ? this.learnedAt
        : learnedAt as DateTime?,
    lastQuality: identical(lastQuality, _$undefined)
        ? this.lastQuality
        : lastQuality as int?,
  );
}

/// Schéma déclaratif projeté depuis @ZcrudField.
const List<ZFieldSpec> $ZRepetitionInfoFieldSpecs = <ZFieldSpec>[
  ZFieldSpec(name: 'flashcard_id', type: EditionFieldType.text),
  ZFieldSpec(name: 'folder_id', type: EditionFieldType.text),
  ZFieldSpec(name: 'interval', type: EditionFieldType.integer),
  ZFieldSpec(name: 'repetitions', type: EditionFieldType.integer),
  ZFieldSpec(
    name: 'ease_factor',
    type: EditionFieldType.float,
    defaultValue: 2.5,
  ),
  ZFieldSpec(name: 'next_review_date', type: EditionFieldType.dateTime),
  ZFieldSpec(name: 'learned_at', type: EditionFieldType.dateTime),
  ZFieldSpec(name: 'last_quality', type: EditionFieldType.integer),
];

/// Clés que `ZRepetitionInfo.toMap()` PEUT produire — surensemble
/// stable, champs nuls compris. Source unique pour une garde d'exhaustivité
/// côté hôte : un champ ajouté par un tag futur apparaît ici sans action.
const Set<String> $ZRepetitionInfoPersistedKeys = <String>{
  'flashcard_id',
  'folder_id',
  'interval',
  'repetitions',
  'ease_factor',
  'next_review_date',
  'learned_at',
  'last_quality',
};

/// Enregistre `ZRepetitionInfo` (kind "repetition_info") sur [registry] : (dé)sérialisation + schéma.
void registerZRepetitionInfo(ZcrudRegistry registry) {
  // DW-ES14-1 (AD-4) : POUVOIR observé, pas seulement signature vérifiée.
  _$zRequireExtraPreserved<ZRepetitionInfo>(
    'ZRepetitionInfo',
    ZRepetitionInfo.fromMap,
    (value) => value.toMap(),
    (value) => value.extra,
  );
  registry.register<ZRepetitionInfo>(
    'repetition_info',
    fromMap: ZRepetitionInfo.fromMap,
    toMap: (value) => value.toMap(),
    fieldSpecs: $ZRepetitionInfoFieldSpecs,
    fromMapWithContext: (map, context) => ZRepetitionInfo.fromMap(
      map,
      extensionParser: context?.extensionParser == null
          ? null
          : (json) => context!.extensionParser!('repetition_info', json),
    ),
  );
}

/// Clés persistées à encoder en `Timestamp` Firestore natif (gap B14, AD-5).
///
/// Métadonnée NEUTRE (littéraux `String`) : à passer au param `timestampFields`
/// de `FirebaseZRepositoryImpl` — `Timestamp` reste confiné à `zcrud_firestore`.
const Set<String> $ZRepetitionInfoTimestampFields = <String>{};
