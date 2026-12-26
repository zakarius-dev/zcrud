/// La cible clavier des commandes du chat, le parcours clavier de leurs menus
/// et ce qu'il laisse de côté dans un contenu replié.
library;

import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart';

/// La cible clavier d'une commande du chat.
///
/// La commande est atteinte par Tab, activée par Entrée ou Espace (web
/// compris), cerclée quand le clavier s'y pose, et porte le curseur de clic à
/// la souris. Avec [onActivate] et [onSecondaryActivate] nuls, la commande est
/// désactivée : ni focalisable ni activable. Coupée par un contenu replié
/// ([zChatIsClippedAway]), elle ne s'actionne pas non plus au clavier.
///
/// La cible n'ajoute ni geste ni annonce : [child] porte le `GestureDetector`
/// et le `Semantics` de la commande.
class ZChatFocusTarget extends StatefulWidget {
  /// Enveloppe [child] dans la cible clavier.
  const ZChatFocusTarget({
    required this.onActivate,
    required this.child,
    this.onSecondaryActivate,
    this.focusNode,
    this.container = true,
    this.paintFocusRing = true,
    this.onFocusHighlight,
    this.onHoverHighlight,
    super.key,
  });

  /// Activation par Entrée ou Espace. Nul : rien à activer.
  final VoidCallback? onActivate;

  /// Geste secondaire, l'équivalent clavier de l'appui long : Maj+Entrée,
  /// touche de menu contextuel ou Maj+F10.
  final VoidCallback? onSecondaryActivate;

  /// Nœud de focus de la commande. Nul : la cible crée le sien.
  final FocusNode? focusNode;

  /// `true` (le défaut) : la commande forme son propre nœud sémantique, qui
  /// porte à la fois son nom et le focus. `false` : ses annotations se
  /// joignent au nœud qui l'entoure.
  // Fusionné dans le nœud parent, le focus se posait sous le nom du parent
  // (« photo.png … Retirer », toute la réponse pour « Afficher plus »).
  final bool container;

  /// `false` : l'appelant peint lui-même le focus (voir [onFocusHighlight]).
  final bool paintFocusRing;

  /// Le focus doit-il être montré ? Seulement quand il est mené au clavier.
  final ValueChanged<bool>? onFocusHighlight;

  /// Le survol à la souris.
  final ValueChanged<bool>? onHoverHighlight;

  /// La commande elle-même.
  final Widget child;

  @override
  State<ZChatFocusTarget> createState() => _ZChatFocusTargetState();
}

class _ZChatFocusTargetState extends State<ZChatFocusTarget> {
  final ValueNotifier<bool> _highlight = ValueNotifier<bool>(false);

  // Le sous-arbre survit à la bascule activée / désactivée : le nœud sémantique
  // du focus n'est posé que sur une commande activable, ce qui change la forme
  // de l'arbre au-dessus de lui (une animation de l'enfant continue).
  final GlobalKey _subtree = GlobalKey();

  FocusNode? _own;

  FocusNode get _node => widget.focusNode ?? (_own ??= FocusNode());

  /// Entrée et Espace ; sur le web, Entrée passe par `ButtonActivateIntent`.
  late final Map<Type, Action<Intent>> _actions = <Type, Action<Intent>>{
    ActivateIntent: _ZChatCommand<ActivateIntent>(
      () => _shown(widget.onActivate),
    ),
    ButtonActivateIntent: _ZChatCommand<ButtonActivateIntent>(
      () => _shown(widget.onActivate),
    ),
    _ZChatSecondaryIntent: _ZChatCommand<_ZChatSecondaryIntent>(
      () => _shown(widget.onSecondaryActivate),
    ),
  };

  // Le parcours clavier ne passe pas sous la coupe, mais un focus peut s'y
  // trouver (repli commandé par l'hôte, focus demandé par un lecteur d'écran) :
  // Entrée n'ouvre alors rien d'invisible.
  VoidCallback? _shown(VoidCallback? action) =>
      zChatIsClippedAway(context.findRenderObject()) ? null : action;

  static const Map<ShortcutActivator, Intent> _secondaryKeys =
      <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.enter, shift: true):
            _ZChatSecondaryIntent(),
        SingleActivator(LogicalKeyboardKey.numpadEnter, shift: true):
            _ZChatSecondaryIntent(),
        SingleActivator(LogicalKeyboardKey.contextMenu):
            _ZChatSecondaryIntent(),
        SingleActivator(LogicalKeyboardKey.f10, shift: true):
            _ZChatSecondaryIntent(),
      };

  @override
  void dispose() {
    _highlight.dispose();
    _own?.dispose();
    super.dispose();
  }

  void _showFocus(bool on) {
    _highlight.value = on;
    widget.onFocusHighlight?.call(on);
  }

  @override
  Widget build(BuildContext context) {
    final bool enabled =
        widget.onActivate != null || widget.onSecondaryActivate != null;
    final FocusNode node = _node;
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final _ZChatFocusRing? ring = widget.paintFocusRing
        ? _ZChatFocusRing(
            color: theme.focusColorOf(context),
            width: theme.inputFocusedBorderWidth,
            radius: theme.radiusS,
          )
        : null;
    final Widget target = FocusableActionDetector(
      enabled: enabled,
      focusNode: node,
      // En navigation directionnelle, Flutter laisse focaliser un détecteur
      // désactivé : il sort au moins du parcours.
      skipTraversal: !enabled,
      includeFocusSemantics: enabled,
      mouseCursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
      shortcuts: widget.onSecondaryActivate == null ? null : _secondaryKeys,
      actions: _actions,
      onShowFocusHighlight: _showFocus,
      onShowHoverHighlight: widget.onHoverHighlight,
      child: KeyedSubtree(
        key: _subtree,
        // Toujours présent : poser l'anneau ne recrée pas le sous-arbre.
        child: ListenableBuilder(
          listenable: Listenable.merge(<Listenable>[_highlight, node]),
          builder: (BuildContext context, Widget? child) => CustomPaint(
            // `hasPrimaryFocus` : la cible d'un descendant ne cercle pas
            // celle qui l'entoure.
            foregroundPainter: _highlight.value && node.hasPrimaryFocus
                ? ring
                : null,
            child: child,
          ),
          child: widget.child,
        ),
      ),
    );
    return widget.container
        ? Semantics(container: true, child: target)
        : target;
  }
}

/// Une boîte qui ne montre que le haut de son contenu.
abstract interface class ZChatClipBox {
  /// La hauteur montrée quand une partie du contenu est coupée, `null` quand
  /// tout se voit.
  double? get clippedHeight;
}

/// Tolérance de la mesure d'une coupe, en pixels logiques.
const double _kClipEpsilon = 0.5;

/// Une partie de [box] est-elle sous la coupe d'une [ZChatClipBox] qui la
/// contient ?
bool zChatIsClippedAway(RenderObject? box) {
  if (box is! RenderBox || !box.attached || !box.hasSize) return false;
  for (RenderObject? up = box.parent; up != null; up = up.parent) {
    final Object region = up;
    if (region is! ZChatClipBox) continue;
    final double? cut = region.clippedHeight;
    if (cut == null) continue;
    final Rect bounds = MatrixUtils.transformRect(
      box.getTransformTo(up),
      Offset.zero & box.size,
    );
    if (bounds.bottom > cut + _kClipEpsilon) return true;
  }
  return false;
}

/// Tient hors du clavier les commandes qu'un contenu replié [child] cache.
///
/// Chaque commande est jugée sur sa propre boîte ([zChatIsClippedAway]),
/// qu'elle vienne du chat ou d'un rendu fourni par l'application : entièrement
/// visible, elle se parcourt et s'active ; sous la coupe, même à moitié, ni
/// Tab ni les flèches ne s'y posent, et si elle avait le focus au moment du
/// repli, ni Entrée, ni Espace, ni la touche de menu contextuel ne l'actionnent.
/// Un champ de saisie garde ses touches.
///
/// L'arbre sémantique, le pointeur et le focus demandé par programme ne
/// changent pas.
class ZChatClipFocusGate extends StatefulWidget {
  /// Enveloppe [child].
  const ZChatClipFocusGate({required this.child, super.key});

  /// Le contenu repliable.
  final Widget child;

  @override
  State<ZChatClipFocusGate> createState() => _ZChatClipFocusGateState();
}

class _ZChatClipFocusGateState extends State<ZChatClipFocusGate> {
  // Ses descendants sont les nœuds de focus du contenu.
  final FocusNode _node = FocusNode();

  // Les nœuds que la barrière a sortis du parcours : eux seuls y sont rendus.
  final Set<FocusNode> _held = <FocusNode>{};

  // Les nœuds d'un rendu d'hôte ne sont pas les nôtres : la barrière ne peut
  // que poser leur `skipTraversal`, et le fait à l'arrivée d'une touche, avant
  // que le parcours ne le lise. La coupe suit ainsi le dépli, la largeur et le
  // défilement sans rien reconstruire. Le reposer après chaque cadre bouclerait
  // avec un hôte qui se reconstruit quand son nœud change, puisqu'une
  // reconstruction l'efface.
  @override
  void initState() {
    super.initState();
    FocusManager.instance.addEarlyKeyEventHandler(_beforeKey);
  }

  @override
  void dispose() {
    FocusManager.instance.removeEarlyKeyEventHandler(_beforeKey);
    // Un nœud détenu par l'hôte survit à la tuile.
    for (final FocusNode node in _held) {
      node.skipTraversal = false;
    }
    _node.dispose();
    super.dispose();
  }

  KeyEventResult _beforeKey(KeyEvent event) {
    final bool cut = _holdBackCut();
    final FocusNode? focused = FocusManager.instance.primaryFocus;
    if (!cut || focused == null) return KeyEventResult.ignored;
    // L'historique des flèches ramène sur un nœud sans lire ses drapeaux. Seule
    // la portée qui contient le contenu, ou qu'il contient, perd le sien.
    final FocusScopeNode? scope = focused.nearestScope;
    if (scope != null &&
        _arrowKeys.contains(event.logicalKey) &&
        (_node.ancestors.contains(scope) || scope.ancestors.contains(_node))) {
      FocusTraversalGroup.maybeOfNode(focused)?.invalidateScopeData(scope);
    }
    // Une commande coupée qui avait déjà le focus : la touche s'arrête ici,
    // avant que le rendu de l'hôte ou l'application ne l'entendent.
    return _activates(event) && _isCut(focused) && !_isTextEntry(focused)
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }

  // Sort du parcours les nœuds coupés et y rend les autres ; vrai quand il en
  // reste un de coupé.
  bool _holdBackCut() {
    final List<FocusNode> inside = _node.descendants.toList();
    _held.removeWhere((FocusNode node) {
      if (inside.contains(node)) return false;
      node.skipTraversal = false;
      return true;
    });
    bool cut = false;
    // `descendants` range les enfants avant leur parent : une portée est jugée
    // après son contenu.
    for (final FocusNode node in inside) {
      if (!node.canRequestFocus) continue;
      // Une portée ne sort que si plus rien n'y reste atteignable : coupée en
      // partie, elle reste le chemin de ses commandes visibles.
      final bool hidden = node is FocusScopeNode
          ? node.traversalDescendants.isEmpty &&
                (_isCut(node) || node.descendants.any(_isCut))
          : _isCut(node);
      if (hidden) {
        cut = true;
        if (!node.skipTraversal) {
          node.skipTraversal = true;
          _held.add(node);
        }
        continue;
      }
      if (_held.remove(node)) node.skipTraversal = false;
      if (node is FocusScopeNode) _repoint(node);
    }
    return cut;
  }

  // Le parcours entre dans une portée par le dernier nœud qu'elle a focalisé,
  // sorti du parcours ou non : sa mémoire est ramenée sur une commande
  // atteignable, sans que le focus bouge.
  void _repoint(FocusScopeNode scope) {
    if (scope.hasFocus) return;
    final FocusNode? last = scope.focusedChild;
    final FocusNode? back = FocusManager.instance.primaryFocus;
    if (last == null || back == null || !_isCut(last)) return;
    for (final FocusNode reachable in scope.traversalDescendants) {
      // La demande la plus récente l'emporte : le focus reste où il est.
      reachable.requestFocus();
      back is FocusScopeNode ? back.requestScopeFocus() : back.requestFocus();
      return;
    }
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    child: widget.child,
  );
}

bool _isCut(FocusNode node) {
  final BuildContext? context = node.context;
  return context != null &&
      context.mounted &&
      zChatIsClippedAway(context.findRenderObject());
}

// Dans un champ de saisie, Entrée et Espace écrivent.
bool _isTextEntry(FocusNode node) =>
    node.context?.findAncestorStateOfType<EditableTextState>() != null;

final Set<LogicalKeyboardKey> _arrowKeys = <LogicalKeyboardKey>{
  LogicalKeyboardKey.arrowUp,
  LogicalKeyboardKey.arrowDown,
  LogicalKeyboardKey.arrowLeft,
  LogicalKeyboardKey.arrowRight,
};

final Set<LogicalKeyboardKey> _activationKeys = <LogicalKeyboardKey>{
  LogicalKeyboardKey.enter,
  LogicalKeyboardKey.numpadEnter,
  LogicalKeyboardKey.space,
  LogicalKeyboardKey.select,
  LogicalKeyboardKey.gameButtonA,
  LogicalKeyboardKey.contextMenu,
};

// Avec Ctrl, Cmd ou Alt, la touche est un raccourci de l'application : il reste
// à sa portée.
bool _activates(KeyEvent event) {
  final HardwareKeyboard keyboard = HardwareKeyboard.instance;
  if (keyboard.isControlPressed ||
      keyboard.isMetaPressed ||
      keyboard.isAltPressed) {
    return false;
  }
  return _activationKeys.contains(event.logicalKey) ||
      (event.logicalKey == LogicalKeyboardKey.f10 && keyboard.isShiftPressed);
}

/// Le geste secondaire au clavier.
class _ZChatSecondaryIntent extends Intent {
  const _ZChatSecondaryIntent();
}

/// L'activation d'une commande — désactivée quand elle n'a rien à appeler, pour
/// que la touche continue sa route.
class _ZChatCommand<T extends Intent> extends Action<T> {
  _ZChatCommand(this._read);

  // Lu à l'instant du geste : le rappel change d'un build à l'autre.
  final VoidCallback? Function() _read;

  @override
  bool isEnabled(T intent) => _read() != null;

  @override
  Object? invoke(T intent) {
    _read()?.call();
    return null;
  }
}

/// L'anneau de focus, peint au premier plan DANS la boîte de la cible : il ne
/// déplace rien.
class _ZChatFocusRing extends CustomPainter {
  const _ZChatFocusRing({
    required this.color,
    required this.width,
    required this.radius,
  });

  final Color color;
  final double width;
  final Radius radius;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, radius).deflate(width / 2),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = color,
    );
  }

  @override
  bool shouldRepaint(_ZChatFocusRing oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.width != width ||
      oldDelegate.radius != radius;
}

/// Échap, depuis un descendant focalisé, appelle [onEscape]. Nul : la touche
/// continue sa route (un dialogue garde son Échap).
///
/// N'ajoute rien à l'arbre sémantique, contrairement à `CallbackShortcuts`.
class ZChatEscapeScope extends StatelessWidget {
  /// Enveloppe [child].
  const ZChatEscapeScope({
    required this.onEscape,
    required this.child,
    super.key,
  });

  /// La fermeture, ou `null` quand il n'y a rien à fermer.
  final VoidCallback? onEscape;

  /// Le sous-arbre écouté.
  final Widget child;

  static const SingleActivator _escape = SingleActivator(
    LogicalKeyboardKey.escape,
  );

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onKeyEvent: (FocusNode node, KeyEvent event) {
      final VoidCallback? close = onEscape;
      if (close == null ||
          !_escape.accepts(event, HardwareKeyboard.instance)) {
        return KeyEventResult.ignored;
      }
      close();
      return KeyEventResult.handled;
    },
    child: child,
  );
}

/// Le parcours clavier d'un menu flottant ouvert par une commande du chat.
///
/// Les entrées forment un groupe de focus : [scope] se pose autour du contenu
/// du menu. Ouvert au clavier, le menu porte le focus sur sa première entrée et
/// le rend au déclencheur à la fermeture. Ouvert au pointeur, aucune entrée ne
/// le reçoit : à la fermeture, il revient là où il était.
class ZChatMenuFocus {
  /// La portée de focus du contenu du menu.
  final FocusScopeNode scope = FocusScopeNode();

  FocusNode? _trigger;
  FocusNode? _opener;

  bool get _entryFocused => scope.hasFocus && !scope.hasPrimaryFocus;

  /// À appeler quand le menu vient d'être montré. [trigger] couvre le
  /// déclencheur ; [stillOpen] dit si le menu l'est encore. Au doigt, le menu
  /// ne prend le focus que si [takeOnTouch] : un champ en cours de saisie garde
  /// son clavier virtuel.
  void open(
    FocusNode trigger, {
    required bool Function() stillOpen,
    bool takeOnTouch = false,
  }) {
    _trigger = trigger;
    // Le clavier mène : le focus est sur le déclencheur (ou dedans).
    final FocusNode? opener = trigger.hasFocus
        ? FocusManager.instance.primaryFocus
        : null;
    _opener = opener;
    final bool keyboard = opener != null;
    if (!keyboard &&
        !takeOnTouch &&
        FocusManager.instance.highlightMode == FocusHighlightMode.touch) {
      return;
    }
    // Après le cadre qui monte le contenu.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!stillOpen()) return;
      // La portée seule d'abord : Échap agit, rien n'est cerclé.
      scope.requestFocus();
      if (!keyboard) return;
      // Un `autofocus` du contenu s'applique dans la micro-tâche qui suit ce
      // cadre : la première entrée n'est prise qu'à défaut, après lui.
      scheduleMicrotask(() {
        if (stillOpen() && scope.focusedChild == null) scope.nextFocus();
      });
    });
  }

  /// À appeler à la fermeture, AVANT que le menu ne quitte l'arbre : le focus
  /// revient au déclencheur quand le clavier menait le parcours.
  void close() {
    final FocusNode? back = _opener ?? (_entryFocused ? _trigger : null);
    _opener = null;
    if (back == null || !(back.hasFocus || _entryFocused)) return;
    // Une demande de focus faite par le geste choisi, avant ou après cette
    // fermeture, est appliquée dans une micro-tâche : la restitution attend la
    // suivante et s'efface si le focus a quitté le menu.
    scheduleMicrotask(
      () => scheduleMicrotask(() {
        if (back.context != null && (scope.hasFocus || back.hasFocus)) {
          back.requestFocus();
        }
      }),
    );
  }

  /// Libère la portée.
  void dispose() => scope.dispose();
}
