/// Rendu neutre d'une conversation.
///
/// ## Trois défauts fréquents qu'un rendu de conversation doit éviter
///
/// 1. Une liste non virtualisée monte toutes ses bulles à la fois, chacune
///    portant potentiellement un rendu riche — ce qui contredit l'invariant
///    AD-2. Ici la liste est bâtie paresseusement
///    (`SliverChildBuilderDelegate`) : le viewport culle des deux côtés.
/// 2. Une réponse qui arrive en streaming sans aucun nœud d'accessibilité
///    est muette pour un lecteur d'écran. Ici la liste est une région live
///    dont le libellé suit `controller.liveAnnouncement` — la tranche que le
///    contrôleur ne fait bouger qu'aux jalons, jamais à chaque jeton (une
///    région live qui parle des centaines de fois par tour est inutilisable).
/// 3. Prendre l'abonnement au texte à haute fréquence en dehors de
///    l'`itemBuilder` reconstruirait toute la conversation à chaque
///    fragment. Ici l'abonnement est pris à l'intérieur de l'`itemBuilder`,
///    sur `controller.streamText(requestId)` — la tranche par requête. Un
///    jeton reconstruit la tuile en cours, pas la conversation. Les tranches
///    grossières (`messages`, `activeRequests`) sont écoutées au-dessus, mais
///    elles ne changent qu'aux transitions de tour.
///
/// ## Où le seam de coquille est posé, et pourquoi là
///
/// ```
/// _ZLiveRegion(liveAnnouncement)     <- AU-DESSUS du seam
///   └── _ZChatList
///         ├── zResolveChatShell(...) <- LE SEAM : le CONTENEUR, et rien d'autre
///         └── ListView.builder(...)  <- le defaut, si la chaine rend `null`
///               └── _tile(context, i) <- LA FABRIQUE, partagee par les DEUX
/// ```
///
/// La fabrique [_ZChatList._tile] est la même dans les deux branches. C'est
/// ce qui rend la non-perte structurelle plutôt que promise : une coquille
/// tierce ne construit ni la tuile, ni le dépli, ni la tuile de streaming —
/// elle les rappelle. Et la région live l'enveloppe, donc lui échappe.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../render/z_chat_render_request.dart';
import '../render/z_chat_seam_failure.dart';
import '../render/z_chat_shell_render_request.dart';
import '../render/z_chat_shell_renderer_scope.dart';
import '../z_chat_controller.dart';
import 'z_chat_block_view.dart';
import 'z_chat_labels.dart';
import 'z_chat_message_tile.dart';
import 'z_chat_tile_shell.dart';

/// Enveloppe une tuile de la liste par défaut. [message] est `null` pour
/// un tour encore en vol.
typedef ZChatItemFrameBuilder =
    Widget Function(BuildContext context, ZChatMessage? message, Widget tile);

/// Rend la conversation d'un [ZChatController] — zéro dépendance tierce.
///
/// Sans `ZChatRendererScope` au-dessus, cette vue est utilisable seule :
/// c'est le défaut fonctionnel qu'exige tout port de rendu de ce paquet.
class ZChatConversationView extends StatelessWidget {
  /// Construit la vue de conversation.
  const ZChatConversationView({
    required this.controller,
    this.collapsedMaxHeight,
    this.summaryDetail,
    this.padding,
    this.reverse = false,
    this.scrollController,
    this.emptyBuilder,
    this.footerBuilder,
    this.threadOverlayBuilder,
    this.identityBuilder,
    this.thinkingBuilder,
    this.onCitationTap,
    this.actionsBuilder,
    this.itemFrameBuilder,
    this.shell,
    this.composer,
    super.key,
  });

  /// Le contrôleur dont les tranches sont écoutées. Il n'est ni créé ni
  /// disposé ici : son cycle de vie appartient à l'hôte (invariant AD-2).
  final ZChatController controller;

  /// Hauteur repliée des tuiles. `null` signifie aucun repli (cf.
  /// [ZChatMessageTile]).
  final double? collapsedMaxHeight;

  /// Présentation « résumé puis détail » des tuiles. `null` — le défaut —
  /// rend tous les blocs de chaque message dans leur ordre (cf.
  /// [ZChatMessageTile.summaryDetail]).
  final ZChatSummaryDetail? summaryDetail;

  /// Marge directionnelle de la liste (invariant AD-13).
  final EdgeInsetsDirectional? padding;

  /// Liste inversée (dernier message en bas, ancrage naturel d'un chat).
  ///
  /// L'index visuel est retourné : le message le plus récent reste en bas,
  /// l'ordre du dialogue ne change pas.
  final bool reverse;

  /// Contrôleur de défilement du fil. L'hôte le possède.
  final ScrollController? scrollController;

  /// Rendu lorsque le fil et les tours en cours sont vides. `null` : liste vide.
  final WidgetBuilder? emptyBuilder;

  /// Contenu d'hôte posé **dans le fil, après le dernier message** : il
  /// défile avec la conversation et suit son ancrage ([reverse] compris).
  ///
  /// C'est la place d'un **tour local** — une question que l'hôte affiche
  /// sans l'envoyer, suivie de ce qu'il veut montrer à la place d'une réponse
  /// (aperçu masqué par [ZChatObscuredPreview], choix, invitation). Rien de ce
  /// qui est rendu ici n'entre dans le fil du contrôleur : ni requête, ni
  /// flux, ni persistance, ni historique transmis au modèle. Pour une question
  /// rendue comme les autres, monter un [ZChatMessageTile] sur un message
  /// d'utilisateur construit par l'hôte.
  ///
  /// `null` — le défaut — laisse la liste strictement inchangée. Fourni, le
  /// fil n'est plus considéré comme vide : [emptyBuilder] n'est pas appelé.
  /// Une coquille tierce construit sa propre liste : ce créneau ne la
  /// traverse pas.
  final WidgetBuilder? footerBuilder;

  /// Surcouche d'hôte posée **sur le fil seul** : elle couvre la liste des
  /// messages, jamais la zone de saisie ([composer]).
  ///
  /// C'est la place d'un bouton « revenir en bas », d'un bandeau de nouveaux
  /// messages, d'un indicateur flottant. Le widget rendu reçoit toute la
  /// surface du fil : le placer avec un `Align` ou un
  /// `PositionedDirectional`. Là où il ne pose rien, les gestes atteignent la
  /// liste.
  ///
  /// `null` — le défaut — laisse l'arbre strictement inchangé.
  final WidgetBuilder? threadOverlayBuilder;

  /// Créneau d'identité par message — relayé tel quel à la fabrique de tuile
  /// unique ([_ZChatList._tile]). `null` (défaut) donne un rendu strictement
  /// inchangé. Cf. [ZChatMessageTile.identityBuilder].
  final ZChatMessageSlotBuilder? identityBuilder;

  /// Créneau de réflexion, entre l'identité et le premier bloc. `null` :
  /// absent. Relayé à la tuile établie et à la bulle en cours.
  final ZChatMessageSlotBuilder? thinkingBuilder;

  /// Renvoi `[n]` activé. `null` : les crochets restent du texte.
  final ZChatCitationTap? onCitationTap;

  /// Créneau d'actions par message — relayé tel quel à la fabrique de tuile
  /// unique. `null` (défaut) donne un rendu strictement inchangé. Cf.
  /// [ZChatMessageTile.actionsBuilder] — les verbes passent par
  /// `runAction(ZChatCustomAction(...))`, jamais par un canal parallèle.
  final ZChatMessageSlotBuilder? actionsBuilder;

  /// Enveloppe chaque tuile de la liste par défaut. Le message est `null`
  /// pour un tour en vol. Une coquille tierce construit sa propre liste :
  /// ce créneau ne la traverse pas.
  final ZChatItemFrameBuilder? itemFrameBuilder;

  /// La **coquille** relayée à la fabrique de tuile unique.
  ///
  /// `null` (défaut) laisse l'arbre strictement inchangé. Déclarée, elle
  /// apporte la carte, son filet, l'horodatage, le style du bouton de dépli,
  /// et la coiffe : [ZChatTileShell.topicOf] est résolu **ici**, parce que
  /// cette vue est la seule à voir le message qui précède.
  final ZChatTileShell? shell;

  /// La zone de saisie montée sous le fil — typiquement un `ZChatComposer`.
  ///
  /// `null` (défaut) laisse l'arbre strictement inchangé : la vue rend son
  /// fil, et rien d'autre — un hôte passif ne voit donc aucune différence.
  ///
  /// [ZChatNotebookView] relaie ce créneau tel quel : les deux surfaces
  /// passent donc par [_zChatComposeSurface], la fabrique unique.
  final Widget? composer;

  @override
  Widget build(BuildContext context) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final Widget thread = ValueListenableBuilder<List<ZChatMessage>>(
      valueListenable: controller.messages,
      builder:
          (BuildContext context, List<ZChatMessage> messages, Widget? child) {
            return ValueListenableBuilder<List<String>>(
              valueListenable: controller.activeRequests,
              builder:
                  (BuildContext context, List<String> active, Widget? child) {
                    return _ZLiveRegion(
                      // La région live est au-dessus du seam : aucune
                      // coquille tierce ne peut la faire disparaître.
                      announcement: controller.liveAnnouncement,
                      child: _ZChatList(
                        controller: controller,
                        messages: messages,
                        activeRequestIds: active,
                        streamAnchors: <String, int>{
                          for (final String id in active)
                            if (controller.displayIndexOf(id) case final int at)
                              id: at,
                        },
                        collapsedMaxHeight: collapsedMaxHeight,
                        summaryDetail: summaryDetail,
                        padding: padding ?? theme.formPadding,
                        reverse: reverse,
                        scrollController: scrollController,
                        emptyBuilder: emptyBuilder,
                        footerBuilder: footerBuilder,
                        identityBuilder: identityBuilder,
                        thinkingBuilder: thinkingBuilder,
                        onCitationTap: onCitationTap,
                        actionsBuilder: actionsBuilder,
                        itemFrameBuilder: itemFrameBuilder,
                        shell: shell,
                      ),
                    );
                  },
            );
          },
    );
    // La fabrique unique de la zone de saisie — cf. son dartdoc. Le fil est
    // construit au-dessus d'elle : le composer est donc un frère des
    // tranches `messages`/`activeRequests`, jamais leur descendant (invariant
    // AD-2 — un tour ne le reconstruit pas).
    final WidgetBuilder? overlay = threadOverlayBuilder;
    return _zChatComposeSurface(
      // La surcouche est empilée sur le fil AVANT la composition avec la
      // saisie : elle ne peut donc pas la couvrir.
      thread: overlay == null
          ? thread
          : Stack(
              children: <Widget>[
                thread,
                Positioned.fill(child: Builder(builder: overlay)),
              ],
            ),
      composer: composer,
    );
  }
}

/// Compose le fil et la zone de saisie — le seul endroit du paquet qui place
/// un composer dans une surface.
///
/// [ZChatNotebookView] délègue à [ZChatConversationView], qui appelle cette
/// fonction : il n'existe donc aucun second endroit où monter une saisie.
/// Une régression ici affecte les deux surfaces à la fois — même patron que
/// la fabrique de tuile unique.
///
/// `composer == null` fait rendre [thread] tel quel — pas une `Column` d'un
/// seul enfant, pas un `SizedBox.shrink()` en second : rien (invariant
/// AD-4). L'arbre d'un hôte qui ne fournit pas de composer reste donc
/// identique à celui d'une vue sans ce paramètre.
Widget _zChatComposeSurface({
  required Widget thread,
  required Widget? composer,
}) {
  if (composer == null) return thread;
  return Column(
    children: <Widget>[
      // Le fil prend la place restante ; la saisie garde sa hauteur
      // naturelle.
      Expanded(child: thread),
      composer,
    ],
  );
}

/// Le conteneur de la conversation : coquille de l'hôte, sinon liste neutre.
///
/// Les deux branches partagent la même fabrique [_tile] : c'est l'unique
/// raison pour laquelle brancher une coquille tierce ne peut rien faire
/// perdre. Dupliquer la construction des tuiles dans la coquille
/// recréerait exactement la divergence que cette architecture évite.
class _ZChatList extends StatelessWidget {
  const _ZChatList({
    required this.controller,
    required this.messages,
    required this.activeRequestIds,
    required this.streamAnchors,
    required this.collapsedMaxHeight,
    required this.summaryDetail,
    required this.padding,
    required this.reverse,
    required this.scrollController,
    required this.emptyBuilder,
    required this.footerBuilder,
    required this.identityBuilder,
    required this.thinkingBuilder,
    required this.onCitationTap,
    required this.actionsBuilder,
    required this.itemFrameBuilder,
    required this.shell,
  });

  final ZChatController controller;
  final List<ZChatMessage> messages;
  final List<String> activeRequestIds;

  /// Index d'insertion des tours ancrés, dans [messages].
  final Map<String, int> streamAnchors;
  final double? collapsedMaxHeight;
  final ZChatSummaryDetail? summaryDetail;
  final EdgeInsetsDirectional padding;
  final bool reverse;
  final ScrollController? scrollController;
  final WidgetBuilder? emptyBuilder;
  final WidgetBuilder? footerBuilder;
  final ZChatMessageSlotBuilder? identityBuilder;
  final ZChatMessageSlotBuilder? thinkingBuilder;
  final ZChatCitationTap? onCitationTap;
  final ZChatMessageSlotBuilder? actionsBuilder;

  /// Enveloppe chaque tuile de la liste par défaut. [message] est `null`
  /// pour un tour en vol. Une coquille tierce construit sa propre liste :
  /// ce créneau ne la traverse pas.
  final ZChatItemFrameBuilder? itemFrameBuilder;

  final ZChatTileShell? shell;

  /// La tuile de l'index d'affichage [index] — le seul constructeur de tuile
  /// du paquet. Un tour ancré est inséré à son index ; les autres suivent
  /// le dernier message.
  Widget _tile(BuildContext context, List<ZChatShellSlot> slots, int index) {
    if (index < 0 || index >= slots.length) return const SizedBox.shrink();
    final ZChatShellSlot slot = slots[index];
    final ZChatMessage? message = slot.message;
    if (message != null) {
      final int messageIndex = messages.indexWhere(
        (ZChatMessage candidate) => identical(candidate, message),
      );
      final Widget tile = ZChatMessageTile(
        key: ValueKey<String>(message.id ?? 'msg#$messageIndex'),
        message: message,
        collapsedMaxHeight: collapsedMaxHeight,
        summaryDetail: summaryDetail,
        // Les créneaux traversent la fabrique unique : une coquille tierce
        // qui rappelle `itemBuilder` les obtient donc aussi, sans rien
        // savoir d'eux. C'est ce qui rend la non-divergence structurelle :
        // il n'existe aucun second endroit où les brancher.
        identityBuilder: identityBuilder,
        thinkingBuilder: thinkingBuilder,
        onCitationTap: onCitationTap == null
            ? null
            : (int index) => onCitationTap!(message, index),
        actionsBuilder: actionsBuilder,
        shell: shell,
        // Le SUJET du tour, résolu ici : c'est le seul endroit qui voit le
        // message précédent. Une tuile, seule, ne peut pas savoir quelle
        // question l'a produite.
        topic: _topicOf(message, messageIndex),
      );
      final ZChatItemFrameBuilder? frame = itemFrameBuilder;
      if (frame == null) return tile;
      return frame(context, message, tile);
    }
    final String? requestId = slot.requestId;
    if (requestId == null) return const SizedBox.shrink();
    final Widget tile = _ZStreamingTile(
      key: ValueKey<String>('stream#$requestId'),
      controller: controller,
      requestId: requestId,
      identityBuilder: identityBuilder,
      thinkingBuilder: thinkingBuilder,
      actionsBuilder: actionsBuilder,
      onCitationTap: onCitationTap,
    );
    final ZChatItemFrameBuilder? frame = itemFrameBuilder;
    if (frame == null) return tile;
    return frame(context, null, tile);
  }

  /// Le sujet du tour du message d'index [index], ou `null`.
  ///
  /// La **question** d'un tour est le message d'utilisateur le plus proche
  /// au-dessus : la recherche remonte le fil, jamais la position d'affichage
  /// — `reverse` retourne la liste à l'écran, pas l'ordre du dialogue.
  ///
  /// Chaîne totale (invariant AD-10) : un résolveur d'hôte qui lève perd la
  /// coiffe, jamais le message ; l'échec est relayé à `FlutterError` avec le
  /// nom du seam.
  String? _topicOf(ZChatMessage message, int index) {
    final ZChatTurnTopicResolver? resolver = shell?.topicOf;
    if (resolver == null) return null;
    ZChatMessage? request;
    for (int i = index - 1; i >= 0; i--) {
      if (messages[i].role == ZChatRole.user) {
        request = messages[i];
        break;
      }
    }
    try {
      return resolver(message, request);
    } catch (error, stack) {
      zChatReportSeamFailure(error: error, stack: stack, seam: kZChatSeamTopic);
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final WidgetBuilder? footer = footerBuilder;
    // Un pied de fil est du contenu : avec lui, le fil n'est pas vide.
    if (messages.isEmpty &&
        activeRequestIds.isEmpty &&
        emptyBuilder != null &&
        footer == null) {
      return emptyBuilder!(context);
    }
    final List<ZChatShellSlot> slots = zChatThreadSlots(
      messages: messages,
      activeRequestIds: activeRequestIds,
      streamAnchors: streamAnchors,
    );
    final ZChatShellRenderRequest request = ZChatShellRenderRequest(
      messages: messages,
      activeRequestIds: activeRequestIds,
      streamAnchors: streamAnchors,
      itemBuilder: (BuildContext context, int index) =>
          _tile(context, slots, index),
      padding: padding,
      reverse: reverse,
    );
    // Chaîne totale : `null` signifie liste neutre — y compris quand la
    // coquille de l'hôte lève (invariant AD-10 ; l'exception est relayée à
    // `FlutterError`, cf. `zResolveChatShell`).
    final Widget? shell = zResolveChatShell(context, request);
    if (shell != null) return shell;
    return ListView.builder(
      // `.builder` — jamais `ListView(children: [...])`.
      controller: scrollController,
      padding: padding,
      reverse: reverse,
      // Le pied de fil est le DERNIER élément du dialogue : un élément de
      // plus, après les messages et les tours en cours.
      itemCount: request.itemCount + (footer == null ? 0 : 1),
      itemBuilder: (BuildContext context, int visual) {
        final int count = request.itemCount + (footer == null ? 0 : 1);
        final int index = reverse ? count - 1 - visual : visual;
        if (footer != null && index == request.itemCount) {
          return footer(context);
        }
        return _tile(context, slots, index);
      },
    );
  }
}

/// Région live : le libellé annoncé suit `liveAnnouncement`.
///
/// Le sous-arbre est passé en `child` du [ValueListenableBuilder] : une
/// annonce ne reconstruit pas la liste. Le nœud sémantique est porté par un
/// widget réellement dimensionné (la liste elle-même) — un
/// `SizedBox.shrink()` annoté n'aurait produit aucun nœud exploitable.
class _ZLiveRegion extends StatelessWidget {
  const _ZLiveRegion({required this.announcement, required this.child});

  final ValueListenable<String> announcement;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: announcement,
      builder: (BuildContext context, String text, Widget? child) {
        return Semantics(
          container: true,
          liveRegion: true,
          // Aucune annonce en cours ⇒ le nœud porte le libellé NEUTRE de la
          // région (clé résolue), jamais une phrase écrite en dur.
          label: text.isEmpty
              ? zChatLabel(context, kZChatLabelLiveRegion)
              : text,
          child: child,
        );
      },
      child: child,
    );
  }
}

/// La tuile d'une réponse en cours — le seul point abonné au canal à haute
/// fréquence.
///
/// Elle passe par la couture de bloc plutôt que de rendre un `Text` en dur :
/// un rendu riche fourni par l'hôte (Markdown, LaTeX) atteint ainsi la
/// réponse en train d'arriver, pas seulement les messages déjà établis. Le
/// texte traverse `ZChatBlockView` comme n'importe quel bloc, avec son canal
/// `ValueListenable` — un renderer d'hôte peut le prendre, et prendra
/// lui-même l'abonnement dans son sous-arbre (invariant AD-2 préservé).
class _ZStreamingTile extends StatelessWidget {
  const _ZStreamingTile({
    required this.controller,
    required this.requestId,
    required this.identityBuilder,
    required this.thinkingBuilder,
    required this.actionsBuilder,
    required this.onCitationTap,
    super.key,
  });

  final ZChatController controller;
  final String requestId;
  final ZChatMessageSlotBuilder? identityBuilder;
  final ZChatMessageSlotBuilder? thinkingBuilder;
  final ZChatMessageSlotBuilder? actionsBuilder;
  final ZChatCitationTap? onCitationTap;

  Widget? _slot(
    BuildContext context,
    ZChatMessageSlotBuilder? builder,
    ZChatMessage ghost,
    String seam,
  ) {
    if (builder == null) return null;
    try {
      return builder(context, ghost);
    } catch (error, stack) {
      zChatReportSeamFailure(error: error, stack: stack, seam: seam);
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final ZChatMessage ghost = ZChatMessage(
      id: zChatStreamingMessageId(requestId),
      conversationId: controller.conversationId,
      role: ZChatRole.assistant,
    );
    final Widget? identity = _slot(
      context,
      identityBuilder,
      ghost,
      kZChatSeamIdentitySlot,
    );
    final Widget? thinking = _slot(
      context,
      thinkingBuilder,
      ghost,
      kZChatSeamThinkingSlot,
    );
    final Widget? actions = _slot(
      context,
      actionsBuilder,
      ghost,
      kZChatSeamActionsSlot,
    );
    final ZChatCitationTap? cite = onCitationTap;
    final Widget body = ValueListenableBuilder<List<ZContentBlock>>(
      valueListenable: controller.streamBlocks(requestId),
      builder: (BuildContext context, List<ZContentBlock> blocks, Widget? _) {
        if (blocks.isEmpty) {
          return ZChatBlockView(
            request: ZChatBlockRenderRequest(
              block: const ZTextBlock(),
              message: ghost,
              isStreaming: true,
              streamingText: controller.streamText(requestId),
              onCitationTap: cite == null
                  ? null
                  : (int index) => cite(ghost, index),
            ),
          );
        }
        // Le MÊME interligne que la tuile établie : sans lui, une réponse de
        // N blocs grandirait de (N − 1) interlignes au cadre où elle se règle.
        final double gap = zChatBlockGap(ZcrudTheme.of(context));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int i = 0; i < blocks.length; i++) ...<Widget>[
              if (i > 0) SizedBox(height: gap),
              ZChatBlockView(
                request: ZChatBlockRenderRequest(
                  block: blocks[i],
                  blockIndex: i,
                  message: ghost,
                  onCitationTap: cite == null
                      ? null
                      : (int index) => cite(ghost, index),
                ),
              ),
            ],
          ],
        );
      },
    );
    return Semantics(
      label: zChatLabel(context, kZChatLabelStreaming),
      child: ConstrainedBox(
        // Invariant AD-13 : la région reste atteignable et annonçable même
        // vide — une bulle de quelques pixels de haut n'est ni pointable ni
        // repérable.
        constraints: const BoxConstraints(minHeight: kZChatMinTapTarget),
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: identity == null && thinking == null && actions == null
              ? body
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[?identity, ?thinking, body, ?actions],
                ),
        ),
      ),
    );
  }
}
