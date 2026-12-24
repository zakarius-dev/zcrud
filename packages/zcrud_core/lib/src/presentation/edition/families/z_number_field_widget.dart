/// Widget de la **famille nombre** : `number` / `integer` / `float`.
///
/// `TextFormField` numérique autonome (aucun `Form` global — invariant AD-2)
/// sur un `TextEditingController`/`FocusNode` **stables** détenus par l'hôte
/// (`ZFieldWidget`) — STATELESS, comme la famille texte (stabilité non
/// dupliquée). Le clavier numérique (`keyboardType`) oriente la saisie ;
/// l'`onChanged` remonte une **valeur TYPÉE** (`int`/`num`, `null` si vide ou
/// illisible, comme « - » ou « 1.2.3 ») : une saisie illisible n'atteint donc
/// jamais la tranche (elle y écrit `null`). `ZFieldWidget` la garde affichée,
/// et la signale : l'enregistrement est refusé tant qu'elle n'est pas corrigée.
///
/// `inputFormatters`/`FilteringTextInputFormatter` (transformateurs **purs,
/// sans état** — vivant dans `package:flutter/services.dart`) sont autorisés
/// sous `presentation/` via une clause `show` **restreinte** (garde de
/// pureté relâchée par symbole ; `services.dart` nu/hors-allowlist reste
/// banni). Ils **filtrent la saisie non numérique** au clavier (plus de
/// caractère non numérique transitoire), EN PLUS du parsing typé défensif
/// (`tryParse → null`) et du validateur mémoïsé — jamais en remplacement.
///
/// a11y/RTL (invariant AD-13) : `labelText` sémantique ; aucune couleur/inset
/// non directionnel en dur (invariant FR-26). Validateur mémoïsé réutilisé.
library;

import 'package:flutter/services.dart'
    show FilteringTextInputFormatter, TextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../../../domain/edition/edition_field_type.dart';
import '../../../domain/edition/z_condition_evaluator.dart' show ZValueOf;
import '../../../domain/edition/z_field_config.dart';
import '../../../domain/edition/z_field_spec.dart';
import '../../l10n/z_localizations.dart';
import '../../theme/z_theme.dart';
import '../z_decimal_comma.dart';
import '../z_field_adornment_view.dart';

/// Champ d'édition **numérique** (générique / entier / décimal).
class ZNumberFieldWidget extends StatelessWidget {
  /// Construit le champ numérique lié au [controller]/[focusNode] **stables**.
  const ZNumberFieldWidget({
    required this.field,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    this.validator,
    this.autovalidateMode = AutovalidateMode.onUserInteraction,
    this.bare = false,
    this.valueOf,
    super.key,
  });

  /// Spécification `const` du champ rendu.
  final ZFieldSpec field;

  /// `TextEditingController` **stable** (détenu par l'hôte).
  final TextEditingController controller;

  /// `FocusNode` **stable** (détenu par l'hôte).
  final FocusNode focusNode;

  /// Validateur **mémoïsé** (identité stable ; `null` si aucun).
  final FormFieldValidator<String>? validator;

  /// Notifié avec la valeur **typée** parsée (`int`/`num`/`null`).
  final ValueChanged<Object?> onChanged;

  /// Mode d'autovalidation (additif ; défaut `onUserInteraction`). Le
  /// stepper le bascule en `always` pour révéler les erreurs d'étape
  /// (invariant AD-2, sans `Form` global).
  final AutovalidateMode autovalidateMode;

  /// Rendu **bare** (borderless, sans label) pour le mode `large` : le
  /// décor est porté par la Card. Défaut `false`.
  final bool bare;

  /// Lecteur **nommé** du formulaire hôte, transmis aux ornements `.widget`
  /// (valeur du champ décoré + lecture d'un champ voisin). `null` ⇒ ornement
  /// rendu sans valeur (comportement d'une composition hors formulaire).
  final ZValueOf? valueOf;

  bool get _isInteger => field.type == EditionFieldType.integer;

  /// Config numérique éventuelle (`null` si absente/non conforme — repli neutre).
  ZNumberConfig? get _numberConfig {
    final c = field.config;
    return c is ZNumberConfig ? c : null;
  }

  /// Suffixe **lecture** NEUTRE (donnée, jamais un style — invariant FR-26) :
  /// `%` pour un pourcentage ; le symbole monétaire (config `currencySymbol` ou
  /// repli l10n `currencySuffix`) pour une devise. `null` si aucun formatage
  /// spécial (rétro-compat : décor inchangé pour un `number` sans config).
  String? _suffixText(BuildContext context) {
    final cfg = _numberConfig;
    if (cfg == null) return null;
    if (cfg.isPercentage) return label(context, 'percentSuffix', fallback: '%');
    if (cfg.isCurrency) {
      return cfg.currencySymbol ??
          label(context, 'currencySuffix', fallback: r'$');
    }
    return null;
  }

  /// Formatters PURS filtrant la saisie non numérique : entiers →
  /// chiffres seuls ; décimaux → chiffres + `.` + signe `-`, la virgule
  /// décimale valant le point.
  List<TextInputFormatter> _formatters(BuildContext context) => _isInteger
      ? <TextInputFormatter>[FilteringTextInputFormatter.digitsOnly]
      : <TextInputFormatter>[
          ...zDecimalCommaFormatters(context),
          FilteringTextInputFormatter.allow(RegExp(r'[0-9.\-]')),
        ];

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      focusNode: focusNode,
      readOnly: field.readOnly,
      keyboardType: _isInteger
          ? const TextInputType.numberWithOptions(signed: true)
          : const TextInputType.numberWithOptions(signed: true, decimal: true),
      inputFormatters: _formatters(context),
      style: ZcrudTheme.of(context).inputTextStyle,
      autovalidateMode: autovalidateMode,
      validator: validator,
      // Label enrichi + hint/helper + ornements leading/prefix/suffix.
      // Suffixe devise/pourcentage NEUTRE lu depuis ZNumberConfig.
      decoration: zFieldDecoration(context, field,
          bare: bare, suffixText: _suffixText(context), valueOf: valueOf),
      onChanged: (raw) => onChanged(_parse(raw)),
    );
  }

  /// Projette la saisie brute en valeur **typée** (`int`/`num`), `null` si vide
  /// ou illisible (`"-"`, `"1.2.3"`) — pas de throw, la tranche reçoit `null`.
  Object? _parse(String raw) {
    if (raw.isEmpty) return null;
    return _isInteger ? int.tryParse(raw) : num.tryParse(raw);
  }
}
