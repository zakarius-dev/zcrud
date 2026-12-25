/// Modèle de PREUVE (test-only) : listes d'**enums** et de **sous-modèles** à
/// éléments nullables — la compilation de cette fixture fait partie de la
/// preuve.
library;

import 'package:zcrud_annotations/zcrud_annotations.dart';
import 'package:zcrud_core/edition.dart';

part 'sparse_record.g.dart';

/// Tonalité.
enum SparseTone {
  /// Grave.
  low,

  /// Aigu.
  high,
}

/// Élément d'une liste de sous-modèles.
@ZcrudModel(kind: 'sparseItem')
class SparseItem {
  /// Construit un élément.
  const SparseItem({this.label = ''});

  /// Décodeur de domaine exigé par le générateur.
  factory SparseItem.fromMap(Map<String, dynamic> map) =>
      _$SparseItemFromMap(map);

  /// Libellé.
  @ZcrudField()
  final String label;
}

/// Listes à trous d'enums et de sous-modèles.
@ZcrudModel(kind: 'sparseRecord')
class SparseRecord {
  /// Construit un relevé.
  const SparseRecord({
    this.tones = const <SparseTone?>[],
    this.items,
  });

  /// Décodeur de domaine exigé par le générateur.
  factory SparseRecord.fromMap(Map<String, dynamic> map) =>
      _$SparseRecordFromMap(map);

  /// Enums à trous.
  @ZcrudField()
  final List<SparseTone?> tones;

  /// Sous-modèles à trous, liste nullable.
  @ZcrudField()
  final List<SparseItem?>? items;
}
