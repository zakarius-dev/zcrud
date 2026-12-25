/// `ZFieldWidget` — **dispatcher de champ par type** + hôte scellé sur sa
/// tranche (invariant AD-2). Rend un contrôle **spécifique par famille**
/// (texte/nombre/date/booléen/select/relation), sans jamais élargir la
/// frontière de rebuild.
///
/// L'hôte générique scellé sur sa tranche (`ZFieldListenableBuilder`) porte la
/// place stable, le contrôleur/focus/validateur `late final` et la sync
/// guardée hors focus. Cette machinerie est **réutilisée INTÉGRALEMENT** (helper
/// de slice, `ZValidatorCompiler`, garde de sync) ; seul le **sous-arbre
/// interne** choisi par [familyOf] varie selon le type de champ.
///
/// INVARIANTS (NON-NÉGOCIABLES) :
/// - **Frontière de rebuild = la tranche** (invariant AD-2) : le rendu vit sous
///   [ZFieldListenableBuilder] ; seul le changement de la tranche `name`
///   reconstruit ce sous-arbre. Le dispatch choisit UNIQUEMENT le contrôle
///   interne rendu, jamais la frontière.
/// - **Contrôleur de texte alloué UNIQUEMENT pour les familles clavier** (texte
///   & nombre — [familyUsesTextController]) : créé 1× en [State.initState],
///   `dispose`, jamais recréé ni ré-injecté dans la voie de frappe. Sync guardée
///   hors focus. Les familles non-clavier (date/booléen/select/relation)
///   lisent `value` et écrivent via `controller.setValue` (aucun contrôleur).
/// - **Dispatch exhaustif** : la classification `EditionFieldType → EditionFamily`
///   est un `switch` **exhaustif SANS `default:`** ([familyOf]). `hidden` →
///   `SizedBox.shrink()` ; tout type « ailleurs » → [ZUnsupportedFieldWidget]
///   (repli contrôlé, jamais une exception).
/// - **Place stable** : l'assembleur ([DynamicEdition]) enveloppe la sortie dans
///   `KeyedSubtree(key: ValueKey(field.name))` — non contournable.
/// - **Mode de présentation par le CONTEXTE** : consultation ou saisie se lit
///   dans [ZReadModeScope] (posé par la surface) quand le paramètre `readMode`
///   n'est pas donné. Un champ monté par un builder de remplacement, dans une
///   étape ou au fond d'une sous-liste, obtient donc le bon rendu sans que
///   personne ait à recopier le drapeau.
/// - **Saisie en attente** : un champ peut afficher un texte que sa tranche ne
///   contient pas encore ([ZPendingInput]). Le dispatcher relaie ce signal au
///   contrôleur, garde le champ monté tant qu'il dure (même défilé hors de
///   l'écran) et le retire au démontage. Une saisie qui ne peut pas être écrite
///   porte son message, affiché ici comme une erreur de validation.
///
/// Aucun gestionnaire d'état (invariant AD-15) : primitives Flutter uniquement.
library;

import 'package:material_ui/material_ui.dart';

import '../../domain/edition/edition_field_type.dart';
import '../../domain/edition/z_date_range.dart';
import '../../domain/edition/z_derivation.dart';
import '../../domain/edition/z_field_choice.dart';
import '../../domain/edition/z_field_config.dart';
import '../../domain/edition/z_field_size.dart';
import '../../domain/edition/z_field_spec.dart';
import '../../domain/edition/z_sub_list_config.dart';
import '../l10n/z_localizations.dart';
import '../theme/z_theme.dart';
import '../z_field_listenable_builder.dart';
import '../z_form_controller.dart';
import '../z_pending_input.dart';
import '../z_run_outside_build.dart';
import '../zcrud_scope.dart';
import 'edition_field_family.dart';
import 'families/z_app_file_field_widget.dart';
// Ornements déclaratifs, label enrichi, fiche de lecture.
import 'families/z_boolean_field_widget.dart';
import 'families/z_color_field_widget.dart';
import 'families/z_color_multi_field_widget.dart';
import 'families/z_date_field_widget.dart';
import 'families/z_date_range_field_widget.dart';
import 'families/z_dynamic_item_field_widget.dart';
import 'families/z_free_widget_field_widget.dart';
import 'families/z_number_field_widget.dart';
import 'families/z_rating_field_widget.dart';
import 'families/z_relation_field_widget.dart';
import 'families/z_row_chips_field_widget.dart';
import 'families/z_select_field_widget.dart';
import 'families/z_signature_field_widget.dart';
import 'families/z_slider_field_widget.dart';
import 'families/z_sub_list_field_widget.dart';
import 'families/z_tags_field_widget.dart';
import 'families/z_text_field_widget.dart';
import 'families/z_unsupported_field_widget.dart';
import 'z_cross_field_validator.dart';
import 'z_field_adornment_view.dart';
import 'z_field_label.dart';
import 'z_large_field_card.dart';
import 'z_read_mode_scope.dart';
import 'z_read_only_field_card.dart';
import 'z_read_only_value.dart';
import 'z_select_choices_resolver.dart';
import 'z_value_emptiness.dart';
import 'z_widget_registry.dart';

/// Dispatcher de champ par type + hôte scellé sur la tranche `field.name`.
///
/// L'assembleur [DynamicEdition] pose la place stable (`KeyedSubtree` /
/// `ValueKey(field.name)`) ; ce widget ne la pose pas lui-même.
class ZFieldWidget extends StatefulWidget {
  /// Construit le champ pour [field], lié à la tranche `field.name` du
  /// [controller].
  const ZFieldWidget({
    required this.controller,
    required this.field,
    this.autovalidateMode,
    this.readMode,
    this.onInit,
    this.onBuild,
    super.key,
  });

  /// Contrôleur détenant la tranche du champ (créé/possédé par l'hôte).
  final ZFormController controller;

  /// Spécification `const` du champ rendu (`name`/`type`/`label`/…).
  final ZFieldSpec field;

  /// Mode d'autovalidation transmis aux familles clavier (texte/nombre) —
  /// **additif**. `null` (défaut) ⇒ `onUserInteraction` (comportement
  /// inchangé). Le stepper le force à `always` pour **révéler** les
  /// erreurs des champs invalides d'une étape à une transition bloquée, SANS
  /// jamais introduire un `Form`/`FormBuilder` global (invariant AD-2).
  final AutovalidateMode? autovalidateMode;

  /// **Mode de présentation** de ce champ — signal DISTINCT de
  /// `ZFieldSpec.readOnly` (qui dit « ce champ-ci n'est pas modifiable », jamais
  /// comment le présenter).
  ///
  /// `true` et famille « fiche-able » ([zReadModeCardable]) ⇒ le champ est rendu
  /// en **fiche de consultation** ([ZReadOnlyFieldCard]) : libellé au-dessus de
  /// la valeur, ni bordure, ni libellé flottant, ni ornement. Les familles non
  /// fiche-ables (sous-liste, item dynamique, signature, fichier…) conservent
  /// leur rendu `readOnly` existant.
  ///
  /// **`null` (défaut) ⇒ le mode de la surface environnante** ([ZReadModeScope],
  /// posé par `DynamicEdition`/`ZStepperEdition` d'après leur `readOnly`) ;
  /// `false` hors de toute surface. Le passer explicitement **prime** sur cette
  /// surface, dans les deux sens : `false` force la saisie au milieu d'une
  /// fiche, `true` force la fiche au milieu d'un formulaire.
  ///
  /// **Un champ déclaré `ZFieldSpec.readOnly` est présenté en fiche même dans
  /// une surface éditable** (famille fiche-able) : il n'est pas modifiable, il
  /// ne se présente donc pas comme modifiable. Ce déclencheur-là ne se
  /// désarme pas en passant `false` ici — une surface éditable passe déjà ce
  /// `false` à tous ses champs : c'est `ZcrudScope.readOnlyFieldsAsCards:
  /// false` qui rétablit le rendu de saisie verrouillé (application entière,
  /// ou sous-arbre si le scope y est re-posé).
  ///
  /// Le mode est arrêté au **montage** du champ (une fiche n'alloue ni
  /// contrôleur de texte ni clavier) : le faire changer suppose de remonter le
  /// champ, ce que fait l'écran assemblé en keyant la place sur le mode.
  final bool? readMode;

  /// Hook d'instrumentation : appelé UNE FOIS en [State.initState] (preuve
  /// « State/contrôleur non recréés » via compteur == 1, invariant AD-2).
  @visibleForTesting
  final VoidCallback? onInit;

  /// Hook d'instrumentation : appelé à chaque (re)build de la tranche (compteur
  /// de build par champ, invariant AD-2).
  @visibleForTesting
  final VoidCallback? onBuild;

  @override
  State<ZFieldWidget> createState() => _ZFieldWidgetState();
}

class _ZFieldWidgetState extends State<ZFieldWidget>
    with AutomaticKeepAliveClientMixin<ZFieldWidget> {
  /// Famille de rendu résolue UNE FOIS (le `type` d'un champ ne change pas).
  late final EditionFamily _family;

  /// `true` si ce champ est rendu en **fiche de lecture** : mode de
  /// présentation effectif (surface en consultation OU champ déclaré
  /// `readOnly`) ET famille fiche-able. Aucun contrôleur de texte n'est alloué
  /// dans ce cas (pas de clavier — invariant AD-2). Résolu UNE FOIS, au
  /// montage : une lecture seule qui survient PENDANT la saisie (dérivation
  /// `ZDerivation.readOnly`) verrouille le champ sans changer sa forme, et ne
  /// lui fait donc perdre ni sa valeur ni son focus.
  late final bool _readModeCard;

  /// Masquage courant d'un champ `password` (œil afficher/masquer). Toujours
  /// masqué au montage ; l'état ne survit PAS au démontage du champ (un
  /// formulaire ré-ouvert repart masqué).
  bool _obscured = true;

  void _toggleObscure() => setState(() => _obscured = !_obscured);

  /// `TextEditingController` interne — alloué UNIQUEMENT pour les familles
  /// clavier (texte/nombre). Créé 1×, jamais recréé (invariant AD-2) ; sa
  /// valeur n'est écrite que par la sync guardée hors focus (jamais dans la
  /// voie de frappe).
  TextEditingController? _text;

  /// `FocusNode` **stable** — alloué pour les familles clavier (oracle de la
  /// sync guardée).
  FocusNode? _focus;

  /// Validateur **mémoïsé** — compilé 1× depuis `field.validators` : champ-local
  /// **+** inter-champs (closures capturant le controller). Identité
  /// stable ; `null` si aucun. Compilé pour **TOUTES** les familles afin que
  /// les non-texte puissent révéler leur message.
  FormFieldValidator<String>? _validator;

  /// Tranches des champs **référencés** par un validateur inter-champs (`refKey`)
  /// — abonnement CIBLÉ : un changement de la valeur référencée re-évalue
  /// CE champ, sans jamais passer par le `notifyListeners()` global (invariant
  /// AD-2).
  final List<Listenable> _refListenables = <Listenable>[];

  /// Listenable fusionné observé PAR-DESSUS la tranche du champ : canal de
  /// révélation ([controller.reveal]), message de la saisie qui ne peut pas être
  /// écrite ([_inputError]) et tranches référencées ([_refListenables]).
  /// Ne change QUE sur une soumission (révélation), quand la saisie devient
  /// illisible ou cesse de l'être, ou sur un changement de champ référencé —
  /// jamais à chaque frappe, dans CE champ ou un champ tiers (invariant AD-2).
  late final Listenable _revealAndRefs;

  /// Tranches VOISINES qu'un widget hôte (champ `widget`/`custom`/`boolean`
  /// servi par le registre, ou ornement `.widget`) a **réellement lues** via
  /// `ZFieldWidgetContext.valueOf` — découvertes par un `valueOf` TRAÇANT
  /// (même mécanique que l'abonnement aux tranches d'un `choicesResolver`).
  ///
  /// Invariant AD-2 : l'abonnement se limite aux noms lus. Une tranche que le
  /// widget hôte ne lit jamais ne provoque aucun rebuild de ce champ, et aucun
  /// abonnement n'est pris tant qu'aucune lecture n'a eu lieu (un champ sans
  /// widget hôte est donc strictement inchangé).
  final Map<String, VoidCallback> _readWatchers = <String, VoidCallback>{};

  /// `valueOf` **traçant** remis aux widgets hôtes et aux ornements `.widget`
  /// rendus SOUS le builder de tranche.
  ///
  /// La tranche propre du champ y est déjà la frontière de rebuild : la lire
  /// ne prend donc aucun abonnement supplémentaire (aucun doublon dans la voie
  /// de frappe). Toute autre tranche lue est abonnée à la PREMIÈRE lecture.
  Object? _tracedValueOf(String name) =>
      _traceRead(name, ownSliceCovered: true);

  /// `valueOf` **traçant** des ornements HISSÉS hors du builder de tranche
  /// (slots `leading`/`suffix` de la Card d'un champ `large`).
  ///
  /// Ceux-là ne bénéficient pas de la frontière de tranche : la tranche ornée
  /// est donc abonnée elle aussi, faute de quoi l'ornement afficherait une
  /// valeur figée.
  Object? _hoistedValueOf(String name) =>
      _traceRead(name, ownSliceCovered: false);

  /// Dernière saisie en attente signalée par le contrôle monté, `null` si
  /// aucune.
  ZPendingInput? _pendingInput;

  /// Message de [_pendingInput] si elle ne peut pas être écrite.
  final ValueNotifier<String?> _inputError = ValueNotifier<String?>(null);

  /// Place stable du contrôle : son état survit à l'apparition et à la
  /// disparition du message d'erreur, qui le changent de parent ([_wrapError]).
  final GlobalKey _controlKey = GlobalKey();

  /// Une liste paresseuse démonte ce qui sort de l'écran : le texte affiché et
  /// pas encore écrit partirait avec.
  @override
  bool get wantKeepAlive => _pendingInput != null;

  /// Relaie le signal du contrôle monté. Appelable à tout moment, y compris
  /// pendant une construction ou depuis le `dispose` du contrôle.
  void _setPendingInput(ZPendingInput? input) => zRunOutsideBuild(() {
        // Le champ a quitté l'écran : plus personne ne retirerait le signal.
        if (!mounted && input != null) return;
        _pendingInput = input;
        widget.controller.setPendingInput(widget.field.name, this, input);
        if (!mounted) return;
        _inputError.value = input?.error;
        updateKeepAlive();
      });

  /// Lit la tranche [name] et, au passage, **abonne ce champ — et lui seul** —
  /// à cette tranche si ce n'est pas déjà fait (invariant AD-2 : abonnement
  /// ciblé, jamais global).
  ///
  /// L'abonnement est pris à la lecture (un simple `addListener`, jamais un
  /// `setState`) parce qu'un builder hôte s'exécute au build de SON widget,
  /// donc après le retour du dispatcher : une fenêtre de tracé fermée à la fin
  /// du dispatch ne verrait jamais ces lectures. Il n'est jamais relâché tant
  /// que le champ vit — une lecture conditionnelle ne se désabonne donc pas
  /// d'elle-même au premier build où elle ne s'exécute pas.
  ///
  /// Nom inconnu ⇒ `null`, jamais d'exception (invariant AD-10).
  Object? _traceRead(String name, {required bool ownSliceCovered}) {
    if (!(ownSliceCovered && name == widget.field.name) &&
        !_readWatchers.containsKey(name)) {
      void watcher() {
        if (mounted) setState(() {});
      }

      _readWatchers[name] = watcher;
      widget.controller.fieldListenable(name).addListener(watcher);
    }
    return widget.controller.valueOf(name);
  }

  @override
  void initState() {
    super.initState();
    _family = familyOf(widget.field.type);
    // Mode de présentation effectif : le paramètre s'il est donné, sinon celui
    // de la surface environnante. C'est ce second canal qui rend le mode
    // indépendant du builder qui a monté ce champ — un builder de
    // remplacement n'a rien à recopier.
    final surfaceReadMode = ZReadModeScope.of(context);
    final readMode = widget.readMode ?? surfaceReadMode;
    // Édition FORCÉE : un appelant qui passe `readMode: false` alors que la
    // surface, elle, est en consultation va délibérément à contre-courant —
    // c'est le contrat « le paramètre prime ». Ce cas-là, et lui seul, désarme
    // aussi le déclencheur par champ : dans une surface en consultation, le
    // moteur a déjà rabattu `readOnly: true` sur la spec EFFECTIVE de chaque
    // champ, si bien que la spec ne dit plus si la lecture seule vient du
    // schéma ou de la surface. Sans cette distinction, forcer l'édition d'un
    // champ au milieu d'une fiche redonnerait… une fiche.
    final forcedEdition = widget.readMode == false && surfaceReadMode;
    // Un `select` ordinaire reste fiche-able en consultation. En revanche, une
    // clé de rendu riche explicitement déclarée et effectivement résolue dans
    // le registre signifie que l'hôte a pris la main sur ce rendu : conserver
    // alors le `ZSelectFieldWidget` lui laisse afficher cette vue, toujours
    // verrouillée par la spec effective de `DynamicEdition`. Une clé absente
    // garde le repli défensif historique vers la fiche (AD-10).
    final selectConfig =
        widget.field.config is ZSelectConfig ? widget.field.config! as ZSelectConfig : null;
    final choiceBuilderKey = selectConfig?.choiceBuilderKey;
    final hasResolvedChoiceBuilder =
        choiceBuilderKey != null &&
        context
                .getInheritedWidgetOfExactType<ZcrudScope>()
                ?.selectChoiceBuilderRegistry
                ?.tryBuildersFor(choiceBuilderKey) !=
            null;
    // Second déclencheur de la fiche : le CHAMP lui-même. Un champ déclaré
    // `readOnly` n'est pas éditable — le rendre comme un champ de saisie le
    // fait prendre le focus, teinte sa bordure au bleu du focus et n'ouvre
    // aucun clavier : la forme promet une saisie que le moteur refuse. La
    // fiche existait déjà, mais n'était atteignable que par la surface
    // entière ; ce déclencheur-ci la rend atteignable champ par champ.
    //
    // ÉCHAPPATOIRE — `ZcrudScope.readOnlyFieldsAsCards: false`, UNE ligne dans
    // le scope déjà posé par l'application, qui rétablit partout le champ de
    // saisie verrouillé. Le seam vit sur `ZcrudScope` et non ailleurs :
    //  * pas sur `ZReadModeScope`, qui est RE-POSÉ par `DynamicEdition`,
    //    `ZStepperEdition` et le dialogue d'item — un réglage posé à la racine
    //    y serait masqué par le premier formulaire rencontré, donc inerte ;
    //  * pas sur un jeton de `ZcrudTheme`, parce que ce mode est arrêté en
    //    `initState`, où `Theme.of` (dépendance) est interdit : le jeton ne
    //    serait lisible que par la voie `ZcrudScope.theme` et resterait mort
    //    pour un hôte qui déclare son thème en `ThemeExtension` — une capacité
    //    câblée mais inerte selon le canal de déclaration ;
    //  * pas sur `ZFieldSpec`, qui demanderait une ligne PAR CHAMP à un hôte
    //    qui, précisément, ne veut pas de ce rendu du tout.
    // Lecture SANS abonnement (`getInheritedWidgetOfExactType`), comme le
    // registre de builders ci-dessus : `initState` interdit la dépendance, et
    // le mode d'un champ est de toute façon arrêté à son montage.
    // ⚠️ `readMode: false` n'est PAS un veto ici. `DynamicEdition`,
    // `ZStepperEdition` et le dialogue d'item passent TOUS `readMode:
    // <leur propre readOnly>` — un formulaire éditable transmet donc un
    // `false` explicite à chacun de ses champs. En faire une échappatoire
    // rendrait le déclencheur inerte partout où il est utile : le seul cas
    // qu'il couvrirait serait un `ZFieldWidget` monté à la main. Le `false`
    // d'une surface dit « CETTE SURFACE n'est pas en consultation », jamais
    // « ce champ non modifiable doit se déguiser en champ modifiable ».
    final readOnlyFieldCard = widget.field.readOnly &&
        !forcedEdition &&
        (context
                .getInheritedWidgetOfExactType<ZcrudScope>()
                ?.readOnlyFieldsAsCards ??
            true);
    _readModeCard = (readMode || readOnlyFieldCard) &&
        zReadModeCardable(_family) &&
        !hasResolvedChoiceBuilder;
    // Validateur combiné (champ-local + inter-champs) pour toutes les familles.
    _validator =
        ZCrossFieldValidator.compileField(widget.field, widget.controller);
    // Abonnement CIBLÉ aux champs référencés (inter-champs) — jamais global.
    for (final refKey in ZCrossFieldValidator.refKeysOf(widget.field.validators)) {
      _refListenables.add(widget.controller.fieldListenable(refKey));
    }
    // Abonnement CIBLÉ aux `filterKeys` d'une relation dynamique — même canal
    // que refKeys (jamais global) : une frappe dans un filterKey recompute le
    // `filterContext` de CE champ relation (ré-abonnement du flux), sans
    // reconstruire le formulaire. `filterKeys` vide ⇒ aucun abonnement.
    if (_family == EditionFamily.relation &&
        widget.field.config is ZRelationConfig) {
      final relCfg = widget.field.config! as ZRelationConfig;
      for (final k in relCfg.filterKeys) {
        _refListenables.add(widget.controller.fieldListenable(k));
      }
    }
    // Abonnement CIBLÉ aux choix dynamiques cross-champ d'un `select` —
    // `choicesFromKey` (tranche portant les options) + `filterKeys` d'une
    // `ZChoicesSource` calculée. Même canal que refKeys/filterKeys relation
    // (jamais global) : un changement d'un champ source recompute UNIQUEMENT
    // ce champ select. Config absente ⇒ aucun abonnement (repli statique).
    // `rowChips` reçoit les MÊMES choix effectifs que `select` (il EST le
    // « select en mode chips ») : sans l'ajouter ici, le canal dynamique
    // serait résolu une fois puis jamais réévalué — une capacité câblée mais
    // inerte.
    if ((_family == EditionFamily.select ||
            _family == EditionFamily.rowChips) &&
        widget.field.config is ZSelectConfig) {
      final selCfg = widget.field.config! as ZSelectConfig;
      final fromKey = selCfg.choicesFromKey;
      if (fromKey != null) {
        _refListenables.add(widget.controller.fieldListenable(fromKey));
      }
      for (final k in selCfg.filterKeys) {
        _refListenables.add(widget.controller.fieldListenable(k));
      }
    }
    // Choix DÉRIVÉS D'AUTRES CHAMPS (`ZFieldSpec.choicesResolver`) : abonnement
    // CIBLÉ aux tranches que le résolveur LIT — découvertes par un premier
    // appel TRAÇANT (le `valueOf` passé enregistre les noms lus). Un changement
    // d'une tranche lue reconstruit UNIQUEMENT ce champ (jamais le formulaire —
    // invariant AD-2/SM-1) ; une tranche jamais lue ne déclenche rien. Le jeu
    // d'abonnements est FIGÉ au montage (première branche du résolveur) —
    // les dépendances d'un résolveur doivent être STABLES, comme les `sources`
    // d'une `ZDerivation`. Résolveur en erreur ⇒ aucun abonnement, le rendu
    // repliera (invariant AD-10).
    if ((_family == EditionFamily.select ||
            _family == EditionFamily.rowChips) &&
        widget.field.choicesResolver != null) {
      final read = <String>{};
      try {
        widget.field.choicesResolver!((name) {
          read.add(name);
          return widget.controller.valueOf(name);
        });
      } catch (_) {
        // Invariant AD-10 : les noms déjà lus avant l'erreur restent abonnés.
      }
      for (final name in read) {
        _refListenables.add(widget.controller.fieldListenable(name));
      }
    }
    // Options DÉRIVÉES : le moteur publie dans une tranche dédiée
    // `ZDerivationChannels.optionsKey(name)`. SANS cet abonnement, la tranche
    // changerait sans que ce champ le voie. Abonnement CIBLÉ : seul ce champ
    // recompute. Indépendant de `ZSelectConfig`, car un champ peut dériver ses
    // options sans porter de config de select.
    if (widget.field.derivedFrom?.options != null) {
      _refListenables.add(
        widget.controller
            .fieldListenable(ZDerivationChannels.optionsKey(widget.field.name)),
      );
    }
    // Bornes DYNAMIQUES de la famille nombre (`ZNumberConfig.minValueKey`/
    // `maxValueKey`) : même canal ciblé que les `refKey` des validateurs
    // inter-champs — un changement du champ référencé re-évalue CE champ
    // borné, et lui seul (invariant AD-2), comme les bornes de date
    // cross-champ résolues par `_resolveDateBound`.
    if (_family == EditionFamily.number) {
      for (final k in ZCrossFieldValidator.zNumberBoundKeysOf(widget.field)) {
        _refListenables.add(widget.controller.fieldListenable(k));
      }
    }
    // Lecture seule DÉRIVÉE (cible `readOnly`) : abonnement CIBLÉ à la tranche
    // compagne publiée par le moteur — seul ce champ se reconstruit quand son
    // mode bascule.
    if (widget.field.derivedFrom?.readOnly != null) {
      _refListenables.add(
        widget.controller.fieldListenable(
          ZDerivationChannels.readOnlyKey(widget.field.name),
        ),
      );
    }
    _revealAndRefs = Listenable.merge(<Listenable>[
      widget.controller.reveal,
      _inputError,
      ..._refListenables,
    ]);
    // Invariant AD-2 : aucun `TextEditingController`/`FocusNode` alloué pour un
    // champ rendu en fiche de lecture (pas de saisie, pas de clavier).
    if (familyUsesTextController(_family) && !_readModeCard) {
      final initial = widget.controller.valueOf(widget.field.name);
      _text = TextEditingController(text: _stringOf(initial));
      _focus = FocusNode();
      // Re-seed DIFFÉRÉ : une valeur externe survenue PENDANT le focus
      // (jamais écrasée alors) est reflétée à la PERTE de focus.
      _focus!.addListener(_onFocusChange);
    }
    widget.onInit?.call();
  }

  @override
  void didUpdateWidget(ZFieldWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ZPendingInput? input = _pendingInput;
    if (input == null ||
        (identical(oldWidget.controller, widget.controller) &&
            oldWidget.field.name == widget.field.name)) {
      return;
    }
    // Le même champ sert désormais un autre formulaire (ou un autre nom) : son
    // signal le suit, l'ancien n'est plus retiré par personne.
    zRunOutsideBuild(() => oldWidget.controller
        .setPendingInput(oldWidget.field.name, this, null));
    _setPendingInput(input);
  }

  @override
  void dispose() {
    // Après les écritures différées du contrôle, démonté avant ce champ : le
    // formulaire ne paraît jamais enregistré entre les deux.
    if (_pendingInput != null) _setPendingInput(null);
    _inputError.dispose();
    for (final entry in _readWatchers.entries) {
      widget.controller.fieldListenable(entry.key).removeListener(entry.value);
    }
    _readWatchers.clear();
    _focus?.removeListener(_onFocusChange);
    _focus?.dispose();
    _text?.dispose();
    super.dispose();
  }

  /// À la perte de focus d'un champ clavier : reflète une éventuelle valeur
  /// EXTERNE (write-back différé) sans jamais toucher une saisie en cours
  /// (ce handler n'agit qu'une fois `hasFocus == false`). Un nombre illisible
  /// reste affiché ; le champ se reconstruit pour dire pourquoi
  /// ([_validateNumber]).
  void _onFocusChange() {
    if (_focus == null || _text == null || _focus!.hasFocus) return;
    _syncText(widget.controller.valueOf(widget.field.name));
    if (_pendingInput != null) setState(() {});
  }

  /// Écrit le nombre saisi. Un texte qui n'en est pas un (« - », « 1.2.3 »)
  /// écrit `null` et reste affiché jusqu'à ce que l'utilisateur le corrige.
  void _onNumberChanged(String name, Object? parsed) {
    widget.controller.setValue(name, parsed);
    final bool invalid = parsed == null && _text!.text.trim().isNotEmpty;
    if (!invalid && _pendingInput == null) return;
    _setPendingInput(
      invalid
          ? ZPendingInput.invalid(
              label(context, 'invalidNumber'),
              discard: _discardText,
            )
          : null,
    );
  }

  /// Abandonne un nombre illisible : le champ remontre la valeur écrite, même
  /// pendant la frappe. Gardé, ce texte ne serait pas celui qui part.
  void _discardText() {
    _pendingInput = null;
    _setPendingInput(null);
    _syncText(widget.controller.valueOf(widget.field.name), typing: true);
  }

  /// Validateur du champ de nombre. L'illisible y passe avant les règles
  /// déclarées, qui le jugeraient comme un nombre (« ≥ 3 » sous « 1.2.3 »), mais
  /// seulement une fois le champ quitté : « - » est le début d'un nombre.
  String? _validateNumber(String? text) {
    final String? error = _pendingInput?.error;
    if (error != null && (_revealed || !_focus!.hasFocus)) return error;
    return _validator?.call(text);
  }

  /// [_validateNumber], **mémoïsé** (identité stable, comme [_validator]).
  late final FormFieldValidator<String> _numberValidator = _validateNumber;

  /// `true` quand les erreurs doivent se voir : étape ou enregistrement refusé.
  bool get _revealed =>
      widget.autovalidateMode == AutovalidateMode.always ||
      widget.controller.reveal.value > 0;

  /// Verrouillé pendant sa saisie, un champ ne se corrige plus : ce qui ne peut
  /// pas être écrit retiendrait l'enregistrement pour toujours.
  void _abandonInvalidInput() {
    final ZPendingInput? input = _pendingInput;
    if (input?.error == null) return;
    zRunOutsideBuild(() {
      if (!mounted || !identical(_pendingInput, input)) return;
      input!.discard?.call();
      if (identical(_pendingInput, input)) _setPendingInput(null);
    });
  }

  /// Représentation textuelle stable d'une valeur de tranche (`null → ''`).
  static String _stringOf(Object? value) => value == null ? '' : '$value';

  @override
  Widget build(BuildContext context) {
    super.build(context); // maintien en vie ([wantKeepAlive]).
    // `hidden` : widget zéro-taille, aucune souscription de tranche.
    if (_family == EditionFamily.hidden) {
      widget.onBuild?.call();
      return const SizedBox.shrink();
    }
    // Repli contrôlé : type « ailleurs », aucune souscription requise.
    if (_family == EditionFamily.unsupported) {
      widget.onBuild?.call();
      return ZUnsupportedFieldWidget(field: widget.field);
    }
    // Mode lecture global + famille fiche-able → fiche de consultation
    // (label/valeur + copie) SOUS la tranche (reflète une écriture externe). Aucun
    // controller/focus (garde en `initState`) ; frontière = la tranche
    // (invariant AD-2).
    if (_readModeCard) {
      return ZFieldListenableBuilder(
        controller: widget.controller,
        name: widget.field.name,
        builder: (context, value, child) {
          widget.onBuild?.call();
          return _buildReadCard(context, value);
        },
      );
    }
    // Mini-CRUD imbriqué (invariant AD-2 — POINT DE VIGILANCE) : monté AVANT
    // la souscription à la tranche parente. Le conteneur écoute un canal
    // STRUCTUREL (add/remove/reorder) et agrège la tranche parente hors de la
    // voie de rebuild → taper dans un sous-champ ne reconstruit PAS cet hôte.
    // Valeur initiale lue une fois via `valueOf`.
    // Mini-CRUD imbriqués : hors de la tranche de valeur (canal structurel). Le
    // write-back externe les re-amorce en re-lisant `valueOf` sur incrément de
    // `reseedRevision` (re-clé) — jamais pendant une frappe (le canal ne
    // change que sur reset/reseed).
    if (_family == EditionFamily.subList) {
      return _withCollectionError(_reseedable((context, write, normalize) {
        widget.onBuild?.call();
        // ACL de ligne : l'ACL du `ZcrudScope` ambiant gouverne les actions
        // d'item du mode compact, avec ou sans `aclCollectionId` déclaré (ce
        // dernier ne fait que discriminer la collection interrogée). En
        // l'absence de scope, le repli est **refusant** — le câblage est laissé
        // à `ZSubListFieldWidget`, qui porte la même règle.
        final subCfg = widget.field.config;
        final aclCid =
            subCfg is ZSubListConfig ? subCfg.aclCollectionId : null;
        return ZSubListFieldWidget(
          field: widget.field,
          initialValue: widget.controller.valueOf(widget.field.name),
          collectionId: aclCid,
          // Capacité STRUCTURELLE, pas un seam relayé : les résolveurs dérivés
          // du canal (`subSchemaResolver`, `creationTemplatesResolver`) lisent
          // le formulaire parent et s'abonnent aux SEULES tranches qu'ils
          // lisent. Aucun `InheritedWidget` ne publie le contrôleur d'édition,
          // et la sous-liste n'y écrit jamais — l'agrégation reste `onChanged`.
          parentController: widget.controller,
          onChanged: write,
          onNormalized: normalize,
          setPendingInput: _setPendingInput,
        );
      }));
    }
    if (_family == EditionFamily.dynamicItem) {
      return _withCollectionError(_reseedable((context, write, _) {
        widget.onBuild?.call();
        return ZDynamicItemFieldWidget(
          field: widget.field,
          initialValue: widget.controller.valueOf(widget.field.name),
          onChanged: write,
          setPendingInput: _setPendingInput,
        );
      }));
    }
    // Frontière de rebuild (invariant AD-2) : la tranche du champ (frappe)
    // reconstruit le closure INTERNE ; le canal [_revealAndRefs] (révélation +
    // champs référencés) enveloppe SANS élargir la frontière à une frappe
    // tierce.
    final reactive = ListenableBuilder(
      listenable: _revealAndRefs,
      builder: (context, _) {
        final revealed = _revealed;
        return ZFieldListenableBuilder(
          controller: widget.controller,
          name: widget.field.name,
          builder: (context, value, child) {
            widget.onBuild?.call();
            return _dispatch(context, value, revealed);
          },
        );
      },
    );
    // La variante `large` enveloppe le RÉSULTAT du builder réactif dans une
    // Card (label au-dessus) — le wrapper est STATIQUE (monté hors de la voie
    // de frappe), il ne déplace JAMAIS la frontière de rebuild (invariant
    // AD-2). `normal` (défaut) : aucun wrapper, rendu inline inchangé.
    if (widget.field.fieldSize == ZFieldSize.large) {
      final resolvedLabel = label(
        context,
        widget.field.label ?? widget.field.name,
        fallback: widget.field.label ?? widget.field.name,
      );
      // Label enrichi (astérisque requis) + slots leading/suffix résolus
      // (statiquement, hors frontière de rebuild). Le `label` String reste porté
      // pour la sémantique conteneur de la Card (a11y).
      // Ces deux ornements sont hissés HORS du builder de tranche : ils lisent
      // par [_hoistedValueOf], qui abonne aussi la tranche ornée — faute de
      // quoi un ornement `.widget` de champ `large` afficherait une valeur
      // figée.
      return _withFieldAccent(
        context,
        ZLargeFieldCard(
          label: resolvedLabel,
          labelWidget: ZFieldLabel(field: widget.field, large: true),
          leading: resolveAdornment(context, widget.field.leading,
              field: widget.field, valueOf: _hoistedValueOf),
          suffix: resolveAdornment(context, widget.field.suffix,
              field: widget.field, valueOf: _hoistedValueOf),
          child: reactive,
        ),
      );
    }
    return _withFieldAccent(context, reactive);
  }

  /// Coiffe le champ de sa **barre d'accent supérieure** — strictement
  /// opt-in, dans les DEUX directions : sans `ZcrudTheme.accentBarHeight`,
  /// ou sans couleur d'accent résolue pour le champ (`zResolveFieldAccent` :
  /// clé par champ, à défaut teinte par type — normalisée pour le contraste),
  /// [child] est rendu tel quel, aucun wrapper ajouté à l'arbre.
  ///
  /// Même grammaire de rendu que le filet supérieur de section
  /// (`ZEditionSectionStyle.topAccent`) : une bande pleine largeur
  /// (`stretch`, symétrique — identique dans les deux sens de lecture,
  /// invariant AD-13) posée AU-DESSUS du champ. Le wrapper est STATIQUE
  /// (monté hors de la voie de frappe, invariant AD-2) et purement décoratif :
  /// aucune cible tactile ajoutée ni réduite.
  Widget _withFieldAccent(BuildContext context, Widget child) {
    final double? height = ZcrudTheme.of(context).accentBarHeight;
    if (height == null || height <= 0) return child;
    final Color? accent = zResolveFieldAccent(context, widget.field);
    if (accent == null) return child;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(height: height, child: ColoredBox(color: accent)),
        child,
      ],
    );
  }

  /// Rend le **champ consulté** : formate la [value] de la tranche (défensif,
  /// invariant AD-10) et compose [ZReadOnlyFieldCard] (libellé + valeur +
  /// copie).
  ///
  /// La **forme** n'est pas décidée ici : seule la surcharge déclarée champ par
  /// champ (`ZFieldSpec.readLayout`) est transmise ; à défaut, la fiche prend
  /// celle de la surface (`ZReadModeScope.layout`) puis celle du thème.
  ///
  /// Le texte est passé en `valueSemantics` **même lorsqu'il n'est pas
  /// copiable** : une valeur affichée doit être annoncée, que la copie soit
  /// offerte ou non. Aucun `textAlign` n'est forcé sur la valeur — c'est la
  /// forme qui l'oriente (alignée à la fin dans la ligne à deux colonnes).
  Widget _buildReadCard(BuildContext context, Object? value) {
    final resolvedLabel = label(
      context,
      widget.field.label ?? widget.field.name,
      fallback: widget.field.label ?? widget.field.name,
    );
    final rov = zReadOnlyValueOf(context, widget.field, value);
    final valueWidget = rov.widget ?? Text(rov.text ?? '');
    return ZReadOnlyFieldCard(
      label: resolvedLabel,
      value: valueWidget,
      copyText: rov.copyable ? rov.text : null,
      valueSemantics: rov.text,
      layout: widget.field.readLayout,
    );
  }

  /// Enveloppe un sous-arbre à **buffer interne** (mini-CRUD/signature) dans un
  /// re-amorçage clé-de-révision : sur incrément de [ZFormController.reseedRevision]
  /// (reset/reseed), le sous-arbre est re-clé ⇒ re-lit `valueOf`. Le canal
  /// ne change JAMAIS sur une frappe (invariant AD-2 préservé).
  ///
  /// [builder] reçoit les voies d'écriture de la tranche — la saisie et la
  /// réécriture sans saisie —, valables pour CETTE révision : un sous-arbre
  /// remplacé par un rechargement n'écrit plus. Ses champs se vident en se
  /// démontant, et leur agrégat, bâti sur l'ancien contenu, écraserait les
  /// valeurs rechargées.
  Widget _reseedable(
    Widget Function(
      BuildContext context,
      ValueChanged<Object?> write,
      ValueChanged<Object?> normalize,
    ) builder,
  ) =>
      ValueListenableBuilder<int>(
        valueListenable: widget.controller.reseedRevision,
        builder: (context, rev, _) => KeyedSubtree(
          key: ValueKey<String>('reseed:${widget.field.name}:$rev'),
          child: builder(context, (value) {
            if (widget.controller.reseedRevision.value != rev) return;
            widget.controller.setValue(widget.field.name, value);
          }, (value) {
            if (widget.controller.reseedRevision.value != rev) return;
            widget.controller.normalizeValue(widget.field.name, value);
          }),
        ),
      );

  /// Rend le contrôle de la famille puis, pour les familles **non-texte**,
  /// ajoute la surface d'erreur révélée : les familles clavier portent
  /// NATIVEMENT l'erreur via `TextFormField.errorText`.
  Widget _dispatch(BuildContext context, Object? value, bool revealed) {
    final control = _buildControl(context, value, revealed);
    if (_family == EditionFamily.text || _family == EditionFamily.number) {
      return control;
    }
    return _wrapError(control, value, revealed);
  }

  /// Surface d'erreur des **mini-CRUD imbriqués** (`subItems`/`dynamicItem`).
  ///
  /// Ces deux familles sont montées **avant** la souscription à la tranche
  /// (canal structurel) et ne passent donc pas par [_wrapError]. Sans cette
  /// surface dédiée, une sous-liste **requise et vide** bloquerait la
  /// soumission et le gate d'étape **sans afficher le moindre message** — un
  /// refus muet, pire qu'un refus.
  ///
  /// L'invariant AD-2 est préservé par **deux** propriétés :
  /// 1. le conteneur est **construit hors** de la voie de valeur (il arrive
  ///    déjà bâti en paramètre) et transite par `child:` — la souscription à la
  ///    tranche n'élargit donc pas la frontière de rebuild. Construire le
  ///    conteneur *dans* le builder de tranche reconstruirait le mini-CRUD à
  ///    chaque agrégation. (Le `child:` seul n'est qu'une optimisation : c'est
  ///    le **lieu de construction** qui protège.)
  /// 2. la **forme de l'arbre est STABLE**. Réutiliser [_wrapError] ici ferait
  ///    alterner `Column(conteneur, erreur)` et `conteneur` selon la présence
  ///    du message — ce **reparentage** détruirait l'élément du mini-CRUD
  ///    (compteur de création 1 → 2), donc l'état de ses items en cours
  ///    d'édition. La place de l'erreur est ici **toujours occupée**
  ///    (`SizedBox.shrink()` quand il n'y a rien à dire), exactement comme la
  ///    « place stable » exigée des champs conditionnels.
  Widget _withCollectionError(Widget container) {
    if (_validator == null) return container;
    return ListenableBuilder(
      listenable: _revealAndRefs,
      builder: (context, _) {
        final revealed = _revealed;
        return ZFieldListenableBuilder(
          controller: widget.controller,
          name: widget.field.name,
          child: container,
          builder: (context, value, child) {
            final error =
                revealed ? _validator!(zValidationText(value)) : null;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                child!,
                if (error == null)
                  const SizedBox.shrink()
                else
                  Semantics(
                    liveRegion: true,
                    container: true,
                    child: Padding(
                      padding:
                          const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
                      child: Text(
                        error,
                        textAlign: TextAlign.start,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: Theme.of(context).colorScheme.error,
                            ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }

  /// Adjoint une surface d'erreur **accessible** (`Semantics(liveRegion)` + `Text`)
  /// sous [child] lorsque la révélation est active et que la saisie ne peut pas
  /// être écrite ([_inputError]) ou que le validateur combiné (champ-local +
  /// inter-champs) échoue — sans jamais monter de `Form` global (AD-2).
  Widget _wrapError(Widget child, Object? value, bool revealed) {
    final Widget control = KeyedSubtree(key: _controlKey, child: child);
    if (!revealed) return control;
    // Projection de VALIDATION (une collection/map VIDE ⇒ `''`), et non
    // `_stringOf` (qui rendrait `"[]"`, non vide ⇒ `required` accepterait un
    // champ obligatoire NON rempli).
    final error =
        _inputError.value ?? _validator?.call(zValidationText(value));
    if (error == null) return control;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        control,
        Semantics(
          liveRegion: true,
          container: true,
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(16, 0, 16, 8),
            child: Text(
              error,
              textAlign: TextAlign.start,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.error,
                  ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildControl(BuildContext context, Object? value, bool revealed) {
    var field = widget.field;
    // Lecture seule DÉRIVÉE (cible `readOnly` de `ZDerivation`) : la tranche
    // compagne publiée par le moteur bascule la spec EFFECTIVE — la
    // propagation est donc exactement celle du `readOnly` statique (toutes
    // familles, champs servis par le registre compris, via `field.readOnly`).
    // Le dérivé ne rend jamais éditable un champ déclaré `readOnly: true` :
    // le statique prime.
    if (field.derivedFrom?.readOnly != null &&
        !field.readOnly &&
        widget.controller
                .valueOf(ZDerivationChannels.readOnlyKey(field.name)) ==
            true) {
      field = field.copyWith(readOnly: true);
    }
    if (field.readOnly) _abandonInvalidInput();
    // En `large`, les familles décor-portantes rendent leur `InputDecoration`
    // en mode « bare » (le décor est porté par la Card).
    final bare = field.fieldSize == ZFieldSize.large;
    final autovalidate = revealed
        ? AutovalidateMode.always
        : (widget.autovalidateMode ?? AutovalidateMode.onUserInteraction);
    switch (_family) {
      case EditionFamily.text:
        _syncText(value);
        return ZTextFieldWidget(
          field: field,
          controller: _text!,
          focusNode: _focus!,
          validator: _validator,
          autovalidateMode: autovalidate,
          bare: bare,
          valueOf: _tracedValueOf,
          // Bascule afficher/masquer NATIVE de la famille mot de passe :
          // l'état vit dans ce State (re-masqué à chaque montage), la bascule
          // n'est offerte qu'à un champ éditable.
          obscured: _obscured,
          onToggleObscure:
              field.type == EditionFieldType.password && !field.readOnly
                  ? _toggleObscure
                  : null,
          onChanged: (v) => widget.controller.setValue(field.name, v),
        );
      case EditionFamily.number:
        _syncText(value);
        return ZNumberFieldWidget(
          field: field,
          controller: _text!,
          focusNode: _focus!,
          validator: _numberValidator,
          autovalidateMode: autovalidate,
          bare: bare,
          valueOf: _tracedValueOf,
          onChanged: (parsed) => _onNumberChanged(field.name, parsed),
        );
      case EditionFamily.date:
        // Seul point du cœur détenant le `ZFormController` : il résout les
        // bornes (littéral > cross-champ) via des fermetures pur-Dart injectées
        // au widget, évaluées AU TAP — aucun abonnement réactif cross-champ,
        // aucun rebuild global (invariant AD-2). Le widget reste
        // `StatelessWidget` pur, sans `ZFormController`.
        final dateCfg =
            field.config is ZDateConfig ? field.config! as ZDateConfig : null;
        return ZDateFieldWidget(
          field: field,
          value: value,
          onChanged: (iso) => widget.controller.setValue(field.name, iso),
          firstDate: () =>
              _resolveDateBound(dateCfg?.minDateIso, dateCfg?.firstDateKey),
          lastDate: () =>
              _resolveDateBound(dateCfg?.maxDateIso, dateCfg?.lastDateKey),
          // Croix d'effacement UNIQUEMENT pour un champ non requis et
          // éditable (retour à `null`). Un champ requis ne l'affiche pas.
          onCleared: (field.isRequired || field.readOnly)
              ? null
              : () => widget.controller.setValue(field.name, null),
          valueOf: _tracedValueOf,
        );
      case EditionFamily.dateRange:
        // Plage de dates (AD-47) : même chemin `ZFieldListenableBuilder`/
        // `setValue` que la famille date. Widget `StatelessWidget` pur (ne reçoit
        // jamais le `ZFormController`) ; `showDateRangePicker` = SDK (CORE OUT=0).
        //
        // Ce point est le SEUL à détenir à la fois la déclaration du champ et
        // l'écriture de la tranche : il y honore les DEUX familles de
        // contraintes de `ZDateConfig` — les bornes (OÙ la plage se situe,
        // résolues paresseusement comme pour la famille date sœur) et
        // l'amplitude (QUELLE LARGEUR elle peut avoir, vérifiée au retour du
        // sélecteur). Les deux se cumulent sans se contredire.
        final rangeCfg =
            field.config is ZDateConfig ? field.config! as ZDateConfig : null;
        return ZDateRangeFieldWidget(
          field: field,
          value: value,
          onChanged: (range) => _commitDateRange(context, field, rangeCfg, range),
          firstDate: () =>
              _resolveDateBound(rangeCfg?.minDateIso, rangeCfg?.firstDateKey),
          lastDate: () =>
              _resolveDateBound(rangeCfg?.maxDateIso, rangeCfg?.lastDateKey),
          // Croix d'effacement UNIQUEMENT pour un champ non requis et
          // éditable (retour à `null`).
          onCleared: (field.isRequired || field.readOnly)
              ? null
              : () => widget.controller.setValue(field.name, null),
          valueOf: _tracedValueOf,
        );
      case EditionFamily.boolean:
        // `boolean` consulte le MÊME seam de registre que les familles
        // routées (`registryOrFallback`, `freeWidget`) — `kind ==
        // field.type.name`, contexte `ZFieldWidgetContext`, écriture
        // `onChanged → setValue`. Aucune seconde convention. PRIORITÉ : un
        // builder enregistré GAGNE ; aucun builder ⇒ rendu NATIF ci-dessous.
        final custom = _tryRegistryWidget(context, field, value);
        if (custom != null) return custom;
        return ZBooleanFieldWidget(
          field: field,
          value: value,
          onChanged: (b) => widget.controller.setValue(field.name, b),
        );
      case EditionFamily.select:
        // Résout la config select + les **choix effectifs** (dynamiques
        // cross-champ) selon la priorité `choicesSourceKey` → `choicesFromKey`
        // → `field.choices` (défensif invariant AD-10). Sans `ZSelectConfig`
        // ⇒ comportement strict sur `field.choices`.
        final selCfg =
            field.config is ZSelectConfig ? field.config! as ZSelectConfig : null;
        return ZSelectFieldWidget(
          field: field,
          value: value,
          choices: _resolveSelectChoices(context, field, selCfg),
          searchable: selCfg?.searchable ?? false,
          modalThreshold: selCfg?.modalThreshold,
          multiple: field.multiple,
          bare: bare,
          // `radio` en modal (option config) + bouton reset (→ null) pour
          // un select/radio MONO non requis et éditable (jamais en multi).
          radioAsModal: selCfg?.radioAsModal ?? false,
          onCleared: (field.multiple || field.isRequired || field.readOnly)
              ? null
              : () => widget.controller.setValue(field.name, null),
          valueOf: _tracedValueOf,
          onChanged: (sel) => widget.controller.setValue(field.name, sel),
        );
      case EditionFamily.relation:
        // Résout la source dynamique NEUTRE (via le registre injecté au
        // scope + `sourceKey`) et bâtit le `filterContext` (snapshot des
        // `filterKeys`). Aucun `ZRelationConfig`/registre/source → `source: null`
        // ⇒ repli statique STRICT sur `choices`. Aucun backend dans le cœur :
        // seule l'abstraction est résolue ici (invariants AD-1/AD-5).
        final relCfg =
            field.config is ZRelationConfig ? field.config! as ZRelationConfig : null;
        final sourceKey = relCfg?.sourceKey;
        final source = sourceKey == null
            ? null
            : ZcrudScope.maybeOf(context)
                ?.relationSourceRegistry
                ?.trySourceFor(sourceKey);
        final filterContext = <String, Object?>{};
        if (relCfg != null) {
          for (final k in relCfg.filterKeys) {
            filterContext[k] = widget.controller.valueOf(k);
          }
        }
        // Résout le handler **CRUD inline** neutre (via le registre injecté
        // au scope + `crudKey`). Aucun `crudKey`/registre/handler →
        // `crudHandler: null` (repli strict, aucun bouton).
        final crudKey = relCfg?.crudKey;
        final crudHandler = crudKey == null
            ? null
            : ZcrudScope.maybeOf(context)
                ?.relationCrudRegistry
                ?.trySourceFor(crudKey);
        return ZRelationFieldWidget(
          field: field,
          value: value,
          options: field.choices,
          source: source,
          filterContext: filterContext,
          multiple: field.multiple,
          searchable: relCfg?.searchable ?? false,
          crudHandler: crudHandler,
          valueOf: _tracedValueOf,
          onChanged: (sel) => widget.controller.setValue(field.name, sel),
        );
      case EditionFamily.tags:
        return ZTagsFieldWidget(
          field: field,
          value: value,
          onChanged: (tags) => widget.controller.setValue(field.name, tags),
          currentValue: () => widget.controller.valueOf(field.name),
          setPendingInput: _setPendingInput,
        );
      case EditionFamily.rowChips:
        // `rowChips` EST le « select en mode chips ». Il reçoit donc la MÊME
        // résolution de choix effectifs que la famille `select` (sans
        // `ZSelectConfig` ni `derivedFrom.options`, `_resolveSelectChoices`
        // rend exactement `field.choices`), et la multiplicité vient de
        // `ZFieldSpec.multiple`.
        final chipsCfg =
            field.config is ZSelectConfig ? field.config! as ZSelectConfig : null;
        return ZRowChipsFieldWidget(
          field: field,
          value: value,
          choices: _resolveSelectChoices(context, field, chipsCfg),
          multiple: field.multiple,
          onChanged: (sel) => widget.controller.setValue(field.name, sel),
        );
      case EditionFamily.rating:
        return ZRatingFieldWidget(
          field: field,
          value: value,
          onChanged: (n) => widget.controller.setValue(field.name, n),
        );
      case EditionFamily.slider:
        return ZSliderFieldWidget(
          field: field,
          value: value,
          onChanged: (n) => widget.controller.setValue(field.name, n),
        );
      case EditionFamily.color:
        // Dispatch conditionnel simple/multiple. Un `ZColorConfig.multiple`
        // (⇒ `multiple == true`) monte le widget multi-sélection (valeur
        // `List<int>` ARGB) ; sinon le champ mono reste strictement intact
        // (valeur `int` ARGB — rétro-compat).
        final colorCfg = field.config;
        if (colorCfg is ZColorConfig && colorCfg.multiple) {
          return ZColorMultiFieldWidget(
            field: field,
            value: value,
            onChanged: (list) => widget.controller.setValue(field.name, list),
          );
        }
        return ZColorFieldWidget(
          field: field,
          value: value,
          onChanged: (argb) => widget.controller.setValue(field.name, argb),
        );
      case EditionFamily.signature:
        // Value-in-slice à propriété locale : `value` amorce le tracé une fois
        // (State persistant à travers les rebuilds du slice — invariant AD-2).
        // Re-clé sur `reseedRevision` pour re-amorcer le tracé sur reset/reseed.
        return ZSignatureFieldWidget(
          key: ValueKey<String>(
              'sig:${field.name}:${widget.controller.reseedRevision.value}'),
          field: field,
          initialValue: value,
          onChanged: (encoded) =>
              widget.controller.setValue(field.name, encoded),
        );
      case EditionFamily.freeWidget:
        // Widget libre host-fourni via le MÊME seam de registre (repli si non
        // enregistré) — value-in-slice, `onChanged → setValue`.
        return ZFreeWidgetFieldWidget(
          field: field,
          value: value,
          valueOf: _tracedValueOf,
          onChanged: (v) => widget.controller.setValue(field.name, v),
          setPendingInput: _setPendingInput,
          normalizeValue: (v) => widget.controller.normalizeValue(field.name, v),
        );
      case EditionFamily.file:
        // Famille fichier : value-in-slice, seams picker/storage injectés
        // via `ZcrudScope` (défaut `null` → dégradation propre).
        // Ce que l'utilisateur DÉTACHE ne tient pas dans la tranche (qui ne
        // porte que ce qui reste) : le champ le remonte, le contrôleur le
        // consigne, et la normalisation le ressort à la soumission.
        return ZAppFileField(
          field: field,
          value: value,
          liveValue: () => widget.controller.valueOf(field.name),
          onChanged: (v) => widget.controller.setValue(field.name, v),
          onRemoved: (entry) =>
              widget.controller.recordRemovedFile(field.name, entry),
        );
      case EditionFamily.registryOrFallback:
        return _dispatchRegistry(context, field, value);
      case EditionFamily.subList:
      case EditionFamily.dynamicItem:
      case EditionFamily.hidden:
      case EditionFamily.unsupported:
        // Traités AVANT la souscription au slice (jamais atteints ici) : les
        // mini-CRUD imbriqués (subList/dynamicItem) écoutent un canal
        // STRUCTUREL, pas la tranche de valeur (invariant AD-2).
        return const SizedBox.shrink();
    }
  }

  /// Résout les **choix effectifs** d'un `select` — **délègue** à
  /// `zResolveSelectChoices` (source unique, cf. `z_select_choices_resolver.dart`).
  /// La priorité et les replis y sont documentés ; ce paquet n'en garde qu'UNE
  /// copie, partagée avec la projection d'affichage du résumé de sous-liste.
  List<ZFieldChoice> _resolveSelectChoices(
    BuildContext context,
    ZFieldSpec field,
    ZSelectConfig? selCfg,
  ) =>
      zResolveSelectChoices(context, widget.controller, field, selCfg);

  /// Résout une borne de date : le **littéral** [iso] (ISO-8601 parsé)
  /// prime ; à défaut, la valeur **cross-champ** du champ [key] lue via
  /// `ZFormController.valueOf` (String ISO parsée ou `DateTime` accepté tel
  /// quel). Toute valeur absente/non parsable ⇒ `null` (le widget repliera sur
  /// 1900/2100). **Jamais de throw** (invariant AD-10).
  /// Écrit la plage retenue dans la tranche — **sauf** si son amplitude sort de
  /// ce que le champ déclare ([ZDateConfig.maxDays]/[ZDateConfig.minDays]).
  ///
  /// Le refus a lieu **à la sélection**, au retour du sélecteur : la plage
  /// n'est pas écrite (la tranche conserve donc sa valeur précédente, et le
  /// champ continue d'afficher la période d'avant), et le motif est présenté et
  /// **annoncé** sur le champ concerné. Aucun report à la validation du
  /// formulaire : l'utilisateur n'a pas à deviner quel champ corriger.
  ///
  /// Sans amplitude déclarée, le chemin est celui d'avant : écriture directe.
  void _commitDateRange(
    BuildContext context,
    ZFieldSpec field,
    ZDateConfig? config,
    ZDateRange range,
  ) {
    final String? refusal = zDateSpanRefusalMessage(context, config, range);
    if (refusal == null) {
      widget.controller.setValue(field.name, range);
      return;
    }
    zShowDateSpanRefusal(context, refusal);
  }

  DateTime? _resolveDateBound(String? iso, String? key) {
    final literal = iso != null ? DateTime.tryParse(iso) : null;
    if (literal != null) return literal;
    if (key != null) {
      final v = widget.controller.valueOf(key);
      if (v is DateTime) return v;
      if (v is String) return DateTime.tryParse(v);
    }
    return null;
  }

  /// Résout un type servi **ailleurs** (markdown/géo/tél/`icon`/`custom`) via le
  /// [ZWidgetRegistry] injecté (`ZcrudScope.widgetRegistry`) : si le `kind` est
  /// enregistré, rend le widget hôte **dans** la tranche (value-in-slice,
  /// `onChanged → setValue`) ; sinon repli contrôlé [ZUnsupportedFieldWidget].
  ///
  /// Convention `kind` (alignée sur `ZTypeRegistry`) : le **nom de l'enum**
  /// (`field.type.name` ; `'custom'` pour `EditionFieldType.custom`). Le cœur
  /// n'importe AUCUN package satellite : le widget réel est fourni par l'app.
  Widget _dispatchRegistry(
    BuildContext context,
    ZFieldSpec field,
    Object? value,
  ) =>
      _tryRegistryWidget(context, field, value) ??
      ZUnsupportedFieldWidget(field: field);

  /// Lookup **défensif** du seam de registre (invariant AD-10) : le widget hôte
  /// du champ s'il est enregistré, sinon `null` — **le** point unique où la
  /// convention de `kind` et la construction du `ZFieldWidgetContext` sont
  /// écrites. Deux appelants : [_dispatchRegistry] (repli
  /// `ZUnsupportedFieldWidget`) et la famille `boolean` (repli **natif**).
  ///
  /// Résolution du `kind` : le **discriminant déclaré** `field.widgetKind` est
  /// consulté d'abord (deux champs `widget`/`custom` d'un même formulaire
  /// peuvent porter deux builders distincts) ; s'il est absent — ou qu'aucun
  /// builder n'est enregistré sous ce discriminant —, repli **inchangé** sur
  /// `field.type.name` (défensif, invariant AD-10).
  Widget? _tryRegistryWidget(
    BuildContext context,
    ZFieldSpec field,
    Object? value,
  ) {
    final registry = ZcrudScope.maybeOf(context)?.widgetRegistry;
    final wk = field.widgetKind;
    final builder = (wk == null ? null : registry?.tryBuilderFor(wk)) ??
        registry?.tryBuilderFor(field.type.name);
    if (builder == null) return null;
    return builder(
      context,
      ZFieldWidgetContext(
        field: field,
        value: value,
        valueOf: _tracedValueOf,
        onChanged: (v) => widget.controller.setValue(field.name, v),
        setPendingInput: _setPendingInput,
        normalizeValue: (v) => widget.controller.normalizeValue(field.name, v),
      ),
    );
  }

  /// SYNC GUARDÉE : refléter une valeur EXTERNE dans le champ clavier
  /// UNIQUEMENT hors focus. Pendant l'édition (`hasFocus`), priorité
  /// ABSOLUE à la saisie/au curseur — aucun write-back (sinon caret sauté),
  /// sauf abandon demandé ([typing]).
  ///
  /// La tranche d'un nombre illisible est vide : son texte reste, sauf si une
  /// valeur arrive d'ailleurs, qui le remplace.
  void _syncText(Object? value, {bool typing = false}) {
    if (_focus!.hasFocus && !typing) return;
    if (value == null && _pendingInput != null) return;
    final s = _stringOf(value);
    if (_text!.text != s) {
      _text!.value = TextEditingValue(
        text: s,
        selection: TextSelection.collapsed(offset: s.length),
      );
    }
    if (_pendingInput == null) return;
    // Tout de suite : ce rendu ne doit plus montrer le message de l'illisible.
    _pendingInput = null;
    _setPendingInput(null);
  }
}
