/// Rendu des étapes de travail d'un tour.
///
/// [ZChatWorkStepList] rend une liste d'étapes déjà projetées ;
/// [ZChatTurnWorkSteps] la branche sur un message — avis en direct pendant le
/// flux, avis conservés une fois la réponse établie.
library;

import 'package:flutter/widgets.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../z_chat_controller.dart';
import '../z_chat_stream_progress.dart';
import '../z_chat_work_step.dart';
import 'z_chat_focus_target.dart';
import 'z_chat_labels.dart';
import 'z_chat_message_tile.dart'
    show ZChatMessageSlotBuilder, kZChatMinTapTarget;
import 'z_chat_settings_sheet.dart'
    show
        kZChatSettingsReferenceGap,
        kZChatSettingsReferenceSelectedDecoration,
        kZChatSettingsReferenceSelectedWeight;

/// Liste d'étapes de travail : une ligne par étape, son état devant.
///
/// L'état d'une étape est rendu par le glyphe d'hôte de cet état
/// ([doneGlyph], [activeGlyph], [pendingGlyph]) ou, sans glyphe, par son nom
/// localisé ; il est toujours annoncé au lecteur d'écran. L'étape en cours
/// porte l'emphase de sélection du thème. La liste n'anime rien par
/// elle-même : un glyphe animé fourni par l'hôte doit respecter
/// `MediaQuery.disableAnimations`.
///
/// Avec [collapsible], un bouton d'en-tête replie et déplie la liste — la
/// forme d'une réponse établie, dont les étapes restent consultables sans
/// occuper la tuile. Une liste vide ne rend rien.
class ZChatWorkStepList extends StatefulWidget {
  /// Construit la liste.
  const ZChatWorkStepList({
    required this.steps,
    this.collapsible = false,
    this.initiallyExpanded = false,
    this.expandController,
    this.summaryLabel,
    this.doneGlyph,
    this.activeGlyph,
    this.pendingGlyph,
    this.spacing,
    super.key,
  });

  /// Les étapes, dans l'ordre du rendu — typiquement le résultat de
  /// `zChatProjectWorkSteps`.
  final List<ZChatWorkStep> steps;

  /// `true` : un bouton d'en-tête replie et déplie la liste. `false` — le
  /// défaut — la liste est toujours visible, sans en-tête.
  final bool collapsible;

  /// État de départ d'une liste repliable sans [expandController].
  final bool initiallyExpanded;

  /// Pilote le dépli depuis l'hôte. `null` signifie un état interne à la
  /// liste. Sans effet quand [collapsible] est `false`.
  final ZToggleController? expandController;

  /// Libellé du bouton d'en-tête, déjà localisé. `null` signifie le libellé
  /// `zchat.workSteps`.
  final String? summaryLabel;

  /// Glyphe d'hôte d'une étape terminée.
  final Widget? doneGlyph;

  /// Glyphe d'hôte de l'étape en cours.
  final Widget? activeGlyph;

  /// Glyphe d'hôte d'une étape à venir.
  final Widget? pendingGlyph;

  /// Écart entre l'état et le libellé, et entre deux lignes. `null` signifie
  /// le jeton `gapS`, puis la référence.
  final double? spacing;

  @override
  State<ZChatWorkStepList> createState() => _ZChatWorkStepListState();
}

class _ZChatWorkStepListState extends State<ZChatWorkStepList> {
  // Aucun miroir du dépli : l'état interne et le contrôleur d'hôte sont la
  // même tranche, lue par le même `ValueListenableBuilder`.
  late final ZDisplayStateBinding<bool> _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = ZDisplayStateBinding<bool>(
      consumer: this,
      initialValue: widget.initiallyExpanded,
    )..bind(widget.expandController);
  }

  @override
  void didUpdateWidget(ZChatWorkStepList oldWidget) {
    super.didUpdateWidget(oldWidget);
    _expanded.bind(widget.expandController);
  }

  @override
  void dispose() {
    _expanded.dispose();
    super.dispose();
  }

  double _gap(BuildContext context) =>
      widget.spacing ??
      ZcrudScope.maybeOf(context)?.theme?.gapS ??
      kZChatSettingsReferenceGap;

  String _stateLabel(BuildContext context, ZChatWorkStepState state) =>
      zChatLabel(context, switch (state) {
        ZChatWorkStepState.done => kZChatLabelWorkStepDone,
        ZChatWorkStepState.active => kZChatLabelWorkStepActive,
        ZChatWorkStepState.pending => kZChatLabelWorkStepPending,
      });

  Widget? _glyph(ZChatWorkStepState state) => switch (state) {
    ZChatWorkStepState.done => widget.doneGlyph,
    ZChatWorkStepState.active => widget.activeGlyph,
    ZChatWorkStepState.pending => widget.pendingGlyph,
  };

  Widget _row(BuildContext context, ZChatWorkStep step, double gap) {
    final ZcrudTheme? theme = ZcrudScope.maybeOf(context)?.theme;
    final TextStyle base = DefaultTextStyle.of(context).style;
    // L'étape en cours porte la même emphase qu'une option sélectionnée.
    final TextStyle style = step.state == ZChatWorkStepState.active
        ? base.copyWith(
            fontWeight:
                theme?.chatSelectedEmphasisWeight ??
                kZChatSettingsReferenceSelectedWeight,
            decoration:
                theme?.chatSelectedEmphasisDecoration ??
                kZChatSettingsReferenceSelectedDecoration,
          )
        : base;
    final String state = _stateLabel(context, step.state);
    return Semantics(
      label: step.label,
      // L'état est une donnée de l'étape, pas un décor : il est lu avec elle.
      value: state,
      excludeSemantics: true,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          _glyph(step.state) ??
              Text(
                state,
                style: base.copyWith(fontStyle: FontStyle.italic),
                textAlign: TextAlign.start,
              ),
          SizedBox(width: gap),
          Expanded(
            child: Text(step.label, style: style, textAlign: TextAlign.start),
          ),
        ],
      ),
    );
  }

  Widget _list(BuildContext context, double gap) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: <Widget>[
      for (int i = 0; i < widget.steps.length; i++) ...<Widget>[
        if (i > 0) SizedBox(height: gap),
        _row(context, widget.steps[i], gap),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    if (widget.steps.isEmpty) return const SizedBox.shrink();
    final double gap = _gap(context);
    final String title =
        widget.summaryLabel ?? zChatLabel(context, kZChatLabelWorkSteps);
    if (!widget.collapsible) {
      return Semantics(
        container: true,
        explicitChildNodes: true,
        label: title,
        child: _list(context, gap),
      );
    }
    return ValueListenableBuilder<bool>(
      valueListenable: _expanded.listenable,
      builder: (BuildContext context, bool expanded, Widget? _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          ZChatFocusTarget(
            onActivate: () => _expanded.value = !expanded,
            child: Semantics(
              button: true,
              expanded: expanded,
              label: title,
              excludeSemantics: true,
              onTap: () => _expanded.value = !expanded,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _expanded.value = !expanded,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: kZChatMinTapTarget,
                    minHeight: kZChatMinTapTarget,
                  ),
                  child: Align(
                    // AD-13 : alignement DIRECTIONNEL.
                    alignment: AlignmentDirectional.centerStart,
                    heightFactor: 1,
                    child: Text(title, textAlign: TextAlign.start),
                  ),
                ),
              ),
            ),
          ),
          if (expanded)
            Semantics(
              container: true,
              explicitChildNodes: true,
              label: title,
              child: _list(context, gap),
            ),
        ],
      ),
    );
  }
}

/// Les étapes de travail du tour qui a produit — ou produit encore — un
/// message.
///
/// Pendant le flux, les étapes suivent les avis d'avancement de la requête en
/// direct : la dernière est en cours, et les étapes [announced] attendent leur
/// tour. Une fois la réponse établie, elles sont lues sur
/// `ZChatMessage.statusNotices`, toutes terminées, et repliées derrière un
/// bouton ([collapseWhenSettled]).
///
/// À monter dans le créneau de réflexion de la conversation :
///
/// ```dart
/// ZChatConversationView(
///   controller: controller,
///   thinkingBuilder: ZChatTurnWorkSteps.slot(
///     controller: controller,
///     labelOf: (notice) => myStepLabels[notice.phase],
///   ),
/// )
/// ```
class ZChatTurnWorkSteps extends StatelessWidget {
  /// Construit les étapes du tour de [message].
  const ZChatTurnWorkSteps({
    required this.controller,
    required this.message,
    this.labelOf,
    this.announced = const <ZChatWorkStep>[],
    this.completeAnnounced = false,
    this.collapseWhenSettled = true,
    this.expandController,
    this.summaryLabel,
    this.doneGlyph,
    this.activeGlyph,
    this.pendingGlyph,
    this.spacing,
    super.key,
  });

  /// Créneau prêt à monter (`thinkingBuilder`). Il rend `null` — aucun nœud —
  /// pour un message qui n'est pas une réponse, et pour une réponse établie
  /// dont le tour n'a annoncé aucune étape.
  static ZChatMessageSlotBuilder slot({
    required ZChatController controller,
    ZChatWorkStepLabel? labelOf,
    List<ZChatWorkStep> announced = const <ZChatWorkStep>[],
    bool completeAnnounced = false,
    bool collapseWhenSettled = true,
    String? summaryLabel,
    Widget? doneGlyph,
    Widget? activeGlyph,
    Widget? pendingGlyph,
    double? spacing,
  }) => (BuildContext context, ZChatMessage message) {
    if (message.role != ZChatRole.assistant) return null;
    final bool live = _requestOf(controller, message) != null;
    if (!live && (message.statusNotices?.isEmpty ?? true)) return null;
    return ZChatTurnWorkSteps(
      controller: controller,
      message: message,
      labelOf: labelOf,
      announced: announced,
      completeAnnounced: completeAnnounced,
      collapseWhenSettled: collapseWhenSettled,
      summaryLabel: summaryLabel,
      doneGlyph: doneGlyph,
      activeGlyph: activeGlyph,
      pendingGlyph: pendingGlyph,
      spacing: spacing,
    );
  };

  /// Le contrôleur de la conversation, pour les avis en direct d'un tour en
  /// vol.
  final ZChatController controller;

  /// Le message dont on rend les étapes : une réponse établie, ou la réponse
  /// en cours que la conversation passe à ses créneaux pendant le flux.
  final ZChatMessage message;

  /// Libellé d'un avis — la correspondance phase → texte de l'hôte, et son
  /// filtre. Cf. [ZChatWorkStepLabel].
  final ZChatWorkStepLabel? labelOf;

  /// Étapes que l'hôte sait devoir venir. Cf. `zChatProjectWorkSteps`.
  final List<ZChatWorkStep> announced;

  /// Marque faites, une fois le tour réglé, les étapes annoncées que le flux
  /// n'a pas atteintes. Défaut `false` : elles disparaissent.
  final bool completeAnnounced;

  /// `true` — le défaut — replie les étapes d'une réponse établie derrière un
  /// bouton. `false` les laisse visibles.
  final bool collapseWhenSettled;

  /// Pilote le dépli des étapes d'une réponse établie.
  final ZToggleController? expandController;

  /// Libellé du bouton de dépli. `null` signifie `zchat.workSteps`.
  final String? summaryLabel;

  /// Glyphe d'hôte d'une étape terminée.
  final Widget? doneGlyph;

  /// Glyphe d'hôte de l'étape en cours.
  final Widget? activeGlyph;

  /// Glyphe d'hôte d'une étape à venir.
  final Widget? pendingGlyph;

  /// Écart de la liste. `null` signifie jeton `gapS`, puis référence.
  final double? spacing;

  /// La requête en vol dont [message] est la réponse en cours, ou `null`.
  static String? _requestOf(ZChatController controller, ZChatMessage message) {
    final String? id = message.id;
    if (id == null) return null;
    for (final String requestId in controller.activeRequests.value) {
      if (zChatStreamingMessageId(requestId) == id) return requestId;
    }
    return null;
  }

  Widget _steps(List<ZChatStatusNotice> notices, {required bool settled}) =>
      ZChatWorkStepList(
        steps: zChatProjectWorkSteps(
          notices,
          settled: settled,
          labelOf: labelOf,
          announced: announced,
          completeAnnounced: completeAnnounced,
        ),
        collapsible: settled && collapseWhenSettled,
        expandController: settled ? expandController : null,
        summaryLabel: summaryLabel,
        doneGlyph: doneGlyph,
        activeGlyph: activeGlyph,
        pendingGlyph: pendingGlyph,
        spacing: spacing,
      );

  @override
  Widget build(BuildContext context) {
    final String? requestId = _requestOf(controller, message);
    if (requestId == null) {
      return _steps(
        message.statusNotices ?? const <ZChatStatusNotice>[],
        settled: true,
      );
    }
    // La tranche de progression de CETTE requête, et elle seule : ni la liste
    // des messages ni le texte de la réponse ne reconstruisent les étapes.
    return ValueListenableBuilder<ZChatStreamProgress>(
      valueListenable: controller.progress(requestId),
      builder:
          (BuildContext context, ZChatStreamProgress progress, Widget? _) =>
              _steps(progress.statuses, settled: false),
    );
  }
}
