/// Validation des **sous-champs** des sous-listes (`subItems`) et des items
/// dynamiques (`dynamicItem`).
///
/// [zValidateFormFields] juge les champs d'un formulaire, pas ce que portent
/// leurs lignes. Une voie d'enregistrement qui doit aussi exiger les sous-champs
/// appelle en plus [zValidateSubFields].
library;

import 'package:flutter/foundation.dart' show immutable;

import '../../domain/edition/z_condition_evaluator.dart' show ZValueOf;
import '../../domain/edition/z_field_spec.dart';
import '../../domain/edition/z_sub_list_config.dart';
import '../../domain/ports/z_acl.dart';
import '../z_form_controller.dart';
import 'edition_field_family.dart';
import 'z_form_values.dart';
import 'z_sub_list_seams.dart';
import 'z_value_emptiness.dart';

/// `true` si [value] et [other] portent la **même saisie** : listes et
/// dictionnaires sont comparés élément par élément, et deux vides (`null`,
/// texte, liste ou dictionnaire vide) se valent — une clé absente vaut donc une
/// clé à `null`.
bool zIsSameValue(Object? value, Object? other) {
  if (identical(value, other)) return true;
  if (zIsEmptyValue(value) && zIsEmptyValue(other)) return true;
  if (value is Map && other is Map) {
    return <Object?>{...value.keys, ...other.keys}
        .every((key) => zIsSameValue(value[key], other[key]));
  }
  if (value is List && other is List) {
    if (value.length != other.length) return false;
    for (var i = 0; i < value.length; i++) {
      if (!zIsSameValue(value[i], other[i])) return false;
    }
    return true;
  }
  return value == other;
}

/// Une étape du chemin qui mène à un sous-champ.
@immutable
class ZSubFieldStep {
  /// Construit une étape.
  const ZSubFieldStep(this.field, {this.row});

  /// Le champ traversé : une sous-liste, un item dynamique, ou, à la dernière
  /// étape, le sous-champ en erreur.
  final ZFieldSpec field;

  /// Rang de la ligne dans [field], à partir de `0` et compté parmi les lignes
  /// conservées, quand [field] est une sous-liste ; `null` sinon.
  final int? row;
}

/// Un sous-champ invalide, rendu par [zValidateSubFields].
@immutable
class ZSubFieldError {
  /// Construit une erreur.
  const ZSubFieldError({required this.path, required this.message});

  /// Du champ de premier niveau au sous-champ en erreur (deux étapes au moins).
  final List<ZSubFieldStep> path;

  /// Message du validateur.
  final String message;
}

/// Valide les lignes des sous-listes et les items dynamiques de [fields], à
/// toute profondeur. Les autres champs sont ignorés : ils relèvent de
/// [zValidateFormFields].
///
/// Chaque ligne est jugée comme un petit formulaire : mêmes validateurs (y
/// compris ceux qui comparent deux sous-champs) et mêmes conditions
/// d'affichage, évaluées sur la ligne. Le sous-schéma est celui que le
/// formulaire rend : [seams] fournit `subSchemaResolver` (sous-liste) et
/// `itemFieldsResolver` (item dynamique). Les erreurs sont rendues dans l'ordre
/// des champs, puis des lignes, puis des sous-champs.
///
/// Ne sont pas jugés :
/// - une collection `readOnly` ou dont la condition d'affichage est fausse ;
/// - les sous-champs en lecture seule, `hidden` ou d'un type non rendu ;
/// - les sous-champs que [canCorrect] refuse ;
/// - en mode `compact`, une ligne inchangée depuis l'ouverture qui ne peut pas
///   être modifiée : droit refusé, ou action de modification non affichée
///   (`ZSubListConfig.showEditAction`). Le droit de la supprimer ne change rien.
///   [acl] est l'autorisation ambiante (celle du `ZcrudScope`), remplacée par
///   celle des [seams] du champ s'ils en déclarent une ; sans aucune, rien n'est
///   permis.
///
/// [canCorrect] reçoit un sous-champ et un contrôleur portant sa ligne : valeurs
/// courantes par `valueOf`, valeurs d'ouverture par `baselineValueOf`, et
/// `isTouched` vrai pour ce qui a changé depuis l'ouverture.
///
/// La ligne d'ouverture d'une ligne est retrouvée par sa clé `id`, à défaut par
/// son contenu, puis par son rang quand le nombre de lignes n'a pas changé.
///
/// Fonction pure : rien n'est affiché ni écrit dans [controller]. Avant un
/// enregistrement, appeler `ZFormController.commitPendingInputs()`.
///
/// La boîte d'ajout d'une sous-liste applique ces règles, avec `zCanFillField`
/// pour [canCorrect], à une ligne qui ne pourra ensuite être ni modifiée ni
/// supprimée. Un sous-champ que seul `onCrud` remplit se déclare alors
/// `readOnly` ou `hidden`.
List<ZSubFieldError> zValidateSubFields({
  required List<ZFieldSpec> fields,
  required ZFormController controller,
  ZSubListSeamRegistry? seams,
  ZAcl? acl,
  bool Function(ZFieldSpec field, ZFormController row)? canCorrect,
}) {
  final validation = _SubFieldValidation(seams, acl, canCorrect);
  validation.collections(fields, controller, const <ZSubFieldStep>[]);
  return validation.errors;
}

/// Erreurs d'une ligne **neuve** de la sous-liste [field] : celles que
/// [zValidateSubFields] rendra pour elle une fois qu'elle aura rejoint [rows].
///
/// [shown] est le sous-schéma à l'écran ; il vaut quand aucun résolveur ne peut
/// être relu. [parent] lit la fiche qui porte la sous-liste.
List<ZSubFieldError> zValidateNewSubRow({
  required ZFieldSpec field,
  required List<ZFieldSpec> shown,
  required Map<String, dynamic> row,
  required List<Map<String, dynamic>> rows,
  ZValueOf? parent,
  ZSubListSeamRegistry? seams,
  ZAcl? acl,
  bool Function(ZFieldSpec field, ZFormController row)? canCorrect,
}) {
  final validation = _SubFieldValidation(seams, acl, canCorrect);
  // Le sous-schéma est relu AVEC la ligne parmi les autres : c'est l'état sur
  // lequel l'enregistrement la jugera.
  final schema = zNewSubRowSchema(
    field: field,
    shown: shown,
    row: row,
    rows: rows,
    parent: parent,
    seams: seams,
  );
  validation._row(schema, row, null, <ZSubFieldStep>[
    ZSubFieldStep(field, row: rows.length),
  ]);
  return validation.errors;
}

/// Sous-schéma d'une ligne neuve, tel que [zValidateNewSubRow] le juge : relu
/// avec la ligne parmi les [rows]. Sans [parent], rien ne se relit : c'est
/// [shown].
///
/// La boîte d'ajout s'en sert pour montrer, au refus, les champs que ce
/// sous-schéma réclame et qu'elle n'affichait pas.
List<ZFieldSpec> zNewSubRowSchema({
  required ZFieldSpec field,
  required List<ZFieldSpec> shown,
  required Map<String, dynamic> row,
  required List<Map<String, dynamic>> rows,
  ZValueOf? parent,
  ZSubListSeamRegistry? seams,
}) =>
    parent == null
        ? shown
        : _SubFieldValidation._schema(
            seams?.resolve(field),
            (name) => name == field.name
                ? <Map<String, dynamic>>[...rows, row]
                : parent(name),
            shown,
          );

/// Parcours d'un jeu de collections, avec les mêmes règles à chaque profondeur.
class _SubFieldValidation {
  _SubFieldValidation(this.seams, this.acl, this.canCorrect);

  final ZSubListSeamRegistry? seams;
  final ZAcl? acl;
  final bool Function(ZFieldSpec, ZFormController)? canCorrect;
  final List<ZSubFieldError> errors = <ZSubFieldError>[];

  void collections(
    List<ZFieldSpec> fields,
    ZFormController form,
    List<ZSubFieldStep> path,
  ) {
    for (final field in fields) {
      final family = familyOf(field.type);
      final isList = family == EditionFamily.subList;
      if (!isList && family != EditionFamily.dynamicItem) continue;
      // La lecture seule DÉCLARÉE descend dans les sous-champs. La dérivée ne
      // les atteint pas (les widgets de collection ne la lisent pas) : une
      // ligne reste modifiable, elle reste donc jugée.
      if (field.readOnly) continue;
      if (!zIsFieldActive(
        field,
        form.valueOf,
        persistedValueOf: form.baselineValueOf,
      )) {
        continue;
      }
      // Sans configuration, les widgets rendent quand même le sous-schéma
      // résolu, en compact : même lecture ici.
      final config = switch (field.config) {
        final ZSubListConfig declared => declared,
        _ => const ZSubListConfig(itemFields: <ZFieldSpec>[]),
      };
      final bundle = seams?.resolve(field);
      final rows = _rows(form.valueOf(field.name), isList);
      final opening = _rows(form.baselineValueOf(field.name), isList);
      final schema = isList
          ? _schema(bundle, form.valueOf, config.itemFields)
          : config.itemFields;
      final locked = isList && !_rowsEditable(config, bundle);
      final matched = <int>{};
      for (var i = 0; i < rows.length; i++) {
        final row = rows[i];
        final before = _openingRow(row, i, rows.length, opening, matched);
        if (locked && before != null && zIsSameValue(row, before)) continue;
        _row(
          isList ? schema : _rendered(bundle, schema, row),
          row,
          before,
          <ZSubFieldStep>[
            ...path,
            ZSubFieldStep(field, row: isList ? i : null),
          ],
        );
      }
    }
  }

  void _row(
    List<ZFieldSpec> specs,
    Map<String, dynamic> row,
    Map<String, dynamic>? before,
    List<ZSubFieldStep> path,
  ) {
    // Un contrôleur par ligne : les validateurs comparatifs et les conditions
    // lisent leurs voisins DANS la ligne.
    final names = <String>{for (final s in specs) s.name, ...row.keys};
    final form = ZFormController(
      initialValues: <String, Object?>{for (final n in names) n: before?[n]},
      visibleFields: <String>[for (final s in specs) s.name],
    );
    try {
      for (final name in names) {
        // Seul ce qui a changé depuis l'ouverture compte comme saisi.
        form.setValue(
          name,
          row[name],
          derived: zIsSameValue(row[name], before?[name]),
        );
      }
      final judged = <ZFieldSpec>[
        for (final spec in specs)
          if (_editable(spec) && (canCorrect?.call(spec, form) ?? true)) spec,
      ];
      final found = zValidateFormFields(fields: judged, controller: form);
      for (final spec in judged) {
        final message = found[spec.name];
        if (message == null) continue;
        errors.add(
          ZSubFieldError(
            path: List<ZSubFieldStep>.unmodifiable(<ZSubFieldStep>[
              ...path,
              ZSubFieldStep(spec),
            ]),
            message: message,
          ),
        );
      }
      collections(specs, form, path);
    } finally {
      form.dispose();
    }
  }

  /// Les droits d'une ligne compacte : sans modification, une ligne ne se
  /// corrige pas. Les autres modes ne les consultent pas.
  // La suppression ne compte pas : retirer une ligne n'est pas la corriger, et
  // une sous-liste obligatoire sans droit d'ajout resterait sans issue.
  bool _rowsEditable(ZSubListConfig config, ZSubListSeams? bundle) {
    if (config.displayMode != ZSubListDisplayMode.compact) return true;
    final rights = bundle?.acl ?? acl ?? const ZDenyAllAcl();
    return config.showEditAction &&
        rights.can(ZCrudAction.update, collectionId: config.aclCollectionId);
  }

  static bool _editable(ZFieldSpec spec) {
    final family = familyOf(spec.type);
    return !spec.readOnly &&
        family != EditionFamily.hidden &&
        family != EditionFamily.unsupported;
  }

  /// Les lignes d'une valeur, lues comme le font les widgets : seules les
  /// entrées `Map` d'une liste, ou la `Map` d'un item dynamique.
  static List<Map<String, dynamic>> _rows(Object? value, bool isList) {
    Map<String, dynamic> asRow(Map<Object?, Object?> map) => <String, dynamic>{
          for (final e in map.entries) '${e.key}': e.value,
        };
    if (!isList) {
      return <Map<String, dynamic>>[if (value is Map) asRow(value)];
    }
    if (value is! List) return const <Map<String, dynamic>>[];
    return <Map<String, dynamic>>[
      for (final entry in value)
        if (entry is Map) asRow(entry),
    ];
  }

  /// Sous-schéma d'une sous-liste, comme la résout son widget.
  static List<ZFieldSpec> _schema(
    ZSubListSeams? bundle,
    ZValueOf parent,
    List<ZFieldSpec> declared,
  ) {
    final resolver = bundle?.subSchemaResolver;
    if (resolver == null) return declared;
    try {
      return resolver(parent);
    } catch (_) {
      return declared;
    }
  }

  /// Sous-champs rendus d'un item dynamique, comme le fait son widget.
  static List<ZFieldSpec> _rendered(
    ZSubListSeams? bundle,
    List<ZFieldSpec> declared,
    Map<String, dynamic> row,
  ) {
    final resolver = bundle?.itemFieldsResolver;
    if (resolver == null) return declared;
    final known = <String>{for (final f in declared) f.name};
    try {
      final rendered = <ZFieldSpec>[
        for (final f in resolver(<String, dynamic>{
          for (final d in declared) d.name: row[d.name],
        }))
          if (known.contains(f.name)) f,
      ];
      return rendered.isEmpty ? declared : rendered;
    } catch (_) {
      return declared;
    }
  }

  static Map<String, dynamic>? _openingRow(
    Map<String, dynamic> row,
    int index,
    int count,
    List<Map<String, dynamic>> opening,
    Set<int> matched,
  ) {
    int? where(bool Function(Map<String, dynamic>) test) {
      for (var i = 0; i < opening.length; i++) {
        if (!matched.contains(i) && test(opening[i])) return i;
      }
      return null;
    }

    final id = row['id'];
    var found = id != null
        ? where((other) => other['id'] == id)
        : where((other) => zIsSameValue(other, row));
    if (found == null &&
        id == null &&
        count == opening.length &&
        !matched.contains(index)) {
      found = index;
    }
    if (found == null) return null;
    matched.add(found);
    return opening[found];
  }
}
