/// Modèle de PREUVE des **listes** (test-only — PAS un package produit) : chaque
/// élément d'une `List<T>` suit la lecture et l'écriture du champ simple `T`.
///
/// Couvre les types lus élément par élément (`int`, `double`, `num`, `bool`,
/// `String`, `DateTime`, `ZDateRange`), les éléments **nullables**, la liste
/// elle-même nullable, et les mêmes listes portées par un **sous-modèle** ou une
/// **map**.
library;

import 'package:zcrud_annotations/zcrud_annotations.dart';
import 'package:zcrud_core/edition.dart';

part 'series_record.g.dart';

/// Sous-modèle portant lui aussi des listes.
@ZcrudModel(kind: 'seriesPoint')
class SeriesPoint {
  /// Construit un point.
  const SeriesPoint({
    this.stamps = const <DateTime>[],
    this.weights = const <double>[],
  });

  /// Décodeur de domaine exigé par le générateur.
  factory SeriesPoint.fromMap(Map<String, dynamic> map) =>
      _$SeriesPointFromMap(map);

  /// Horodatages.
  @ZcrudField()
  final List<DateTime> stamps;

  /// Poids.
  @ZcrudField()
  final List<double> weights;
}

/// Relevé de séries.
@ZcrudModel(kind: 'seriesRecord')
class SeriesRecord {
  /// Construit un relevé.
  const SeriesRecord({
    this.count = 0,
    this.counts = const <int>[],
    this.ratios = const <double>[],
    this.amounts = const <num>[],
    this.flags = const <bool>[],
    this.labels = const <String>[],
    this.dates = const <DateTime>[],
    this.optionalDates,
    this.periods = const <ZDateRange>[],
    this.sparseCounts = const <int?>[],
    this.sparseRatios = const <double?>[],
    this.sparseDates = const <DateTime?>[],
    this.sparsePeriods,
    this.sparseLabels = const <String?>[],
    this.point,
    this.points = const <SeriesPoint>[],
    this.datesByKey = const <String, List<DateTime>>{},
    this.window,
    this.countsByKey = const <String, int>{},
  });

  /// Décodeur de domaine exigé par le générateur.
  factory SeriesRecord.fromMap(Map<String, dynamic> map) =>
      _$SeriesRecordFromMap(map);

  /// Entier SIMPLE — la référence à laquelle les listes se comparent.
  @ZcrudField()
  final int count;

  /// Entiers.
  @ZcrudField()
  final List<int> counts;

  /// Décimaux.
  @ZcrudField()
  final List<double> ratios;

  /// Nombres.
  @ZcrudField()
  final List<num> amounts;

  /// Booléens.
  @ZcrudField()
  final List<bool> flags;

  /// Textes.
  @ZcrudField()
  final List<String> labels;

  /// Dates, marquées `timestamp` (la clé entre dans `$…TimestampFields`).
  @ZcrudField(persistAs: ZPersistAs.timestamp)
  final List<DateTime> dates;

  /// Liste de dates elle-même nullable.
  @ZcrudField()
  final List<DateTime>? optionalDates;

  /// Plages de dates.
  @ZcrudField()
  final List<ZDateRange> periods;

  /// Entiers à trous.
  @ZcrudField()
  final List<int?> sparseCounts;

  /// Décimaux à trous.
  @ZcrudField()
  final List<double?> sparseRatios;

  /// Dates à trous.
  @ZcrudField()
  final List<DateTime?> sparseDates;

  /// Plages à trous, liste nullable.
  @ZcrudField()
  final List<ZDateRange?>? sparsePeriods;

  /// Textes à trous.
  @ZcrudField()
  final List<String?> sparseLabels;

  /// Sous-modèle seul.
  @ZcrudField()
  final SeriesPoint? point;

  /// Liste de sous-modèles.
  @ZcrudField()
  final List<SeriesPoint> points;

  /// Listes de dates portées par une map.
  @ZcrudField()
  final Map<String, List<DateTime>> datesByKey;

  /// Plage SIMPLE — la référence des listes de plages.
  @ZcrudField()
  final ZDateRange? window;

  /// Entiers portés par une map.
  @ZcrudField()
  final Map<String, int> countsByKey;
}
