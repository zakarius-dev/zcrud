import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../domain/edition/edition_field_type.dart';
import '../domain/edition/z_field_spec.dart';
import 'edition/z_field_label.dart';
import 'theme/z_theme.dart';

/// Champ texte **autonome**, au style des champs de formulaire zcrud.
///
/// Il se pose n'importe où — une boîte de dialogue, une barre, une feuille —
/// sans `ZFormController` ni `ZFieldSpec` : la saisie se lit par [onChanged],
/// [onSubmitted] ou le [controller] fourni.
///
/// ```dart
/// ZTextInput(
///   label: 'Nom de la clé',
///   maxLength: 60,
///   autofocus: true,
///   onSubmitted: (name) => Navigator.of(context).pop(name),
/// )
/// ```
///
/// La décoration (bordure, remplissage, libellé, texte d'aide et d'erreur) est
/// celle des champs de formulaire : elle suit `ZcrudScope.theme`, puis
/// l'extension `ZcrudTheme` du thème Material, puis le thème Material seul. Un
/// `ZcrudScope` ancêtre n'est pas requis.
///
/// Propriété des objets : un [controller] ou un [focusNode] fourni reste à
/// l'appelant, qui le libère ; sans eux, le champ crée les siens une fois et
/// les libère à son démontage.
///
/// Pour un champ lié à un formulaire (validation, visibilité conditionnelle,
/// soumission), déclarez un `ZFieldSpec` rendu par `DynamicEdition`.
class ZTextInput extends StatefulWidget {
  /// Construit le champ. [controller] et [initialValue] s'excluent : la valeur
  /// de départ d'un contrôleur fourni se pose sur le contrôleur lui-même.
  const ZTextInput({
    this.controller,
    this.focusNode,
    this.initialValue,
    this.label,
    this.hintText,
    this.helperText,
    this.errorText,
    this.prefixIcon,
    this.suffixIcon,
    this.maxLength,
    this.showCounter = true,
    this.autofocus = false,
    this.enabled = true,
    this.readOnly = false,
    this.obscureText = false,
    this.minLines,
    this.maxLines = 1,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    super.key,
  }) : assert(
         controller == null || initialValue == null,
         'Fournir `controller` ou `initialValue`, pas les deux.',
       ),
       assert(maxLength == null || maxLength > 0, '`maxLength` doit être > 0.'),
       assert(
         !obscureText || maxLines == 1,
         'Une saisie masquée tient sur une seule ligne.',
       );

  /// Contrôleur de l'appelant (`null` ⇒ le champ crée et libère le sien).
  final TextEditingController? controller;

  /// Nœud de focus de l'appelant (`null` ⇒ le champ crée et libère le sien).
  final FocusNode? focusNode;

  /// Texte de départ quand aucun [controller] n'est fourni.
  final String? initialValue;

  /// Libellé du champ : un texte, ou une clé de libellé résolue comme celles
  /// des champs de formulaire. `null` ⇒ champ sans libellé.
  final String? label;

  /// Indice affiché dans le champ vide.
  final String? hintText;

  /// Texte d'aide affiché sous le champ.
  final String? helperText;

  /// Message d'erreur affiché sous le champ ; non `null`, il met le champ en
  /// état d'erreur. La validation appartient à l'appelant.
  final String? errorText;

  /// Ornement placé en tête du champ, à l'intérieur de la bordure.
  final Widget? prefixIcon;

  /// Ornement placé en fin de champ, à l'intérieur de la bordure.
  final Widget? suffixIcon;

  /// Nombre maximal de caractères acceptés (`null` ⇒ aucune limite). La saisie
  /// et le collage sont tronqués à cette longueur.
  final int? maxLength;

  /// Affiche le compteur « saisis / maximum » sous le champ quand [maxLength]
  /// est défini. `false` garde la limite sans l'afficher.
  final bool showCounter;

  /// Prend le focus dès le montage (ouverture d'une boîte de dialogue).
  final bool autofocus;

  /// `false` désactive la saisie et le focus.
  final bool enabled;

  /// `true` affiche le texte sans permettre de le modifier ; le champ reste
  /// focalisable et son texte sélectionnable.
  final bool readOnly;

  /// Masque les caractères saisis (secret). Impose une seule ligne.
  final bool obscureText;

  /// Nombre minimal de lignes affichées.
  final int? minLines;

  /// Nombre maximal de lignes affichées ; `1` par défaut (champ d'une ligne),
  /// `null` pour un champ qui grandit avec son contenu.
  final int? maxLines;

  /// Clavier logiciel demandé (`null` ⇒ texte, ou multiligne si
  /// [maxLines] ≠ 1).
  final TextInputType? keyboardType;

  /// Action de la touche de validation du clavier logiciel.
  final TextInputAction? textInputAction;

  /// Capitalisation suggérée au clavier logiciel.
  final TextCapitalization textCapitalization;

  /// Formateurs appliqués à chaque modification, avant la limite de longueur.
  final List<TextInputFormatter>? inputFormatters;

  /// Notifié à chaque modification du texte.
  final ValueChanged<String>? onChanged;

  /// Notifié quand l'utilisateur valide la saisie au clavier.
  final ValueChanged<String>? onSubmitted;

  @override
  State<ZTextInput> createState() => _ZTextInputState();
}

class _ZTextInputState extends State<ZTextInput> {
  // Contrôleur et nœud POSSÉDÉS : créés une fois, jamais au `build`, libérés
  // au démontage. `null` tant que l'appelant fournit les siens.
  TextEditingController? _ownedController;
  FocusNode? _ownedFocusNode;

  TextEditingController get _controller =>
      widget.controller ?? _ownedController!;
  FocusNode get _focusNode => widget.focusNode ?? _ownedFocusNode!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _ownedController = TextEditingController(text: widget.initialValue);
    }
    if (widget.focusNode == null) _ownedFocusNode = FocusNode();
  }

  @override
  void didUpdateWidget(ZTextInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Passage d'un objet possédé à un objet fourni (ou l'inverse) : le texte
    // en cours suit, et seul ce que le champ a créé est libéré.
    if (widget.controller == null && _ownedController == null) {
      _ownedController = TextEditingController.fromValue(
        oldWidget.controller?.value,
      );
    } else if (widget.controller != null && _ownedController != null) {
      _ownedController!.dispose();
      _ownedController = null;
    }
    if (widget.focusNode == null && _ownedFocusNode == null) {
      _ownedFocusNode = FocusNode();
    } else if (widget.focusNode != null && _ownedFocusNode != null) {
      _ownedFocusNode!.dispose();
      _ownedFocusNode = null;
    }
  }

  @override
  void dispose() {
    _ownedController?.dispose();
    _ownedFocusNode?.dispose();
    super.dispose();
  }

  /// Compteur « saisis / maximum ». Appelé par le champ à chaque changement de
  /// longueur ou de focus : aucun `setState` ici.
  Widget? _buildCounter(
    BuildContext context, {
    required int currentLength,
    required int? maxLength,
    required bool isFocused,
  }) {
    if (maxLength == null || !widget.showCounter) return null;
    final ThemeData theme = Theme.of(context);
    final int remaining = (maxLength - currentLength).clamp(0, maxLength);
    return Semantics(
      container: true,
      // Annoncé pendant la saisie seulement, comme le compteur natif.
      liveRegion: isFocused,
      child: Text(
        '$currentLength / $maxLength',
        style:
            theme.inputDecorationTheme.counterStyle ??
            theme.inputDecorationTheme.helperStyle ??
            theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
        semanticsLabel: MaterialLocalizations.of(
          context,
        ).remainingTextFieldCharacterCount(remaining),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ZcrudTheme tokens = ZcrudTheme.of(context);
    final String? label = widget.label;
    return TextField(
      controller: _controller,
      focusNode: _focusNode,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      obscureText: widget.obscureText,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      maxLength: widget.maxLength,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      textCapitalization: widget.textCapitalization,
      inputFormatters: widget.inputFormatters,
      style: tokens.inputTextStyle,
      // Même décoration et même libellé que les champs de formulaire : la
      // source est partagée (`ZcrudTheme.inputDecoration`, `ZFieldLabel`),
      // jamais recopiée.
      decoration: tokens.inputDecoration(
        context,
        labelWidget: label == null
            ? null
            : ZFieldLabel(
                field: ZFieldSpec(
                  name: label,
                  type: EditionFieldType.text,
                  label: label,
                ),
              ),
        hintText: widget.hintText,
        helperText: widget.helperText,
        errorText: widget.errorText,
        prefixIcon: widget.prefixIcon,
        suffixIcon: widget.suffixIcon,
      ),
      buildCounter: widget.maxLength == null ? null : _buildCounter,
      onChanged: widget.onChanged,
      onSubmitted: widget.onSubmitted,
    );
  }
}
