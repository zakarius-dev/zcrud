/// Tuile neutre d'une conversation.
///
/// Rendu zéro dépendance tierce, sur le patron strict de
/// `ZChatMessageTile` / `ZChatAttachmentStrip` : `Semantics`, cible ≥ 48 dp,
/// variantes directionnelles, libellés résolus par `zChatLabel`, jetons de
/// `ZcrudTheme`.
///
/// ## Le défaut, et rien de plus
///
/// Une tuile construite sans aucun slot ni callback rend exactement trois
/// choses : la pastille, le titre, l'horodatage relatif. Pas de sous-titre,
/// pas de badge, pas d'action, pas de `trailing` — et aucun champ métier
/// propre à un hôte particulier (par exemple un compteur de messages ou un
/// épinglage) n'est rendu par défaut : ces informations, quand elles
/// existent, s'affichent par un [ZChatConversationBadge] dont le prédicat
/// lit ce qu'il veut (un champ du schéma ou une clé d'`extra`), jamais par
/// un champ que le socle aurait porté lui-même.
///
/// ## Le champ de date est choisi, jamais deviné
///
/// Différentes applications font des choix différents et légitimes entre
/// afficher la date de création ou la date du dernier message : le socle ne
/// peut pas trancher à leur place. Il expose donc
/// [ZChatConversationTile.timestampOf] et deux sélecteurs prêts à l'emploi
/// ([zChatLastMessageTimestamp], [zChatCreatedTimestamp]).
///
/// Le formateur est lui aussi injectable, et son défaut ne code aucune
/// locale (cf. `zChatDefaultRelativeTime`).
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'z_chat_conversation_actions.dart';
import 'z_chat_focus_target.dart';
import 'z_chat_highlight.dart';
import 'z_chat_labels.dart';
import 'z_chat_menu_chrome.dart';
import 'z_chat_message_tile.dart' show kZChatMinTapTarget;

/// Largeur sous laquelle les actions de ligne se replient derrière un bouton.
///
/// En dessous, une rangée de cibles de 48 dp à côté du titre déborde : un
/// tiroir standard mesure 304 dp. Au-dessus, les actions restent des boutons.
const double kZChatConversationActionsInlineMinWidth = 360;

/// Choisit la date affichée par la tuile — couture d'hôte.
typedef ZChatConversationTimestamp =
    DateTime? Function(ZChatConversation conversation);

/// Sélecteur **par défaut** : la récence métier, avec repli sur la création.
///
/// `lastMessageAt` est le champ de récence de `ZChatConversation` (jamais
/// `updated_at`, réservé hors-entité à `ZSyncMeta` — décision D3 du kernel).
DateTime? zChatLastMessageTimestamp(ZChatConversation c) =>
    c.lastMessageAt ?? c.createdAt;

/// Sélecteur « date de création » — un choix disponible sans être imposé.
DateTime? zChatCreatedTimestamp(ZChatConversation c) => c.createdAt;

/// Construit le leading complet d'une tuile — remplace la pastille.
///
/// Ce créneau existe parce qu'un hôte peut vouloir superposer une icône et
/// un badge dans un `Stack` : ce n'est pas exprimable en simple champ, et
/// sans ce créneau il devrait réécrire la tuile entière.
typedef ZChatConversationLeadingBuilder =
    Widget? Function(BuildContext context, ZChatConversation conversation);

/// Construit le sous-titre — typiquement l'extrait du dernier message, ou le
/// `snippet` d'un `ZChatConversationHit`.
///
/// Une tuile minimale n'affiche que le titre. C'est pourtant une demande
/// fréquente sur une liste de conversations, et c'est la raison pour
/// laquelle ce créneau existe sans que le socle n'invente le champ
/// correspondant.
typedef ZChatConversationSubtitleBuilder =
    Widget? Function(BuildContext context, ZChatConversation conversation);

/// Un badge de statut piloté par prédicat.
///
/// Aucun champ métier n'est câblé en dur : le prédicat lit ce qu'il veut
/// (un champ du schéma, une clé d'`extra`, un préfixe de titre).
@immutable
class ZChatConversationBadge {
  /// Construit un badge.
  const ZChatConversationBadge({
    required this.labelKey,
    required this.isVisible,
    this.colorKey = '',
    this.slotIndex = 0,
  });

  /// Clé de libellé — jamais un libellé. Elle est annoncée : un badge muet
  /// est une information réservée aux voyants (invariant AD-13).
  final String labelKey;

  /// Prédicat d'affichage.
  final bool Function(ZChatConversation conversation) isVisible;

  /// Clé de teinte, résolue par `zResolveColorKeyOrSlot`.
  final String colorKey;

  /// Slot de repli, si [colorKey] reste inconnue du thème.
  final int slotIndex;
}

/// Rend une conversation en une ligne de liste.
class ZChatConversationTile extends StatelessWidget {
  /// Construit une tuile.
  const ZChatConversationTile({
    required this.conversation,
    this.titleMaxLines = 1,
    this.isStrongTitle,
    this.timestampOf = zChatLastMessageTimestamp,
    this.timeFormatter = zChatDefaultRelativeTime,
    this.now,
    this.iconColorKey = '',
    this.iconSlotIndex = 0,
    this.iconBuilder,
    this.leadingBuilder,
    this.subtitleBuilder,
    this.trailing,
    this.badges = const <ZChatConversationBadge>[],
    this.actions = const <ZChatConversationAction>[],
    this.actionsGlyph,
    this.actionsMenuBuilder,
    this.onTap,
    this.onLongPress,
    this.isSelected = false,
    this.searchTerm = '',
    this.minHeight = kZChatMinTapTarget,
    this.padding,
    super.key,
  });

  /// La conversation rendue.
  final ZChatConversation conversation;

  /// Nombre maximal de lignes du titre — **paramétrable**.
  final int titleMaxLines;

  /// Prédicat de graisse du titre (« non lu », « nouveau »…), ou `null`.
  ///
  /// Un prédicat, pas un champ : la condition qui rend un titre « nouveau »
  /// varie d'un hôte à l'autre (un préfixe dans le titre, une propriété
  /// calculée ailleurs) ; aucune de ces formes n'est un champ propre, et les
  /// modéliser les figerait.
  final bool Function(ZChatConversation conversation)? isStrongTitle;

  /// Sélecteur de la date affichée.
  final ZChatConversationTimestamp timestampOf;

  /// Formateur d'horodatage relatif.
  final ZChatRelativeTimeFormatter timeFormatter;

  /// Instant de référence. `null` signifie `DateTime.now()` lu une seule
  /// fois par `build` : deux lignes d'une même frame se réfèrent au même
  /// instant.
  final DateTime? now;

  /// Clé de teinte de la pastille — aucune couleur en dur.
  final String iconColorKey;

  /// Slot de repli de la pastille.
  final int iconSlotIndex;

  /// Contenu de la pastille (une icône d'hôte), ou `null` (pastille nue).
  final ZChatActionIconBuilder? iconBuilder;

  /// Remplace **tout** le leading, pastille comprise.
  final ZChatConversationLeadingBuilder? leadingBuilder;

  /// Sous-titre optionnel — `null` ⇒ aucune ligne supplémentaire.
  final ZChatConversationSubtitleBuilder? subtitleBuilder;

  /// Slot de fin de ligne (un compteur, un chevron…). Rien par défaut.
  final Widget? trailing;

  /// Glyphe du menu d'actions replié. `null` : le libellé résolu.
  final Widget? actionsGlyph;

  /// Remplace le menu d'actions replié. Reçoit la fermeture.
  final Widget Function(BuildContext context, VoidCallback close)?
  actionsMenuBuilder;

  /// Badges de statut — aucun par défaut.
  final List<ZChatConversationBadge> badges;

  /// Actions déclarées — aucune par défaut.
  final List<ZChatConversationAction> actions;

  /// Appui simple, ou `null` (la tuile n'est pas interactive).
  final void Function(ZChatConversation conversation)? onTap;

  /// Appui long — l'entrée en sélection multiple, côté liste.
  final void Function(ZChatConversation conversation)? onLongPress;

  /// État de sélection (mono-sélection **ou** case d'un lot).
  final bool isSelected;

  /// Terme surligné dans le titre, ou `''`.
  final String searchTerm;

  /// Hauteur minimale **demandée**. Lire [effectiveMinHeight] pour dimensionner.
  final double minHeight;

  /// Marge directionnelle (invariant AD-13). `null` signifie marge
  /// horizontale du thème.
  ///
  /// Le défaut est horizontal seul : une marge verticale posée ici
  /// s'ajouterait à la cible tactile et empêcherait de la borner par le haut.
  final EdgeInsetsDirectional? padding;

  /// Hauteur réellement appliquée : jamais sous le plancher tactile
  /// (invariant AD-13).
  ///
  /// Le plancher est porté par le CONTENEUR, pas par l'enfant : un enfant ne
  /// peut pas être plus grand que la place que son parent lui impose
  /// (protocole de Flutter), et un `ConstrainedBox` interne serait écrasé en
  /// silence sous une contrainte serrée.
  double get effectiveMinHeight => math.max(minHeight, kZChatMinTapTarget);

  /// Les badges **visibles** pour cette conversation.
  List<ZChatConversationBadge> get visibleBadges => <ZChatConversationBadge>[
    for (final ZChatConversationBadge b in badges)
      if (b.isVisible(conversation)) b,
  ];

  /// Les actions **visibles** pour cette conversation.
  List<ZChatConversationAction> get visibleActions => <ZChatConversationAction>[
    for (final ZChatConversationAction a in actions)
      if (a.visibleFor(conversation)) a,
  ];

  @override
  Widget build(BuildContext context) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final DateTime reference = now ?? DateTime.now();
    final DateTime? stamp = timestampOf(conversation);
    final String time = stamp == null
        ? ''
        : timeFormatter(context, stamp, reference);
    final List<ZChatConversationBadge> shown = visibleBadges;
    final Widget? subtitle = subtitleBuilder?.call(context, conversation);

    final Widget body = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final double cap = constraints.maxWidth.isFinite
                ? constraints.maxWidth * 0.4
                : double.infinity;
            return Row(
              children: <Widget>[
                Expanded(
                  child: ZChatHighlightedText(
                    text: conversation.title,
                    term: searchTerm,
                    maxLines: titleMaxLines,
                    strong: isStrongTitle?.call(conversation) ?? false,
                  ),
                ),
                if (time.isNotEmpty) ...<Widget>[
                  SizedBox(width: theme.gapM),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: cap),
                    child: Text(
                      time,
                      textAlign: TextAlign.start,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ],
            );
          },
        ),
        if (shown.isNotEmpty) ...<Widget>[
          SizedBox(height: theme.gapS),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              for (final ZChatConversationBadge b in shown) ...<Widget>[
                _ZBadgePill(badge: b),
                SizedBox(width: theme.gapS),
              ],
            ],
          ),
        ],
        if (subtitle != null) ...<Widget>[
          SizedBox(height: theme.gapS),
          subtitle,
        ],
      ],
    );

    // Un seul nœud sémantique pour la ligne : titre + badges + date +
    // sélection. `excludeSemantics` évite un doublon d'annonce — mais il est
    // posé sur le texte seulement : la pastille (décorative) est exclue à
    // part, et les actions sont des frères, donc leur sémantique de bouton
    // reste intacte.
    // Cette zone est aussi la cible clavier de la ligne : Entrée l'ouvre,
    // Maj+Entrée (ou la touche de menu) fait l'appui long. Le geste au pointeur
    // reste posé sur la ligne entière, actions comprises.
    final Widget announced = ZChatFocusTarget(
      onActivate: onTap == null ? null : () => onTap!(conversation),
      onSecondaryActivate: onLongPress == null
          ? null
          : () => onLongPress!(conversation),
      // Nœud propre : le focus et l'annonce tiennent sur le même.
      container: true,
      child: Semantics(
        selected: isSelected,
        label: _semanticLabel(context, time, shown),
        excludeSemantics: true,
        onTap: onTap == null ? null : () => onTap!(conversation),
        onLongPress: onLongPress == null
            ? null
            : () => onLongPress!(conversation),
        child: body,
      ),
    );

    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final bool collapseActions =
            constraints.maxWidth < kZChatConversationActionsInlineMinWidth &&
            visibleActions.isNotEmpty;
        final Widget row = Row(
          children: <Widget>[
            ExcludeSemantics(child: _leading(context, theme)),
            SizedBox(width: theme.gapM),
            Expanded(child: announced),
            if (trailing != null) ...<Widget>[
              SizedBox(width: theme.gapM),
              trailing!,
            ],
            if (collapseActions)
              _ZActionMenu(
                actions: visibleActions,
                conversation: conversation,
                glyph: actionsGlyph,
                menuBuilder: actionsMenuBuilder,
              )
            else
              for (final ZChatConversationAction a in visibleActions)
                _ZActionButton(
                  key: ValueKey<String>('zchat.action#${a.labelKey}'),
                  action: a,
                  conversation: conversation,
                ),
          ],
        );

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap == null ? null : () => onTap!(conversation),
          onLongPress: onLongPress == null
              ? null
              : () => onLongPress!(conversation),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: effectiveMinHeight),
            child: Padding(
              padding:
                  padding ??
                  EdgeInsetsDirectional.symmetric(horizontal: theme.gapM),
              child: row,
            ),
          ),
        );
      },
    );
  }

  /// L'annonce composite de la ligne — jamais une chaîne en dur.
  String _semanticLabel(
    BuildContext context,
    String time,
    List<ZChatConversationBadge> shown,
  ) {
    final List<String> parts = <String>[
      if (conversation.title.trim().isNotEmpty) conversation.title,
      for (final ZChatConversationBadge b in shown)
        zChatLabel(context, b.labelKey),
      if (time.isNotEmpty) time,
      if (isSelected) zChatLabel(context, kZChatLabelRowSelected),
    ];
    return parts.join(kZContentBlockAccessibleSeparator);
  }

  Widget _leading(BuildContext context, ZcrudTheme theme) {
    final Widget? custom = leadingBuilder?.call(context, conversation);
    if (custom != null) return custom;
    final ZColorPair pair = zResolveColorKeyOrSlot(
      context,
      iconColorKey,
      slotIndex: iconSlotIndex,
    );
    final double size = theme.iconContainerSize ?? theme.gapL * 2;
    return SizedBox(
      width: size,
      height: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: pair.color,
          borderRadius: BorderRadius.all(
            theme.iconContainerRadius ?? theme.radiusM,
          ),
        ),
        child: Align(
          // Invariant AD-13 : alignement directionnel.
          alignment: AlignmentDirectional.center,
          child: iconBuilder?.call(context) ?? const SizedBox.shrink(),
        ),
      ),
    );
  }
}

/// Une pastille de badge — libellé **résolu**, teinte du thème.
class _ZBadgePill extends StatelessWidget {
  const _ZBadgePill({required this.badge});

  final ZChatConversationBadge badge;

  @override
  Widget build(BuildContext context) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final ZColorPair pair = zResolveColorKeyOrSlot(
      context,
      badge.colorKey,
      slotIndex: badge.slotIndex,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: pair.color,
        borderRadius: BorderRadius.all(theme.badgeRadius ?? theme.radiusS),
      ),
      child: Padding(
        padding:
            theme.countPillPadding ??
            EdgeInsetsDirectional.symmetric(horizontal: theme.gapS),
        child: Text(
          zChatLabel(context, badge.labelKey),
          textAlign: TextAlign.start,
        ),
      ),
    );
  }
}

/// Le bouton d'une action — cible ≥ 48 dp, sémantique de bouton, libellé résolu.
class _ZActionButton extends StatelessWidget {
  const _ZActionButton({
    required this.action,
    required this.conversation,
    this.onInvoked,
    this.inMenu = false,
    super.key,
  });

  final ZChatConversationAction action;
  final ZChatConversation conversation;
  final VoidCallback? onInvoked;

  /// `true` dans le menu déplié : l'icône ET le nom du verbe sont rendus, sur
  /// une ligne. `false` dans la rangée de la tuile, où la place manque : une
  /// icône y tient lieu de nom.
  final bool inMenu;

  @override
  Widget build(BuildContext context) {
    final Widget? icon = action.iconBuilder?.call(context);
    final String name = zChatLabel(context, action.labelKey);
    final Widget face = _face(context, icon, name);
    return ZChatFocusTarget(
      onActivate: () => _invoke(context),
      child: Semantics(
        button: true,
        label: icon == null ? null : name,
        excludeSemantics: icon != null,
        onTap: () => _invoke(context),
        child: GestureDetector(
          excludeFromSemantics: true,
          behavior: HitTestBehavior.opaque,
          onTap: () => _invoke(context),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: kZChatMinTapTarget,
              minWidth: kZChatMinTapTarget,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              heightFactor: 1,
              child: face,
            ),
          ),
        ),
      ),
    );
  }

  /// Ce que le bouton montre. Un verbe destructif prend la couleur d'erreur du
  /// thème, icône et libellé ensemble.
  Widget _face(BuildContext context, Widget? icon, String name) {
    final Widget content = !inMenu || icon == null
        ? icon ?? Text(name, textAlign: TextAlign.start)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              icon,
              SizedBox(width: ZcrudTheme.of(context).gapS),
              Flexible(
                child: Text(
                  name,
                  textAlign: TextAlign.start,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          );
    if (!action.isDestructive) return content;
    return ZForegroundOverride(
      color: ZcrudTheme.of(context).errorColorOf(context),
      child: content,
    );
  }

  void _invoke(BuildContext context) {
    onInvoked?.call();
    final Future<bool> Function(BuildContext context)? confirm = action.confirm;
    if (confirm == null) {
      action.onInvoke(conversation);
      return;
    }
    unawaited(
      confirm(context).then((bool ok) {
        if (ok) action.onInvoke(conversation);
      }),
    );
  }
}

/// Actions repliées : un bouton, puis la liste au tap.
///
/// Pas de menu Material : ce paquet n'importe pas `material`. Le dépli est
/// inline, sous le bouton, avec les mêmes cibles que la rangée large.
class _ZActionMenu extends StatefulWidget {
  const _ZActionMenu({
    required this.actions,
    required this.conversation,
    required this.glyph,
    this.menuBuilder,
  });

  final List<ZChatConversationAction> actions;
  final ZChatConversation conversation;
  final Widget? glyph;
  final Widget Function(BuildContext context, VoidCallback close)? menuBuilder;

  @override
  State<_ZActionMenu> createState() => _ZActionMenuState();
}

class _ZActionMenuState extends State<_ZActionMenu> {
  /// Ouverture locale du menu. Un `ValueNotifier` plutôt qu'un `setState` :
  /// seule cette colonne se reconstruit, pas la tuile.
  final ValueNotifier<bool> _open = ValueNotifier<bool>(false);
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final FocusNode _triggerFocus = FocusNode();
  final ZChatMenuFocus _menu = ZChatMenuFocus();

  @override
  void dispose() {
    _open.dispose();
    _menu.dispose();
    _triggerFocus.dispose();
    super.dispose();
  }

  void _close() {
    if (!_open.value) return;
    _menu.close();
    _portal.hide();
    _open.value = false;
  }

  void _toggle() {
    if (_open.value) {
      _close();
    } else {
      _portal.show();
      _open.value = true;
      // Le menu du socle prend le focus au doigt aussi ; un menu d'hôte, au
      // clavier et à la souris seulement.
      _menu.open(
        _triggerFocus,
        stillOpen: () => mounted && _open.value,
        takeOnTouch: widget.menuBuilder == null,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final String label = zChatLabel(context, kZChatLabelConversationActions);
    final TextDirection direction = Directionality.of(context);
    return ValueListenableBuilder<bool>(
      valueListenable: _open,
      builder: (BuildContext context, bool open, Widget? child) =>
          ZChatOverlayDismiss(open: open, onClose: _close, child: child!),
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (BuildContext context) {
          final Widget Function(BuildContext context, VoidCallback close)?
          custom = widget.menuBuilder;
          final Widget menu = FocusScope(
            node: _menu.scope,
            child: custom != null
                ? custom(context, _close)
                : ZChatMenuSurface(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: <Widget>[
                        for (final ZChatConversationAction a in widget.actions)
                          _ZActionButton(
                            key: ValueKey<String>('zchat.action#${a.labelKey}'),
                            action: a,
                            conversation: widget.conversation,
                            onInvoked: _close,
                            inMenu: true,
                          ),
                      ],
                    ),
                  ),
          );
          return Stack(
            children: <Widget>[
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.translucent,
                  onTap: _close,
                  child: const ExcludeSemantics(child: SizedBox.expand()),
                ),
              ),
              ZChatClampShift(
                link: _link,
                targetAnchor: AlignmentDirectional.bottomEnd.resolve(direction),
                followerAnchor: AlignmentDirectional.topEnd.resolve(direction),
                showWhenUnlinked: false,
                child: menu,
              ),
            ],
          );
        },
        child: CompositedTransformTarget(
          link: _link,
          child: ValueListenableBuilder<bool>(
            valueListenable: _open,
            builder: (BuildContext context, bool open, Widget? _) =>
                ZChatFocusTarget(
                  focusNode: _triggerFocus,
                  onActivate: _toggle,
                  child: Semantics(
                    button: true,
                    expanded: open,
                    label: label,
                    excludeSemantics: true,
                    onTap: _toggle,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: _toggle,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          minHeight: kZChatMinTapTarget,
                          minWidth: kZChatMinTapTarget,
                        ),
                        child: Align(
                          alignment: AlignmentDirectional.center,
                          child:
                              widget.glyph ??
                              Text(label, textAlign: TextAlign.start),
                        ),
                      ),
                    ),
                  ),
                ),
          ),
        ),
      ),
    );
  }
}
