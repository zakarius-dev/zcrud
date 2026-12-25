/// Le **rendu d'état** des artefacts déclarés d'un message : un glyphe par
/// artefact, teinté quand le contenu existe, avec sa pastille de compte et
/// son menu de verbes.
///
/// ## 🔴 « C'est un ÉTAT, pas un style »
///
/// C'est la règle par **défaut** de ce fichier : la
/// teinte n'est peinte **que si l'artefact existe**. Un glyphe teinté en
/// permanence est une décoration ; un glyphe qui se teint quand le contenu
/// arrive est une information — c'est ce qui fait la valeur de l'écran.
///
/// Une application peut vouloir l'autre convention : la couleur dit la
/// **nature** de l'artefact — « ceci EST la carte mentale » — et l'existence
/// 🔴 Ce drapeau n'a pas d'équivalent en forçant la lecture de présence : la
/// présence gouverne AUSSI l'annonce, et un artefact vide qui s'annoncerait
/// « déjà généré » mentirait au lecteur d'écran. Les deux canaux sont
/// séparés pour cette raison précise.
///
/// Et parce qu'une information ne repose jamais sur la seule couleur
/// (invariant AD-13), l'état est **annoncé** : `Semantics.value` porte
/// « déjà généré » ou « aucun contenu », l'occupation et le compte. Un
/// utilisateur daltonien, un thème qui écrase la teinte, un lecteur d'écran :
/// aucun des trois ne perd le signal.
///
/// ## Ce que ce fichier CONSOMME de l'existant
///
/// `ZChatNotebookSkin.capabilityAccents`, le jeton
/// `ZcrudTheme.chatCapabilityAccents` et
/// `ZChatNotebookReference.capabilities` existaient — **sans aucun
/// consommateur** hors des fichiers qui les déclarent (motif « offert, non
/// passé », vérifié par grep). Ce rendu est leur premier lecteur : la chaîne
/// complète paramètre > jeton > référence décide de la teinte d'un artefact,
/// et la géométrie de la pastille vient elle aussi de la référence
/// (`perMessageActionIconSize`, `perMessageActionBadgeRadius`,
/// `perMessageActionBadgeFontSize`, et les deux décalages directionnels).
///
/// ## 🔴 La pastille ne vole PAS le tap
///
/// `Badge.count` de Material rend son label **hit-testable** : un tap à
/// 8 px du coin du glyphe était absorbé par la pastille et ne déclenchait
/// rien. Ici la pastille entière — pas seulement son texte — est enveloppée
/// d'`IgnorePointer`, et le `GestureDetector` opaque est son **ancêtre** :
/// le rectangle de la pastille reste une zone active du bouton. La garde
/// tape sous la pastille pour le prouver.
///
/// ## Contraste (défaut ④)
///
/// La teinte déclarée par l'hôte est portée au plancher WCAG **avant** d'être
/// peinte (`zReadableTintOn`, remonté dans `zcrud_core` — ce paquet n'en
/// porte plus de copie et n'acquiert aucune arête vers `zcrud_study`,
/// invariant AD-1). Un orange courant (`#FF9800`) mesure **2,155:1 sur
/// blanc pur** et **2,049:1 sur le `surface` d'un thème clair Material 3**
/// (`#FEF7FF`) : les deux chiffres sont exacts, sur deux surfaces
/// différentes, et tous deux sont sous le plancher §1.4.11 (3,0:1) : le
/// peindre brut serait illisible. 🔴 Ce qui est
/// mesuré ici n'est NI l'un NI l'autre : `zReadableTintOn` mesure contre la
/// surface réellement résolue par `_surface(context)`. La couleur de l'hôte
/// qui satisfait déjà le plancher est rendue **inchangée**.
///
/// ## L'occupation : animée PAR ARTEFACT
///
/// `busyPalette` porte les teintes de l'animation d'attente : quand
/// [ZChatArtifactSpec.busy] rend `true`, **le glyphe de CET artefact**
/// parcourt la palette. L'animation n'est pas écrite ici : elle est déléguée à
/// [ZColorCycle], la primitive de `zcrud_core` (« une teinte qui parcourt une
/// palette »), qui ne connaît ni le chat ni les artefacts — le même signal
/// sert ailleurs (flashcards, carte mentale, résumé) et n'a pas à être enfoui
/// dans une barre d'artefacts.
///
/// 🔴 **Indexée par artefact, par construction.** Le cycle est monté DANS le
/// bouton d'un artefact, alimenté par la lecture `busy` de SA spec. Il n'y a
/// aucun endroit où écrire « tout est occupé » : une occupation qui animerait
/// tous les glyphes à la fois n'est pas exprimable.
///
/// L'animation **prime sur** la teinte de présence, comme chez le legacy
/// (`animationColor ?? (mindmap != null ? orange : null)`) : c'est
/// [ZColorCycle.idle] qui porte la teinte d'état, rendue dès que l'occupation
/// retombe.
///
/// **La séquence vient de la chaîne complète.** `ZChatNotebookSkin.busyPalette`
/// d'abord, puis le jeton `ZcrudTheme.chatBusyPalette`, puis le jeton de socle
/// `ZcrudTheme.busyPalette`, puis la référence auditée. Sous
/// `ZReferenceProfile.neutral`, aucune séquence n'est due : le glyphe prend
/// **une** teinte ambiante (`ColorScheme.primary`), sans cycle donc sans
/// animation. Un hôte qui déclare sa propre palette la garde dans les deux
/// profils.
///
/// ## « Réduire les animations » (AD-13) — l'état reste
///
/// Sous `MediaQuery.disableAnimations`, [ZColorCycle] n'arme aucun contrôleur
/// et fige la **première teinte** de la palette. L'occupation reste donc
/// perceptible sur deux canaux : cette teinte, et l'annonce sémantique
/// (`Semantics.value`) qui la portait déjà. Un état qui disparaîtrait avec
/// l'animation serait un défaut d'accessibilité, pas une simplification.
///
/// ## Mise en page : le nombre d'artefacts n'a pas de plafond
///
/// Les glyphes sont disposés en `Wrap`, pas en rangée : quel que soit le
/// nombre d'artefacts déclarés, chaque cible garde ses 48 dp et reste dans
/// l'écran — la rangée passe à la ligne au lieu de rétrécir ou de déborder.
/// Mesuré jusqu'à neuf artefacts, une pastille sur chacun : 6 + 3 sur une
/// largeur de 360 dp, 5 + 4 sur 320 dp, 4 + 4 + 1 sur 240 dp, aucune cible
/// hors écran, aucune recouvrant une voisine, les neuf répondant au tap. En
/// RTL, le remplissage va de la fin vers le début, sans autre changement
/// (invariant AD-13).
///
/// Un appelant n'a donc **aucun mécanisme de débordement à prévoir** — ni
/// menu « … », ni défilement horizontal, ni repli au-delà de N — et il ne
/// devrait pas en ajouter : cela déplacerait des cibles déjà atteignables
/// derrière une affordance de plus. [spacing] règle l'écartement, dans les
/// deux axes.
///
/// ## Le menu : le socle choisit les VERBES, l'hôte choisit la PEINTURE
///
/// La barre décide **quels** verbes sont visibles — un verbe dont la condition
/// ne tient pas n'est pas rendu, et une présentation injectée ne peut pas le
/// faire réapparaître. Elle ne décide plus **comment** ils sont peints :
/// [ZChatArtifactBar.menuBuilder] reçoit les verbes visibles et rend la
/// présentation, y compris celle d'une bibliothèque de menus tierce déjà
/// employée ailleurs dans l'application.
///
/// Sans injection, le menu est une **grille** de
/// [kZChatArtifactMenuCrossAxisCount] colonnes ; `menuCrossAxisCount: 1`
/// retrouve une colonne. La sélection — filtrage des verbes, question posée
/// avant un effet destructeur, fermeture — reste au socle dans les deux cas.
///
/// **Le verbe unique : trois activations, au choix de l'hôte.** Quand un seul
/// verbe est visible, ce que le toucher déclenche est déclaré **par spec**
/// ([ZChatArtifactSpec.activation]) :
///
/// * `menu` (défaut) — le menu, même à un seul élément : rien ne part au
///   toucher, le verbe part au second geste. C'est le défaut parce qu'un
///   verbe unique est souvent une **génération** — coûteuse, parfois longue —
///   qu'un simple toucher ne doit pas lancer sans que l'hôte l'ait demandé ;
/// * `direct` — le tap invoque le verbe directement, aucun menu, et l'entrée
///   est annoncée comme un bouton simple, jamais comme un menu dépliable.
///   C'est ce qui permet de déclarer une **commande** — un artefact dont la
///   seule raison d'être est son verbe — au même rang que les artefacts
///   d'état, dans la même grille, soumise au même repli responsive ;
/// * `confirm` — une **question** est posée avant tout effet (message et
///   libellés de l'hôte, localisation du socle en repli) ; annuler n'exécute
///   rien. Le cycle complet précède le lancement.
///
/// Dans les trois modes, un verbe destructeur garde sa confirmation
/// destructrice — et n'en reçoit jamais deux : en mode `confirm`, la question
/// destructrice tient lieu de question d'activation. Quand plusieurs verbes
/// sont visibles, le menu est la seule forme possible et le mode est sans
/// effet.
///
/// ## Au clavier (invariant AD-13)
///
/// Chaque artefact actionnable et chaque entrée de son menu sont atteints par
/// Tab, activés par Entrée ou Espace, et cerclés quand le focus s'y pose ; un
/// indicateur sans verbe n'est pas une cible. Ouvert au clavier, le menu place
/// le focus sur sa première entrée — sur « annuler » pour une confirmation en
/// place —, Tab boucle à l'intérieur, Échap le ferme et rend le focus au
/// glyphe, et un verbe choisi le lui rend aussi.
///
/// Un toucher ou un clic ne donne le focus à aucune cible, donc ne cercle
/// rien. Un menu ouvert à la souris se ferme aussi par Échap ; au doigt, le
/// focus n'est pas déplacé : un champ en cours de saisie le garde.
///
/// ## Additif strict
///
/// Le cycle n'est monté que si la spec **déclare** une lecture `busy`. Un hôte
/// qui n'en déclare pas retrouve, au widget près, l'arbre d'avant ce lot :
/// aucun `ZColorCycle`, aucun contrôleur, aucune animation.
library;

import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../render/z_chat_seam_failure.dart';
import 'z_chat_artifact_spec.dart';
import 'z_chat_labels.dart';
import 'z_chat_message_tile.dart'
    show ZChatMessageSlotBuilder, kZChatMinTapTarget;
import 'z_chat_notebook_reference.dart';
import 'z_chat_notebook_skin.dart';

/// Nombre de colonnes de la **grille** rendue par défaut dans un menu
/// d'artefact.
///
/// Trois, comme le menu d'actions par item du socle : deux défauts différents
/// pour deux menus du même écran seraient un piège. Un hôte qui veut d'autres
/// colonnes — ou la colonne unique — le déclare
/// (`ZChatArtifactBar.menuCrossAxisCount`).
const int kZChatArtifactMenuCrossAxisCount = 3;

/// Présentation **INJECTÉE** du contenu d'un menu d'artefact.
///
/// La barre décide **quels** verbes sont visibles ; ce rappel décide **comment**
/// ils sont peints — une grille bornée, une colonne, des sections, ou la
/// surface de menu que l'application emploie déjà partout ailleurs.
///
/// * [actions] — **exactement** les verbes dont la condition tient, dans
///   l'ordre déclaré par l'hôte. La sélection reste au socle : une
///   présentation alternative ne peut pas faire réapparaître un verbe écarté.
/// * [select] — invoque le verbe **par le MÊME chemin** que le rendu par
///   défaut : confirmation d'un verbe destructeur comprise, fermeture du menu
///   comprise. L'appelant n'a ni à fermer le menu, ni à appeler
///   `ZChatArtifactAction.onSelected`, ni à rejouer la confirmation — une
///   présentation injectée ne peut donc pas diverger du comportement du socle,
///   ni contourner la question posée avant un effet destructeur.
///
/// **Au clavier**, la barre donne le focus à la première cible focalisable du
/// rendu à l'ouverture, et le ferme à Échap. Les entrées portent leur propre
/// focus — un bouton l'a déjà ; une entrée faite d'un seul détecteur de gestes
/// n'est pas atteignable au clavier.
///
/// Un rappel qui **lève** ne casse jamais l'écran : l'exception est relayée à
/// `FlutterError.onError` et le menu du socle prend le relais (AD-10).
typedef ZChatArtifactMenuBuilder =
    Widget Function(
      BuildContext context,
      List<ZChatArtifactAction> actions,
      void Function(ZChatArtifactAction action) select,
    );

/// Où [ZChatArtifactBar.slot] place le créneau d'actions que l'hôte avait
/// déjà, relativement à la rangée d'artefacts.
///
/// Le défaut est [above] — la composition historique, inchangée. [inline]
/// est la valeur qui reconstruit une **grille unique** : le contenu de
/// l'hôte entre dans le même `Wrap` que les glyphes, à la suite des
/// artefacts, soumis au même repli responsive et au même espacement.
enum ZChatArtifactHostPosition {
  /// Le contenu de l'hôte est rendu **au-dessus** de la rangée (défaut).
  above,

  /// Le contenu de l'hôte est rendu **en dessous** de la rangée.
  below,

  /// Le contenu de l'hôte entre **dans la grille**, à la suite des
  /// artefacts — même `Wrap`, même repli, même espacement.
  ///
  /// Le contenu est un enfant du `Wrap` : un hôte qui veut que chacune de
  /// ses commandes se replie indépendamment les déclare plutôt comme des
  /// artefacts à verbe unique en activation
  /// [ZChatArtifactActivation.direct] — elles s'exécutent alors au clic.
  inline,
}

/// Où le menu de verbes d'un artefact s'ouvre, relativement à son glyphe.
///
/// Le défaut est [adaptive] : le menu se déroule vers le bas quand la place
/// suffit sous le glyphe, vers le haut sinon. Les deux valeurs fixes ne
/// mesurent rien.
enum ZChatArtifactMenuAnchor {
  /// Vers le bas quand la place suffit en dessous, vers le haut sinon
  /// (défaut).
  ///
  /// La place est mesurée dans le **viewport défilable** qui porte la rangée
  /// — la liste des messages — et non dans la fenêtre entière : un menu qui
  /// tiendrait dans la fenêtre mais recouvrirait ce qui suit la liste (le
  /// composer) n'est pas à sa place. Sans ancêtre défilable, c'est la surface
  /// de l'`Overlay` qui borne. Quand la place manque des deux côtés, le côté
  /// le plus vaste est retenu, sans réduire le menu.
  adaptive,

  /// Toujours vers le bas : le haut du menu accroche le bas du glyphe.
  below,

  /// Toujours vers le haut : le bas du menu accroche le haut du glyphe.
  above,
}

/// La rangée d'artefacts d'**un** message.
///
/// Montée automatiquement par `ZChatNotebookView.artifacts` ; un hôte qui
/// reste sur `ZChatConversationView` la monte lui-même par [slot] — c'est
/// l'échappatoire d'un cran vers les briques, sans rien perdre.
class ZChatArtifactBar extends StatelessWidget {
  /// Construit la rangée.
  const ZChatArtifactBar({
    required this.message,
    required this.artifacts,
    this.skin,
    this.confirm,
    this.spacing,
    this.menuBuilder,
    this.menuCrossAxisCount = kZChatArtifactMenuCrossAxisCount,
    this.menuAnchor = ZChatArtifactMenuAnchor.adaptive,
    this.trailing,
    super.key,
  })
    // Un nombre de colonnes nul ou négatif est une erreur d'appelant : elle
    // rougit en debug, et le rendu la BORNE en release (AD-10) plutôt que de
    // lever au milieu d'une conversation. Aucun message : une chaîne écrite en
    // dur dans un fichier de rendu est interdite, message d'assertion compris.
    : assert(menuCrossAxisCount > 0);

  /// Point de montage dans un créneau d'actions par message : rend `null`
  /// quand rien n'est déclaré — le créneau est alors absent de l'arbre
  /// (invariant AD-4), et l'hôte passif retrouve son rendu au widget près.
  ///
  /// [host] est le créneau d'actions que l'hôte avait déjà : les deux
  /// **cohabitent** — son contenu n'est jamais remplacé par la rangée, et
  /// [hostPosition] dit où il va : au-dessus (défaut), en dessous, ou dans
  /// la grille elle-même ([ZChatArtifactHostPosition.inline] — même `Wrap`,
  /// même repli responsive, même espacement que les glyphes). La composition
  /// vit ICI, et non dans `ZChatNotebookView` : la surface notebook doit
  /// rester une composition mince — elle relaie, elle ne dispose pas (garde
  /// CMP-F2).
  static ZChatMessageSlotBuilder slot({
    required List<ZChatArtifactSpec> artifacts,
    ZChatMessageSlotBuilder? host,
    ZChatArtifactHostPosition hostPosition = ZChatArtifactHostPosition.above,
    ZChatNotebookSkin? skin,
    ZChatArtifactConfirm? confirm,
    double? spacing,
    ZChatArtifactMenuBuilder? menuBuilder,
    int menuCrossAxisCount = kZChatArtifactMenuCrossAxisCount,
    ZChatArtifactMenuAnchor menuAnchor = ZChatArtifactMenuAnchor.adaptive,
  }) => (BuildContext context, ZChatMessage message) {
    final Widget? own = host?.call(context, message);
    if (artifacts.isEmpty) return own;
    final bool inline =
        own != null && hostPosition == ZChatArtifactHostPosition.inline;
    final Widget bar = ZChatArtifactBar(
      message: message,
      artifacts: artifacts,
      skin: skin,
      confirm: confirm,
      spacing: spacing,
      menuBuilder: menuBuilder,
      menuCrossAxisCount: menuCrossAxisCount,
      menuAnchor: menuAnchor,
      trailing: inline ? own : null,
    );
    if (own == null || inline) return bar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: hostPosition == ZChatArtifactHostPosition.below
          ? <Widget>[bar, own]
          : <Widget>[own, bar],
    );
  };

  /// Le message dont on rend les artefacts.
  final ZChatMessage message;

  /// Les artefacts déclarés, **dans l'ordre de l'hôte**.
  final List<ZChatArtifactSpec> artifacts;

  /// Réglage de rendu — c'est lui qui porte `capabilityAccents`. `null`
  /// signifie « le jeton, puis la référence ».
  final ZChatNotebookSkin? skin;

  /// Couture de confirmation d'un verbe destructeur. `null` signifie la
  /// confirmation **en place** du socle.
  final ZChatArtifactConfirm? confirm;

  /// Espacement entre glyphes. `null` signifie le jeton `gapS`.
  final double? spacing;

  /// Présentation **injectée** du contenu des menus de verbes. `null` signifie
  /// la grille du socle, dont [menuCrossAxisCount] règle le nombre de
  /// colonnes.
  ///
  /// C'est l'unique point où l'apparence d'un menu se remplace : la barre
  /// continue de décider quels verbes sont visibles, et le chemin de sélection
  /// reste le sien (cf. [ZChatArtifactMenuBuilder]).
  final ZChatArtifactMenuBuilder? menuBuilder;

  /// Nombre de colonnes de la grille rendue quand [menuBuilder] est `null`.
  ///
  /// La disposition en **colonne** reste atteignable, sans couture, par
  /// `menuCrossAxisCount: 1`. Ignoré quand [menuBuilder] est fourni : la
  /// présentation injectée dispose comme elle l'entend.
  final int menuCrossAxisCount;

  /// Où le menu s'ouvre relativement au glyphe — cf.
  /// [ZChatArtifactMenuAnchor]. Le défaut est adaptatif ;
  /// [ZChatArtifactMenuAnchor.below] redonne l'ouverture toujours vers le
  /// bas. S'applique aussi à la présentation injectée par [menuBuilder] : le
  /// rappel décide du contenu, ce réglage décide de l'ancrage.
  final ZChatArtifactMenuAnchor menuAnchor;

  /// Contenu rendu **dans la grille**, après le dernier glyphe — même `Wrap`,
  /// même repli responsive, même espacement. C'est ce que [slot] alimente
  /// pour [ZChatArtifactHostPosition.inline]. `null` (défaut) ne change rien
  /// à l'arbre.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final ZChatNotebookStyle style = (skin ?? const ZChatNotebookSkin())
        .resolve(context);
    final List<Widget> entries = <Widget>[
      for (final ZChatArtifactSpec spec in artifacts)
        if (_isRendered(spec))
          _ZChatArtifactButton(
            key: ValueKey<String>(spec.key),
            message: message,
            spec: spec,
            style: style,
            confirm: confirm,
            menuBuilder: menuBuilder,
            menuCrossAxisCount: menuCrossAxisCount,
            menuAnchor: menuAnchor,
          ),
    ];
    final Widget? own = trailing;
    // Aucun artefact à montrer sur ce message : rien dans l'arbre, pas même
    // un conteneur vide (invariant AD-4). Un contenu hôte en grille, lui,
    // reste rendu — c'est le sien.
    if (entries.isEmpty && own == null) return const SizedBox.shrink();
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: zChatLabel(context, kZChatLabelArtifacts),
      // 🔴 UN `Wrap`, JAMAIS UN `Row` — et c'est mesuré, pas supposé. Le
      // relevé de l'hôte pose le problème ainsi : « neuf cibles de 48 dp font
      // 432 dp, au-delà d'un téléphone courant ». C'est exact pour une
      // rangée. Avec ce `Wrap`, les neuf cibles restent à 48 × 48 dp, dans le
      // viewport et disjointes, à 360, 320 et 240 dp de large. Repasser en
      // `Row` fait sortir la 6ᵉ cible à `right = 372` sur 360 dp : le groupe
      // A12 de `z_chat_cr84_artifacts_test.dart` le mesure, et rougit.
      child: Wrap(
        spacing: spacing ?? theme.gapS,
        runSpacing: spacing ?? theme.gapS,
        // Le contenu hôte APRÈS le dernier glyphe : la grille du legacy met
        // ses verbes de carte à la suite de ses artefacts. Sans [trailing],
        // la liste est `entries` à l'identique.
        children: own == null ? entries : <Widget>[...entries, own],
      ),
    );
  }

  /// Un artefact ni présent ni actionnable n'est **pas** rendu : une
  /// affordance inerte est pire qu'une absence (invariant AD-4). C'est aussi
  /// ce qui permet à un hôte de déclarer ses artefacts une fois pour tout le
  /// fil : sur un message d'utilisateur, aucune condition ne tient, donc
  /// aucun glyphe n'apparaît.
  ///
  /// 🔴 Une occupation en cours SUFFIT à rendre l'entrée, même sans contenu ni
  /// verbe : un artefact en cours de génération est justement celui dont l'état
  /// intéresse le plus — l'annoncer sans le rendre reviendrait à annoncer un
  /// nœud que personne ne peut atteindre.
  bool _isRendered(ZChatArtifactSpec spec) {
    final bool present = spec.isPresent(message);
    if (present || spec.isBusy(message)) return true;
    return spec.visibleActions(message, present: present).isNotEmpty;
  }
}

/// Un glyphe d'artefact : état peint, état annoncé, menu de verbes.
class _ZChatArtifactButton extends StatefulWidget {
  const _ZChatArtifactButton({
    required this.message,
    required this.spec,
    required this.style,
    required this.confirm,
    required this.menuBuilder,
    required this.menuCrossAxisCount,
    required this.menuAnchor,
    super.key,
  });

  final ZChatMessage message;
  final ZChatArtifactSpec spec;
  final ZChatNotebookStyle style;
  final ZChatArtifactConfirm? confirm;
  final ZChatArtifactMenuBuilder? menuBuilder;
  final int menuCrossAxisCount;
  final ZChatArtifactMenuAnchor menuAnchor;

  @override
  State<_ZChatArtifactButton> createState() => _ZChatArtifactButtonState();
}

class _ZChatArtifactButtonState extends State<_ZChatArtifactButton> {
  /// Créés une fois, jamais au rebuild (invariant AD-2).
  final OverlayPortalController _portal = OverlayPortalController();
  final LayerLink _link = LayerLink();
  final FocusNode _focus = FocusNode();
  final FocusScopeNode _menuScope = FocusScopeNode();
  final FocusNode _cancelFocus = FocusNode();

  /// Tranche locale « menu ouvert » — jamais un `setState` d'échelle tuile.
  final ValueNotifier<bool> _open = ValueNotifier<bool>(false);

  /// Le verbe destructeur en attente de confirmation, `null` sinon. Une
  /// tranche, pas un `setState` : ouvrir la confirmation ne reconstruit que
  /// le contenu du portail.
  final ValueNotifier<ZChatArtifactAction?> _pending =
      ValueNotifier<ZChatArtifactAction?>(null);

  // La question en attente est-elle celle de l'ACTIVATION (`confirm`) plutôt
  // que celle d'un verbe destructeur ? Simple drapeau, toujours posé avant
  // `_pending` : c'est `_pending` qui déclenche le rebuild du portail.
  bool _pendingActivation = false;

  @override
  void dispose() {
    _focus.dispose();
    _menuScope.dispose();
    _cancelFocus.dispose();
    _open.dispose();
    _pending.dispose();
    super.dispose();
  }

  // Le clavier mène-t-il le parcours ? Il l'a fait quand le glyphe, ou une
  // entrée du portail, a le focus : un geste au pointeur ne le donne jamais
  // (à la souris, seul le portail lui-même le reçoit).
  bool get _byKeyboard =>
      _focus.hasPrimaryFocus ||
      (_menuScope.hasFocus && !_menuScope.hasPrimaryFocus);

  void _toggle() {
    if (_open.value) {
      _close();
    } else {
      _show();
    }
  }

  /// Ouvre le portail, ou y porte le focus quand son contenu change.
  void _show() {
    // Lu AVANT que l'entrée focalisée ne quitte l'arbre.
    final bool keyboard = _byKeyboard;
    if (!_open.value) {
      _portal.show();
      _open.value = true;
    }
    // Au doigt, le focus ne bouge pas : un champ en cours de saisie garde son
    // clavier virtuel.
    if (!keyboard &&
        FocusManager.instance.highlightMode == FocusHighlightMode.touch) {
      return;
    }
    // Après le cadre qui monte le contenu.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_open.value) return;
      // Une question destructrice ou coûteuse : « annuler » d'abord, pour
      // qu'une seconde pression d'Entrée ne lance rien.
      if (keyboard && _pending.value != null) {
        _cancelFocus.requestFocus();
        return;
      }
      // Le portail seul d'abord : Échap agit, rien n'est cerclé.
      _menuScope.requestFocus();
      if (!keyboard) return;
      // L'`autofocus` d'un rendu injecté s'applique dans la micro-tâche qui
      // suit ce cadre, et est abandonné si une entrée a déjà le focus : la
      // première n'est prise qu'à défaut, après elle.
      scheduleMicrotask(() {
        if (mounted && _open.value && _menuScope.focusedChild == null) {
          _menuScope.nextFocus();
        }
      });
    });
  }

  /// Ferme le portail. Le focus revient au glyphe quand le clavier menait le
  /// parcours, ou sur Échap ([restoreFocus]) ; sinon rien n'est déplacé.
  void _close({bool restoreFocus = false}) {
    final bool back = restoreFocus || _byKeyboard;
    _pendingActivation = false;
    _pending.value = null;
    if (_open.value) {
      _portal.hide();
      _open.value = false;
      if (back) _focus.requestFocus();
    }
  }

  void _dismiss() => _close(restoreFocus: true);

  /// Un verbe a été choisi. Destructeur ⇒ confirmation AVANT tout effet.
  Future<void> _select(ZChatArtifactAction action) async {
    if (!action.destructive) {
      _close();
      action.onSelected(widget.message);
      return;
    }
    final ZChatArtifactConfirm? ask = widget.confirm;
    if (ask == null) {
      // Confirmation EN PLACE : le socle ne dépend d'aucune surface stylée,
      // il ne peut pas pousser un dialogue — il transforme donc son menu.
      // Une seule question, même en activation `confirm` : la question
      // DESTRUCTRICE prime (elle porte le message du verbe), et
      // `_confirmActivation` route déjà les destructeurs ici sans poser la
      // sienne — deux confirmations empilées ne sont pas exprimables.
      _pendingActivation = false;
      _pending.value = action;
      // Verbe exécuté au clic (activation `direct`) : aucun menu n'est
      // ouvert quand la sélection arrive, le portail doit donc être monté
      // ICI pour que la question soit posée. Depuis un menu, il l'est déjà :
      // seul le focus suit la question.
      _show();
      return;
    }
    _close();
    final bool ok = await ask(
      context,
      ZChatArtifactConfirmRequest(
        message: widget.message,
        artifact: widget.spec,
        action: action,
      ),
    );
    if (!mounted || !ok) return;
    action.onSelected(widget.message);
  }

  /// Le toucher d'un artefact en activation `confirm` : la question, PUIS le
  /// verbe — jamais l'inverse, et jamais deux questions.
  Future<void> _confirmActivation(ZChatArtifactAction action) async {
    // Un verbe DESTRUCTEUR porte déjà sa propre question, plus spécifique
    // (message du verbe, chemin `confirm` de l'hôte compris) : la poser via
    // `_select` suffit — y superposer la question d'activation ferait payer
    // deux confirmations pour un seul effet. Même arbitrage pour un rappel
    // qui confirme EN AVAL (`confirmsDownstream` — chaîne déclarative : le
    // contrôleur pose la question des verbes destructeurs) : la question
    // aval est LA question.
    if (action.destructive || action.confirmsDownstream) {
      return _select(action);
    }
    final ZChatArtifactConfirm? ask = widget.confirm;
    if (ask == null) {
      // Même mécanisme que la confirmation destructrice : le portail en
      // place, jamais un second dialogue maison (le socle ne dépend d'aucune
      // surface stylée). Seuls le message et les libellés diffèrent.
      _pendingActivation = true;
      _pending.value = action;
      _show();
      return;
    }
    // L'hôte a fourni sa couture de confirmation : elle vaut pour la question
    // d'activation comme pour la destructrice — un seul dialogue d'hôte pour
    // tout ce que la barre demande de confirmer.
    final bool ok = await ask(
      context,
      ZChatArtifactConfirmRequest(
        message: widget.message,
        artifact: widget.spec,
        action: action,
      ),
    );
    if (!mounted || !ok) return;
    action.onSelected(widget.message);
  }

  void _confirmPending() {
    final ZChatArtifactAction? action = _pending.value;
    _close();
    if (action == null) return;
    action.onSelected(widget.message);
  }

  /// La surface contre laquelle tout contraste est mesuré. `null` ⇒ aucune
  /// teinte n'est peinte : une couleur dont on ne peut pas mesurer la
  /// lisibilité n'est pas un état lisible (repli **fermant**, AD-10).
  Color? _surface(BuildContext context) => ZcrudTheme.of(context).surfaceColor;

  /// La couleur ambiante du glyphe — celle d'un artefact absent.
  Color? _ambient(BuildContext context) =>
      IconTheme.of(context).color ?? DefaultTextStyle.of(context).style.color;

  /// Chaîne d'accent d'un artefact : paramètre de la spec > paramètre du
  /// skin > jeton de thème > référence.
  ///
  /// Les deux tables du milieu sont lues **par clé** : un accent déclaré pour
  /// une clé que la référence ne connaît pas est honoré malgré tout — c'est
  /// la seule façon qu'un hôte ait de teinter un artefact qu'il invente.
  Color? _accent() {
    final ZChatArtifactSpec spec = widget.spec;
    return spec.accent ??
        widget.style.capabilityAccents?[spec.key] ??
        widget.style.themeCapabilityAccents?[spec.key] ??
        widget.style.capability(spec.key)?.accent;
  }

  /// La teinte réellement peinte : la teinte déclarée, portée au plancher de
  /// contraste des composants graphiques. `null` ⇒ couleur ambiante.
  Color? _tint(BuildContext context, {required bool present}) {
    // L'ÉTAT, et rien d'autre : teinte si le contenu existe ou si une
    // génération est en cours, couleur ambiante sinon. Un canal découplant la
    // teinte de la présence a été publié puis RETIRÉ : l'observation qui le
    // demandait s'est révélée fausse (l'absence de pastille avait été prise
    // pour l'absence d'artefact), et la règle ci-dessus correspond au legacy.
    if (!present) return null;
    final Color? accent = _accent();
    final Color? surface = _surface(context);
    if (accent == null || surface == null) return null;
    return zReadableTintOn(accent, surface: surface);
  }

  /// L'état, en TEXTE : présence, occupation, compte. C'est le canal non
  /// chromatique — il existe même quand aucune teinte n'est peinte.
  String _stateValue(
    BuildContext context, {
    required bool present,
    required bool busy,
    required int? count,
  }) {
    final List<String> parts = <String>[
      zChatLabel(
        context,
        present ? kZChatLabelGenerated : kZChatLabelArtifactEmpty,
      ),
      if (busy) zChatLabel(context, kZChatLabelArtifactBusy),
      if (count != null)
        zChatCountLabel(context, kZChatLabelArtifactCount, count),
    ];
    return parts.join(', ');
  }

  String _actionLabel(BuildContext context, ZChatArtifactAction action) =>
      action.label ?? zChatLabel(context, action.labelKey!);

  @override
  Widget build(BuildContext context) {
    final ZChatArtifactSpec spec = widget.spec;
    final bool present = spec.isPresent(widget.message);
    final int? count = spec.countOf(widget.message);
    final bool busy = spec.isBusy(widget.message);
    final List<ZChatArtifactAction> actions = spec.visibleActions(
      widget.message,
      present: present,
    );
    final String value = _stateValue(
      context,
      present: present,
      busy: busy,
      count: count,
    );
    final Widget glyph = _glyph(
      context,
      present: present,
      busy: busy,
      count: count,
    );

    // Aucun verbe visible : l'entrée reste un INDICATEUR d'état, jamais un
    // bouton qui n'ouvrirait rien (invariant AD-4).
    if (actions.isEmpty) {
      return Semantics(
        label: spec.label,
        value: value,
        excludeSemantics: true,
        child: glyph,
      );
    }

    // Le verbe UNIQUE suit le mode d'activation DÉCLARÉ par la spec ; à
    // plusieurs verbes, le menu est la seule forme possible. Le défaut est le
    // menu — même à un seul élément : rien ne part d'un simple toucher tant
    // que l'hôte n'a pas déclaré `direct` ou `confirm`. En `direct` et
    // `confirm`, le portail reste monté — c'est lui qui porte les questions
    // en place — mais il ne s'ouvre jamais sur un menu, et l'entrée n'est
    // plus annoncée comme dépliable : un bouton qui agit, pas un bouton qui
    // ouvre.
    final ZChatArtifactAction? sole =
        actions.length == 1 && spec.activation != ZChatArtifactActivation.menu
        ? actions.single
        : null;
    final VoidCallback activate = sole == null
        ? _toggle
        : spec.activation == ZChatArtifactActivation.confirm
        ? () => unawaited(_confirmActivation(sole))
        : () => unawaited(_select(sole));
    return ValueListenableBuilder<bool>(
      valueListenable: _open,
      // Échap ferme le menu ouvert, depuis le glyphe comme depuis une entrée ;
      // menu fermé, rien n'est intercepté (un dialogue garde son Échap).
      builder: (BuildContext context, bool open, Widget? child) =>
          CallbackShortcuts(
            bindings: <ShortcutActivator, VoidCallback>{
              if (open)
                const SingleActivator(LogicalKeyboardKey.escape): _dismiss,
            },
            child: child!,
          ),
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (BuildContext context) =>
            _overlay(context, actions),
        child: CompositedTransformTarget(
          link: _link,
          child: _ZChatFocusTarget(
            focusNode: _focus,
            onActivate: activate,
            child: ValueListenableBuilder<bool>(
              valueListenable: _open,
              builder: (BuildContext context, bool open, Widget? child) =>
                  Semantics(
                    button: true,
                    expanded: sole == null ? open : null,
                    label: spec.label,
                    value: value,
                    excludeSemantics: true,
                    onTap: activate,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: activate,
                      child: child,
                    ),
                  ),
              // Le glyphe est passé en `child` : ouvrir le menu ne le
              // reconstruit pas (invariant AD-2).
              child: glyph,
            ),
          ),
        ),
      ),
    );
  }

  /// Le glyphe teinté : occupation animée si elle est déclarée, teinte d'état
  /// sinon.
  ///
  /// 🔴 Le cycle vit ICI, dans le bouton d'UN artefact : l'occupation ne peut
  /// pas déborder sur ses voisins. Et l'`AnimatedBuilder` de [ZColorCycle]
  /// étant sous ce `build`, l'animation ne reconstruit ni ce bouton, ni la
  /// rangée, ni la vue (invariant AD-2).
  Widget _icon(BuildContext context, Color? color) {
    final IconData? icon = widget.spec.icon;
    if (icon == null) {
      // Aucun glyphe déclaré : le libellé de l'hôte tient lieu de cible,
      // teinté par le même état. Rien n'est inventé à sa place.
      final TextStyle ambient = DefaultTextStyle.of(context).style;
      return Text(
        widget.spec.label,
        style: color == null ? ambient : ambient.copyWith(color: color),
      );
    }
    return Icon(
      icon,
      size: ZChatNotebookReference.perMessageActionIconSize,
      // L'ÉTAT, et rien d'autre : teinte si le contenu existe ou si une
      // génération est en cours, couleur ambiante sinon (cf. `_tint`).
      color: color,
    );
  }

  /// Le glyphe et sa pastille — la cible tactile, jamais la seule icône.
  Widget _glyph(
    BuildContext context, {
    required bool present,
    required bool busy,
    required int? count,
  }) {
    final Color? tint = _tint(context, present: present);
    final Color? surface = _surface(context);
    // Aucune surface ⇒ aucune teinte mesurable, donc aucune teinte peinte —
    // la même règle FERMANTE que `_tint` (AD-10). L'annonce, elle, reste.
    final List<Color> palette = surface == null
        ? const <Color>[]
        : widget.style.busyPalette;
    // 🔴 ADDITIF STRICT : sans lecture d'occupation DÉCLARÉE, l'arbre est
    // exactement celui d'avant — pas de cycle, donc pas de contrôleur.
    // Profil de référence NEUTRE et aucune séquence déclarée : la palette
    // résolue est vide, et c'est le socle qui dit quoi peindre — une teinte
    // ambiante unique, donc aucune animation. Le tempo devient celui du socle,
    // ce qui est sans effet : une palette d'une seule teinte n'arme aucun
    // contrôleur.
    final bool neutralBusy = surface != null &&
        palette.isEmpty &&
        widget.style.neutralAccent != null;
    final Widget glyph = widget.spec.busy == null
        ? _icon(context, tint)
        : neutralBusy
        ? ZColorCycle.busy(
            context,
            active: busy,
            idle: tint,
            surface: surface,
            builder: (BuildContext context, Color? color, Widget? _) =>
                _icon(context, color),
          )
        : ZColorCycle(
            palette: palette,
            period: ZChatNotebookReference.busyCycleDuration,
            active: busy,
            // L'animation PRIME sur la teinte d'état, et la teinte d'état
            // revient dès que l'occupation retombe.
            idle: tint,
            surface: surface,
            builder: (BuildContext context, Color? color, Widget? _) =>
                _icon(context, color),
          );
    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: kZChatMinTapTarget,
        minHeight: kZChatMinTapTarget,
      ),
      child: Stack(
        alignment: AlignmentDirectional.center,
        children: <Widget>[
          glyph,
          if (count != null)
            PositionedDirectional(
              top: ZChatNotebookReference.perMessageActionBadgeTopInset,
              end: ZChatNotebookReference.perMessageActionBadgeEndInset,
              // 🔴 Le badge ENTIER est transparent au geste — pas seulement
              // son texte : c'est le badge assemblé qui absorbait le tap.
              child: IgnorePointer(
                child: ExcludeSemantics(child: _badge(context, count)),
              ),
            ),
        ],
      ),
    );
  }

  /// La pastille de compte. Son fond **et** son libellé sont des **rôles**,
  /// jamais des valeurs de référence : la référence a explicitement REFUSÉ de
  /// porter ces couleurs, dérivables d'un `ColorScheme`.
  ///
  /// 🔴 **Le libellé n'est JAMAIS la couleur de surface.** Fond et premier
  /// plan sont deux rôles **appariés** : quand le fond vient du rôle
  /// d'erreur, le libellé vient du rôle *premier plan d'erreur*
  /// (`ZcrudTheme.onErrorColor`) — celui que le thème alimente depuis le
  /// même `ColorScheme` que le fond.
  ///
  /// Non résolu, le libellé retombe sur la chaîne appariée d'origine —
  /// `errorColor`, puis la couleur ambiante du texte, puis la surface : le
  /// fond au premier terme disponible, le libellé au **terme suivant**.
  ///
  /// Le plancher de contraste du texte (4,5:1, mesuré contre le fond de la
  /// pastille) reste appliqué **en garde-fou** : il corrige un couple que le
  /// thème de l'hôte rendrait illisible, il ne choisit pas la couleur.
  Widget _badge(BuildContext context, int count) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final Color? surface = _surface(context);
    // Un rôle, jamais un littéral. Aucune couleur résolvable ⇒ aucune
    // décoration : le compte reste lisible, il ne devient pas invisible sur
    // un fond inventé (repli fermant, AD-10).
    final Color? errorRole = theme.errorColor;
    final Color? ambient = _ambient(context);
    final Color? background = errorRole ?? ambient ?? surface;
    // Le TERME SUIVANT de la même chaîne. Le défaut corrigé ici était de
    // partir de `surface` quel que soit le fond : en thème sombre la surface
    // (#121212 chez l'hôte) tient déjà le plancher contre un rouge saturé,
    // donc elle était peinte telle quelle — du noir sur une pastille
    // d'alerte, correct à la mesure et faux à l'usage.
    //
    // Quand le fond ne vient PAS du rôle d'erreur, l'appariement est le même,
    // d'un cran plus bas : fond ambiant ⇒ libellé sur la surface ; fond
    // surface ⇒ plus aucun terme, on repart du fond lui-même et c'est le
    // plancher qui écarte les deux (repli TOTAL, AD-10).
    // Le rôle DÉDIÉ d'abord — « ce qui se pose sur la couleur d'erreur » —,
    // puis l'ancienne chaîne appariée en repli : un thème qui ne porte pas ce
    // rôle rend exactement ce qu'il rendait.
    final Color? onErrorRole = theme.onErrorColor;
    final Color? paired = errorRole != null
        ? (onErrorRole ?? ambient ?? surface)
        : (ambient != null ? surface : null);
    final TextStyle base = DefaultTextStyle.of(context).style;
    // Le libellé d'une pastille est du TEXTE : plancher 4.5, mesuré contre le
    // fond de la pastille, jamais contre la page.
    final Color? foreground = background == null
        ? null
        : zReadableTintOn(
            paired ?? background,
            surface: background,
            minContrast: kZTextMinContrast,
          );
    final double diameter =
        ZChatNotebookReference.perMessageActionBadgeRadius * 2;
    final Widget body = ConstrainedBox(
      constraints: BoxConstraints(minWidth: diameter, minHeight: diameter),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          '$count',
          textAlign: TextAlign.center,
          style: base.copyWith(
            fontSize: ZChatNotebookReference.perMessageActionBadgeFontSize,
            color: foreground,
          ),
        ),
      ),
    );
    if (background == null) return body;
    return DecoratedBox(
      decoration: BoxDecoration(color: background, shape: BoxShape.circle),
      child: body,
    );
  }

  /// Le portail : toile de fermeture + menu ancré sur le bouton.
  Widget _overlay(BuildContext context, List<ZChatArtifactAction> actions) {
    final TextDirection direction = Directionality.of(context);
    final Widget content = FocusScope(
      node: _menuScope,
      child: ValueListenableBuilder<ZChatArtifactAction?>(
        valueListenable: _pending,
        builder:
            (BuildContext context, ZChatArtifactAction? pending, Widget? _) =>
                pending == null
                ? _menu(context, actions)
                : _confirmation(context, pending),
      ),
    );
    // Les deux ancrages FIXES restent un pur jeu d'ancres sur le suiveur —
    // `below` est, à l'octet, l'ancrage historique. Le mode adaptatif seul
    // mesure la place ; il reste sur le même suiveur (le menu suit le glyphe
    // sans reconstruire), avec une boîte assez haute pour porter les deux
    // côtés — un enfant posé HORS de la boîte de son suiveur se peindrait
    // mais ne recevrait aucun toucher.
    final Widget? follower = switch (widget.menuAnchor) {
      ZChatArtifactMenuAnchor.below => CompositedTransformFollower(
        link: _link,
        targetAnchor: AlignmentDirectional.bottomStart.resolve(direction),
        followerAnchor: AlignmentDirectional.topStart.resolve(direction),
        child: Align(
          alignment: AlignmentDirectional.topStart.resolve(direction),
          child: content,
        ),
      ),
      ZChatArtifactMenuAnchor.above => CompositedTransformFollower(
        link: _link,
        targetAnchor: AlignmentDirectional.topStart.resolve(direction),
        followerAnchor: AlignmentDirectional.bottomStart.resolve(direction),
        child: Align(
          alignment: AlignmentDirectional.bottomStart.resolve(direction),
          child: content,
        ),
      ),
      // La boîte du mode adaptatif est dimensionnée par le `Positioned`
      // lui-même : un `OverflowBox` garderait une boîte propre d'une hauteur
      // d'overlay, et `RenderBox.hitTest` refuse tout toucher hors de sa
      // boîte — le menu ouvert vers le bas se peignait sans recevoir de tap.
      ZChatArtifactMenuAnchor.adaptive => null,
    };
    if (follower != null) return _portalStack(Positioned.fill(child: follower));
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final Size overlay = constraints.biggest;
        return _portalStack(
          Positioned(
            left: 0,
            top: 0,
            width: overlay.width,
            height: overlay.height * 2,
            child: _adaptiveFollower(overlay, direction, content),
          ),
        );
      },
    );
  }

  /// La toile de fermeture, puis le suiveur positionné.
  Widget _portalStack(Widget positionedFollower) => Stack(
    children: <Widget>[
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _close,
          child: const ExcludeSemantics(child: SizedBox.expand()),
        ),
      ),
      positionedFollower,
    ],
  );

  /// Le suiveur du mode adaptatif : une boîte de **deux** hauteurs d'overlay
  /// dont le milieu est posé sur le bord haut du glyphe, et dans laquelle le
  /// délégué place le menu au-dessus ou en dessous selon la place mesurée.
  Widget _adaptiveFollower(
    Size overlay,
    TextDirection direction,
    Widget content,
  ) {
    final _ZChatMenuRoom room = _measureRoom(overlay);
    final Alignment start = AlignmentDirectional.topStart.resolve(direction);
    return CompositedTransformFollower(
      link: _link,
      targetAnchor: start,
      followerAnchor: start,
      offset: Offset(0, -overlay.height),
      child: CustomSingleChildLayout(
        delegate: _ZChatMenuLayout(room: room, direction: direction),
        child: content,
      ),
    );
  }

  /// Mesure, dans le repère de l'overlay, la place libre au-dessus et en
  /// dessous du glyphe.
  ///
  /// Le borne est le **viewport défilable** le plus proche (la liste des
  /// messages), intersecté avec l'overlay — pas l'overlay seul : la rangée
  /// d'artefacts est en bas de la carte, et le composer suit la liste. Un
  /// menu mesuré contre la fenêtre entière se croirait à l'aise et viendrait
  /// recouvrir la saisie ; c'est précisément le défaut à corriger. Sans
  /// ancêtre défilable (rangée montée seule), l'overlay borne.
  _ZChatMenuRoom _measureRoom(Size overlay) {
    final RenderObject? target = context.findRenderObject();
    final RenderObject? overlayBox = Overlay.maybeOf(
      context,
    )?.context.findRenderObject();
    final Rect window = Offset.zero & overlay;
    if (target is! RenderBox ||
        overlayBox is! RenderBox ||
        !target.hasSize ||
        !overlayBox.hasSize) {
      // Rien de mesurable (première disposition) : on ouvre vers le bas, le
      // comportement historique, plutôt que de lever (AD-10).
      return const _ZChatMenuRoom(targetHeight: 0, above: 0, below: 1);
    }
    final Rect anchor = MatrixUtils.transformRect(
      target.getTransformTo(overlayBox),
      Offset.zero & target.size,
    );
    Rect bounds = window;
    final RenderObject? viewport = Scrollable.maybeOf(
      context,
      axis: Axis.vertical,
    )?.context.findRenderObject();
    if (viewport is RenderBox && viewport.hasSize) {
      bounds = window.intersect(
        MatrixUtils.transformRect(
          viewport.getTransformTo(overlayBox),
          Offset.zero & viewport.size,
        ),
      );
    }
    return _ZChatMenuRoom(
      targetHeight: anchor.height,
      above: anchor.top - bounds.top,
      below: bounds.bottom - anchor.bottom,
    );
  }

  /// Le menu : **exactement** les verbes dont la condition tient, dans
  /// l'ordre déclaré par l'hôte — et leur présentation, injectée ou par
  /// défaut.
  ///
  /// La sélection reste ici, quelle que soit la présentation : c'est le socle
  /// qui filtre les verbes et qui pose la question avant un effet destructeur.
  Widget _menu(BuildContext context, List<ZChatArtifactAction> actions) {
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: widget.spec.label,
      child: _menuContent(context, actions),
    );
  }

  /// La présentation de l'hôte si elle est fournie ET qu'elle rend, celle du
  /// socle sinon.
  Widget _menuContent(BuildContext context, List<ZChatArtifactAction> actions) {
    final ZChatArtifactMenuBuilder? host = widget.menuBuilder;
    if (host == null) return _defaultMenu(context, actions);
    try {
      return host(
        context,
        actions,
        // MÊME chemin de sortie que le défaut : ni double invocation, ni
        // confirmation contournée, ni menu resté ouvert.
        (ZChatArtifactAction action) => unawaited(_select(action)),
      );
    } on Object catch (error, stack) {
      // Un seam d'hôte qui lève ne fait pas tomber l'écran (AD-10) : le menu
      // du socle prend le relais, l'exception reste observable.
      zChatReportSeamFailure(
        error: error,
        stack: stack,
        seam: kZChatSeamArtifactMenu,
      );
      return _defaultMenu(context, actions);
    }
  }

  /// Le menu du socle : une **grille** bornée, `menuCrossAxisCount` colonnes.
  ///
  /// La largeur est fixée à deux fois le plancher tactile par colonne — la
  /// même mesure que la grille d'actions par item : sans elle, la grille n'a
  /// aucune contrainte transversale dans le portail et ne peut pas se
  /// dimensionner.
  Widget _defaultMenu(BuildContext context, List<ZChatArtifactAction> actions) {
    // Borné : cf. l'assertion du constructeur — jamais de `RangeError` chez un
    // hôte en release.
    final int columns = widget.menuCrossAxisCount < 1
        ? 1
        : widget.menuCrossAxisCount;
    return SizedBox(
      width: columns * kZChatMinTapTarget * 2,
      child: GridView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: columns,
          mainAxisExtent: kZChatMinTapTarget * 2,
        ),
        itemCount: actions.length,
        itemBuilder: (BuildContext context, int index) =>
            _menuItem(context, actions[index]),
      ),
    );
  }

  /// Une cellule de la grille : glyphe au-dessus du libellé, cible pleine
  /// cellule (donc ≥ 48 dp dans les deux axes).
  Widget _menuItem(BuildContext context, ZChatArtifactAction action) {
    final String resolved = _actionLabel(context, action);
    return _tappableTile(
      context,
      label: resolved,
      icon: action.icon,
      accent: action.accent,
      onTap: () => unawaited(_select(action)),
    );
  }

  /// Une cellule tapable de la grille — même contrat que [_tappableRow]
  /// (cible ≥ 48 dp, teinte portée au plancher de contraste du TEXTE, aucun
  /// mot codé en dur), disposée verticalement.
  ///
  /// Le libellé est borné à une ligne : une grille borne la hauteur de ses
  /// cellules, et le nœud sémantique porte de toute façon la chaîne entière.
  Widget _tappableTile(
    BuildContext context, {
    required String label,
    required IconData? icon,
    required Color? accent,
    required VoidCallback onTap,
  }) {
    final Color? tint = _readableAccent(context, accent);
    final TextStyle base = DefaultTextStyle.of(context).style;
    return _ZChatFocusTarget(
      onActivate: onTap,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              if (icon != null) ...<Widget>[
                ExcludeSemantics(
                  child: Icon(
                    icon,
                    size: ZChatNotebookReference.perMessageActionIconSize,
                    color: tint,
                  ),
                ),
                SizedBox(height: ZcrudTheme.of(context).gapS),
              ],
              Flexible(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tint == null ? base : base.copyWith(color: tint),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// La teinte d'un verbe, portée au plancher de contraste du TEXTE. `null`
  /// (accent absent, ou surface non mesurable) ⇒ couleur ambiante.
  Color? _readableAccent(BuildContext context, Color? accent) {
    final Color? surface = _surface(context);
    if (accent == null || surface == null) return null;
    return zReadableTintOn(
      accent,
      surface: surface,
      minContrast: kZTextMinContrast,
    );
  }

  /// La confirmation **en place** d'un verbe destructeur : la question de
  /// l'hôte (ou celle du socle), puis deux verbes. Le rappel de l'hôte n'est
  /// appelé que par « confirmer » : une suppression qui partirait sans question
  /// n'est pas exprimable ici.
  Widget _confirmation(BuildContext context, ZChatArtifactAction action) {
    // Deux saveurs pour un même portail : la question DESTRUCTRICE (message
    // du verbe) et la question d'ACTIVATION (message et libellés de la spec).
    // Chaque texte retombe sur le libellé localisé du socle.
    final bool activation = _pendingActivation;
    final ZChatArtifactSpec spec = widget.spec;
    final String question = activation
        ? spec.activationPrompt ??
              zChatLabel(context, kZChatLabelArtifactActivatePrompt)
        : action.confirmMessage ??
              zChatLabel(context, kZChatLabelArtifactConfirmPrompt);
    final String confirmLabel =
        (activation ? spec.activationConfirmLabel : null) ??
        zChatLabel(context, kZChatLabelArtifactConfirm);
    final String cancelLabel =
        (activation ? spec.activationCancelLabel : null) ??
        zChatLabel(context, kZChatLabelArtifactCancel);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: _actionLabel(context, action),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(question, textAlign: TextAlign.start),
          _tappableRow(
            context,
            label: confirmLabel,
            icon: null,
            accent: action.accent,
            onTap: _confirmPending,
          ),
          _tappableRow(
            context,
            label: cancelLabel,
            icon: null,
            accent: null,
            onTap: _close,
            focusNode: _cancelFocus,
          ),
        ],
      ),
    );
  }

  /// Une ligne tapable du portail — cible ≥ 48 dp, teinte portée au plancher
  /// de contraste du TEXTE, et jamais un mot codé en dur.
  Widget _tappableRow(
    BuildContext context, {
    required String label,
    required IconData? icon,
    required Color? accent,
    required VoidCallback onTap,
    FocusNode? focusNode,
  }) {
    final Color? tint = _readableAccent(context, accent);
    final TextStyle base = DefaultTextStyle.of(context).style;
    return _ZChatFocusTarget(
      focusNode: focusNode,
      onActivate: onTap,
      child: Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onTap,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minWidth: kZChatMinTapTarget,
              minHeight: kZChatMinTapTarget,
            ),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: 1,
              heightFactor: 1,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    ExcludeSemantics(
                      child: Icon(
                        icon,
                        size: ZChatNotebookReference.perMessageActionIconSize,
                        color: tint,
                      ),
                    ),
                    SizedBox(width: ZcrudTheme.of(context).gapS),
                  ],
                  Text(
                    label,
                    textAlign: TextAlign.start,
                    style: tint == null ? base : base.copyWith(color: tint),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Cible clavier d'une commande de la barre : atteinte par Tab, activée par
/// Entrée ou Espace, cerclée quand le clavier s'y pose. Au pointeur, elle ne
/// prend pas le focus et ne peint rien.
class _ZChatFocusTarget extends StatefulWidget {
  const _ZChatFocusTarget({
    required this.onActivate,
    required this.child,
    this.focusNode,
  });

  final VoidCallback onActivate;
  final Widget child;
  final FocusNode? focusNode;

  @override
  State<_ZChatFocusTarget> createState() => _ZChatFocusTargetState();
}

class _ZChatFocusTargetState extends State<_ZChatFocusTarget> {
  final ValueNotifier<bool> _highlight = ValueNotifier<bool>(false);

  /// Entrée et Espace ; sur le web, Entrée passe par `ButtonActivateIntent`.
  late final Map<Type, Action<Intent>> _actions = <Type, Action<Intent>>{
    ActivateIntent: CallbackAction<ActivateIntent>(
      onInvoke: (ActivateIntent intent) {
        widget.onActivate();
        return null;
      },
    ),
    ButtonActivateIntent: CallbackAction<ButtonActivateIntent>(
      onInvoke: (ButtonActivateIntent intent) {
        widget.onActivate();
        return null;
      },
    ),
  };

  @override
  void dispose() {
    _highlight.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final _ZChatFocusRing ring = _ZChatFocusRing(
      color: theme.focusColorOf(context),
      width: theme.inputFocusedBorderWidth,
      radius: theme.radiusS,
    );
    return FocusableActionDetector(
      focusNode: widget.focusNode,
      onShowFocusHighlight: (bool on) => _highlight.value = on,
      actions: _actions,
      child: ValueListenableBuilder<bool>(
        valueListenable: _highlight,
        // Toujours présent : poser l'anneau ne recrée pas le sous-arbre (une
        // animation d'occupation continue).
        builder: (BuildContext context, bool on, Widget? child) =>
            CustomPaint(foregroundPainter: on ? ring : null, child: child),
        child: widget.child,
      ),
    );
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

/// La place mesurée autour du glyphe, en dp, dans le repère de l'overlay.
@immutable
class _ZChatMenuRoom {
  const _ZChatMenuRoom({
    required this.targetHeight,
    required this.above,
    required this.below,
  });

  final double targetHeight;
  final double above;
  final double below;

  @override
  bool operator ==(Object other) =>
      other is _ZChatMenuRoom &&
      other.targetHeight == targetHeight &&
      other.above == above &&
      other.below == below;

  @override
  int get hashCode => Object.hash(targetHeight, above, below);
}

/// Place le menu dans la boîte du suiveur adaptatif.
///
/// Le repère : la boîte fait deux hauteurs d'overlay, son milieu vertical est
/// le bord HAUT du glyphe. Vers le bas, le menu part du bas du glyphe ; vers
/// le haut, son bas touche le haut du glyphe — il ne recouvre jamais l'ancre.
class _ZChatMenuLayout extends SingleChildLayoutDelegate {
  const _ZChatMenuLayout({required this.room, required this.direction});

  final _ZChatMenuRoom room;
  final TextDirection direction;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      // Le menu est mesuré à sa taille NATURELLE, jamais écrasé dans la place
      // restante : la grille du socle ne défile pas, et la borner la rendrait
      // partiellement inatteignable. Quand la place manque des deux côtés, le
      // côté le plus vaste est choisi et le menu y déborde — comme il
      // débordait toujours avant.
      BoxConstraints.loose(constraints.biggest);

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final double top = size.height / 2;
    final bool fitsBelow = childSize.height <= room.below;
    final bool fitsAbove = childSize.height <= room.above;
    // La même règle que les menus Material : d'abord la place demandée
    // (le bas), puis l'autre côté, puis le côté le plus vaste.
    final bool openBelow =
        fitsBelow || (!fitsAbove && room.below >= room.above);
    final double dy = openBelow
        ? top + room.targetHeight
        : top - childSize.height;
    // Le bord de DÉPART du menu sur le bord de départ du glyphe : à gauche en
    // LTR, à droite en RTL (AD-13) — la boîte a la largeur de l'overlay et sa
    // fin est posée sur la fin du glyphe en RTL.
    final double dx = direction == TextDirection.ltr
        ? 0
        : size.width - childSize.width;
    return Offset(dx, dy);
  }

  @override
  bool shouldRelayout(_ZChatMenuLayout oldDelegate) =>
      oldDelegate.room != room || oldDelegate.direction != direction;
}
