/// Widget de la **famille tags** : `tags`.
///
/// Saisie multi-valeur à puces : la valeur est une `List<String>` **en tranche**
/// (lecture `value`, écriture via `onChanged`). L'ajout se fait par un champ de
/// saisie interne **éphémère** ; le retrait par une action par puce.
///
/// **Stabilité (invariant AD-2)** : le `TextEditingController` de la saisie
/// d'ajout est un état **local éphémère** (ce n'est PAS la valeur du champ, qui
/// vit en tranche) — créé 1× en [State.initState], `dispose`, **jamais recréé**
/// pendant la frappe. Taper dans la saisie d'ajout n'écrit PAS la tranche (aucun
/// rebuild de tranche tant qu'aucune étiquette n'est validée) ; valider une
/// étiquette écrit la `List` via `onChanged` (rebuild de la seule tranche).
///
/// Une étiquette **tapée et pas encore validée** est une saisie en attente
/// ([ZPendingInput]) : fermer le formulaire demande confirmation, et
/// l'enregistrer l'ajoute comme l'aurait fait le bouton. Dans un formulaire, elle
/// est ajoutée aussi quand le champ quitte l'écran (masqué par une condition).
///
/// a11y/RTL (invariant AD-13) : chaque puce supprimable expose une action
/// sémantique via un `IconButton` (cible ≥ 48 dp garantie) ; la saisie et le
/// bouton d'ajout sont ≥ 48 dp ; `Wrap` respecte la `Directionality`. Aucune
/// couleur/inset non directionnel en dur (invariant FR-26 : bordure dérivée
/// du `ZcrudTheme`).
library;

import 'package:material_ui/material_ui.dart';

import '../../../domain/edition/z_field_spec.dart';
import '../../l10n/z_localizations.dart';
import '../../theme/z_theme.dart';
import '../../z_pending_input.dart';
import '../../z_run_outside_build.dart';

/// Champ d'édition à **étiquettes** (`List<String>` en tranche, add/remove).
class ZTagsFieldWidget extends StatefulWidget {
  /// Construit le champ d'étiquettes lié à [field], valeur courante [value]
  /// (`List<String>` ou `null`), notifiant [onChanged] avec la nouvelle liste.
  const ZTagsFieldWidget({
    required this.field,
    required this.value,
    required this.onChanged,
    this.currentValue,
    this.setPendingInput,
    super.key,
  });

  /// Spécification `const` du champ rendu.
  final ZFieldSpec field;

  /// Valeur courante de la tranche (`List<String>` ou `null`).
  final Object? value;

  /// Notifié avec la nouvelle `List<String>` d'étiquettes.
  final ValueChanged<List<String>> onChanged;

  /// Lit la valeur de la tranche **au moment de l'ajout**, plus récente que
  /// [value] quand elle a été écrite depuis la dernière construction. `null` :
  /// [value] fait foi.
  final Object? Function()? currentValue;

  /// Signale l'étiquette tapée et pas encore ajoutée. `null` hors formulaire.
  final ValueChanged<ZPendingInput?>? setPendingInput;

  @override
  State<ZTagsFieldWidget> createState() => _ZTagsFieldWidgetState();
}

class _ZTagsFieldWidgetState extends State<ZTagsFieldWidget> {
  /// Saisie d'ajout **éphémère** (état local, PAS la valeur du champ) — stable.
  late final TextEditingController _add;
  late final FocusNode _addFocus;

  late final ZPendingInput _pendingTag =
      ZPendingInput(commit: _commitTag, discard: _discardTag);

  @override
  void initState() {
    super.initState();
    _add = TextEditingController();
    _addFocus = FocusNode();
  }

  @override
  void dispose() {
    // Hors formulaire (aucun signal demandé), `onChanged` appartient à un hôte
    // qui est peut-être démonté lui aussi.
    final String typed = _add.text.trim();
    if (typed.isNotEmpty && widget.setPendingInput != null) {
      zRunOutsideBuild(() => _write(typed));
    }
    _add.dispose();
    _addFocus.dispose();
    super.dispose();
  }

  /// Étiquettes affichées.
  List<String> get _tags => _listOf(widget.value);

  /// Lecture **défensive** d'une liste (`null`/type inattendu → `[]`).
  static List<String> _listOf(Object? v) => v is List
      ? <String>[for (final e in v) if (e != null) '$e']
      : const <String>[];

  void _onAddChanged(String text) => widget.setPendingInput
      ?.call(text.trim().isEmpty ? null : _pendingTag);

  void _addTag() {
    if (_add.text.trim().isEmpty) return;
    _commitTag();
    _addFocus.requestFocus();
  }

  /// Ajoute l'étiquette tapée et vide la saisie, sans prendre le focus : c'est
  /// aussi la voie de l'enregistrement.
  void _commitTag() {
    _write(_add.text.trim());
    _discardTag();
  }

  /// Ajoute [raw] à la tranche ; un doublon est écarté, et un champ verrouillé
  /// entre-temps ne s'écrit plus.
  void _write(String raw) {
    if (raw.isEmpty || widget.field.readOnly) return;
    final tags = _listOf(
        widget.currentValue == null ? widget.value : widget.currentValue!());
    if (!tags.contains(raw)) widget.onChanged(<String>[...tags, raw]);
  }

  void _discardTag() {
    // Un champ démonté a libéré son contrôleur ; son signal peut encore servir.
    if (mounted) _add.clear();
    widget.setPendingInput?.call(null);
  }

  void _removeAt(int index) {
    final next = List<String>.of(_tags)..removeAt(index);
    widget.onChanged(next);
  }

  @override
  Widget build(BuildContext context) {
    final resolvedLabel = label(context, widget.field.label ?? widget.field.name,
        fallback: widget.field.label ?? widget.field.name);
    final theme = ZcrudTheme.of(context);
    final removeLabel = label(context, 'removeTag');
    final tags = _tags;

    return Semantics(
      container: true,
      // Pas de `label:` ici : le `Text(resolvedLabel)` visible ci-dessous fournit
      // déjà le nom accessible du conteneur — le dupliquer sur le Semantics
      // provoquerait une DOUBLE annonce.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 16, 0),
            child:
                Text(resolvedLabel, style: Theme.of(context).textTheme.bodySmall),
          ),
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 4, 16, 4),
            child: Wrap(
              spacing: 8,
              runSpacing: 4,
              children: <Widget>[
                for (var i = 0; i < tags.length; i++)
                  _TagChip(
                    text: tags[i],
                    borderColor: theme.fieldBorderColor,
                    radius: theme.radiusM,
                    removeLabel: '$removeLabel: ${tags[i]}',
                    onRemove: widget.field.readOnly ? null : () => _removeAt(i),
                  ),
              ],
            ),
          ),
          if (!widget.field.readOnly)
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _add,
                      focusNode: _addFocus,
                      decoration:
                          InputDecoration(labelText: label(context, 'addTag')),
                      onChanged: _onAddChanged,
                      onSubmitted: (_) => _addTag(),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.add),
                    tooltip: label(context, 'addTag'),
                    onPressed: _addTag,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Puce d'étiquette avec action de retrait accessible (`IconButton` ≥ 48 dp).
class _TagChip extends StatelessWidget {
  const _TagChip({
    required this.text,
    required this.borderColor,
    required this.radius,
    required this.removeLabel,
    required this.onRemove,
  });

  final String text;
  final Color? borderColor;
  final Radius radius;
  final String removeLabel;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        border: borderColor == null ? null : Border.all(color: borderColor!),
        borderRadius: BorderRadius.all(radius),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(12, 0, 4, 0),
            child: Text(text),
          ),
          if (onRemove != null)
            IconButton(
              icon: const Icon(Icons.close, size: 18),
              tooltip: removeLabel,
              onPressed: onRemove,
            ),
        ],
      ),
    );
  }
}
