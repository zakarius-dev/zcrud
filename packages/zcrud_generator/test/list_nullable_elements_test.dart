// Listes d'enums et de sous-modèles à éléments NULLABLES : un `null` déclaré
// reste à sa place, un élément illisible est écarté (AD-10).
//
// La fixture est séparée : sa seule compilation prouve que le code émis pour ces
// types est valide.
import 'dart:convert';

import 'package:test/test.dart';

import 'models/sparse_record.dart';

void main() {
  test('lecture : `null` préservé, élément illisible écarté', () {
    final record = SparseRecord.fromMap(<String, dynamic>{
      'tones': <Object?>[null, 'high', 'disparue', 3],
      'items': <Object?>[
        null,
        <String, dynamic>{'label': 'a'},
        'x',
        3,
      ],
    });
    expect(record.tones, <SparseTone?>[null, SparseTone.high]);
    expect(
      record.items!.map((i) => i?.label).toList(),
      <String?>[null, 'a'],
    );
  });

  test('écriture et round-trip JSON : `null` à leur place', () {
    const record = SparseRecord(
      tones: <SparseTone?>[SparseTone.low, null],
      items: <SparseItem?>[null, SparseItem(label: 'b')],
    );
    expect(record.toMap(), <String, dynamic>{
      'tones': <String?>['low', null],
      'items': <Object?>[
        null,
        <String, dynamic>{'label': 'b'},
      ],
    });
    final back = SparseRecord.fromMap(
      jsonDecode(jsonEncode(record.toMap())) as Map<String, dynamic>,
    );
    expect(back.tones, record.tones);
    expect(back.items!.map((i) => i?.label).toList(), <String?>[null, 'b']);
    expect(record.copyWith(items: null).items, isNull);
  });

  test('valeur qui n\'est pas une liste → repli qui accepte un `null`', () {
    final record = SparseRecord.fromMap(<String, dynamic>{
      'tones': 'x',
      'items': 3,
    });
    expect(record.tones, isEmpty);
    expect(record.tones.toList()..add(null), <SparseTone?>[null]);
    expect(record.items, isNull);
  });
}
