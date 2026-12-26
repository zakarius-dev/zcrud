// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'z_study_topic.dart';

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

ZStudyTopic _$ZStudyTopicFromMap(Map<String, dynamic> map) => ZStudyTopic(
  id: map['id'] is String ? map['id'] as String : null,
  curriculumId: map['curriculum_id'] is String
      ? map['curriculum_id'] as String
      : '',
  parentId: map['parent_id'] is String ? map['parent_id'] as String : null,
  kind: map['kind'] is String ? map['kind'] as String : '',
  code: map['code'] is String ? map['code'] as String : null,
  label: map['label'] is String ? map['label'] as String : '',
  order: _$asInt(map['order']),
  expectedDuration: map['expected_duration'] is String
      ? map['expected_duration'] as String
      : null,
  weight: _$asDouble(map['weight']),
  ancestorIds: map['ancestor_ids'] is List
      ? (map['ancestor_ids'] as List).whereType<String>().toList()
      : const <String>[],
);

extension ZStudyTopicZcrud on ZStudyTopic {
  /// Sérialise vers la map persistée (snake_case, enum camelCase, ISO-8601).
  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': this.id,
    'curriculum_id': this.curriculumId,
    'parent_id': this.parentId,
    'kind': this.kind,
    'code': this.code,
    'label': this.label,
    'order': this.order,
    'expected_duration': this.expectedDuration,
    'weight': this.weight,
    'ancestor_ids': this.ancestorIds,
  };

  /// Copie avec sentinelle : un argument omis préserve la valeur, `null` explicite la remet à `null`.
  ZStudyTopic copyWith({
    Object? id = _$undefined,
    Object? curriculumId = _$undefined,
    Object? parentId = _$undefined,
    Object? kind = _$undefined,
    Object? code = _$undefined,
    Object? label = _$undefined,
    Object? order = _$undefined,
    Object? expectedDuration = _$undefined,
    Object? weight = _$undefined,
    Object? ancestorIds = _$undefined,
  }) => ZStudyTopic(
    id: identical(id, _$undefined) ? this.id : id as String?,
    curriculumId: identical(curriculumId, _$undefined)
        ? this.curriculumId
        : curriculumId as String,
    parentId: identical(parentId, _$undefined)
        ? this.parentId
        : parentId as String?,
    kind: identical(kind, _$undefined) ? this.kind : kind as String,
    code: identical(code, _$undefined) ? this.code : code as String?,
    label: identical(label, _$undefined) ? this.label : label as String,
    order: identical(order, _$undefined) ? this.order : order as int?,
    expectedDuration: identical(expectedDuration, _$undefined)
        ? this.expectedDuration
        : expectedDuration as String?,
    weight: identical(weight, _$undefined) ? this.weight : weight as double?,
    ancestorIds: identical(ancestorIds, _$undefined)
        ? this.ancestorIds
        : ancestorIds as List<String>,
  );
}

/// `toMap()`/`copyWith()` de `ZStudyTopic` en MEMBRES D'INSTANCE.
///
/// À appliquer (`class ZStudyTopic … with _$ZStudyTopicZcrud`) quand un membre
/// d'extension ne suffit pas : un membre d'extension ne satisfait jamais un
/// membre abstrait hérité et reste invisible à un appel fait à travers un type
/// de base. Corps identiques à ceux de l'extension `ZStudyTopicZcrud` : la map
/// produite ne change pas. Les champs déclarés par la classe deviennent alors
/// des `@override` des getters ci-dessous.
mixin _$ZStudyTopicZcrud {
  String? get id;
  String get curriculumId;
  String? get parentId;
  String get kind;
  String? get code;
  String get label;
  int? get order;
  String? get expectedDuration;
  double? get weight;
  List<String> get ancestorIds;

  /// Sérialise vers la map persistée (snake_case, enum camelCase, ISO-8601).
  Map<String, dynamic> toMap() => <String, dynamic>{
    'id': this.id,
    'curriculum_id': this.curriculumId,
    'parent_id': this.parentId,
    'kind': this.kind,
    'code': this.code,
    'label': this.label,
    'order': this.order,
    'expected_duration': this.expectedDuration,
    'weight': this.weight,
    'ancestor_ids': this.ancestorIds,
  };

  /// Copie avec sentinelle : un argument omis préserve la valeur, `null` explicite la remet à `null`.
  ZStudyTopic copyWith({
    Object? id = _$undefined,
    Object? curriculumId = _$undefined,
    Object? parentId = _$undefined,
    Object? kind = _$undefined,
    Object? code = _$undefined,
    Object? label = _$undefined,
    Object? order = _$undefined,
    Object? expectedDuration = _$undefined,
    Object? weight = _$undefined,
    Object? ancestorIds = _$undefined,
  }) => ZStudyTopic(
    id: identical(id, _$undefined) ? this.id : id as String?,
    curriculumId: identical(curriculumId, _$undefined)
        ? this.curriculumId
        : curriculumId as String,
    parentId: identical(parentId, _$undefined)
        ? this.parentId
        : parentId as String?,
    kind: identical(kind, _$undefined) ? this.kind : kind as String,
    code: identical(code, _$undefined) ? this.code : code as String?,
    label: identical(label, _$undefined) ? this.label : label as String,
    order: identical(order, _$undefined) ? this.order : order as int?,
    expectedDuration: identical(expectedDuration, _$undefined)
        ? this.expectedDuration
        : expectedDuration as String?,
    weight: identical(weight, _$undefined) ? this.weight : weight as double?,
    ancestorIds: identical(ancestorIds, _$undefined)
        ? this.ancestorIds
        : ancestorIds as List<String>,
  );
}

/// Schéma déclaratif projeté depuis @ZcrudField.
const List<ZFieldSpec> $ZStudyTopicFieldSpecs = <ZFieldSpec>[
  ZFieldSpec(name: 'id', type: EditionFieldType.text, isId: true),
  ZFieldSpec(name: 'curriculum_id', type: EditionFieldType.text),
  ZFieldSpec(name: 'parent_id', type: EditionFieldType.text),
  ZFieldSpec(name: 'kind', type: EditionFieldType.text),
  ZFieldSpec(name: 'code', type: EditionFieldType.text),
  ZFieldSpec(name: 'label', type: EditionFieldType.text),
  ZFieldSpec(name: 'order', type: EditionFieldType.integer),
  ZFieldSpec(name: 'expected_duration', type: EditionFieldType.text),
  ZFieldSpec(name: 'weight', type: EditionFieldType.float),
  ZFieldSpec(name: 'ancestor_ids', type: EditionFieldType.text, multiple: true),
];

/// Clés que `ZStudyTopic.toMap()` PEUT produire — surensemble
/// stable, champs nuls compris. Source unique pour une garde d'exhaustivité
/// côté hôte : un champ ajouté par un tag futur apparaît ici sans action.
const Set<String> $ZStudyTopicPersistedKeys = <String>{
  'id',
  'curriculum_id',
  'parent_id',
  'kind',
  'code',
  'label',
  'order',
  'expected_duration',
  'weight',
  'ancestor_ids',
};

/// Enregistre `ZStudyTopic` (kind "study_topic") sur [registry] : (dé)sérialisation + schéma.
void registerZStudyTopic(ZcrudRegistry registry) {
  // DW-ES14-1 (AD-4) : POUVOIR observé, pas seulement signature vérifiée.
  _$zRequireExtraPreserved<ZStudyTopic>(
    'ZStudyTopic',
    ZStudyTopic.fromMap,
    (value) => value.toMap(),
    (value) => value.extra,
  );
  registry.register<ZStudyTopic>(
    'study_topic',
    fromMap: ZStudyTopic.fromMap,
    toMap: (value) => value.toMap(),
    fieldSpecs: $ZStudyTopicFieldSpecs,
    fromMapWithContext: (map, context) => ZStudyTopic.fromMap(
      map,
      extensionParser: context?.extensionParser == null
          ? null
          : (json) => context!.extensionParser!('study_topic', json),
    ),
  );
}

/// Clés persistées à encoder en `Timestamp` Firestore natif (gap B14, AD-5).
///
/// Métadonnée NEUTRE (littéraux `String`) : à passer au param `timestampFields`
/// de `FirebaseZRepositoryImpl` — `Timestamp` reste confiné à `zcrud_firestore`.
const Set<String> $ZStudyTopicTimestampFields = <String>{};
