/// Ce qu'un enregistrement peut exiger, et comment le dire quand il refuse.
library;

import 'package:flutter/widgets.dart' show BuildContext;

import '../../domain/edition/z_field_spec.dart';
import '../../domain/edition/z_sub_list_config.dart';
import '../../domain/ports/z_acl.dart';
import '../l10n/z_localizations.dart';
import '../z_form_controller.dart';
import '../zcrud_scope.dart';
import 'edition_field_family.dart';
import 'z_sub_field_validation.dart';

/// `true` si l'usager peut remplir ou corriger [field], porté par [form] (la
/// fiche, ou une ligne), avec les ports de [scope].
///
/// Un enregistrement n'a pas à exiger le reste : rien ne permettrait de le
/// terminer. Rendent `false` : un type `hidden` ou non rendu, un type servi par
/// le `ZWidgetRegistry` sans builder enregistré, un champ fichier sans
/// `ZcrudScope.filePicker`, et une sous-liste compacte vide à laquelle aucune
/// ligne ne peut être ajoutée — sauf, pour ces trois derniers, si l'usager en a
/// lui-même changé la valeur depuis l'ouverture. La lecture seule se juge à
/// part.
bool zCanFillField(
  ZFieldSpec field,
  ZFormController form, {
  ZcrudScope? scope,
}) {
  // Ce que l'usager a lui-même changé depuis l'ouverture (une ligne retirée, un
  // fichier détaché) reste à sa charge, même là où rien ne permet de le remplir
  // de nouveau.
  bool changedByUser() =>
      form.isTouched(field.name) &&
      !zIsSameValue(
        form.valueOf(field.name),
        form.baselineValueOf(field.name),
      );
  // Mêmes ports que ceux que lisent les champs montés : sans eux, le champ
  // n'est qu'un repli inerte (ou, pour un fichier, des boutons grisés).
  bool served() {
    final registry = scope?.widgetRegistry;
    final kind = field.widgetKind;
    return (kind != null && registry?.tryBuilderFor(kind) != null) ||
        registry?.tryBuilderFor(field.type.name) != null;
  }

  // Une sous-liste vide à laquelle aucune ligne ne peut être ajoutée. Seul le
  // rendu compact soumet l'ajout aux droits, avec la résolution reprise ici.
  bool canAdd() {
    final value = form.valueOf(field.name);
    if (value is Iterable && value.isNotEmpty) return true;
    final config = field.config;
    if (config is ZSubListConfig &&
        config.displayMode != ZSubListDisplayMode.compact) {
      return true;
    }
    final ZAcl acl =
        scope?.subListSeamRegistry?.resolve(field)?.acl ??
        scope?.acl ??
        const ZDenyAllAcl();
    return acl.can(
      ZCrudAction.create,
      collectionId: config is ZSubListConfig ? config.aclCollectionId : null,
    );
  }

  return switch (familyOf(field.type)) {
    EditionFamily.hidden || EditionFamily.unsupported => false,
    EditionFamily.registryOrFallback ||
    EditionFamily.freeWidget => served() || changedByUser(),
    EditionFamily.file => scope?.filePicker != null || changedByUser(),
    EditionFamily.subList => canAdd() || changedByUser(),
    _ => true,
  };
}

String _nameOf(BuildContext context, ZFieldSpec field) {
  final text = field.label ?? field.name;
  return label(context, text, fallback: text);
}

/// La désignation d'un sous-champ invalide, dans la langue de [context] :
/// « Lignes, ligne 2 : Libellé (obligatoire) ».
String zDescribeSubFieldError(BuildContext context, ZSubFieldError error) {
  final steps = error.path;
  final path = <String>[
    for (final step in steps.take(steps.length - 1))
      switch (step.row) {
        null => _nameOf(context, step.field),
        final int row =>
          label(context, 'errorInRow')
              .replaceFirst('{list}', _nameOf(context, step.field))
              .replaceFirst('{row}', '${row + 1}'),
      },
  ].join(', ');
  return label(context, 'errorInField')
      .replaceFirst('{path}', path)
      .replaceFirst('{field}', _nameOf(context, steps.last.field))
      .replaceFirst('{error}', error.message);
}

/// Le message d'un enregistrement refusé : l'invite `fixBeforeSaving`, puis une
/// ligne par entrée de [entries]. Cinq au plus sont écrites, le reste est
/// compté.
String zRefusalMessage(BuildContext context, List<String> entries) {
  // Borné : le message ne doit pas repousser les boutons hors de l'écran.
  const shown = 5;
  return <String>[
    label(context, 'fixBeforeSaving'),
    ...entries.take(shown),
    if (entries.length > shown) '… (+${entries.length - shown})',
  ].join('\n');
}
