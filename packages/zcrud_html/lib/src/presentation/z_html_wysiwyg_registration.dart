/// Enregistrement des champs HTML dans un [ZWidgetRegistry] injecté.
///
/// Les `kind` `html` et `inlineHtml` sont aussi ceux de `zcrud_markdown` : les
/// deux voies sont **mutuellement exclusives**, et l'application en choisit une.
/// La collision lève [ZDuplicateRegistrationError] ; aucun des deux paquets ne
/// dépend de l'autre (invariant AD-1).
library;

import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'z_html_editor_field.dart';
import 'z_html_view.dart';

/// Enregistre les champs HTML riches dans [registry].
///
/// Enregistre EXACTEMENT deux `kind` :
///
/// | `kind`       | mode   | rendu éditable        |
/// |--------------|--------|-----------------------|
/// | `inlineHtml` | inline | [ZHtmlEditorField] compact |
/// | `html`       | block  | [ZHtmlEditorField] pleine hauteur |
///
/// Chaque builder pose `key: ValueKey('z-html-<field.name>')` (place stable —
/// AD-2). `field.readOnly` est honoré : rendu **lecteur** [ZHtmlView] prioritaire
/// (patron « lecteur-prioritaire » de l'adaptateur markdown).
///
/// Une collision de `kind` (2ᵉ propriétaire — voie markdown OU double appel) fait
/// **`throw`** [ZDuplicateRegistrationError] (contrat [ZWidgetRegistry.register]).
void registerZHtmlFields(ZWidgetRegistry registry) {
  registry.register(
    'inlineHtml',
    (context, ctx) => _build(ctx, ZHtmlFieldMode.inline),
  );
  registry.register(
    'html',
    (context, ctx) => _build(ctx, ZHtmlFieldMode.block),
  );
}

/// Route sur le lecteur (`readOnly`) ou l'éditeur, avec place stable.
Widget _build(ZFieldWidgetContext ctx, ZHtmlFieldMode mode) {
  final Key key = ValueKey<String>('z-html-${ctx.field.name}');
  final String label = ctx.field.label ?? ctx.field.name;
  if (ctx.field.readOnly) {
    // Lecteur prioritaire (AD-10 : valeur non-`String`/`null` ⇒ rendu vide ; un
    // HTML malformé `String` est rendu best-effort par ZHtmlView, jamais throw).
    return ZHtmlView(
      key: key,
      html: ctx.value is String ? ctx.value as String : null,
      label: label,
    );
  }
  return ZHtmlEditorField(key: key, ctx: ctx, mode: mode);
}
