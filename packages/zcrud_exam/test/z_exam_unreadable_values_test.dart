/// Lecture défensive (AD-10) : une valeur persistée d'un type inattendu ne doit
/// jamais rendre l'examen entier illisible.
///
/// PUR `dart test` (JS-safe : `gate:web` default-ON) — aucun `dart:io`, aucun
/// `DateTime.now()`.
library;

import 'package:test/test.dart';
import 'package:zcrud_exam/zcrud_exam.dart';

/// Examen persisté sain, auquel chaque cas ajoute la valeur à l'épreuve.
Map<String, dynamic> _persisted(String key, Object? value) => <String, dynamic>{
      'id': 'exam-1',
      'folder_id': 'f42',
      'title': 'Partiel',
      'date': '2026-07-20T00:00:00.000Z',
      'reminder_enabled': true,
      'reminder_days_before': <int>[7, 1],
      key: value,
    };

/// L'examen reste lu en entier : la valeur à l'épreuve n'emporte rien d'autre.
void _expectRestLisible(ZExam exam) {
  expect(exam.id, 'exam-1');
  expect(exam.folderId, 'f42');
  expect(exam.title, 'Partiel');
  expect(exam.date, DateTime.utc(2026, 7, 20));
  expect(exam.reminderEnabled, isTrue);
  expect(exam.reminderDaysBefore, <int>[7, 1]);
}

void main() {
  group('reminder_time qui n\'est pas une chaîne', () {
    final cases = <String, Object?>{
      'un entier': 830,
      'un flottant': 8.5,
      'un booléen': true,
      'une map {hour, minute}': <String, dynamic>{'hour': 8, 'minute': 30},
      'une liste': <String>['08', '30'],
      'une date': DateTime.utc(2026, 7, 20, 8, 30),
    };
    for (final MapEntry<String, Object?> c in cases.entries) {
      test('${c.key} ⇒ heure absente, jamais d\'exception', () {
        final map = _persisted(kReminderTimeKey, c.value);
        expect(() => ZExam.fromMap(map), returnsNormally);
        final exam = ZExam.fromMap(map);
        expect(exam.reminderTime, isNull);
        _expectRestLisible(exam);
        // La clé reste réservée : elle ne glisse pas dans `extra` et `toMap()`
        // ne l'écrit pas.
        expect(exam.extra, isEmpty);
        expect(exam.toMap().containsKey(kReminderTimeKey), isFalse);
      });
    }

    test('une chaîne valide reste décodée', () {
      final exam = ZExam.fromMap(_persisted(kReminderTimeKey, '08:30'));
      expect(exam.reminderTime, const ZReminderTime(hour: 8, minute: 30));
    });
  });

  group('reminder_recurrence portant un nombre non fini', () {
    test('le seuil ou le jour non fini est écarté, les autres sont gardés', () {
      final map = _persisted(kReminderRecurrenceKey, <String, dynamic>{
        'days_before': <Object?>[double.nan, 3, double.infinity, 7.0],
        'weekdays': <Object?>[double.negativeInfinity, 1, double.nan, '5'],
      });
      expect(() => ZExam.fromMap(map), returnsNormally);
      final exam = ZExam.fromMap(map);
      _expectRestLisible(exam);
      expect(exam.reminderRecurrence?.daysBefore, <int>[3, 7]);
      expect(exam.reminderRecurrence?.weekdays, <int>{1, 5});
    });

    test('rien d\'autre que des nombres non finis ⇒ récurrence absente', () {
      expect(
        () => ZReminderRecurrence.fromJsonSafe(<String, dynamic>{
          'days_before': <Object?>[double.nan],
          'weekdays': <Object?>[double.infinity],
        }),
        returnsNormally,
      );
      expect(
        ZReminderRecurrence.fromJsonSafe(<String, dynamic>{
          'days_before': <Object?>[double.nan],
          'weekdays': <Object?>[double.infinity],
        }),
        isNull,
      );
    });
  });
}
