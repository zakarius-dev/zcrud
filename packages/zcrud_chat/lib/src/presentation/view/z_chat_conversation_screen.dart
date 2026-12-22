/// L'écran **assemblé** d'une conversation — `ZChatConversationScreen`.
///
/// ## Une couche mince au-dessus des briques publiques
///
/// Le pendant de `ZChatNotebookScreen` pour le chat :
/// `ZChatConversationController` (créé dans `initState` et libéré dans
/// `dispose` lorsqu'aucun contrôleur externe n'est fourni, **jamais** dans
/// `build` — il compose le `ZChatController` et, si un dépôt est fourni, la
/// persistance du fil),
/// `ZChatConversationView` (la surface, avec sa région live), le composer
/// assemblé (`ZDefaultChatComposer`), la feuille de réglages
/// (`ZChatSettingsSheet`), le contrôleur d'outils (`ZChatToolController`) et
/// la session de routage (`ZChatRouteSession`) — câblés une fois, par
/// l'assemblage **commun** aux deux écrans (`z_chat_route_assembly.dart`).
/// Il n'ajoute aucune logique qui n'existe pas déjà dans une brique.
///
/// ## Rien n'est inventé, tout est remplaçable
///
/// Le socle ne choisit ni glyphe, ni libellé, ni couleur, ni phrase d'échec :
/// les libellés live, le créneau d'échec et le dialogue de confirmation
/// viennent de l'hôte. Chaque pièce montée par défaut a son paramètre de
/// remplacement ([composerBuilder], [toolsSheetBuilder], [shell]…).
///
/// ## L'échappatoire
///
/// Un hôte qui a besoin d'autre chose descend d'un cran sans rien perdre :
/// `ZChatController` + `ZChatConversationView(composer:
/// ZDefaultChatComposer(...))` rendent **exactement** l'arbre que cet écran
/// rend avec ses défauts. Avec un dépôt, la brique est
/// `ZChatConversationController(transcript: …)`.
///
/// ## Invariant AD-2
///
/// L'écran n'écoute **aucune** tranche : chaque sous-arbre s'abonne à la
/// sienne (le fil à `messages`, le composer à `composer`/`canSend`, le
/// sélecteur de routeur à `routerId`, la feuille à ses contrôleurs). Un jeton
/// reçu, un réglage changé, un routeur choisi ne reconstruisent ni l'écran ni
/// le composer.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/domain.dart';

import '../routing/z_chat_route_session.dart';
import '../routing/z_chat_route_settings_adapter.dart';
import '../settings/z_chat_settings_controller.dart';
import '../tools/z_chat_tool_controller.dart';
import '../tools/z_chat_tool_settings_adapter.dart';
import '../z_chat_assembly_contract.dart';
import '../z_chat_controller.dart';
import '../z_chat_conversation_controller.dart';
import '../z_chat_live_labels.dart';
import 'z_chat_composer_band.dart';
import 'z_chat_composer_chrome.dart';
import 'z_chat_composer_keys.dart';
import 'z_chat_composer_model_selector.dart';
import 'z_chat_composer_slots.dart';
import 'z_chat_conversation_view.dart';
import 'z_chat_message_tile.dart';
import 'z_chat_notebook_screen.dart'
    show ZChatNotebookSheetPresenter, zChatNotebookFailureIsReportable;
import 'z_chat_route_assembly.dart';
import 'z_chat_settings_sheet.dart';
import 'z_chat_tile_shell.dart';
import 'z_default_chat_composer.dart';

/// Remplace la feuille de réglages et d'outils par défaut. [tools] est `null`
/// quand aucun catalogue d'outils n'a été déclaré.
typedef ZChatConversationToolsSheetBuilder =
    Widget Function(
      BuildContext context,
      ZChatSettingsController settings,
      ZChatToolController? tools,
    );

/// Remplace la zone de saisie par défaut. Rendre `null` signifie aucune zone
/// de saisie (invariant AD-4).
typedef ZChatConversationComposerBuilder =
    Widget? Function(
      BuildContext context,
      ZChatController controller,
      ZChatSettingsController settings,
    );

/// Rend un échec de tour. Rendre `null` signifie rien d'affiché pour cet
/// échec.
typedef ZChatConversationFailureBuilder =
    Widget? Function(BuildContext context, ZFailure failure);

/// Un créneau de l'écran qui reçoit le contrôleur de conversation. Rendre
/// `null` signifie absent de l'arbre (invariant AD-4).
typedef ZChatConversationSlotBuilder =
    Widget? Function(BuildContext context, ZChatController controller);

/// L'écran assemblé d'une conversation : une déclaration (port, exécuteur,
/// confirmation, session de routage) et un écran fonctionnel.
class ZChatConversationScreen extends StatefulWidget {
  /// Construit l'écran.
  ///
  /// Les ports et réglages du contrôleur ([streamPort], [transcript],
  /// [actionExecutor], [confirm], [newRequestId], [buildRequest],
  /// [lifecycle], [liveLabels], [maxResumeAttempts], [conversationId],
  /// [initialMessages], [routeSession]) sont **lus une fois**, à la création
  /// du contrôleur : pour changer de conversation, donner une `key`
  /// différente à l'écran. [readOnly] et [toolCatalog], eux, sont suivis à
  /// chaque mise à jour.
  const ZChatConversationScreen({
    this.streamPort,
    this.controller,
    required this.cursorColor,
    this.conversationId = '',
    this.transcript,
    this.initialMessages = const <ZChatMessage>[],
    this.actionExecutor = const ZChatUnsupportedActionExecutor(),
    this.confirm = zChatConfirmWithoutDialog,
    this.newRequestId,
    this.buildRequest,
    this.lifecycle,
    this.liveLabels = ZChatLiveLabels.none,
    this.maxResumeAttempts = 2,
    this.readOnly = false,
    this.collapsedMaxHeight,
    this.summaryDetail,
    this.footerBuilder,
    this.threadOverlayBuilder,
    this.padding,
    this.reverse = false,
    this.scrollController,
    this.emptyBuilder,
    this.identityBuilder,
    this.thinkingBuilder,
    this.onCitationTap,
    this.actionsBuilder,
    this.itemFrameBuilder,
    this.shell,
    this.settings,
    this.composerBuilder,
    this.composerSlots,
    this.composerChrome,
    this.composerBackgroundColor,
    this.composerBorderColor,
    this.composerActiveAccent,
    this.composerFocusNode,
    this.hints = const <String>[],
    this.submitPolicy = ZChatComposerSubmitPolicy.standard,
    this.pickers = const <ZChatComposerPickerAction>[],
    this.pickersEnabled = true,
    this.pickerGlyph,
    this.pickerMenuBuilder,
    this.showThinkingToggle = true,
    this.showWebSearchToggle = true,
    this.showEffortSelector = true,
    this.onDictate,
    this.modelOptions = const <ZChatModelOption>[],
    this.modelActiveId,
    this.onSelectModel,
    this.modelSelectionMark,
    this.routeSession,
    this.routerOptions = const <ZChatModelOption>[],
    this.modelLabelOf,
    this.taskLabelKeyOf,
    this.routeSectionId,
    this.toolCatalog,
    this.toolReasonOf,
    this.onToolCommand,
    this.corpusCatalog = const <ZChatCorpusOption>[],
    this.presetCatalog = const <ZChatSettingsPreset>[],
    this.capabilityCatalog = const <ZChatSettingsHostOption>[],
    this.presentTools,
    this.onCloseTools,
    this.toolsSheetBuilder,
    this.failureBuilder,
    this.headerBuilder,
    super.key,
  }) : assert(
         controller != null || streamPort != null,
         kZChatOwnedControllerAssertMessage,
       ),
       assert(
         composerBuilder == null || composerSlots == null,
         kZChatComposerSlotsExclusiveAssertMessage,
       );

  // ── Le contrôleur de conversation ─────────────────────────────────────────

  /// Génération des réponses.
  ///
  /// Ignoré lorsque [controller] est fourni : le contrôleur externe porte
  /// déjà son port. L'écran ne le crée pas et ne le libère pas.
  final ZChatStreamPort? streamPort;

  /// Contrôleur déjà possédé par l'hôte. `null` : l'écran le crée et le
  /// libère.
  final ZChatConversationController? controller;

  /// Identité de la conversation.
  final String conversationId;

  /// Dépôt du fil. Fourni, le fil vient du dépôt (abonnement à
  /// `messages(conversationId)`, amorce sur le premier instantané) et chaque
  /// tour y est écrit ; les échecs d'écriture sont présentés à
  /// [failureBuilder]. Absent, [initialMessages] est la source du fil et rien
  /// n'est persisté.
  final ZChatTranscriptPort? transcript;

  /// Fil initial — lu seulement sans [transcript].
  final List<ZChatMessage> initialMessages;

  /// Exécuteur des verbes de l'hôte.
  final ZChatActionExecutor actionExecutor;

  /// Confirmation des verbes de conversation. Le défaut **refuse** tout
  /// verbe destructeur : brancher le dialogue de l'application.
  final ZChatConfirm confirm;

  /// Fabrique d'identités de requête. `null` signifie séquentielle.
  final ZChatRequestIdFactory? newRequestId;

  /// Construction de la requête d'un tour. `null` signifie le brouillon
  /// copié, style `converse`.
  final ZChatRequestBuilder? buildRequest;

  /// Cycle de vie de la conversation chez l'hôte.
  final ZChatConversationLifecyclePort? lifecycle;

  /// Libellés des annonces live. Sans libellé, le jalon est muet.
  final ZChatLiveLabels liveLabels;

  /// Tentatives de reprise d'un flux interrompu.
  final int maxResumeAttempts;

  /// Consultation : aucune zone de saisie. Suivi à chaque mise à jour.
  final bool readOnly;

  // ── La surface ────────────────────────────────────────────────────────────

  /// Hauteur repliée des tuiles. `null` signifie aucun repli.
  final double? collapsedMaxHeight;

  /// Présentation « résumé puis détail » des tuiles — relayée telle quelle.
  final ZChatSummaryDetail? summaryDetail;

  /// Contenu d'hôte posé dans le fil après le dernier message — relayé tel
  /// quel (cf. [ZChatConversationView.footerBuilder]).
  final WidgetBuilder? footerBuilder;

  /// Surcouche d'hôte posée sur le fil seul, jamais sur la zone de saisie —
  /// relayée telle quelle (cf. [ZChatConversationView.threadOverlayBuilder]).
  final WidgetBuilder? threadOverlayBuilder;

  /// Marge directionnelle de la liste.
  final EdgeInsetsDirectional? padding;

  /// Liste inversée.
  final bool reverse;

  /// Contrôleur de défilement du fil, relayé à la vue.
  final ScrollController? scrollController;

  /// Fil vide, relayé à la vue.
  final WidgetBuilder? emptyBuilder;

  /// Créneau d'identité par message.
  final ZChatMessageSlotBuilder? identityBuilder;

  /// Créneau de réflexion, entre l'identité et le premier bloc.
  final ZChatMessageSlotBuilder? thinkingBuilder;

  /// Renvoi `[n]` activé dans le texte de l'assistant.
  final ZChatCitationTap? onCitationTap;

  /// Créneau d'actions par message.
  final ZChatMessageSlotBuilder? actionsBuilder;

  /// Enveloppe chaque tuile de la liste par défaut. Relayé à
  /// [ZChatConversationView.itemFrameBuilder].
  final ZChatItemFrameBuilder? itemFrameBuilder;

  /// Coquille de tuile déclarée. `null` laisse l'arbre inchangé.
  final ZChatTileShell? shell;

  // ── La zone de saisie ─────────────────────────────────────────────────────

  /// Couleur du curseur — fournie par l'hôte.
  final Color cursorColor;

  /// Contrôleur de réglages **de l'hôte**. `null` : l'écran en possède un,
  /// créé et libéré avec lui.
  final ZChatSettingsController? settings;

  /// Remplace la zone de saisie par défaut. Ignoré en lecture seule.
  final ZChatConversationComposerBuilder? composerBuilder;

  /// Habille le composer par défaut **pièce par pièce**, sans remonter de
  /// composer : chaque créneau renseigné remplace la pièce correspondante,
  /// tout le reste du câblage de l'écran (réglages, déclencheur d'outils et
  /// son badge, sélecteur de routeur, chrome) est **conservé**.
  ///
  /// `null` laisse l'écran strictement inchangé. Exclusif de
  /// [composerBuilder], qui prime. Ignoré en lecture seule.
  final ZChatComposerSlots? composerSlots;

  /// Chrome du composer par défaut.
  final ZChatComposerChrome? composerChrome;

  /// Fond du composer par défaut.
  final Color? composerBackgroundColor;

  /// Filet du composer par défaut.
  final Color? composerBorderColor;

  /// Teinte d'état actif des bascules du composer par défaut.
  final Color? composerActiveAccent;

  /// Nœud de focus du composer par défaut.
  final FocusNode? composerFocusNode;

  /// Suggestions du placeholder, déjà localisées.
  final List<String> hints;

  /// Ce que la touche Entrée fait.
  final ZChatComposerSubmitPolicy submitPolicy;

  /// Catalogue du menu `+`. Vide signifie absent.
  final List<ZChatComposerPickerAction> pickers;

  /// `false` : le déclencheur `+` ne s'ouvre pas.
  final bool pickersEnabled;

  /// Glyphe du déclencheur `+`.
  final Widget? pickerGlyph;

  /// Habillage du menu `+` du composer par défaut. Relayé à
  /// [ZDefaultChatComposer.pickerMenuBuilder].
  final Widget Function(BuildContext context, VoidCallback close)?
  pickerMenuBuilder;

  /// Bascule de réflexion du composer par défaut.
  final bool showThinkingToggle;

  /// Bascule de recherche web du composer par défaut.
  final bool showWebSearchToggle;

  /// Sélecteur d'effort du composer par défaut.
  final bool showEffortSelector;

  /// Dictée du composer par défaut.
  final VoidCallback? onDictate;

  /// Catalogue du sélecteur de modèle de l'hôte. Vide signifie absent.
  /// Remplacé par le sélecteur de routeur quand [routeSession] est déclarée.
  final List<ZChatModelOption> modelOptions;

  /// Modèle actif.
  final String? modelActiveId;

  /// Sélection d'un modèle.
  final ValueChanged<String>? onSelectModel;

  /// Glyphe d'hôte posé devant l'option active du sélecteur.
  final Widget? modelSelectionMark;

  // ── Routage ───────────────────────────────────────────────────────────────

  /// Session de routage **de l'hôte** (possédée par lui, partagée entre ses
  /// écrans). Déclarée, elle route chaque tour avant l'envoi, monte le
  /// sélecteur de routeur dans le composer et le choix de repli par tâche
  /// dans la feuille. `null` ⇒ l'écran est **strictement inchangé**.
  final ZChatRouteSession? routeSession;

  /// Catalogue du sélecteur de routeur (un id = un routeur du catalogue).
  /// Vide signifie sélecteur absent.
  final List<ZChatModelOption> routerOptions;

  /// Libellé d'un modèle candidat, déjà localisé. `null` ⇒ candidat absent.
  /// Sans résolveur, aucune entrée de repli n'est projetée.
  final ZChatModelLabelResolver? modelLabelOf;

  /// Clé de libellé d'une tâche routée. `null` ⇒ tâche absente de la
  /// feuille. Sans résolveur, aucune entrée de repli n'est projetée.
  final ZChatTaskLabelKeyResolver? taskLabelKeyOf;

  /// Section de la feuille qui reçoit les entrées de repli. `null` signifie
  /// la section de génération du socle.
  final String? routeSectionId;

  // ── Réglages et outils ────────────────────────────────────────────────────

  /// Catalogue d'outils de l'hôte. Renseigné, l'écran possède un
  /// `ZChatToolController`, projette ses entrées dans la feuille et porte
  /// son compte actif sur le déclencheur d'outils.
  final ZChatToolCatalog? toolCatalog;

  /// Résolution des jetons de raison de grisage des outils.
  final ZChatToolTokenResolver? toolReasonOf;

  /// Geste d'une action ponctuelle d'outil.
  final void Function(String key)? onToolCommand;

  /// Catalogue de corpus de la feuille. Vide signifie tuile absente.
  final List<ZChatCorpusOption> corpusCatalog;

  /// Préréglages de la feuille. Vide signifie tuile absente.
  final List<ZChatSettingsPreset> presetCatalog;

  /// Capacités de l'hôte dans la feuille. Vide signifie tuile absente.
  final List<ZChatSettingsHostOption> capabilityCatalog;

  /// Présente la feuille de réglages et d'outils. `null` signifie le bouton
  /// « outils » **absent** du composer (invariant AD-4).
  final ZChatNotebookSheetPresenter? presentTools;

  /// Geste de fermeture de la feuille par défaut. `null` signifie aucun
  /// en-tête de fermeture.
  final VoidCallback? onCloseTools;

  /// Remplace la feuille par défaut.
  final ZChatConversationToolsSheetBuilder? toolsSheetBuilder;

  // ── Échecs et action globale ──────────────────────────────────────────────

  /// Rend les échecs de tour (`lastFailure` de la conversation) et, avec un
  /// [transcript], les échecs d'écriture du fil, au-dessus du fil. `null`
  /// signifie rien de rendu. Les échecs tus par
  /// [zChatNotebookFailureIsReportable] ne lui sont jamais présentés.
  final ZChatConversationFailureBuilder? failureBuilder;

  /// Créneau d'**action globale** rendu au-dessus du fil. `null` signifie
  /// absent.
  final ZChatConversationSlotBuilder? headerBuilder;

  @override
  State<ZChatConversationScreen> createState() =>
      _ZChatConversationScreenState();
}

class _ZChatConversationScreenState extends State<ZChatConversationScreen> {
  late final ZChatConversationController _conversation;
  late final bool _ownsConversation;
  ZChatSettingsController? _ownedSettings;
  ZChatToolController? _tools;

  /// Le contrôleur de conversation composé — celui que les briques reçoivent.
  ZChatController get _chat => _conversation.chat;

  @override
  void initState() {
    super.initState();
    // UNE création, ici et nulle part ailleurs : un contrôleur créé dans
    // `build` serait recréé à chaque frame, perdant requêtes en vol,
    // abonnement au fil et saisie.
    final ZChatConversationController? external = widget.controller;
    if (external != null) {
      _conversation = external;
      _ownsConversation = false;
    } else {
      _conversation = ZChatConversationController(
        streamPort: widget.streamPort!,
        transcript: widget.transcript,
        conversationId: widget.conversationId,
        initialMessages: widget.initialMessages,
        actionExecutor: widget.actionExecutor,
        confirm: widget.confirm,
        newRequestId: widget.newRequestId,
        buildRequest: widget.buildRequest,
        lifecycle: widget.lifecycle,
        // La session résout, le contrôleur décide : le résolveur est la
        // fonction PURE de la session, jamais un port.
        routeResolver: widget.routeSession?.resolve,
        liveLabels: widget.liveLabels,
        maxResumeAttempts: widget.maxResumeAttempts,
      );
      _ownsConversation = true;
    }
    if (widget.settings == null) _ownedSettings = ZChatSettingsController();
    final ZChatToolCatalog? catalog = widget.toolCatalog;
    if (catalog != null) _tools = ZChatToolController(catalog: catalog);
  }

  @override
  void didUpdateWidget(ZChatConversationScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ZChatToolCatalog? catalog = widget.toolCatalog;
    final ZChatToolController? tools = _tools;
    if (catalog != null &&
        tools != null &&
        !identical(catalog, oldWidget.toolCatalog)) {
      tools.replaceCatalog(catalog);
    }
    if (widget.settings == null && _ownedSettings == null) {
      _ownedSettings = ZChatSettingsController();
    }
  }

  @override
  void dispose() {
    _tools?.dispose();
    _ownedSettings?.dispose();
    if (_ownsConversation) _conversation.dispose();
    super.dispose();
  }

  ZChatSettingsController get _settings => widget.settings ?? _ownedSettings!;

  @override
  Widget build(BuildContext context) {
    final Widget body = ZChatConversationView(
      controller: _chat,
      collapsedMaxHeight: widget.collapsedMaxHeight,
      summaryDetail: widget.summaryDetail,
      footerBuilder: widget.footerBuilder,
      threadOverlayBuilder: widget.threadOverlayBuilder,
      padding: widget.padding,
      reverse: widget.reverse,
      scrollController: widget.scrollController,
      emptyBuilder: widget.emptyBuilder,
      identityBuilder: widget.identityBuilder,
      thinkingBuilder: widget.thinkingBuilder,
      onCitationTap: widget.onCitationTap,
      actionsBuilder: widget.actionsBuilder,
      itemFrameBuilder: widget.itemFrameBuilder,
      shell: widget.shell,
      composer: widget.readOnly ? null : _composer(context),
    );
    final List<Widget> above = <Widget>[
      if (widget.headerBuilder != null)
        _ZChatOptionalSlot(
          builder: (BuildContext context) =>
              widget.headerBuilder!(context, _chat),
        ),
      if (widget.failureBuilder != null) ...<Widget>[
        // La tranche d'écriture du fil n'existe qu'avec un dépôt : sans lui,
        // l'arbre est strictement celui d'aujourd'hui.
        if (_conversation.isPersisted)
          _ZChatFailureSlice(
            failure: _conversation.lastFailure,
            builder: widget.failureBuilder!,
          ),
        _ZChatFailureSlice(
          failure: _chat.lastFailure,
          builder: widget.failureBuilder!,
        ),
      ],
    ];
    // Sans créneau déclaré, l'arbre est EXACTEMENT celui de l'échappatoire :
    // la vue, et rien autour (invariant AD-4).
    if (above.isEmpty) return body;
    return Column(
      children: <Widget>[
        ...above,
        Expanded(child: body),
      ],
    );
  }

  Widget? _composer(BuildContext context) {
    final ZChatConversationComposerBuilder? custom = widget.composerBuilder;
    if (custom != null) return custom(context, _chat, _settings);
    final ZChatNotebookSheetPresenter? present = widget.presentTools;
    final ZChatToolController? tools = _tools;
    final ZChatRouteSession? session = widget.routeSession;
    final ZChatComposerSlots? slots = widget.composerSlots;
    return ZDefaultChatComposer(
      controller: _chat,
      settings: _settings,
      cursorColor: widget.cursorColor,
      chrome: widget.composerChrome,
      backgroundColor: widget.composerBackgroundColor,
      borderColor: widget.composerBorderColor,
      activeAccent: widget.composerActiveAccent,
      focusNode: widget.composerFocusNode,
      hints: widget.hints,
      submitPolicy: widget.submitPolicy,
      pickers: widget.pickers,
      pickersEnabled: widget.pickersEnabled,
      pickerGlyph: widget.pickerGlyph,
      pickerMenuBuilder: widget.pickerMenuBuilder,
      showThinkingToggle: widget.showThinkingToggle,
      showWebSearchToggle: widget.showWebSearchToggle,
      showEffortSelector: widget.showEffortSelector,
      onDictate: widget.onDictate,
      onOpenTools: present == null ? null : () => present(context, _sheet),
      toolsBadge: tools == null
          ? null
          : ValueListenableBuilder<int>(
              valueListenable: tools.activeCount,
              builder: (BuildContext context, int count, Widget? _) =>
                  ZChatComposerCountBadge(count: count),
            ),
      showToolsBadge: tools == null,
      modelOptions: widget.modelOptions,
      modelActiveId: widget.modelActiveId,
      onSelectModel: widget.onSelectModel,
      modelSelectionMark: widget.modelSelectionMark,
      // Le sélecteur de ROUTEUR remplace le sélecteur de modèle de l'hôte
      // (règle des trois cas) — seulement si une session est déclarée.
      // Les créneaux d'hôte, relayés TELS QUELS — le reste du câblage de
      // l'écran (réglages, badge d'outils, routeur, chrome) reste en place.
      // `slots.model` prime sur le sélecteur de routeur : règle des trois
      // cas, un créneau d'hôte remplace le défaut de l'écran quel qu'il soit.
      modelBuilder:
          slots?.model ??
          (session == null
              ? null
              : zChatRouteModelSlot(
                  session: session,
                  options: widget.routerOptions,
                  selectionMark: widget.modelSelectionMark,
                )),
      draftNoticeBuilder: slots?.draftNotice,
      editingBannerBuilder: slots?.editingBanner,
      progressBuilder: slots?.progress,
      suggestionsBuilder: slots?.suggestions,
      attachmentsBuilder: slots?.attachments,
      dictation: slots?.capture,
      hintBuilder: slots?.hint,
      plusBuilder: slots?.plus,
      thinkingBuilder: slots?.thinking,
      webSearchBuilder: slots?.webSearch,
      toolsBuilder: slots?.tools,
      effortBuilder: slots?.effort,
      dictationBuilder: slots?.dictationTrigger,
      stopBuilder: slots?.stop,
      sendBuilder: slots?.send,
    );
  }

  Widget _sheet(BuildContext context) {
    final ZChatConversationToolsSheetBuilder? custom = widget.toolsSheetBuilder;
    if (custom != null) return custom(context, _settings, _tools);
    return zChatSettingsSheetOf(
      context,
      controller: _settings,
      tools: _tools,
      toolReasonOf: widget.toolReasonOf,
      onToolCommand: widget.onToolCommand,
      session: widget.routeSession,
      modelLabelOf: widget.modelLabelOf,
      taskLabelKeyOf: widget.taskLabelKeyOf,
      routeSectionId: widget.routeSectionId,
      corpusCatalog: widget.corpusCatalog,
      presetCatalog: widget.presetCatalog,
      capabilityCatalog: widget.capabilityCatalog,
      onClose: widget.onCloseTools,
    );
  }
}

/// Un créneau d'hôte dont le `null` est absent de l'arbre.
class _ZChatOptionalSlot extends StatelessWidget {
  const _ZChatOptionalSlot({required this.builder});

  final Widget? Function(BuildContext context) builder;

  @override
  Widget build(BuildContext context) =>
      builder(context) ?? const SizedBox.shrink();
}

/// La tranche d'échec de tour : n'écoute que sa tranche, ne rend que les
/// échecs à montrer.
class _ZChatFailureSlice extends StatelessWidget {
  const _ZChatFailureSlice({required this.failure, required this.builder});

  final ValueListenable<ZFailure?> failure;
  final ZChatConversationFailureBuilder builder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ZFailure?>(
      valueListenable: failure,
      builder: (BuildContext context, ZFailure? f, Widget? _) {
        if (f == null || !zChatNotebookFailureIsReportable(f)) {
          return const SizedBox.shrink();
        }
        return builder(context, f) ?? const SizedBox.shrink();
      },
    );
  }
}
