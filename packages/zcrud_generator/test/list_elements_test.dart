// Listes : chaque élément d'une `List<T>` suit la lecture et l'écriture du champ
// simple `T` (AD-10 : un élément illisible est écarté, jamais de throw).
//
// Comportement observé sur la fixture `test/models/series_record.dart` compilée
// par build_runner réel.
//
// Pur-Dart (`dart test`) : le fixture importe `edition.dart` (surface pure).
import 'dart:convert';

import 'package:test/test.dart';
import 'package:zcrud_core/edition.dart';

import 'models/series_record.dart';

/// Valeurs brutes qu'un stockage peut rendre là où un nombre est attendu.
const List<Object?> _numericRaws = <Object?>[
  1,
  -7,
  3.0,
  2.7,
  '42',
  '2.5',
  'abc',
  '',
  null,
  true,
  <String, dynamic>{},
  <int>[],
  double.nan,
  double.infinity,
  double.negativeInfinity,
];

final DateTime _utc = DateTime.utc(2026, 1, 2, 3, 4, 5);
final DateTime _local = DateTime(2026, 5, 6, 7, 8);

ZDateRange _range() =>
    ZDateRange(start: DateTime.utc(2026), end: DateTime.utc(2026, 1, 31));

const Map<String, dynamic> _rangeMap = <String, dynamic>{
  'start': '2026-01-01T00:00:00.000Z',
  'end': '2026-01-31T00:00:00.000Z',
};

SeriesRecord _sample() => SeriesRecord(
      count: 3,
      counts: const <int>[1, 2],
      ratios: const <double>[2, 2.5],
      amounts: const <num>[1, 2.5],
      flags: const <bool>[true, false],
      labels: const <String>['a'],
      dates: <DateTime>[_utc, _local],
      optionalDates: <DateTime>[_utc],
      periods: <ZDateRange>[_range()],
      sparseCounts: const <int?>[null, 4],
      sparseRatios: const <double?>[null, 1.5],
      sparseDates: <DateTime?>[null, _utc],
      sparsePeriods: <ZDateRange?>[null, _range()],
      sparseLabels: const <String?>['a', null],
      point: SeriesPoint(
        stamps: <DateTime>[_utc],
        weights: const <double>[1, 1.5],
      ),
      points: <SeriesPoint>[
        SeriesPoint(stamps: <DateTime>[_local]),
      ],
      datesByKey: <String, List<DateTime>>{
        'k': <DateTime>[_utc],
      },
    );

void _expectSame(SeriesRecord actual, SeriesRecord expected) {
  expect(actual.count, expected.count);
  expect(actual.counts, expected.counts);
  expect(actual.ratios, expected.ratios);
  expect(actual.amounts, expected.amounts);
  expect(actual.flags, expected.flags);
  expect(actual.labels, expected.labels);
  expect(actual.dates, expected.dates);
  expect(actual.optionalDates, expected.optionalDates);
  expect(actual.periods, expected.periods);
  expect(actual.sparseCounts, expected.sparseCounts);
  expect(actual.sparseRatios, expected.sparseRatios);
  expect(actual.sparseDates, expected.sparseDates);
  expect(actual.sparsePeriods, expected.sparsePeriods);
  expect(actual.sparseLabels, expected.sparseLabels);
  expect(actual.point?.stamps, expected.point?.stamps);
  expect(actual.point?.weights, expected.point?.weights);
  expect(actual.points.map((p) => p.stamps).toList(),
      expected.points.map((p) => p.stamps).toList());
  expect(actual.datesByKey, expected.datesByKey);
}

void main() {
  group('lecture — la règle du champ simple, élément par élément', () {
    test('`List<int>` accepte ce qu\'un champ `int` accepte', () {
      // Référence : le champ SIMPLE `count`. La liste d'un seul élément rend la
      // même valeur, ou rien quand le champ simple retombe sur son défaut.
      for (final raw in _numericRaws) {
        final fromList = SeriesRecord.fromMap(<String, dynamic>{
          'counts': <Object?>[raw],
        }).counts;
        final fromScalar =
            SeriesRecord.fromMap(<String, dynamic>{'count': raw}).count;
        if (fromList.isEmpty) {
          expect(fromScalar, 0, reason: 'brut $raw (${raw.runtimeType})');
        } else {
          expect(fromList, <int>[fromScalar],
              reason: 'brut $raw (${raw.runtimeType})');
        }
      }
      expect(
        SeriesRecord.fromMap(<String, dynamic>{
          'counts': <Object?>[1, '2', 3.0, 'abc', null],
        }).counts,
        <int>[1, 2, 3],
      );
    });

    test('NaN et infini sur un entier : écartés, jamais de throw (AD-10)', () {
      for (final raw in <double>[
        double.nan,
        double.infinity,
        double.negativeInfinity,
      ]) {
        expect(
          () => SeriesRecord.fromMap(<String, dynamic>{'count': raw}),
          returnsNormally,
          reason: 'champ simple, brut $raw',
        );
        expect(
          () => SeriesRecord.fromMap(<String, dynamic>{
            'counts': <Object?>[raw, 5],
            'sparse_counts': <Object?>[raw, 5],
          }),
          returnsNormally,
          reason: 'liste, brut $raw',
        );
        final record = SeriesRecord.fromMap(<String, dynamic>{
          'count': raw,
          'counts': <Object?>[raw, 5],
          'sparse_counts': <Object?>[raw, 5],
        });
        expect(record.count, 0);
        expect(record.counts, <int>[5]);
        expect(record.sparseCounts, <int?>[5]);
      }
    });

    test('`List<double>` accepte un entier et un texte numérique', () {
      final record = SeriesRecord.fromMap(<String, dynamic>{
        'ratios': <Object?>[2, 2.5, '3.5', 'abc', null, true],
      });
      expect(record.ratios, <double>[2, 2.5, 3.5]);
    });

    test('`List<double>` relue d\'un JSON qui a perdu le `.0`', () {
      // Forme écrite par un encodeur Web, où `2.0` s'écrit `2`.
      final record = SeriesRecord.fromMap(
        jsonDecode('{"ratios":[2,3.5],"point":{"weights":[1]}}')
            as Map<String, dynamic>,
      );
      expect(record.ratios, <double>[2, 3.5]);
      expect(record.point!.weights, <double>[1]);
    });

    test('`List<num>` accepte un texte numérique', () {
      final record = SeriesRecord.fromMap(<String, dynamic>{
        'amounts': <Object?>[1, 2.5, '3', 'abc', null],
      });
      expect(record.amounts, <num>[1, 2.5, 3]);
    });

    test('`List<DateTime>` relit l\'ISO-8601 et un `DateTime` déjà typé', () {
      final record = SeriesRecord.fromMap(<String, dynamic>{
        'dates': <Object?>[
          '2026-01-02T03:04:05.000Z',
          _local,
          'pas une date',
          42,
          null,
        ],
      });
      expect(record.dates, <DateTime>[_utc, _local]);
    });

    test('`List<ZDateRange>` relit les maps et une plage déjà typée', () {
      final record = SeriesRecord.fromMap(<String, dynamic>{
        'periods': <Object?>[
          _rangeMap,
          <String, dynamic>{'start': 'x'},
          'pas une plage',
          null,
          _range(),
        ],
      });
      expect(record.periods, <ZDateRange>[_range(), _range()]);
    });

    test('une plage déjà typée : relue par le champ simple comme par la liste',
        () {
      final record = SeriesRecord.fromMap(<String, dynamic>{
        'window': _range(),
        'periods': <Object?>[_range()],
      });
      expect(record.periods, <ZDateRange>[_range()]);
      expect(record.window, _range());
    });

    test('entiers d\'une map : NaN écarte la seule entrée, jamais de throw', () {
      const raw = <String, dynamic>{
        'counts_by_key': <String, dynamic>{'a': 1, 'b': double.nan, 'c': '3'},
      };
      expect(() => SeriesRecord.fromMap(raw), returnsNormally);
      expect(
        SeriesRecord.fromMap(raw).countsByKey,
        <String, int>{'a': 1, 'c': 3},
      );
    });

    test('`bool` et `String` : aucun élément converti', () {
      final record = SeriesRecord.fromMap(<String, dynamic>{
        'flags': <Object?>[true, 'false', 1, false, null],
        'labels': <Object?>['a', 1, null, 'b'],
      });
      expect(record.flags, <bool>[true, false]);
      expect(record.labels, <String>['a', 'b']);
    });

    test('élément nullable : `null` déclaré PRÉSERVÉ, illisible écarté', () {
      final record = SeriesRecord.fromMap(<String, dynamic>{
        'sparse_counts': <Object?>[null, 4, '5', 'x'],
        'sparse_ratios': <Object?>[null, 1, 'x'],
        'sparse_dates': <Object?>[null, '2026-01-02T03:04:05.000Z', 'x'],
        'sparse_periods': <Object?>[null, _rangeMap, 'x'],
        'sparse_labels': <Object?>['a', null, 3],
      });
      expect(record.sparseCounts, <int?>[null, 4, 5]);
      expect(record.sparseRatios, <double?>[null, 1]);
      expect(record.sparseDates, <DateTime?>[null, _utc]);
      expect(record.sparsePeriods, <ZDateRange?>[null, _range()]);
      expect(record.sparseLabels, <String?>['a', null]);
    });

    test('valeur qui n\'est pas une liste → défaut ; liste nullable → `null`',
        () {
      final record = SeriesRecord.fromMap(<String, dynamic>{
        'counts': 'x',
        'ratios': 1.5,
        'dates': <String, dynamic>{},
        'periods': 3,
        'optional_dates': 'x',
        'sparse_periods': 'x',
      });
      expect(record.counts, isEmpty);
      expect(record.ratios, isEmpty);
      expect(record.dates, isEmpty);
      expect(record.periods, isEmpty);
      expect(record.optionalDates, isNull);
      expect(record.sparsePeriods, isNull);
      expect(
        SeriesRecord.fromMap(<String, dynamic>{
          'optional_dates': <Object?>['x'],
        }).optionalDates,
        isEmpty,
      );
    });
  });

  group('écriture — la forme persistée du champ simple', () {
    test('dates en ISO-8601, plages en maps, `null` déclarés à leur place', () {
      final map = _sample().toMap();
      expect(map['dates'], <String>[
        '2026-01-02T03:04:05.000Z',
        '2026-05-06T07:08:00.000',
      ]);
      expect(map['optional_dates'], <String>['2026-01-02T03:04:05.000Z']);
      expect(map['periods'], <Map<String, dynamic>>[_rangeMap]);
      expect(map['sparse_dates'], <String?>[null, '2026-01-02T03:04:05.000Z']);
      expect(map['sparse_periods'], <Object?>[null, _rangeMap]);
      expect(map['counts'], <int>[1, 2]);
      expect(map['ratios'], <double>[2, 2.5]);
      expect(map['sparse_counts'], <int?>[null, 4]);
      expect(map['sparse_labels'], <String?>['a', null]);
    });

    test('liste nullable absente → `null`', () {
      final map = const SeriesRecord().toMap();
      expect(map['optional_dates'], isNull);
      expect(map['sparse_periods'], isNull);
    });

    test('sous-modèle, liste de sous-modèles et map de listes', () {
      final map = _sample().toMap();
      expect((map['point'] as Map)['stamps'],
          <String>['2026-01-02T03:04:05.000Z']);
      expect(((map['points'] as List).single as Map)['stamps'],
          <String>['2026-05-06T07:08:00.000']);
      expect(map['dates_by_key'], <String, List<String>>{
        'k': <String>['2026-01-02T03:04:05.000Z'],
      });
    });
  });

  group('round-trip', () {
    test('`toMap()` est encodable en JSON et se relit à l\'identique', () {
      final record = _sample();
      expect(() => jsonEncode(record.toMap()), returnsNormally);
      final back = SeriesRecord.fromMap(
        jsonDecode(jsonEncode(record.toMap())) as Map<String, dynamic>,
      );
      _expectSame(back, record);
    });

    test('par le registre', () {
      final registry = ZcrudRegistry();
      registerSeriesPoint(registry);
      registerSeriesRecord(registry);
      final record = _sample();
      final back = registry.decode(
        'seriesRecord',
        registry.encode('seriesRecord', record),
      ) as SeriesRecord;
      _expectSame(back, record);
    });

    test('`copyWith()` conserve les listes, leurs trous, et remet à `null`', () {
      final record = _sample();
      _expectSame(record.copyWith(), record);
      expect(record.copyWith(optionalDates: null).optionalDates, isNull);
      expect(
        record.copyWith(sparseDates: <DateTime?>[null]).sparseDates,
        <DateTime?>[null],
      );
    });

    test('le hint `timestamp` d\'une liste de dates est collecté', () {
      expect($SeriesRecordTimestampFields, <String>{'dates'});
    });
  });
}
