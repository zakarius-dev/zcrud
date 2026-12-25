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

/// Retire du parcours clavier ce que [child] contient quand il est coupé par un
/// contenu replié ([zChatIsClippedAway]) : ni Tab ni les flèches ne s'y posent.
///
/// L'arbre sémantique, le pointeur et le focus demandé par programme ne
/// changent pas.
class ZChatClipFocusGate extends StatefulWidget {
  /// Enveloppe [child].
  const ZChatClipFocusGate({required this.child, super.key});

  /// Le sous-arbre gardé.
  final Widget child;

  @override
  State<ZChatClipFocusGate> createState() => _ZChatClipFocusGateState();
}

class _ZChatClipFocusGateState extends State<ZChatClipFocusGate> {
  // La coupe est lue à l'instant du parcours : elle suit le dépli, la largeur
  // et le défilement sans rien reconstruire.
  late final _ZChatClipNode _node = _ZChatClipNode(_clipped);

  // Un élément désactivé ne rend pas son objet de rendu.
  bool _active = true;

  bool _clipped() => _active && zChatIsClippedAway(context.findRenderObject());

  @override
  void activate() {
    super.activate();
    _active = true;
  }

  @override
  void deactivate() {
    _active = false;
    super.deactivate();
  }

  @override
  void dispose() {
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    focusNode: _node,
    canRequestFocus: false,
    skipTraversal: true,
    // Explicite : omis, `Focus` recopie dans le nœud la valeur LUE par le
    // getter à chaque reconstruction, et une barrière reconstruite pendant le
    // repli le resterait après le dépli.
    descendantsAreTraversable: true,
    includeSemantics: false,
    child: widget.child,
  );
}

class _ZChatClipNode extends FocusNode {
  _ZChatClipNode(this._clipped);

  final bool Function() _clipped;

  @override
  bool get descendantsAreTraversable =>
      super.descendantsAreTraversable && !_clipped();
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
