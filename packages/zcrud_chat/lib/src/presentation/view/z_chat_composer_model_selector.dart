/// Le sélecteur de modèle d'IA du composer.
///
/// ## Contrat opaque — zéro nom de modèle au socle
///
/// Les options ([ZChatModelOption]) sont injectées par l'hôte : id opaque,
/// libellé par clé de registre ou déjà localisé, icône optionnelle. Le socle
/// ne connaît aucun nom de modèle particulier. La sélection remonte par
/// callback ([ZChatComposerModelSelector.onSelect]) : le socle ne décide pas
/// où elle est persistée, c'est l'affaire de l'hôte. Aucun membre n'est
/// ajouté à `ZChatController`.
///
/// ## Le rendu par défaut
///
/// Un déclencheur dans la rangée d'accessoires du composer (l'hôte le monte
/// dans son créneau `tools` — ou `trailing` —, à droite, avant le bouton
/// d'envoi), qui ouvre un menu au-dessus de lui, coche sur l'actif. En
/// widgets purs : l'état actif est porté par `Semantics(selected:)` et par
/// l'emphase du thème (graisse + soulignement) ; la coche picturale est un
/// glyphe d'hôte ([ZChatComposerModelSelector.selectionMark]) — le socle
/// n'invente ni glyphe ni couleur. Le rendu pixel-perfect d'un design system
/// particulier est l'affaire du satellite qui le porte.
///
/// ## Invariant AD-4 — pas d'options, pas de menu
///
/// Le point de montage recommandé est [ZChatComposerModelSelector.slot] : un
/// `ZChatComposerSlotBuilder` qui rend `null` quand l'hôte n'a fourni aucune
/// option — le créneau est alors absent de l'arbre, jamais un bouton inerte.
///
/// ## Invariant AD-2 — ouvrir le menu ne reconstruit rien d'autre
///
/// L'état « ouvert » est un `OverlayPortalController` local : ni la liste des
/// messages, ni le champ, ni les autres créneaux ne sont abonnés.
library;

import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart';

import 'z_chat_composer.dart';
import 'z_chat_focus_target.dart';
import 'z_chat_labels.dart';
import 'z_chat_menu_chrome.dart';
import 'z_chat_message_tile.dart' show kZChatMinTapTarget;
import 'z_chat_settings_sheet.dart'
    show
        kZChatSettingsReferenceGap,
        kZChatSettingsReferenceMarkGap,
        kZChatSettingsReferenceSelectedDecoration,
        kZChatSettingsReferenceSelectedWeight;

/// Une option de modèle d'IA, entièrement fournie par l'hôte.
///
/// [id] est opaque — un identifiant de routage propre à l'hôte, le socle
/// n'en lit jamais le contenu ; le libellé vient d'une clé de registre
/// ([labelKey]) ou d'un texte déjà localisé ([label]) — exactement l'un des
/// deux.
///
/// ## Dire autre chose qu'un identifiant
///
/// Une option peut porter une **description** ([description] ou
/// [descriptionKey], exactement l'une des deux) et un **badge** ([badge]) :
/// de quoi distinguer deux modèles autrement que par leur nom. Les deux sont
/// **additifs** — `null` de part et d'autre, le menu est rendu exactement
/// comme avant qu'ils existent (invariant AD-4).
///
/// ## Dire ce qu'elle exige, et la verrouiller
///
/// Une **ligne secondaire** ([caption] ou [captionKey], exactement l'une des
/// deux) se rend sous la description, dans un style distinct : la place d'une
/// condition d'accès (« Inclus dans l'offre Pro »), qui ne doit ni se
/// confondre avec la description ni être tronquée avec elle.
///
/// Une option [locked] reste visible dans le menu, porte une marque de verrou
/// et n'est **jamais** remontée par `onSelect` : son toucher appelle
/// `ZChatComposerModelSelector.onLockedSelect`, où l'hôte explique ou propose
/// l'accès. Sans ce rappel, l'option est inerte.
@immutable
class ZChatModelOption {
  /// Option à libellé **déjà localisé par l'hôte**.
  const ZChatModelOption({
    required this.id,
    required String this.label,
    this.icon,
    this.description,
    this.descriptionKey,
    this.badge,
    this.caption,
    this.captionKey,
    this.locked = false,
  }) : labelKey = null,
       // Une description vient du texte OU de la clé, jamais des deux —
       // même règle d'exclusivité que le libellé.
       assert(description == null || descriptionKey == null),
       assert(caption == null || captionKey == null);

  /// Option à libellé par **clé** (registre + repli de l'hôte).
  const ZChatModelOption.byKey({
    required this.id,
    required String this.labelKey,
    this.icon,
    this.description,
    this.descriptionKey,
    this.badge,
    this.caption,
    this.captionKey,
    this.locked = false,
  }) : label = null,
       // Une description vient du texte OU de la clé, jamais des deux —
       // même règle d'exclusivité que le libellé.
       assert(description == null || descriptionKey == null),
       assert(caption == null || captionKey == null);

  /// Identifiant **opaque et stable** — c'est lui qui remonte par `onSelect`.
  final String id;

  /// Libellé d'hôte. Exclusif de [labelKey].
  final String? label;

  /// Clé de libellé. Exclusive de [label].
  final String? labelKey;

  /// Glyphe d'hôte, déjà stylé par lui. `null` signifie absent (invariant
  /// AD-4).
  final Widget? icon;

  /// Description **déjà localisée par l'hôte**, rendue sous le libellé dans
  /// le menu et annoncée après lui. Exclusive de [descriptionKey] ; `null`
  /// signifie absente — le menu est alors rendu comme sans ce canal.
  final String? description;

  /// Clé de description (registre + repli de l'hôte). Exclusive de
  /// [description].
  final String? descriptionKey;

  /// Badge d'hôte posé après le libellé dans le menu — décoratif pour le
  /// lecteur d'écran (l'état de sélection est déjà annoncé). `null` signifie
  /// absent (invariant AD-4).
  final Widget? badge;

  /// Ligne secondaire **déjà localisée par l'hôte**, rendue sous la
  /// description dans un style distinct et annoncée après elle. Exclusive de
  /// [captionKey] ; `null` signifie absente.
  final String? caption;

  /// Clé de la ligne secondaire (registre + repli de l'hôte). Exclusive de
  /// [caption].
  final String? captionKey;

  /// `true` : l'option est montrée mais ne peut pas être choisie. Elle porte
  /// la marque de verrou du menu, est annoncée verrouillée, et son toucher
  /// appelle `ZChatComposerModelSelector.onLockedSelect` au lieu de
  /// `onSelect`. Défaut `false`.
  final bool locked;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ZChatModelOption &&
          id == other.id &&
          label == other.label &&
          labelKey == other.labelKey &&
          description == other.description &&
          descriptionKey == other.descriptionKey &&
          caption == other.caption &&
          captionKey == other.captionKey &&
          locked == other.locked;

  @override
  int get hashCode => Object.hash(
    id,
    label,
    labelKey,
    description,
    descriptionKey,
    caption,
    captionKey,
    locked,
  );
}

/// Construit — ou retire — le déclencheur du sélecteur. Rendre `null`
/// signifie affordance absente (invariant AD-4). [toggle] ouvre/ferme le
/// menu ; [open] est l'état courant.
typedef ZChatModelTriggerBuilder =
    Widget? Function(
      BuildContext context,
      ZChatModelOption? active,
      bool open,
      VoidCallback toggle,
    );

/// Construit le MENU entier à la place du défaut. [close] referme le portail.
///
/// [select] applique la règle des options verrouillées : appelé avec l'id
/// d'une option `locked`, il appelle `onLockedSelect` et jamais `onSelect`.
/// Un menu d'hôte lit `caption` et `locked` sur chaque option pour les
/// rendre.
typedef ZChatModelMenuBuilder =
    Widget Function(
      BuildContext context,
      List<ZChatModelOption> options,
      String? activeId,
      void Function(String id) select,
      VoidCallback close,
    );

/// Le sélecteur de modèle du composer — déclencheur + menu par défaut au
/// rendu des vidéos, tout surchargeable (règle des trois cas sur le
/// déclencheur, builder de menu).
class ZChatComposerModelSelector extends StatefulWidget {
  /// Construit le sélecteur. [options] ne doit pas être vide — un hôte sans
  /// option ne monte pas le widget (passer par [slot], qui rend `null`).
  const ZChatComposerModelSelector({
    required this.options,
    required this.onSelect,
    this.activeId,
    this.selectionMark,
    this.triggerBuilder,
    this.menuBuilder,
    this.spacing,
    this.onLockedSelect,
    this.lockedMark,
    super.key,
    // Sans option, pas de sélecteur : passer par [slot], qui rend `null`
    // (invariant AD-4) — l'assert tient la promesse côté montage direct.
  }) : assert(options.length > 0);

  /// Le point de montage recommandé : un builder de créneau qui rend `null`
  /// quand [options] est vide — le sélecteur est alors absent de l'arbre
  /// (invariant AD-4), jamais un bouton inerte.
  static ZChatComposerSlotBuilder slot({
    required List<ZChatModelOption> options,
    required ValueChanged<String> onSelect,
    String? activeId,
    Widget? selectionMark,
    ZChatModelTriggerBuilder? triggerBuilder,
    ZChatModelMenuBuilder? menuBuilder,
    double? spacing,
    ValueChanged<String>? onLockedSelect,
    Widget? lockedMark,
  }) =>
      (BuildContext context, ZChatComposerSlot slot) => options.isEmpty
      ? null
      : ZChatComposerModelSelector(
          options: options,
          onSelect: onSelect,
          activeId: activeId,
          selectionMark: selectionMark,
          triggerBuilder: triggerBuilder,
          menuBuilder: menuBuilder,
          spacing: spacing,
          onLockedSelect: onLockedSelect,
          lockedMark: lockedMark,
        );

  /// Le catalogue d'hôte — jamais une donnée du socle.
  final List<ZChatModelOption> options;

  /// Id de l'option active, ou `null` (aucune coche — l'état vit chez
  /// l'hôte, le socle ne présume rien, invariant AD-10).
  final String? activeId;

  /// La sélection remonte ici — l'hôte la range où il veut. Le socle ne la
  /// stocke pas.
  final ValueChanged<String> onSelect;

  /// Glyphe d'hôte posé devant l'option active du menu. `null` signifie
  /// l'emphase du thème seule — le socle n'invente aucun glyphe.
  final Widget? selectionMark;

  /// Remplace le déclencheur (règle des trois cas : absent, défaut du
  /// socle ; rend un widget, le remplace ; rend `null`, affordance absente).
  final ZChatModelTriggerBuilder? triggerBuilder;

  /// Remplace le menu entier. `null` signifie le menu par défaut du socle.
  final ZChatModelMenuBuilder? menuBuilder;

  /// Interligne du menu. `null` signifie jeton `gapS`, puis référence.
  final double? spacing;

  /// Appelé avec l'id d'une option `locked` que l'utilisateur a touchée — la
  /// place d'une explication ou d'une offre d'accès. Le menu se referme après
  /// l'appel. `null` — le défaut — rend les options verrouillées inertes.
  ///
  /// [onSelect] n'est jamais appelé pour une option verrouillée, que le menu
  /// soit celui du socle ou celui de [menuBuilder].
  final ValueChanged<String>? onLockedSelect;

  /// Glyphe d'hôte marquant une option verrouillée dans le menu. `null`
  /// signifie le libellé localisé `zchat.modelLocked` — le socle n'invente
  /// aucun glyphe.
  final Widget? lockedMark;

  @override
  State<ZChatComposerModelSelector> createState() =>
      _ZChatComposerModelSelectorState();
}

class _ZChatComposerModelSelectorState
    extends State<ZChatComposerModelSelector> {
  /// Créés une fois — jamais au rebuild (invariant AD-2).
  final OverlayPortalController _portal = OverlayPortalController();

  /// Tranche locale « menu ouvert » — pilote uniquement le drapeau
  /// `expanded` du déclencheur, jamais un `setState`.
  final ValueNotifier<bool> _open = ValueNotifier<bool>(false);

  final LayerLink _link = LayerLink();

  /// Le parcours clavier du menu, qu'il soit celui du socle ou celui de
  /// l'hôte.
  final ZChatMenuFocus _menu = ZChatMenuFocus();

  /// Le déclencheur par défaut.
  final FocusNode _triggerFocus = FocusNode();

  /// Observe un déclencheur d'hôte : jamais focalisable lui-même.
  final FocusNode _hostTriggerFocus = FocusNode();

  @override
  void dispose() {
    _menu.dispose();
    _triggerFocus.dispose();
    _hostTriggerFocus.dispose();
    _open.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_open.value) {
      _close();
      return;
    }
    _portal.show();
    _open.value = true;
    // `autofocus` ne prend pas le focus à un champ déjà focalisé — or le
    // sélecteur vit dans une zone de saisie. La demande est donc explicite, au
    // doigt compris : c'est elle qui donne Échap au menu et rend le focus au
    // champ à la fermeture.
    _menu.open(
      widget.triggerBuilder != null ? _hostTriggerFocus : _triggerFocus,
      stillOpen: () => mounted && _open.value,
      takeOnTouch: true,
    );
  }

  void _close() {
    if (_open.value) {
      _menu.close();
      _portal.hide();
      _open.value = false;
    }
  }

  void _select(String id) {
    // L'UNIQUE porte de la sélection, pour le menu du socle comme pour celui
    // de l'hôte : c'est ici, et nulle part ailleurs, qu'une option verrouillée
    // est détournée de `onSelect`.
    if (_isLocked(id)) {
      final ValueChanged<String>? onLocked = widget.onLockedSelect;
      // Sans rappel, l'option est inerte : le menu reste ouvert, rien ne
      // remonte.
      if (onLocked == null) return;
      onLocked(id);
      _close();
      return;
    }
    // La sélection remonte, puis le menu se ferme — jamais l'inverse : un
    // hôte qui reconstruit sur `onSelect` ne doit pas retrouver un portail
    // ouvert sur un arbre disparu.
    widget.onSelect(id);
    _close();
  }

  bool _isLocked(String id) {
    for (final ZChatModelOption o in widget.options) {
      if (o.id == id) return o.locked;
    }
    return false;
  }

  /// La ligne secondaire résolue, ou `null` si l'hôte n'en a déclaré aucune.
  String? _optionCaption(BuildContext context, ZChatModelOption o) {
    final String? key = o.captionKey;
    return o.caption ?? (key == null ? null : zChatLabel(context, key));
  }

  ZChatModelOption? get _active {
    final String? id = widget.activeId;
    if (id == null) return null;
    for (final ZChatModelOption o in widget.options) {
      if (o.id == id) return o;
    }
    // Id actif inconnu du catalogue : aucune présomption (invariant AD-10)
    // — le déclencheur retombe sur son libellé générique.
    return null;
  }

  String _optionLabel(BuildContext context, ZChatModelOption o) =>
      o.label ?? zChatLabel(context, o.labelKey!);

  /// La description résolue, ou `null` si l'hôte n'en a déclaré aucune — le
  /// socle n'en fabrique pas (FR-26).
  String? _optionDescription(BuildContext context, ZChatModelOption o) {
    final String? key = o.descriptionKey;
    return o.description ?? (key == null ? null : zChatLabel(context, key));
  }

  double _gap(BuildContext context) =>
      widget.spacing ??
      ZcrudScope.maybeOf(context)?.theme?.gapS ??
      kZChatSettingsReferenceGap;

  ({TextStyle plain, TextStyle chosen, TextStyle caption}) _styles(
    BuildContext context,
  ) {
    final ZcrudTheme? theme = ZcrudScope.maybeOf(context)?.theme;
    final TextStyle base = DefaultTextStyle.of(context).style;
    final FontWeight weight =
        theme?.chatSelectedEmphasisWeight ??
        kZChatSettingsReferenceSelectedWeight;
    final TextDecoration decoration =
        theme?.chatSelectedEmphasisDecoration ??
        kZChatSettingsReferenceSelectedDecoration;
    return (
      plain: base,
      chosen: base.copyWith(fontWeight: weight, decoration: decoration),
      // La ligne secondaire se distingue sans couleur ni taille inventée :
      // même convention que la ligne secondaire de la feuille de réglages.
      caption: base.copyWith(fontStyle: FontStyle.italic),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: _open,
      builder: (BuildContext context, bool open, Widget? child) =>
          ZChatOverlayDismiss(open: open, onClose: _close, child: child!),
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: _overlay,
        child: CompositedTransformTarget(
          link: _link,
          child: ValueListenableBuilder<bool>(
            valueListenable: _open,
            builder: (BuildContext context, bool open, Widget? _) =>
                _trigger(context, open),
          ),
        ),
      ),
    );
  }

  Widget _trigger(BuildContext context, bool open) {
    final ZChatModelOption? active = _active;
    final ZChatModelTriggerBuilder? override = widget.triggerBuilder;
    if (override != null) {
      // Règle des trois cas : rendre `null` ⇒ affordance absente (AD-4) —
      // un `SizedBox.shrink` serait une cible fantôme. Le nœud posé autour
      // n'est pas focalisable : il dit seulement si le focus est dans le
      // déclencheur d'hôte, qui porte sa propre cible.
      return Focus(
        focusNode: _hostTriggerFocus,
        canRequestFocus: false,
        skipTraversal: true,
        includeSemantics: false,
        child:
            override(context, active, open, _toggle) ?? const SizedBox.shrink(),
      );
    }
    final String resolved = active == null
        ? zChatLabel(context, kZChatLabelModelSelector)
        : _optionLabel(context, active);
    final Widget? icon = active?.icon;
    return ZChatFocusTarget(
      focusNode: _triggerFocus,
      onActivate: _toggle,
      child: Semantics(
        button: true,
        expanded: open,
        label: zChatLabel(context, kZChatLabelModelSelector),
        value: active == null ? null : _optionLabel(context, active),
        excludeSemantics: true,
        onTap: _toggle,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _toggle,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: kZChatMinTapTarget,
              minHeight: kZChatMinTapTarget,
            ),
            child: Align(
              // Invariant AD-13 : alignement directionnel.
              alignment: AlignmentDirectional.center,
              widthFactor: 1,
              heightFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    ExcludeSemantics(child: icon),
                    const SizedBox(width: kZChatSettingsReferenceMarkGap),
                  ],
                  Text(resolved, textAlign: TextAlign.start),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _overlay(BuildContext context) {
    final ZChatModelMenuBuilder? override = widget.menuBuilder;
    // La MÊME portée de focus entoure le menu du socle et celui de l'hôte : un
    // menu d'hôte reçoit donc le focus à l'ouverture, sans avoir à le prendre.
    final Widget menu = FocusScope(
      node: _menu.scope,
      child: override != null
          ? override(context, widget.options, widget.activeId, _select, _close)
          : _defaultMenu(context),
    );
    // Invariant AD-13 : ancres résolues contre la direction du texte — le
    // menu s'ouvre au-dessus du déclencheur, aligné sur son bord de fin.
    final TextDirection direction = Directionality.of(context);
    return Stack(
      children: <Widget>[
        // La toile de fermeture : un tap hors menu referme, sans consommer le
        // geste d'un autre widget au-delà de cette frame.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: _close,
            // Sémantiquement muette : la fermeture est déjà offerte par le
            // déclencheur (`expanded`), la toile n'est pas une affordance.
            child: const ExcludeSemantics(child: SizedBox.expand()),
          ),
        ),
        // Le suiveur EST le menu : son bord bas touche le bord haut du
        // déclencheur. Un suiveur plein écran ancré de la même façon
        // placerait le menu au sommet d'une boîte haute comme l'écran,
        // donc hors cadre dès que le déclencheur est en bas — la position
        // normale d'un composer.
        CompositedTransformFollower(
          link: _link,
          showWhenUnlinked: false,
          targetAnchor: AlignmentDirectional.topEnd.resolve(direction),
          followerAnchor: AlignmentDirectional.bottomEnd.resolve(direction),
          child: _ZClampToScreen(child: menu),
        ),
      ],
    );
  }

  /// Le menu par défaut : une option par ligne, coche sur l'actif —
  /// `Semantics(selected:)` + emphase du thème + glyphe d'hôte éventuel.
  /// Cibles ≥ 48 dp en géométrie rendue.
  Widget _defaultMenu(BuildContext context) {
    final double gap = _gap(context);
    final ({TextStyle plain, TextStyle chosen, TextStyle caption}) styles =
        _styles(context);
    final double screen = MediaQuery.sizeOf(context).width;
    final double cap = screen > 16 ? screen - 16 : screen;
    return ZChatMenuSurface(
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: zChatLabel(context, kZChatLabelModelSelector),
        child: SizedBox(
          width: cap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              for (final ZChatModelOption option in widget.options)
                _menuItem(context, option, gap, styles),
            ],
          ),
        ),
      ),
    );
  }

  Widget _menuItem(
    BuildContext context,
    ZChatModelOption option,
    double gap,
    ({TextStyle plain, TextStyle chosen, TextStyle caption}) styles,
  ) {
    // La coche suit l'actif — elle n'est jamais figée : c'est l'id, et lui
    // seul, qui décide.
    final bool selected = option.id == widget.activeId;
    final String resolved = _optionLabel(context, option);
    final Widget? icon = option.icon;
    final Widget? mark = widget.selectionMark;
    // Canaux ADDITIFS : sans description ni badge, l'arbre est exactement
    // celui d'avant qu'ils existent (invariant AD-4).
    final String? described = _optionDescription(context, option);
    final Widget? badge = option.badge;
    final String? caption = _optionCaption(context, option);
    final bool locked = option.locked;
    // Une option verrouillée sans rappel d'hôte n'a aucun geste à offrir.
    final bool inert = locked && widget.onLockedSelect == null;
    final String? lockedLabel = locked
        ? zChatLabel(context, kZChatLabelModelLocked)
        : null;
    // Lus APRÈS l'étiquette, dans l'ordre du rendu : description, ligne
    // secondaire, puis l'état verrouillé. Tous absents ⇒ nœud inchangé.
    final List<String> spoken = <String>[?described, ?caption, ?lockedLabel];
    final VoidCallback? activate = inert ? null : () => _select(option.id);
    return ZChatFocusTarget(
      onActivate: activate,
      child: Semantics(
        button: true,
        selected: selected,
        // Seule une option verrouillée renseigne `enabled` : les autres gardent
        // exactement le nœud d'avant.
        enabled: locked ? !inert : null,
        label: resolved,
        value: spoken.isEmpty ? null : spoken.join('\n'),
        excludeSemantics: true,
        onTap: activate,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: activate,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: kZChatMinTapTarget,
              minHeight: kZChatMinTapTarget,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              heightFactor: 1,
              child: Row(
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    ExcludeSemantics(child: icon),
                    SizedBox(width: gap),
                  ],
                  Expanded(
                    child: described == null && caption == null
                        ? Text(
                            resolved,
                            style: selected ? styles.chosen : styles.plain,
                            textAlign: TextAlign.start,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          )
                        : Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                resolved,
                                style: selected ? styles.chosen : styles.plain,
                                textAlign: TextAlign.start,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (described != null)
                                Text(
                                  described,
                                  style: styles.plain,
                                  textAlign: TextAlign.start,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              // Sa propre ligne et son propre style : elle ne
                              // partage ni la troncature ni l'emphase de la
                              // description.
                              if (caption != null)
                                Text(
                                  caption,
                                  style: styles.caption,
                                  textAlign: TextAlign.start,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                  ),
                  if (locked) ...<Widget>[
                    SizedBox(width: gap),
                    // Décorative : l'état est annoncé par la valeur du nœud.
                    ExcludeSemantics(
                      child:
                          widget.lockedMark ??
                          Text(
                            lockedLabel!,
                            style: styles.caption,
                            textAlign: TextAlign.start,
                          ),
                    ),
                  ],
                  if (badge != null) ...<Widget>[
                    SizedBox(width: gap),
                    // Décoratif : la description est déjà annoncée par la
                    // valeur sémantique, l'état par `selected`.
                    ExcludeSemantics(child: badge),
                  ],
                  if (selected && mark != null) ...<Widget>[
                    SizedBox(width: gap),
                    // Décorative : l'état est déjà annoncé par `selected`.
                    ExcludeSemantics(child: mark),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Décale un menu pour qu'il reste dans l'écran, dans les deux axes.
class _ZClampToScreen extends StatefulWidget {
  const _ZClampToScreen({required this.child});

  final Widget child;

  @override
  State<_ZClampToScreen> createState() => _ZClampToScreenState();
}

class _ZClampToScreenState extends State<_ZClampToScreen> {
  final ValueNotifier<Offset> _shift = ValueNotifier<Offset>(Offset.zero);
  final GlobalKey _boxKey = GlobalKey();

  @override
  void dispose() {
    _shift.dispose();
    super.dispose();
  }

  void _measure() {
    final BuildContext? target = _boxKey.currentContext;
    final RenderObject? object = target?.findRenderObject();
    if (object is! RenderBox || !object.hasSize || !object.attached) return;
    final Offset painted = object.localToGlobal(Offset.zero);
    final Offset natural = painted - _shift.value;
    final Size size = object.size;
    final Size screen = MediaQuery.sizeOf(target!);
    double dx = 0;
    double dy = 0;
    if (natural.dx < 0) dx = -natural.dx;
    final double right = natural.dx + size.width;
    if (right > screen.width) dx += screen.width - right;
    if (natural.dx + dx < 0) dx = -natural.dx;
    if (natural.dy < 0) dy = -natural.dy;
    final double bottom = natural.dy + size.height;
    if (bottom > screen.height) dy += screen.height - bottom;
    if (natural.dy + dy < 0) dy = -natural.dy;
    final Offset next = Offset(dx, dy);
    if (next != _shift.value) _shift.value = next;
  }

  @override
  Widget build(BuildContext context) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measure();
    });
    return ValueListenableBuilder<Offset>(
      valueListenable: _shift,
      builder: (BuildContext context, Offset shift, Widget? _) =>
          Transform.translate(
            offset: shift,
            child: KeyedSubtree(key: _boxKey, child: widget.child),
          ),
    );
  }
}
