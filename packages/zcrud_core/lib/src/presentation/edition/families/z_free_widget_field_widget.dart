/// Widget de la **famille freeWidget** (`widget` libre).
///
/// Le type `widget` rend un **widget d'édition host-fourni** résolu via le
/// [ZWidgetRegistry] injecté (`ZcrudScope.widgetRegistry`) — **exactement le même
/// seam** que les types [EditionFamily.registryOrFallback] (markdown/géo/tél/
/// `custom`). Le `kind` résolu est le **discriminant déclaré**
/// `ZFieldSpec.widgetKind` s'il est non-`null` **et** enregistré ; sinon le
/// **nom de l'enum** (`'widget'`, aligné sur `ZTypeRegistry`) — deux champs
/// `widget` d'un même formulaire peuvent ainsi porter deux builders distincts.
/// Si aucun builder n'est enregistré pour aucun de ces `kind`, on **retombe**
/// sur le repli contrôlé [ZUnsupportedFieldWidget] (jamais une exception,
/// invariant AD-10).
///
/// **Aucun libellé n'est rendu par le socle** pour cette famille — c'est
/// délibéré : un widget libre peut vouloir occuper **toute** sa surface. Le
/// widget hôte dessine son propre libellé, typiquement depuis
/// `ctx.field.label`.
///
/// **CONSOMME** ce registre (ne le réimplémente pas, invariant AD-4) : le cœur
/// reste agnostique du widget métier (aucun import satellite ; graphe OUT=0
/// inchangé). Le builder hôte lit `value` et écrit via `onChanged` **dans** la
/// frontière de rebuild du dispatcher (value-in-slice, invariant AD-2) — s'il
/// a besoin d'un contrôleur isolé, c'est **sa** responsabilité (invariant
/// AD-7).
///
/// a11y/RTL (invariant AD-13) : délégués au widget hôte (démo/satellite) ou
/// au repli accessible `ZUnsupportedFieldWidget`.
library;

import 'package:flutter/widgets.dart';

import '../../../domain/edition/z_condition_evaluator.dart' show ZValueOf;
import '../../../domain/edition/z_field_spec.dart';
import '../../z_pending_input.dart';
import '../../zcrud_scope.dart';
import '../z_widget_registry.dart';
import 'z_unsupported_field_widget.dart';

/// Champ d'édition **widget libre** : rend le widget host-fourni (registre) ou
/// le repli contrôlé si le `kind` n'est pas enregistré.
///
/// Cette famille ne rend **aucun libellé** (surface entière laissée au widget
/// hôte — qui dessine le sien depuis `ctx.field.label`).
class ZFreeWidgetFieldWidget extends StatelessWidget {
  /// Construit le champ pour [field], valeur courante [value] (lue par le widget
  /// hôte), notifiant [onChanged] (branché sur `setValue` par le dispatcher).
  const ZFreeWidgetFieldWidget({
    required this.field,
    required this.value,
    required this.onChanged,
    this.valueOf,
    this.setPendingInput,
    this.normalizeValue,
    super.key,
  });

  /// Spécification `const` du champ rendu (`type == EditionFieldType.widget`).
  final ZFieldSpec field;

  /// Valeur COURANTE de la tranche `field.name` (lue par le builder hôte).
  final Object? value;

  /// Écrit une nouvelle valeur dans la tranche (branché sur `setValue`).
  final ValueChanged<Object?> onChanged;

  /// Lecteur **nommé** des autres champs du même formulaire, remis tel quel au
  /// builder hôte (`ZFieldWidgetContext.valueOf`). `null` hors formulaire : le
  /// builder doit prévoir le repli. Le dispatcher observe les noms lus pour
  /// n'abonner ce champ qu'aux tranches réellement consultées (invariant AD-2).
  final ZValueOf? valueOf;

  /// Signale une saisie affichée et pas encore écrite, remis tel quel au
  /// builder hôte (`ZFieldWidgetContext.setPendingInput`). `null` hors
  /// formulaire.
  final ValueChanged<ZPendingInput?>? setPendingInput;

  /// Réécrit la valeur sans la modifier, remis tel quel au builder hôte
  /// (`ZFieldWidgetContext.normalizeValue`). `null` hors formulaire.
  final ValueChanged<Object?>? normalizeValue;

  @override
  Widget build(BuildContext context) {
    final registry = ZcrudScope.maybeOf(context)?.widgetRegistry;
    // Discriminant déclaré (`ZFieldSpec.widgetKind`) consulté AVANT le repli
    // sur la convention `kind` alignée sur `ZTypeRegistry` : le nom de l'enum
    // (`'widget'`). Discriminant absent OU non enregistré ⇒ repli inchangé
    // (défensif, invariant AD-10).
    final wk = field.widgetKind;
    final builder = (wk == null ? null : registry?.tryBuilderFor(wk)) ??
        registry?.tryBuilderFor(field.type.name);
    if (builder == null) {
      return ZUnsupportedFieldWidget(field: field);
    }
    return builder(
      context,
      ZFieldWidgetContext(
        field: field,
        value: value,
        onChanged: onChanged,
        valueOf: valueOf,
        setPendingInput: setPendingInput,
        normalizeValue: normalizeValue,
      ),
    );
  }
}
