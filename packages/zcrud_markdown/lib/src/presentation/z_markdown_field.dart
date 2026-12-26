/// `ZMarkdownField` — champ **rich-text** (éditeur Quill) au controller ISOLÉ,
/// scellé sur **sa seule tranche** de `ZFormController` (AD-2, AD-7, OBJECTIF
/// PRODUIT N°1).
///
/// origine : `ZEditionField` [zcrud_core] est le patron canonique AD-2
/// (`TextEditingController` stable, sync guardée hors focus, saisie à sens
/// unique). `ZMarkdownField` MIROITE exactement ce contrat en remplaçant le
/// `TextEditingController` par un [QuillController] et l'`onChanged` par un
/// **listener** de mutation de document. Taper N caractères ne reconstruit QUE
/// ce champ (rendu sous [ZFieldListenableBuilder], RÉUTILISÉ, jamais
/// réimplémenté) — jamais un voisin, jamais le formulaire — et ne recrée JAMAIS
/// le [QuillController] (focus + sélection/curseur préservés).
///
/// ajoute (SANS régresser) :
/// - une voie d'intégration **`ctx`-native** ([ZMarkdownField.fromContext])
///   pilotée par un [ZFieldWidgetContext] (`field`/`value`/`onChanged`) — pour
///   le [ZWidgetRegistry] injecté (le builder ne reçoit PAS le `ZFormController`) ;
/// - le respect de `field.readOnly` (rendu **lecteur** non éditable, [ZMarkdownReader]) ;
/// - la distinction de **mode** ([ZMarkdownFieldMode]) : `inline` (éditeur
///   compact + toggle plein-écran) vs `block` (aperçu lecteur + bouton
///   « Rédiger »/« Modifier » ouvrant [ZRichTextFullscreenDialog]).
///
/// INVARIANTS (NON-NÉGOCIABLES) :
/// - **AD-2** : [QuillController] + [FocusNode] + [ScrollController] créés UNE
///   SEULE fois en [State.initState], disposés en [State.dispose] ; l'abonnement
///   au flux de **mutations de document** (`document.changes`) est ANNULÉ au
///   dispose (zéro fuite). Saisie à **sens unique**. Aucune ré-injection
///   écrasant la sélection pendant l'édition : la **sync guardée** ne reflète
///   une valeur EXTERNE que **hors focus** ; arrivée pendant la saisie, elle
///   attend la sortie du champ. En mode **lecture seule** ET en mode **block**,
///   AUCUNE voie de frappe n'existe (ni controller mutant, ni abonnement, ni
///   `setValue`).
/// - **Écriture différée** ([ZMarkdownFieldChrome.deferWrites]) : le texte tapé
///   est signalé au formulaire tant qu'il n'est pas écrit. Le fermer demande
///   confirmation, l'enregistrer l'envoie, et le champ démonté l'écrit.
/// - **AD-7/AD-1** : la valeur portée par la tranche est **NEUTRE** (Delta JSON) ;
///   AUCUN type Quill n'apparaît dans la signature publique.
/// - **AD-10** : décodage **défensif** — valeur absente/vide/Delta corrompu →
///   document VIDE utilisable, **jamais** de throw.
/// - **AD-13** : directionnel, [Semantics] explicites, cibles ≥ 48 dp,
///   couleurs issues du thème injecté (repli `Theme.of`), **zéro** couleur codée
///   en dur.
///
/// L'assembleur DOIT poser `key: ValueKey(field.name)` (place stable — AD-2) ;
/// sans quoi un rebuild externe pourrait voler l'état d'un voisin ou recréer le
/// [QuillController].
library;

import 'dart:async';
import 'dart:convert';

// SEULE arête Quill du package (AD-1). Aucun symbole Quill n'est re-exporté par
// le barrel : l'isolation de type est garantie.
import 'package:flutter_quill/flutter_quill.dart';
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../data/delta_neutral_ops.dart';
import '../data/z_delta_codec.dart';
import '../domain/z_codec.dart';
import '../domain/z_markdown_copy_format.dart';
import 'z_markdown_chrome.dart';
import 'z_markdown_codec_scope.dart';
import 'z_markdown_reader.dart';
import 'z_media_embed.dart';
import 'z_rich_text_core.dart';
import 'z_rich_text_fullscreen_dialog.dart';
import 'z_rich_text_style_set.dart';
import 'z_rich_text_toolbar_config.dart';

/// Mode de présentation d'un champ rich-text servi par le registre (B6).
///
/// - [inline] : éditeur **compact en place** (toolbar minimale, hauteur bornée)
///   + bouton toggle plein-écran. Dérivé de `EditionFieldType.inlineMarkdown`.
/// - [block] : **aperçu lecteur** + bouton « Rédiger »/« Modifier » ouvrant le
///   dialog plein-écran (pas d'édition en place). Dérivé de
///   `EditionFieldType.markdown`/`richText`.
enum ZMarkdownFieldMode {
  /// Éditeur compact en place + toggle plein-écran.
  inline,

  /// Aperçu lecteur + édition en dialog plein-écran.
  block,
}

/// Fenêtre de test (AD-2 anti-fuite / efficacité MED-1) exposant l'état interne
/// VÉRIFIABLE du champ, SANS divulguer le [State] privé ni un type Quill.
///
/// Récupérée en test via
/// `tester.state<State<ZMarkdownField>>(...) as ZMarkdownFieldDebug`.
@visibleForTesting
abstract interface class ZMarkdownFieldDebug {
  /// Nombre de fois où le listener de **mutation de document** a effectivement
  /// tourné (⇒ un encodage neutre). N'augmente JAMAIS sur un simple
  /// déplacement de curseur/sélection.
  int get debugDocChangeCount;

  /// `true` tant que l'abonnement au flux `document.changes` est actif ;
  /// repasse à `false` après [State.dispose] — preuve DIRECTE du retrait de
  /// l'abonnement (anti-fuite). Toujours `false` en lecture seule / mode block
  /// (aucune voie de frappe).
  bool get debugDocSubscriptionActive;

  /// Valeur PERSISTÉE courante = `codec.encode(<tranche Delta neutre>)`.
  Object? get debugPersistedValue;
}

/// Champ d'édition **rich-text** (Quill) scellé sur la tranche `field.name`.
///
/// Expose/consomme une **valeur neutre** (Delta JSON `List<Map<String, dynamic>>`)
/// — jamais un type Quill (AD-1/AD-7).
class ZMarkdownField extends StatefulWidget {
  /// Construit le champ rich-text (voie **`controller`**, INCHANGÉE) pour
  /// [field], lié à la tranche `field.name` du [controller].
  ///
  /// Rendu par DÉFAUT : éditeur pleine-toolbar (mode « legacy » — le mode
  /// inline/block ne s'applique qu'à la voie `ctx`/registre). `field.readOnly`
  /// est honoré (rendu lecteur). L'assembleur DOIT poser `key: ValueKey(field.name)`.
  const ZMarkdownField({
    required ZFormController this.controller,
    required this.field,
    this.showToolbar = true,
    this.showLabel = true,
    this.toolbarConfig,
    this.placeholder,
    this.codec,
    this.minLines,
    this.maxLines,
    this.characterLimit,
    this.styleSet,
    this.chrome,
    this.textScaleFactor,
    this.formulaSpec,
    this.emptyIcon,
    this.emptySubtitle,
    this.emptyBuilder,
    this.copyOnLongPress = false,
    this.copyFormats = const <ZMarkdownCopyFormat>[],
    this.copiedFeedbackText,
    this.copySemanticsLabel,
    this.extraEmbedRenderers = const <ZEmbedRenderer>[],
    this.onInit,
    this.onBuild,
    super.key,
  })  : ctx = null,
        mode = ZMarkdownFieldMode.inline;

  /// Construit le champ rich-text (voie **`ctx`**/registre) piloté par un
  /// [ZFieldWidgetContext] (`field`/`value`/`onChanged`), SANS `ZFormController`.
  ///
  /// [mode] fixe la présentation (`inline` compact vs `block` aperçu+dialog).
  /// `ctx.field.readOnly` est honoré (rendu lecteur, prioritaire sur le mode).
  /// L'assembleur (dispatcher) rend ce widget DANS sa frontière de rebuild
  /// value-in-slice : le `State` persiste (place stable) ⇒ le [QuillController]
  /// n'est jamais recréé (AD-2).
  ZMarkdownField.fromContext({
    required ZFieldWidgetContext this.ctx,
    required this.mode,
    this.showLabel = true,
    this.toolbarConfig,
    this.placeholder,
    this.codec,
    this.minLines,
    this.maxLines,
    this.characterLimit,
    this.styleSet,
    this.chrome,
    this.textScaleFactor,
    this.formulaSpec,
    this.emptyIcon,
    this.emptySubtitle,
    this.emptyBuilder,
    this.copyOnLongPress = false,
    this.copyFormats = const <ZMarkdownCopyFormat>[],
    this.copiedFeedbackText,
    this.copySemanticsLabel,
    this.extraEmbedRenderers = const <ZEmbedRenderer>[],
    this.onInit,
    this.onBuild,
    super.key,
  })  : controller = null,
        field = ctx.field,
        showToolbar = true;

  /// Rendus d'embed DÉCLARÉS PAR L'APPELANT, en plus de ceux du socle.
  ///
  /// Vide (défaut) ⇒ rendu strictement inchangé. Un rendu déclaré ici l'emporte
  /// sur celui du socle pour le même type d'op — voir [ZEmbedRenderer] pour la
  /// règle de collision. Relayé au rendu lecteur du champ et au dialogue
  /// plein-écran : une seule déclaration couvre les trois.
  final List<ZEmbedRenderer> extraEmbedRenderers;

  /// Le libellé du champ est-il RENDU au-dessus de l'éditeur ?
  ///
  /// `true` par défaut : c'est ce que font tous les autres types de champ, via
  /// `InputDecoration.labelText`. Un hôte qui pose déjà son propre libellé peut
  /// le désactiver — mais qu'il sache que le socle EXCLUT le sien de la
  /// sémantique, donc un libellé app-side sera annoncé une seule fois.
  final bool showLabel;

  /// Contrôleur détenant la tranche (voie `controller`) — `null` en voie `ctx`.
  final ZFormController? controller;

  /// Contexte value-in-slice (voie `ctx`/registre) — `null` en voie `controller`.
  final ZFieldWidgetContext? ctx;

  /// Spécification `const` du champ rendu.
  final ZFieldSpec field;

  /// Mode de présentation (voie `ctx`). Ignoré en voie `controller` (legacy).
  final ZMarkdownFieldMode mode;

  /// Affiche la **toolbar** Quill presets (voie `controller` ; défaut `true`).
  final bool showToolbar;

  /// Configuration GRANULAIRE de la barre d'outils (boutons + habillage).
  ///
  /// `null` (défaut) ⇒ préset du MODE : [ZRichTextToolbarConfig.inline] pour le
  /// mode `inline`, [ZRichTextToolbarConfig.full] pour la voie
  /// `controller`/plein-écran. Fournie ⇒ elle pilote chaque bouton (natif +
  /// custom formule/tableau/image/vidéo) ET l'habillage, et REMPLACE le préset
  /// du mode. `showToolbar` (voie `controller`) reste prioritaire pour
  /// AFFICHER/MASQUER toute la barre.
  final ZRichTextToolbarConfig? toolbarConfig;

  /// Placeholder (texte indicatif) affiché dans l'éditeur VIDE.
  ///
  /// Chaîne : **paramètre > `field.hintText` (résolu l10n) > rien** — le
  /// TEXTE vient toujours de l'hôte ou du système l10n injecté
  /// (`label(context, key, fallback: key)`), JAMAIS d'un libellé codé en dur
  /// dans le paquet. `null` (défaut) ⇒ repli sur `ZFieldSpec.hintText` ; si le
  /// champ n'en a pas non plus, aucun placeholder (comportement historique).
  ///
  /// Fourni EXPLICITEMENT, il est aussi relayé aux rendus lecteur du champ
  /// ([ZMarkdownReader.placeholder] — texte de l'état vide) ; sans
  /// déclaration, le lecteur garde son texte par défaut (rendu inchangé).
  final String? placeholder;

  /// `ZCodec` de (dé)sérialisation du **format persisté** (AD-7).
  ///
  /// Précédence : ce paramètre > [ZMarkdownCodecScope] hérité > `ZDeltaCodec()`.
  final ZCodec? codec;

  /// Nombre MINIMAL de lignes de hauteur de l'éditeur. `null` ⇒ hauteur
  /// intrinsèque (comportement inchangé).
  final int? minLines;

  /// Nombre MAXIMAL de lignes de hauteur de l'éditeur (mode compact borné).
  /// `null` ⇒ hauteur intrinsèque non bornée (comportement inchangé). Quand
  /// fourni, l'éditeur défile en interne au-delà de cette hauteur.
  final int? maxLines;

  /// Limite SOUPLE de caractères (texte brut). `null` ⇒ aucune limite
  /// (comportement inchangé). Fournie ⇒ un compteur vivant est affiché et
  /// la saisie au-delà de la limite est tronquée (best-effort, hors chemin chaud
  /// pour les champs sans limite).
  final int? characterLimit;

  /// Jeu de styles NEUTRE par champ — la voie « signature visuelle » passe
  /// par INJECTION DE L'HÔTE (polices Google et palette
  /// legacy restent chez lui, cf. `z_rich_text_style_set.dart`). `null` ⇒
  /// styles historiques (thème seul) STRICTEMENT inchangés (AD-57). Propagé à
  /// l'éditeur, au lecteur ET au dialog plein-écran.
  final ZRichTextStyleSet? styleSet;

  /// Habillage « carte » : en-tête icône + libellé, bordure/ombre teintées,
  /// pilule d'action.
  ///
  /// `null` (défaut) ⇒ chrome par DÉFAUT du mode — carte pour le champ compact
  /// servi par le registre (mode `inline`), aucune carte pour la voie
  /// `controller` ni pour le mode `block`. Fourni ⇒ remplace ce défaut trait
  /// par trait. Voir [ZMarkdownFieldChrome] (chaîne de couleurs, écriture
  /// différée).
  final ZMarkdownFieldChrome? chrome;

  /// Facteur d'échelle du TEXTE de l'éditeur/lecteur (parité
  /// `textScaleFactor` legacy). Appliqué par [TextScaler.linear] via
  /// `MediaQuery` LOCAL au contenu (mesuré : Quill peint via
  /// `MediaQuery.textScalerOf`) — la toolbar et le
  /// libellé ne changent pas. `null` ⇒ échelle ambiante inchangée.
  final double? textScaleFactor;

  /// Rendu des formules par champ : style + facteurs d'échelle
  /// bloc/inline ([ZRichTextFormulaSpec]). `null` ⇒ rendu historique.
  final ZRichTextFormulaSpec? formulaSpec;

  /// (opt-in) icône de l'état VIDE des rendus lecteur du champ (lecture
  /// seule et aperçu `block`) — relayée à [ZMarkdownReader.emptyIcon].
  /// `null` (défaut) ⇒ état vide historique inchangé.
  final IconData? emptyIcon;

  /// (opt-in) seconde ligne de l'état vide des rendus lecteur — libellé
  /// INJECTÉ par l'hôte, relayé à [ZMarkdownReader.emptySubtitle].
  final String? emptySubtitle;

  /// (opt-in) constructeur d'état vide ENTIÈREMENT custom des rendus
  /// lecteur — prioritaire sur [emptyIcon]/[emptySubtitle], relayé à
  /// [ZMarkdownReader.emptyBuilder].
  final WidgetBuilder? emptyBuilder;

  /// (opt-in) un appui long sur les rendus LECTEUR du champ copie le
  /// contenu ([ZMarkdownReader.copyOnLongPress] — désactive la sélection
  /// interactive du lecteur). Défaut `false` ⇒ gestes historiques inchangés.
  final bool copyOnLongPress;

  /// Formats de copie DÉCLARÉS PAR L'HÔTE, relayés à
  /// [ZMarkdownReader.copyFormats] (menu au geste de copie ; vide ⇒ copie
  /// directe historique). Sans effet si [copyOnLongPress] est `false`.
  final List<ZMarkdownCopyFormat> copyFormats;

  /// Libellé du retour après copie (SnackBar), INJECTÉ par l'hôte —
  /// relayé à [ZMarkdownReader.copiedFeedbackText]. `null` ⇒ copie silencieuse.
  final String? copiedFeedbackText;

  /// Libellé `Semantics` du geste de copie, relayé à
  /// [ZMarkdownReader.copySemanticsLabel].
  final String? copySemanticsLabel;

  /// Hook d'instrumentation : appelé UNE FOIS en [State.initState].
  @visibleForTesting
  final VoidCallback? onInit;

  /// Hook d'instrumentation : appelé à chaque (re)build de la **tranche**.
  @visibleForTesting
  final VoidCallback? onBuild;

  /// Valeur PERSISTÉE (format du [codec]) de la tranche [name] portée par
  /// [controller] — **voie de persistance PUBLIQUE** (AD-7).
  ///
  /// Le codec n'intervient QU'ICI (couture de persistance), jamais dans le
  /// chemin chaud de frappe. Robuste au type de la tranche (décode
  /// défensivement — AD-10 — puis encode).
  static Object? persistedValueOf(
    ZFormController controller,
    String name, {
    ZCodec codec = _kDefaultPersistedCodec,
  }) {
    final ops = codec.decode(controller.valueOf(name));
    return codec.encode(ops);
  }

  @override
  State<ZMarkdownField> createState() => _ZMarkdownFieldState();
}

/// Ce que le champ DOIT rendre, dérivé de `field.readOnly` + voie + mode.
enum _RenderMode {
  /// `field.readOnly == true` (voie `controller` OU `ctx`) → lecteur exclusif.
  reader,

  /// Voie `controller` éditable → éditeur pleine-toolbar (legacy).
  fullEditor,

  /// Voie `ctx` `inline` éditable → éditeur compact + toggle plein-écran.
  inlineEditor,

  /// Voie `ctx` `block` éditable → aperçu lecteur + bouton « Rédiger »/« Modifier ».
  blockPreview,
}

/// Action portée par la pilule d'en-tête du chrome carte.
enum _ChromeAction {
  /// Lecture seule : aucune pilule.
  none,

  /// Modes éditeur : « Valider » (commit explicite + blur).
  commit,

  /// Mode block : « Rédiger »/« Modifier » (ouvre le plein-écran).
  fullscreen,
}

class _ZMarkdownFieldState extends State<ZMarkdownField>
    implements ZMarkdownFieldDebug {
  /// Controller Quill **isolé** — créé UNE FOIS, jamais recréé (AD-2). `null`
  /// pour les rendus SANS voie d'édition en place (lecteur / block).
  QuillController? _quill;

  /// `FocusNode` **stable** — oracle « le champ a le focus ? » de la sync guardée.
  FocusNode? _focus;

  /// `ScrollController` stable de l'éditeur.
  ScrollController? _scroll;

  /// JSON canonique de la dernière valeur neutre **synchronisée**.
  String _lastValueJson = '[]';

  /// Garde de ré-entrance pendant l'application d'une valeur EXTERNE.
  bool _applyingExternal = false;

  /// Document à la dernière synchronisation (écriture différée seulement).
  ZDocumentSnapshot? _synced;

  /// Le texte affiché n'est pas encore écrit (écriture différée).
  bool _pending = false;

  /// Dernière valeur écrite ou reçue : la retrouver au rendu suivant n'apprend
  /// rien, inutile de la décoder.
  Object? _knownValue;

  /// Le texte affiché ne vaut plus : remplacé de l'extérieur pendant que le champ
  /// avait le foyer. Relu à la sortie du champ, sauf si l'usager reprend sa saisie
  /// d'ici là.
  bool _reloadOnBlur = false;

  /// Abonnement au flux de **mutations de document** — ANNULÉ au [dispose].
  StreamSubscription<DocChange>? _docChangesSub;

  /// Compteur d'invocations effectives du listener de mutation.
  int _documentChangeCount = 0;

  /// Codec de (dé)sérialisation du format persisté. Résolu UNE FOIS.
  late final ZCodec _codec;

  /// Config de toolbar STABLE (AD-2) — construite UNE FOIS si édition.
  QuillSimpleToolbarConfig? _toolbarConfig;

  // Mémoïsation de la liste d'`EmbedBuilder`s : recalculée seulement quand la
  // liste déclarée par l'appelant CHANGE D'IDENTITÉ, jamais à chaque build
  // (AD-2 : la référence passée à Quill doit rester stable).
  List<ZEmbedRenderer>? _renderersSeen;
  List<EmbedBuilder>? _embedBuildersCache;

  List<EmbedBuilder> get _embedBuilders {
    if (!identical(_renderersSeen, widget.extraEmbedRenderers)) {
      _renderersSeen = widget.extraEmbedRenderers;
      _embedBuildersCache = zEmbedBuildersWith(widget.extraEmbedRenderers);
    }
    return _embedBuildersCache!;
  }

  /// Ce que le champ rend, calculé UNE FOIS en [initState].
  late final _RenderMode _renderMode;

  /// Chrome EFFECTIF — paramètre de l'hôte, sinon défaut du champ compact.
  /// Calculé UNE FOIS en [initState], après [_renderMode].
  late final ZMarkdownFieldChrome? _chrome;

  /// Styles Quill dérivés du thème — mémoïsés (recalculés seulement si
  /// les dépendances de thème changent, jamais dans le chemin chaud de frappe).
  DefaultStyles? _themedStyles;

  /// Garde de ré-entrance de l'application de la limite de caractères.
  bool _enforcingLimit = false;

  /// Longueur de texte brut VIVANTE — n'existe que si [ZMarkdownField.characterLimit]
  /// est posé. Le compteur s'y abonne ([ValueListenableBuilder]) : granulaire.
  ValueNotifier<int>? _plainLength;

  @override
  int get debugDocChangeCount => _documentChangeCount;

  @override
  bool get debugDocSubscriptionActive => _docChangesSub != null;

  @override
  Object? get debugPersistedValue {
    final q = _quill;
    if (q != null) {
      return _codec.encode(DeltaNeutralOps.encodeNeutral(q.document));
    }
    // Lecteur / block : pas de controller mutant → dérive de la valeur courante.
    return _codec.encode(_codec.decode(_readValue()));
  }

  ZFieldSpec get _field => widget.field;

  String get _name => _field.name;

  /// Lit la valeur COURANTE de la tranche (voie `controller` OU `ctx`).
  Object? _readValue() => widget.controller != null
      ? widget.controller!.valueOf(_name)
      : widget.ctx!.liveValue;

  /// Écrit une nouvelle valeur (sens unique — voie `controller` OU `ctx`).
  /// [normalized] : la même valeur, écrite autrement ; ce n'est pas une saisie.
  ///
  /// Le champ s'écrit aussi depuis `dispose` : prévenir alors un widget resté
  /// monté lèverait, arbre verrouillé.
  void _write(Object? value, {bool normalized = false}) {
    _knownValue = value;
    final ZFormController? controller = widget.controller;
    final ZFieldWidgetContext? ctx = widget.ctx;
    final String name = _name;
    zRunOutsideBuild(() {
      if (controller == null) {
        ((normalized ? ctx!.normalizeValue : null) ?? ctx!.onChanged)(value);
      } else if (normalized) {
        controller.normalizeValue(name, value);
      } else {
        controller.setValue(name, value);
      }
    });
  }

  /// Signale au formulaire que le texte affiché reste à écrire, ou qu'il ne
  /// l'est plus.
  void _setPending(bool value) {
    if (value == _pending) return;
    _pending = value;
    _signal(value
        ? ZPendingInput(commit: _commitDeferred, discard: _discardDeferred)
        : null);
  }

  void _signal(ZPendingInput? input) {
    final ZFormController? controller = widget.controller;
    final ZFieldWidgetContext? ctx = widget.ctx;
    final String name = _name;
    zRunOutsideBuild(() {
      if (controller != null) {
        controller.setPendingInput(name, this, input);
      } else {
        ctx!.setPendingInput?.call(input);
      }
    });
  }

  /// Le document affiché et la valeur écrite concordent désormais.
  void _markSynced(Document document, String neutralJson) {
    _lastValueJson = neutralJson;
    _reloadOnBlur = false;
    if (!_deferWrites) return;
    _synced = ZDocumentSnapshot(document);
    _setPending(false);
  }

  /// Résout le [_RenderMode] : `readOnly` prioritaire, puis voie + mode.
  _RenderMode _resolveRenderMode() {
    if (_field.readOnly) return _RenderMode.reader;
    if (widget.controller != null) return _RenderMode.fullEditor;
    return widget.mode == ZMarkdownFieldMode.inline
        ? _RenderMode.inlineEditor
        : _RenderMode.blockPreview;
  }

  bool get _needsEditingController =>
      _renderMode == _RenderMode.fullEditor ||
      _renderMode == _RenderMode.inlineEditor;

  /// Config de toolbar EFFECTIVE pilotant chaque bouton.
  ///
  /// Chaîne **paramètre > défaut de la surface** : sans configuration, le
  /// champ compact d'un formulaire applique [ZRichTextToolbarConfig.inline]
  /// (barre compacte habillée), tout autre éditeur compact
  /// [ZRichTextToolbarConfig.minimal], et la voie `controller`/plein-écran
  /// [ZRichTextToolbarConfig.full]. Fournie ⇒ elle pilote intégralement les
  /// boutons ET l'habillage, et REMPLACE ce défaut.
  ZRichTextToolbarConfig get _effectiveToolbarConfig {
    final provided = widget.toolbarConfig;
    if (provided != null) return provided;
    if (_renderMode != _RenderMode.inlineEditor) {
      return ZRichTextToolbarConfig.full;
    }
    return _isCompactFormField
        ? ZRichTextToolbarConfig.inline
        : ZRichTextToolbarConfig.minimal;
  }

  /// Résout le [ZCodec] effectif. Lecture de l'inherited scope SANS créer de
  /// dépendance ([BuildContext.getElementForInheritedWidgetOfExactType]).
  ZCodec _resolveCodec() {
    final fromParam = widget.codec;
    if (fromParam != null) return fromParam;
    final element =
        context.getElementForInheritedWidgetOfExactType<ZMarkdownCodecScope>();
    final fromScope = (element?.widget as ZMarkdownCodecScope?)?.codec;
    return fromScope ?? const ZDeltaCodec();
  }

  /// Ce champ est-il le champ rich-text COMPACT d'un formulaire ?
  ///
  /// C'est la seule surface qui porte des défauts de présentation : carte et
  /// barre compacte habillée. Le prédicat tient au TYPE du champ, jamais au
  /// seul mode — le même widget compact sert aussi des surfaces qui ne sont
  /// pas des formulaires (éditeur de contenu d'un nœud dans un panneau, autres
  /// charges utiles riches), où une carte à en-tête et pilule serait
  /// intrusive. Ces surfaces gardent leur rendu et déclarent explicitement le
  /// chrome ou la config de barre qu'elles veulent.
  bool get _isCompactFormField =>
      widget.ctx != null &&
      widget.mode == ZMarkdownFieldMode.inline &&
      _field.type == EditionFieldType.inlineMarkdown;

  /// Chrome EFFECTIF du champ — chaîne **paramètre > défaut du type**.
  ///
  /// Le défaut habille le champ de type [EditionFieldType.inlineMarkdown]
  /// servi par le registre (voie `ctx`, mode `inline`), qu'il soit éditable ou
  /// en lecture seule : c'est la présentation attendue d'un éditeur riche
  /// compact inséré dans un FORMULAIRE.
  ///
  /// La portée est volontairement tenue au TYPE, jamais au seul mode : le même
  /// widget compact sert aussi des surfaces qui ne sont pas des formulaires
  /// (éditeur de contenu d'un nœud dans un panneau, autres charges utiles
  /// riches). Une carte à en-tête et pilule y serait intrusive. Ces
  /// surfaces-là gardent leur rendu et déclarent un [ZMarkdownFieldChrome] si
  /// elles en veulent un.
  ///
  /// La voie `controller` et le mode `block` gardent également leur rendu.
  ZMarkdownFieldChrome? _resolveChrome() {
    final ZMarkdownFieldChrome? fromParam = widget.chrome;
    if (fromParam != null) return fromParam;
    if (!_isCompactFormField) return null;
    return _renderMode == _RenderMode.inlineEditor ||
            _renderMode == _RenderMode.reader
        ? const ZMarkdownFieldChrome()
        : null;
  }

  @override
  void initState() {
    super.initState();
    _codec = _resolveCodec();
    _renderMode = _resolveRenderMode();
    // AVANT [_initEditingController] : celui-ci lit [_deferWrites], donc
    // [_chrome].
    _chrome = _resolveChrome();
    if (_needsEditingController) {
      _initEditingController();
    }
    widget.onInit?.call();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // (re)calcule les styles thémés quand le thème ambiant change —
    // hors chemin chaud de frappe (le thème ne change pas à chaque caractère).
    // le jeu de styles par champ est fusionné ICI (même cadence que le
    // thème — jamais dans le chemin chaud de frappe).
    _themedStyles = zQuillThemedStyles(context, styleSet: widget.styleSet);
  }

  /// l'écriture est-elle DIFFÉRÉE (articulation legacy opt-in) ?
  /// Seulement quand un chrome le demande ET qu'une voie d'édition existe.
  bool get _deferWrites =>
      (_chrome?.deferWrites ?? false) && _needsEditingController;

  /// Crée la voie d'édition (QuillController + focus + scroll + abonnement +
  /// toolbar). Appelé UNIQUEMENT pour `fullEditor`/`inlineEditor`.
  void _initEditingController() {
    final initial = _readValue();
    final seededOps = _codec.decode(initial);
    final Document? read = DeltaNeutralOps.tryDecodeDocument(seededOps);
    final document = read ?? Document();
    final quill = QuillController(
      document: document,
      selection: const TextSelection.collapsed(offset: 0),
    );
    _quill = quill;
    _focus = FocusNode();
    _scroll = ScrollController();
    if (widget.characterLimit != null) {
      // Compteur GRANULAIRE : un ValueNotifier dédié — la frappe ne
      // rebâtit que le compteur, jamais le champ (indispensable en écriture
      // différée, où la tranche ne bouge plus à chaque caractère).
      _plainLength = ValueNotifier<int>(_plainTextLength);
    }
    _focus!.addListener(_onFocusChanged);
    final neutralSeed = DeltaNeutralOps.encodeNeutral(document);
    _knownValue = initial;
    _markSynced(document, jsonEncode(neutralSeed));
    _subscribeToDocumentChanges();
    // Une valeur illisible s'affiche vide : la garder tant que rien n'est tapé.
    if (read != null) _normalizeSliceIfNeeded(neutralSeed, initial);
    _toolbarConfig = buildZToolbarConfig(
      onInsertLatex: () =>
          insertZLatex(context, quill, isMounted: () => mounted),
      onInsertTable: () =>
          insertZTable(context, quill, isMounted: () => mounted),
      onInsertImage: () => insertZMedia(context, quill,
          kind: ZMediaKind.image, isMounted: () => mounted),
      onInsertVideo: () => insertZMedia(context, quill,
          kind: ZMediaKind.video, isMounted: () => mounted),
      config: _effectiveToolbarConfig,
      // CR 2026-08-11 : les DEUX modes éditeur de ce State (`fullEditor` ET
      // `inlineEditor`) rendent leur barre DANS LE FLUX d'un formulaire ⇒
      // AUTO = une rangée défilante (un champ inséré dans un formulaire ne
      // doit jamais consommer la hauteur de l'écran — mesuré : 262 dp vs
      // 67 dp à 400 dp de large, cf. ZRichTextToolbarConfig.multiRow). Le
      // multi-rangées AUTO vit dans ZRichTextFullscreenDialog.
      autoMultiRow: false,
    );
  }

  /// MEDIUM-1 — Normalise la tranche vers la forme Delta NEUTRE (`List<Map>`).
  void _normalizeSliceIfNeeded(
    List<Map<String, dynamic>> neutralSeed,
    Object? initial,
  ) {
    final alreadyNeutral = initial is List &&
        jsonEncode(DeltaNeutralOps.decodeDefensiveOps(initial)) ==
            jsonEncode(neutralSeed);
    if (alreadyNeutral) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // Un chargement a pu passer entre le montage et ce rappel : la conversion
      // porte sur la valeur lue au montage, et l'écrire remettrait l'ancien
      // texte à la place du nouveau, baseline comprise. La valeur chargée
      // s'affiche par `_syncFromExternal` à la reconstruction suivante.
      if (!identical(_readValue(), initial)) return;
      _write(neutralSeed, normalized: true);
    });
  }

  @override
  void didUpdateWidget(ZMarkdownField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ZFormController? old = oldWidget.controller;
    if (!_pending || old == null) return;
    if (identical(old, widget.controller) && oldWidget.field.name == _name) {
      return;
    }
    // Le même éditeur sert un autre formulaire : son signal le suit.
    zRunOutsideBuild(() => old.setPendingInput(oldWidget.field.name, this, null));
    _signal(ZPendingInput(commit: _commitDeferred, discard: _discardDeferred));
  }

  @override
  void dispose() {
    // Écriture différée : un champ démonté sans perte de focus (masqué, étape
    // quittée, défilé hors de l'écran) écrit sa saisie. Encodée ici, tant que
    // l'éditeur vit.
    if (_pending) _commitDeferred();
    // Anti-fuite : annuler l'abonnement AVANT de disposer le controller.
    unawaited(_docChangesSub?.cancel());
    _docChangesSub = null;
    _quill?.dispose();
    _focus?.dispose();
    _scroll?.dispose();
    _plainLength?.dispose();
    super.dispose();
  }

  /// (Ré)abonne le listener au flux `document.changes` du document COURANT.
  void _subscribeToDocumentChanges() {
    final q = _quill;
    if (q == null) return;
    unawaited(_docChangesSub?.cancel());
    _docChangesSub = q.document.changes.listen((_) => _onQuillChanged());
  }

  /// Listener de mutation de CONTENU : pousse la valeur **neutre** courante dans
  /// la tranche (sens unique).
  void _onQuillChanged() {
    _documentChangeCount++;
    if (_applyingExternal) {
      _plainLength?.value = _plainTextLength;
      return;
    }
    final q = _quill;
    if (q == null) return;
    _reloadOnBlur = false;
    // borne SOUPLE de caractères (best-effort, opt-in). La troncature
    // émet une mutation imbriquée qui persistera la valeur bornée.
    _enforceCharacterLimit();
    _plainLength?.value = _plainTextLength;
    // écriture DIFFÉRÉE (opt-in chrome) — la tranche n'est écrite que par
    // [_commitDeferred] : « Valider », perte de focus, enregistrement, ou
    // démontage. D'ici là, le formulaire sait qu'il reste un texte à écrire.
    if (_deferWrites) return _setPending(!_synced!.matches(q.document));
    final neutral = DeltaNeutralOps.encodeNeutral(q.document);
    final neutralJson = jsonEncode(neutral);
    if (neutralJson == _lastValueJson) return;
    _lastValueJson = neutralJson;
    _write(neutral);
  }

  /// commit EXPLICITE de la valeur neutre courante (pilule « Valider »
  /// ou perte de focus en écriture différée). Idempotent (dédup JSON).
  void _commitDeferred() {
    final q = _quill;
    if (q == null) return;
    final neutral = DeltaNeutralOps.encodeNeutral(q.document);
    final neutralJson = jsonEncode(neutral);
    // Écrire d'abord, retirer le signal ensuite.
    if (neutralJson != _lastValueJson) _write(neutral);
    _markSynced(q.document, neutralJson);
  }

  /// Abandonne la saisie en attente, même pendant la frappe : le champ remontre
  /// la valeur du formulaire.
  void _discardDeferred() => _forceApplyNeutral(_readValue());

  /// Perte de focus : relit une valeur qui a remplacé le texte affiché, sinon
  /// écrit la saisie différée (parité legacy). Sans ce commit, la sync hors
  /// focus ré-injecterait la valeur périmée par-dessus la saisie.
  void _onFocusChanged() {
    if (_focus!.hasFocus) return;
    if (_reloadOnBlur) return _forceApplyNeutral(_readValue());
    if (_deferWrites) _commitDeferred();
  }

  /// Longueur du texte BRUT (hors `\n` terminal Delta) du document courant.
  int get _plainTextLength {
    final q = _quill;
    if (q == null) return 0;
    final String plain = q.document.toPlainText();
    final int raw = plain.length;
    return plain.endsWith('\n') ? (raw - 1).clamp(0, raw) : raw;
  }

  /// Applique la limite SOUPLE de caractères : tronque l'excédent juste
  /// avant le `\n` terminal. Best-effort, DÉFENSIF (jamais de throw), gardé
  /// contre la ré-entrance. No-op si aucune limite (chemin chaud intact).
  void _enforceCharacterLimit() {
    final int? limit = widget.characterLimit;
    final q = _quill;
    if (limit == null || q == null || _enforcingLimit) return;
    final int len = _plainTextLength;
    if (len <= limit) return;
    final int overflow = len - limit;
    // Position juste avant le `\n` terminal (document.length inclut ce `\n`).
    final int deleteAt = (q.document.length - 1 - overflow).clamp(0, 1 << 30);
    _enforcingLimit = true;
    try {
      q.replaceText(
        deleteAt,
        overflow,
        '',
        TextSelection.collapsed(offset: deleteAt),
      );
    } on Object catch (_) {
      // AD-10 : une troncature qui échoue ne casse jamais l'éditeur.
    } finally {
      _enforcingLimit = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final bool chromed = _chrome != null;
    switch (_renderMode) {
      case _RenderMode.reader:
        // Lecture seule : lecteur exclusif (aucune voie d'édition).
        if (widget.controller != null) {
          return ZFieldListenableBuilder(
            controller: widget.controller!,
            name: _name,
            builder: (context, value, child) {
              widget.onBuild?.call();
              return _maybeChrome(
                context,
                _buildReader(value, chromeless: chromed),
                value: value,
                action: _ChromeAction.none,
              );
            },
          );
        }
        widget.onBuild?.call();
        return _maybeChrome(
          context,
          _buildReader(widget.ctx!.value, chromeless: chromed),
          value: widget.ctx!.value,
          action: _ChromeAction.none,
        );
      case _RenderMode.fullEditor:
        // Voie `controller` : frontière de rebuild value-in-slice.
        return ZFieldListenableBuilder(
          controller: widget.controller!,
          name: _name,
          builder: (context, value, child) {
            widget.onBuild?.call();
            _syncFromExternal(value);
            return _maybeChrome(
              context,
              _buildEditor(context, withFullscreenToggle: false),
              value: value,
              action: _ChromeAction.commit,
              // `_buildEditor` rembourre lui-même sous chrome (barre à fleur).
              padContent: false,
            );
          },
        );
      case _RenderMode.inlineEditor:
        // Voie `ctx` : la frontière value-in-slice est déjà posée par le
        // dispatcher ⇒ on lit `ctx.value` directement.
        widget.onBuild?.call();
        _syncFromExternal(widget.ctx!.value);
        return _maybeChrome(
          context,
          _buildEditor(context, withFullscreenToggle: true),
          value: widget.ctx!.value,
          action: _ChromeAction.commit,
          // `_buildEditor` rembourre lui-même sous chrome (barre à fleur).
          padContent: false,
        );
      case _RenderMode.blockPreview:
        widget.onBuild?.call();
        if (!chromed) return _buildBlockPreview(context, widget.ctx!.value);
        // sous chrome, l'affordance d'édition MONTE dans la pilule
        // d'en-tête (« Rédiger »/« Modifier », parité `mef`) — le bouton bas
        // du rendu par défaut disparaît (une seule affordance).
        return _maybeChrome(
          context,
          _buildReader(widget.ctx!.value, chromeless: true),
          value: widget.ctx!.value,
          action: _ChromeAction.fullscreen,
        );
    }
  }

  /// SYNC GUARDÉE : reflète une valeur EXTERNE dans l'éditeur
  /// UNIQUEMENT hors focus et si elle diffère. Pendant l'édition, priorité
  /// ABSOLUE à la saisie/au curseur (aucune ré-injection) : la valeur sera relue
  /// à la perte de focus.
  void _syncFromExternal(Object? value) {
    final q = _quill;
    final f = _focus;
    if (q == null || f == null) return;
    // Pendant la frappe, notre propre écho revient à chaque caractère.
    if (f.hasFocus && identical(value, _knownValue)) return;
    _knownValue = value;
    final incomingOps = _codec.decode(value);
    final incoming = DeltaNeutralOps.decodeDefensiveDocument(incomingOps);
    final incomingJson = jsonEncode(DeltaNeutralOps.encodeNeutral(incoming));
    if (incomingJson == _lastValueJson) return;
    if (f.hasFocus) {
      _lastValueJson = incomingJson;
      if (_deferWrites) _synced = ZDocumentSnapshot(incoming);
      if (!_pending) _reloadOnBlur = true;
    } else {
      _applyExternal(incoming, incomingJson);
    }
  }

  void _applyExternal(Document document, String neutralJson) {
    _applyingExternal = true;
    _quill!.document = document;
    _subscribeToDocumentChanges();
    _markSynced(document, neutralJson);
    _applyingExternal = false;
  }

  /// Applique EXPLICITEMENT une valeur neutre au document local (retour du
  /// dialog plein-écran, saisie abandonnée) — swap SANS recréer le controller
  /// (AD-2), indépendant du focus.
  void _forceApplyNeutral(Object? value) {
    if (_quill == null) return;
    final doc = DeltaNeutralOps.decodeDefensiveDocument(_codec.decode(value));
    _applyExternal(doc, jsonEncode(DeltaNeutralOps.encodeNeutral(doc)));
  }

  /// Valeur neutre la plus fraîche pour pré-remplir le dialog : le document
  /// local vivant (édition en place) ou la valeur de tranche (block).
  Object? _currentValueForDialog() {
    final q = _quill;
    return q != null
        ? DeltaNeutralOps.encodeNeutral(q.document)
        : _readValue();
  }

  /// Ouvre le dialog plein-écran ; à la validation, écrit la valeur éditée
  /// (sens unique) et ré-hydrate l'éditeur en place s'il existe (inline).
  Future<void> _openFullscreen() async {
    final Object? result = await showZRichTextFullscreenDialog(
      context,
      initialValue: _currentValueForDialog(),
      title: _field.label ?? _field.name,
      codec: _codec,
      // le plein-écran porte le MÊME placeholder que le champ.
      placeholder: _effectivePlaceholder(context),
      // le plein-écran rend avec les MÊMES styles par champ.
      styleSet: widget.styleSet,
      textScaleFactor: widget.textScaleFactor,
      formulaSpec: widget.formulaSpec,
      // la config de barre FOURNIE par l'hôte suit en plein-écran
      // (habillage compris). `null` ⇒ défaut historique du dialog (full).
      toolbarConfig: widget.toolbarConfig,
      // les rendus d'embed déclarés suivent le champ jusqu'au plein-écran.
      extraEmbedRenderers: widget.extraEmbedRenderers,
    );
    if (result == null || !mounted) return;
    _write(result);
    _forceApplyNeutral(result);
  }

  /// Placeholder EFFECTIF — chaîne : paramètre >
  /// `field.hintText` résolu par `label(context, key, fallback: key)` (même
  /// voie que `zFieldDecoration` pour les autres familles) > `null` (rien).
  String? _effectivePlaceholder(BuildContext context) {
    final String? fromParam = widget.placeholder;
    if (fromParam != null) return fromParam;
    final String? hint = _field.hintText;
    if (hint == null) return null;
    return label(context, hint, fallback: hint);
  }

  Widget _buildReader(Object? value, {bool chromeless = false}) =>
      ZMarkdownReader(
        value: value,
        codec: _codec,
        label: _field.label ?? _field.name,
        // sous chrome carte, le lecteur perd son propre cadre (la carte
        // habille) — sinon boîte dans une boîte (précédent).
        chrome: chromeless
            ? ZMarkdownReaderChrome.none
            : ZMarkdownReaderChrome.bordered,
        // mêmes styles/échelle/formules qu'en édition.
        styleSet: widget.styleSet,
        textScaleFactor: widget.textScaleFactor,
        formulaSpec: widget.formulaSpec,
        // état vide déclaré (placeholder EXPLICITE seulement : sans
        // déclaration, le lecteur garde son défaut — rendu inchangé).
        placeholder: widget.placeholder ?? ZMarkdownReader.defaultPlaceholder,
        emptyIcon: widget.emptyIcon,
        emptySubtitle: widget.emptySubtitle,
        emptyBuilder: widget.emptyBuilder,
        // geste de copie (opt-in) + formats de l'hôte.
        copyOnLongPress: widget.copyOnLongPress,
        copyFormats: widget.copyFormats,
        copiedFeedbackText: widget.copiedFeedbackText,
        copySemanticsLabel: widget.copySemanticsLabel,
        // ... et jusqu'au rendu lecteur du champ.
        extraEmbedRenderers: widget.extraEmbedRenderers,
      );

  Widget _buildEditor(
    BuildContext context, {
    required bool withFullscreenToggle,
  }) {
    final zTheme = ZcrudTheme.of(context);
    final borderColor =
        zTheme.fieldBorderColor ?? Theme.of(context).colorScheme.outline;
    final label = _field.label ?? _field.name;

    // hauteur bornée (mode compact) via minLines/maxLines. Quand une
    // borne max est posée, l'éditeur défile en interne (scrollable) et sa
    // hauteur est plafonnée; sinon comportement (intrinsèque, non-scroll).
    final double lineHeight =
        (Theme.of(context).textTheme.bodyMedium?.fontSize ?? 16) * 1.5;
    // la hauteur est une propriété du CHAMP, pas de
    // l'application. Elle n'était lisible que depuis le registre
    // (`registerZMarkdownFields(minLines:)`), donc fixée par sous-arbre : un
    // formulaire portant deux éditeurs de hauteurs différentes (3/5 et 5/10)
    // n'était pas portable, aucune valeur de registre ne satisfaisant les deux.
    //
    // La spec l'emporte, le registre reste le DÉFAUT — rien ne casse. Aucune
    // config nouvelle : `ZTextConfig` porte déjà `minLines`/`maxLines` pour le
    // texte simple, et un éditeur riche est un champ de texte. L'asymétrie
    // entre les deux familles n'avait pas de raison d'être.
    final ZFieldConfig? config = _field.config;
    final ZTextConfig? textConfig = config is ZTextConfig ? config : null;
    final int? minLines = textConfig?.minLines ?? widget.minLines;
    final int? maxLines = textConfig?.maxLines ?? widget.maxLines;
    final bool bounded = maxLines != null;

    Widget quill = QuillEditor(
      controller: _quill!,
      focusNode: _focus!,
      scrollController: _scroll!,
      config: QuillEditorConfig(
        // Borné ⇒ défilement interne ; sinon hauteur intrinsèque.
        scrollable: bounded,
        padding: EdgeInsetsDirectional.zero,
        embedBuilders: _embedBuilders,
        // (AD-10) : repli TOTAL. Sans lui, un type
        // d'embed inconnu — d'un hôte, d'une version future, ou né
        // d'une op corrompue — lève un `UnimplementedError` EN PLEIN
        // BUILD, donc irrattrapable : écran rouge, puis cascade de
        // `RenderErrorBox`. Mesuré sur `divider`.
        unknownEmbedBuilder: kZUnknownEmbedBuilder,
        // styles de titres dérivés du thème (zéro couleur en dur).
        customStyles: _themedStyles,
        // placeholder par champ (paramètre > hintText l10n > rien).
        placeholder: _effectivePlaceholder(context),
      ),
    );
    if (minLines != null || maxLines != null) {
      quill = ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: minLines != null ? minLines * lineHeight : 0.0,
          maxHeight: maxLines != null ? maxLines * lineHeight : double.infinity,
        ),
        child: quill,
      );
    }
    // échelle de texte par champ (MediaQuery LOCAL au contenu — Quill
    // lit `MediaQuery.textScalerOf`) + spec de formules ambiante. `null` ⇒
    // aucun wrapper (rendu historique inchangé, AD-57).
    quill = zWrapRichTextContent(
      context,
      quill,
      textScaleFactor: widget.textScaleFactor,
      formulaSpec: widget.formulaSpec,
    );

    // CR double-bordure 2026-08-11 : sous chrome carte, la CARTE porte le
    // cadre (bordure + ombre, TOUJOURS dessinés par [_maybeChrome] — largeurs
    // `ZMarkdownChromeReference.borderWidthFilled/Empty`, non configurables,
    // donc jamais de champ sans aucun cadre) ET le `fieldPadding` (le texte ne
    // colle pas au bord). La zone d'édition devient une simple surface —
    // précédent côté lecteur (`none` retire cadre ET padding
    // l'appelant habille). Sans chrome : rendu historique STRICTEMENT
    // inchangé, c'est la bordure qui matérialise le champ.
    final bool chromed = _chrome != null;
    final editor = Semantics(
      textField: true,
      label: label,
      child: chromed
          ? quill
          : DecoratedBox(
              decoration: BoxDecoration(
                border: Border.all(color: borderColor),
                borderRadius: BorderRadius.all(zTheme.radiusM),
              ),
              child: Padding(
                padding: zTheme.fieldPadding,
                child: quill,
              ),
            ),
    );

    // Toolbar : montrée pour l'éditeur compact (inline) TOUJOURS ; pour la voie
    // `controller` (legacy) selon `showToolbar` (parité STRICTE).
    final bool showToolbar = _renderMode == _RenderMode.inlineEditor
        ? true
        : widget.showToolbar;

    final Widget? toolbarRow = !showToolbar
        ? null
        : Semantics(
            container: true,
            label: '$label toolbar',
            child: Row(
              children: <Widget>[
                Expanded(
                  // Le fond de barre passe par la config Quill (transparence)
                  // + cette décoration : cf. `buildZToolbarConfig`.
                  child: zDecorateToolbar(
                    context,
                    _effectiveToolbarConfig,
                    ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight:
                            _effectiveToolbarConfig.barHeight ?? kZMinTapTarget,
                      ),
                      child: QuillSimpleToolbar(
                        controller: _quill!,
                        config: _toolbarConfig!,
                      ),
                    ),
                  ),
                ),
                if (withFullscreenToggle) _fullscreenToggleButton(context),
              ],
            ),
          );

    // Sous chrome carte, la barre est À FLEUR des bords de la carte (son fond
    // et son liseré bas traversent toute la largeur) : c'est le contenu SOUS
    // la barre qui porte le rembourrage, pas la colonne entière. Sans chrome,
    // le rembourrage vit dans la bordure de la zone d'édition — rien ne bouge.
    if (chromed) {
      return Localizations.override(
        context: context,
        delegates: const <LocalizationsDelegate<dynamic>>[
          FlutterQuillLocalizations.delegate,
        ],
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            ?toolbarRow,
            Padding(
              padding: zTheme.fieldPadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  editor,
                  if (widget.characterLimit != null) _characterCounter(context),
                ],
              ),
            ),
          ],
        ),
      );
    }

    final column = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        // le libellé n'était RENDU nulle part — il n'alimentait
        // que la sémantique et le titre du dialog plein écran. Dans un même
        // formulaire, « Titre » s'affichait au-dessus de son champ et
        // « Contenu » non : incohérence INTERNE au socle, tous les autres types
        // passant par `zFieldDecoration` (donc par un `InputDecoration.labelText`
        // visible).
        //
        // `ExcludeSemantics` est indispensable : le libellé est DÉJÀ porté
        // par le `Semantics(textField:, label:)` de l'éditeur. Sans exclusion,
        // un lecteur d'écran l'annoncerait DEUX FOIS — exactement le défaut
        // corrigé sur `ZStudyToolsItemCard` (handoff v0.4.6 §2), et la raison
        // pour laquelle un consommateur legacy s'est délibérément abstenue de le contourner.
        if (_showLabel)
          ExcludeSemantics(
            child: Padding(
              padding: const EdgeInsetsDirectional.only(bottom: 4),
              child: Text(label, style: _labelStyle(context)),
            ),
          ),
        ?toolbarRow,
        editor,
        if (widget.characterLimit != null) _characterCounter(context),
      ],
    );

    return Localizations.override(
      context: context,
      delegates: const <LocalizationsDelegate<dynamic>>[
        FlutterQuillLocalizations.delegate,
      ],
      child: column,
    );
  }

  /// Le libellé doit-il être RENDU ?
  ///
  /// Non quand l'hôte l'a explicitement désactivé, ni quand le champ n'a aucun
  /// libellé propre (`label` retombe alors sur `name`, un identifiant technique
  /// qu'il vaut mieux ne pas afficher), ni sous chrome carte : le libellé vit
  /// dans l'EN-TÊTE de la carte — le doubler produirait une annonce
  /// d'accessibilité redondante.
  bool get _showLabel =>
      widget.showLabel && _field.label != null && _chrome == null;

  /// L'EN-TÊTE de la carte doit-il porter le libellé ?
  ///
  /// Même drapeau que le libellé texte : un hôte qui pose déjà le sien
  /// (`showLabel: false`) ne doit pas le voir réapparaître dans l'en-tête —
  /// sinon le drapeau devient inopérant du seul fait que la carte est le rendu
  /// par défaut. Sans libellé propre, le champ n'affiche pas son `name`
  /// (identifiant technique).
  bool get _showChromeLabel => widget.showLabel && _field.label != null;

  /// Style du libellé — aligné sur celui d'un `InputDecoration.labelText`, pour
  /// que le champ riche s'accorde visuellement à ses voisins ( : aucune
  /// couleur ni taille en dur).
  TextStyle? _labelStyle(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return theme.inputDecorationTheme.labelStyle ??
        theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        );
  }

  /// Compteur vivant de caractères — affiché sous l'éditeur quand une
  /// [characterLimit] est fournie. Couleur d'alerte issue du thème à
  /// l'approche/au dépassement, `Semantics` lisible. Directionnel.
  ///
  /// GRANULAIRE : abonné au [ValueNotifier] de longueur — la frappe ne
  /// rebâtit QUE ce compteur (indispensable en écriture différée, où la
  /// tranche — donc la frontière value-in-slice — ne bouge plus à la frappe).
  Widget _characterCounter(BuildContext context) {
    final int limit = widget.characterLimit!;
    // Toujours non-nul ici : le compteur n'est rendu que par [_buildEditor]
    // (voie d'édition ⇒ [_initEditingController] a créé le notifier).
    final ValueNotifier<int> lengthListenable = _plainLength!;
    return ValueListenableBuilder<int>(
      valueListenable: lengthListenable,
      builder: (context, len, _) {
        final bool atLimit = len >= limit;
        final Color color = atLimit
            ? (ZcrudTheme.of(context).errorColor ??
                Theme.of(context).colorScheme.error)
            : Theme.of(context).colorScheme.onSurfaceVariant;
        final String text = '$len / $limit';
        return Padding(
          padding: const EdgeInsetsDirectional.only(top: 4, end: 4),
          child: Align(
            alignment: AlignmentDirectional.centerEnd,
            child: Semantics(
              label: 'Nombre de caractères : $len sur $limit',
              child: Text(
                text,
                textAlign: TextAlign.end,
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: color),
              ),
            ),
          ),
        );
      },
    );
  }

  /// Bouton toggle plein-écran (mode inline) — cible ≥ 48 dp, `Semantics`.
  /// Libellé résolu par le système l10n injecté (aucun texte codé ici).
  Widget _fullscreenToggleButton(BuildContext context) {
    final String expand = label(context, 'z.markdown.expand');
    return Semantics(
      button: true,
      label: expand,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: kZMinTapTarget,
          minHeight: kZMinTapTarget,
        ),
        child: IconButton(
          key: const Key('z-markdown-fullscreen-toggle'),
          icon: const Icon(Icons.fullscreen),
          tooltip: expand,
          onPressed: _openFullscreen,
        ),
      ),
    );
  }

  /// Libellé de l'affordance d'édition, résolu par le système l10n injecté.
  ///
  /// `commit` valide la saisie en cours ; sinon le libellé dépend de la
  /// PRÉSENCE de contenu — rédiger un champ vide n'est pas modifier un champ
  /// rempli.
  String _actionLabel(
    BuildContext context, {
    required bool commit,
    required bool hasContent,
  }) =>
      commit
          ? label(context, 'z.markdown.commit')
          : label(context,
              hasContent ? 'z.markdown.edit' : 'z.markdown.write');

  // ───────────────────────── Chrome carte ─────────────────────────

  /// Dégradé EFFECTIF du chrome — chaîne : paramètre hôte > seam
  /// `zResolveGradient` ([ZMarkdownFieldChrome.gradientKey], défaut = nom du
  /// champ) > rôles `primaryContainer → tertiaireContainer` (même paire mesurée
  /// que `zDerivedGradientResolver`). AUCUNE couleur legacy dans le paquet.
  (List<Color>, Color) _chromeColors(BuildContext context) {
    final ZMarkdownFieldChrome chrome = _chrome!;
    final ColorScheme scheme = Theme.of(context).colorScheme;
    final List<Color>? fromParam = chrome.gradient;
    if (fromParam != null && fromParam.isNotEmpty) {
      return (fromParam, chrome.onGradient ?? scheme.onPrimaryContainer);
    }
    final ZGradientSpec? spec =
        zResolveGradient(context, chrome.gradientKey ?? _name);
    final Gradient? g = spec?.gradient;
    if (spec != null && g != null && g.colors.isNotEmpty) {
      return (g.colors, chrome.onGradient ?? spec.onGradient);
    }
    return (
      <Color>[scheme.primaryContainer, scheme.tertiaryContainer],
      chrome.onGradient ?? scheme.onPrimaryContainer,
    );
  }

  /// Enveloppe [content] dans la carte chrome quand un chrome est effectif —
  /// sinon retourne [content] TEL QUEL.
  ///
  /// [padContent] `false` quand [content] porte DÉJÀ son propre rembourrage
  /// (cas de la barre à fleur de carte, qui doit échapper au rembourrage).
  Widget _maybeChrome(
    BuildContext context,
    Widget content, {
    required Object? value,
    required _ChromeAction action,
    bool padContent = true,
  }) {
    final ZMarkdownFieldChrome? chrome = _chrome;
    if (chrome == null) return content;
    final ThemeData theme = Theme.of(context);
    final zTheme = ZcrudTheme.of(context);
    final (List<Color> gradient, Color onGradient) = _chromeColors(context);
    final Color first = gradient.first;
    // 🔴 CHEMIN CHAUD : la carte se reconstruit à chaque frappe, donc cette
    // mesure aussi. Quand un document VIVANT existe, l'émettre en ops neutres
    // puis le redécoder par le codec ferait entrer la couture de persistance
    // dans le chemin de frappe (mesuré : 100 appels de codec pour 100
    // caractères) — le document répond directement à la question posée.
    final QuillController? live = _quill;
    final bool hasContent = live != null
        ? live.document.toPlainText().trim().isNotEmpty
        : !_isValueEmpty(value);
    final String label = _field.label ?? _field.name;

    // En-tête : puce d'icône dégradée + libellé (+ pilule d'action).
    final Widget header = Container(
      padding: ZMarkdownChromeReference.headerPadding,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: AlignmentDirectional.centerStart,
          end: AlignmentDirectional.centerEnd,
          colors: gradient
              .map((c) => c.withValues(
                  alpha: ZMarkdownChromeReference.headerGradientOpacity))
              .toList(),
        ),
        borderRadius: const BorderRadiusDirectional.only(
          topStart: ZMarkdownChromeReference.headerRadius,
          topEnd: ZMarkdownChromeReference.headerRadius,
        ),
      ),
      child: Row(
        children: <Widget>[
          Container(
            padding: ZMarkdownChromeReference.iconChipPadding,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: AlignmentDirectional.centerStart,
                end: AlignmentDirectional.centerEnd,
                colors: gradient
                    .map((c) => c.withValues(
                        alpha:
                            ZMarkdownChromeReference.iconChipGradientOpacity))
                    .toList(),
              ),
              borderRadius: const BorderRadius.all(
                ZMarkdownChromeReference.chipRadius,
              ),
            ),
            child: Icon(
              chrome.icon ?? Icons.article_rounded,
              size: ZMarkdownChromeReference.headerIconSize,
              // Puce quasi-transparente (opacité 40/255) : le fond effectif
              // est la surface — la couleur du thème y reste lisible.
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            // Libellé DÉJÀ porté par la sémantique du contenu (éditeur
            // `Semantics(textField:, label:)` / lecteur `Semantics(label:)`) —
            // même exclusion que le libellé texte historique. `Expanded` est
            // conservé même sans libellé : c'est lui qui pousse la pilule
            // d'action au bout de l'en-tête.
            child: !_showChromeLabel
                ? const SizedBox.shrink()
                : ExcludeSemantics(
                    child: chrome.labelBuilder?.call(context, label) ??
                        Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w600),
                        ),
                  ),
          ),
          if (chrome.showActionButton && action != _ChromeAction.none)
            _chromeActionPill(
              context,
              action: action,
              hasContent: hasContent,
              gradient: gradient,
              onGradient: onGradient,
            ),
        ],
      ),
    );

    final Color borderColor = hasContent
        ? first.withValues(alpha: ZMarkdownChromeReference.borderOpacity)
        : (zTheme.fieldBorderColor ?? theme.colorScheme.outlineVariant);
    final Widget card = DecoratedBox(
      decoration: BoxDecoration(
        color: zTheme.surfaceColor ?? theme.colorScheme.surface,
        borderRadius:
            const BorderRadius.all(ZMarkdownChromeReference.cardRadius),
        border: Border.all(
          color: borderColor,
          width: hasContent
              ? ZMarkdownChromeReference.borderWidthFilled
              : ZMarkdownChromeReference.borderWidthEmpty,
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: (hasContent ? first : theme.colorScheme.shadow)
                .withValues(alpha: ZMarkdownChromeReference.shadowOpacity),
            blurRadius: ZMarkdownChromeReference.shadowBlurRadius,
            offset: ZMarkdownChromeReference.shadowOffset,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          header,
          if (padContent)
            Padding(padding: zTheme.fieldPadding, child: content)
          else
            content,
        ],
      ),
    );
    return card;
  }

  /// Pilule d'action de l'en-tête — « Valider » (commit, modes
  /// éditeur) ou « Rédiger »/« Modifier » (plein-écran, mode block). Cible
  /// ≥ 48 dp (AD-13), `Semantics` bouton, dégradé paramétré.
  Widget _chromeActionPill(
    BuildContext context, {
    required _ChromeAction action,
    required bool hasContent,
    required List<Color> gradient,
    required Color onGradient,
  }) {
    final bool commit = action == _ChromeAction.commit;
    final String text =
        _actionLabel(context, commit: commit, hasContent: hasContent);
    final IconData icon = commit
        ? Icons.save_rounded
        : (hasContent ? Icons.edit_rounded : Icons.edit_note);
    void onTap() {
      if (commit) {
        // Commit EXPLICITE : écrit la valeur courante (idempotent si
        // l'auto-save a déjà tout écrit) puis rend le focus (parité save/edit
        // legacy — c'est le blur qui clôt la saisie).
        _commitDeferred();
        _focus?.unfocus();
      } else {
        unawaited(_openFullscreen());
      }
    }

    return Semantics(
      button: true,
      label: text,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: kZMinTapTarget,
          minHeight: kZMinTapTarget,
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            key: const Key('z-markdown-chrome-action'),
            borderRadius:
                const BorderRadius.all(ZMarkdownChromeReference.chipRadius),
            onTap: onTap,
            child: Center(
              child: Container(
                padding: ZMarkdownChromeReference.actionPillPadding,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: AlignmentDirectional.centerStart,
                    end: AlignmentDirectional.centerEnd,
                    colors: gradient,
                  ),
                  borderRadius: const BorderRadius.all(
                    ZMarkdownChromeReference.chipRadius,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    Icon(icon, size: 16, color: onGradient),
                    const SizedBox(width: 6),
                    Text(
                      text,
                      style: Theme.of(context)
                          .textTheme
                          .labelMedium
                          ?.copyWith(
                            color: onGradient,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Mode block : aperçu lecteur + affordance d'édition (libellé l10n).
  Widget _buildBlockPreview(BuildContext context, Object? value) {
    final bool empty = _isValueEmpty(value);
    final String actionLabel =
        _actionLabel(context, commit: false, hasContent: !empty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _buildReader(value),
        const SizedBox(height: 8),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: Semantics(
            button: true,
            label: actionLabel,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kZMinTapTarget),
              child: OutlinedButton.icon(
                key: const Key('z-markdown-block-edit'),
                icon: Icon(empty ? Icons.edit_note : Icons.edit),
                label: Text(actionLabel),
                onPressed: _openFullscreen,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// `true` si la valeur (neutre / format persisté) rend un document VIDE.
  bool _isValueEmpty(Object? value) {
    final doc = DeltaNeutralOps.decodeDefensiveDocument(_codec.decode(value));
    return doc.toPlainText().trim().isEmpty;
  }
}

/// Codec de persistance par DÉFAUT (identité Delta JSON) de
/// [ZMarkdownField.persistedValueOf].
const ZCodec _kDefaultPersistedCodec = ZDeltaCodec();
