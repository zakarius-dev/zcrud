/// `ZMultiFlashcardEditor` — édition d'un lot de flashcards en régime brouillon
/// avant un enregistrement groupé unique (invariants AD-2, AD-10, AD-13, AD-15).
///
/// ## Ce que ce widget compose (il ne réimplémente rien)
///
/// - **Brouillon en mémoire** : [ZMultiFlashcardDraftController] (régime
///   [ZEditingMode.draft]) — liste de travail pur-Flutter, aucun store (aucune
///   écriture directe vers un repository ou un store local/distant).
/// - **Sortie gardée** : `ZDiscardChangesGuard` existant (zcrud_ui_kit) — jamais
///   une garde réécrite. Le brouillon alimente son `isDirty`
///   ([ZMultiFlashcardDraftController.isDirty]).
/// - **Sélection + actions de lot** : `ZListSelectionController` + `ZBatchActionBar`
///   + `applyCommonField` (validateurs dérivés du `ZFieldSpec`, invariant AD-3) du
///   cœur — le seam d'écriture est injecté et écrit la liste en mémoire
///   (`writeRootInMemory`), jamais un store. `clearSucceededFromSelection` reste
///   au défaut `false` (édition in-place ⇒ la sélection est conservée).
/// - **Aperçu** : `ZFlashcardReviewCard` — jamais un rendu de contenu de carte
///   parallèle.
/// - **Génération IA** : `ZFlashcardGenerationSheet`/`ZFlashcardGenerationLauncher`
///   — `onGenerated` ajoute les cartes éphémères (`id == null`) à la liste de
///   travail, jamais persistées.
/// - **Split-view** : `ZResponsiveLayout` (zcrud_responsive) — grand écran :
///   liste + formulaire simultanés ; mobile : navigation liste ↔ formulaire. Aucun
///   breakpoint réécrit.
///
/// ## Rien n'est persisté avant le commit unique
///
/// La seule frontière de persistance est le callback [onCommit] injecté :
/// éditer / ajouter / supprimer / appliquer un champ commun / recevoir un lot
/// généré ne touche que la liste de travail. Le commit remet l'intégralité de
/// la liste en une seule invocation ; un échec de commit préserve le brouillon
/// dirty (aucun vidage optimiste).
library;

// `ValueListenable` n'est pas ré-exporté par `material.dart` : les tranches
// exposées au slot de formulaire le nomment explicitement.
import 'package:flutter/foundation.dart' show ValueListenable, listEquals;
import 'package:material_ui/material_ui.dart';
// `Unit` est RÉ-EXPORTÉ par `zcrud_core` (via `domain.dart` → dartz) : aucune
// dépendance directe à `dartz` (arête pubspec unique = `zcrud_ui_kit`).
import 'package:zcrud_core/zcrud_core.dart'
    show
        ZBatchAction,
        ZBatchActionKind,
        ZBatchActionBar,
        ZBatchReport,
        ZFieldSpec,
        ZFieldWidgetContext,
        ZFormController,
        ZListSelectionController,
        ZListSelectionMode,
        ZPendingInput,
        ZResult,
        ZTagsFieldWidget,
        ZcrudTheme,
        Unit,
        zRunOutsideBuild;
import 'package:zcrud_flashcard/zcrud_flashcard.dart'
    show
        ZChoice,
        ZChoicesFieldWidget,
        ZFlashcard,
        ZFlashcardEditionFields,
        ZFlashcardEditionMessages,
        ZFlashcardEditionValidator,
        ZFlashcardReviewCard,
        ZFlashcardType,
        ZTrueFalseFieldWidget;
import 'package:zcrud_responsive/zcrud_responsive.dart' show ZResponsiveLayout;
import 'package:zcrud_study_kernel/zcrud_study_kernel.dart'
    show ZFlashcardTag, ZSuggestedTag;
import 'package:zcrud_ui_kit/zcrud_ui_kit.dart' show ZDiscardChangesGuard;

import '../domain/z_flashcard_generation_port.dart';
import 'z_flashcard_generation_controller.dart';
import 'z_flashcard_generation_sheet.dart';
import 'z_multi_flashcard_editor_controller.dart';

/// Cible de taille interactive minimale (invariant AD-13).
const double _kMinTapTarget = 48.0;

/// Signature du commit unique : remet l'intégralité de la liste de
/// travail à l'appelant. Retourne un `Either<ZFailure, Unit>` — un `Left` laisse
/// le brouillon dirty intact, un `Right` valide le brouillon.
typedef ZFlashcardBatchCommit = Future<ZResult<Unit>> Function(
  List<ZFlashcard> cards,
);

/// Champ texte du formulaire de carte, adressé par un slot de rendu injecté.
///
/// Sert de discriminant à [ZFlashcardFieldBuilder] : une application qui
/// partage une même fabrique entre plusieurs champs distingue le champ courant
/// par cette valeur, jamais par son libellé (qui est localisé).
enum ZFlashcardEditorField {
  /// Question de la carte (recto) — le seul champ non nullable.
  question,

  /// Réponse de la carte (verso).
  answer,

  /// Explication associée à la réponse.
  explanation,

  /// Indice.
  hint,
}

/// Ce qu'un slot de rendu de champ reçoit pour rendre un champ de texte.
///
/// [controller] est le controller STABLE du champ (créé une fois, jamais
/// recréé au rebuild — invariant AD-2). L'éditeur l'ÉCOUTE : tout texte écrit
/// dedans par le widget injecté est publié dans le brouillon, exactement comme
/// une frappe dans le champ par défaut. Le widget injecté ne doit donc ni
/// remplacer ce controller par le sien, ni oublier de l'alimenter — sans quoi
/// la saisie n'atteint jamais la carte.
///
/// [onEditingComplete] est la voie de FIN DE SAISIE : elle publie la valeur
/// courante et rafraîchit l'aperçu de la carte. Le champ par défaut l'invoque
/// sur `TextField.onEditingComplete` ; un widget injecté l'invoque quand sa
/// propre saisie se termine (perte de focus, validation).
@immutable
class ZFlashcardFieldSlot {
  /// Construit le contexte d'un champ remis au slot de rendu.
  const ZFlashcardFieldSlot({
    required this.field,
    required this.controller,
    required this.label,
    required this.onEditingComplete,
  });

  /// Champ adressé (discriminant STABLE, indépendant de la langue).
  final ZFlashcardEditorField field;

  /// Controller STABLE du champ — à alimenter pour que la saisie soit publiée.
  final TextEditingController controller;

  /// Libellé LOCALISÉ INJECTÉ du champ (i18n).
  final String label;

  /// Fin de saisie : publie la valeur et rafraîchit l'aperçu.
  final VoidCallback onEditingComplete;
}

/// Slot de rendu d'un champ texte du formulaire de carte.
///
/// Permet à l'application hôte de substituer son propre éditeur (rich-text,
/// Markdown, formules…) au champ de texte simple, sans qu'aucune dépendance
/// d'édition riche n'entre dans ce package. Absent pour un champ ⇒ le champ de
/// texte par défaut est rendu, inchangé.
typedef ZFlashcardFieldBuilder = Widget Function(
  BuildContext context,
  ZFlashcardFieldSlot slot,
);

/// Ce qu'un slot de formulaire COMPLET reçoit pour éditer une carte du lot.
///
/// Là où [ZFlashcardFieldSlot] substitue **un champ de texte**, ce contexte
/// remet **toute** la carte : l'application monte son propre formulaire dans
/// l'ossature de lot (liste, sélection, suppression groupée, aperçu, commit
/// unique) sans rien réécrire de cette ossature.
///
/// ## Écrire dans le brouillon
///
/// Chaque `onXxxChanged` publie **dans la carte du brouillon** : la validation
/// bloquante et le commit unique voient donc l'écriture, exactement comme une
/// frappe dans le formulaire par défaut. Écrire ailleurs (un état local au
/// widget de l'application) laisserait le brouillon inchangé et la saisie
/// serait perdue au commit.
///
/// [controllerOf] rend le controller **STABLE** du champ de texte demandé
/// (créé une fois, jamais recréé au rebuild). Il est ÉCOUTÉ tant que ce slot
/// est monté : le texte qu'un widget y écrit est publié sans autre appel. Le
/// remplacer par un controller local coupe cette voie.
///
/// [type], [choices], [isTrue] et [tagIds] sont les tranches courantes de la
/// carte : chacune s'observe séparément (`ValueListenableBuilder`), de sorte
/// qu'un champ ne se reconstruit pas quand un autre change.
@immutable
class ZFlashcardCardFormSlot {
  /// Construit le contexte remis au slot de formulaire complet.
  const ZFlashcardCardFormSlot({
    required this.card,
    required this.controllerOf,
    required this.type,
    required this.choices,
    required this.isTrue,
    required this.tagIds,
    required this.labels,
    required this.onQuestionChanged,
    required this.onAnswerChanged,
    required this.onExplanationChanged,
    required this.onHintChanged,
    required this.onTypeChanged,
    required this.onChoicesChanged,
    required this.onIsTrueChanged,
    required this.onTagIdsChanged,
    required this.onEditingComplete,
    required this.validate,
  });

  /// Carte VIVANTE du brouillon (relue à chaque reconstruction) — jamais un
  /// instantané figé au montage.
  final ZFlashcard card;

  /// Controller STABLE du champ de texte demandé — à alimenter (ou à laisser
  /// alimenter par un `TextField`) pour que la saisie soit publiée.
  final TextEditingController Function(ZFlashcardEditorField field) controllerOf;

  /// Tranche du type de carte.
  final ValueListenable<ZFlashcardType> type;

  /// Tranche des choix (QCM) — `null` tant qu'aucun choix n'existe.
  final ValueListenable<List<ZChoice>?> choices;

  /// Tranche de la valeur vrai/faux — `null` tant qu'aucune valeur n'est posée.
  final ValueListenable<bool?> isTrue;

  /// Tranche des identifiants de balises.
  final ValueListenable<List<String>> tagIds;

  /// Libellés LOCALISÉS injectés du multi-éditeur.
  final ZMultiFlashcardEditorLabels labels;

  /// Publie l'énoncé (recto).
  final ValueChanged<String> onQuestionChanged;

  /// Publie la réponse (`null` ou vide ⇒ aucune réponse).
  final ValueChanged<String?> onAnswerChanged;

  /// Publie l'explication (`null` ou vide ⇒ aucune explication).
  final ValueChanged<String?> onExplanationChanged;

  /// Publie l'indice (`null` ou vide ⇒ aucun indice).
  final ValueChanged<String?> onHintChanged;

  /// Publie le type de carte.
  final ValueChanged<ZFlashcardType> onTypeChanged;

  /// Publie les choix du QCM (`null` ⇒ aucun choix).
  final ValueChanged<List<ZChoice>?> onChoicesChanged;

  /// Publie la valeur vrai/faux (`null` ⇒ aucune sélection).
  final ValueChanged<bool?> onIsTrueChanged;

  /// Publie les identifiants de balises.
  final ValueChanged<List<String>> onTagIdsChanged;

  /// Fin de saisie : publie la valeur courante et rafraîchit l'aperçu.
  final VoidCallback onEditingComplete;

  /// Message d'invalidité de la carte telle qu'elle est actuellement saisie,
  /// ou `null` si elle est valide. C'est **la même règle** que celle qui
  /// bloque le commit : l'afficher au fil de la saisie n'introduit aucune
  /// divergence.
  final String? Function() validate;
}

/// Slot de rendu du formulaire COMPLET d'une carte du lot.
///
/// Absent ⇒ le formulaire du multi-éditeur est rendu. Présent ⇒ il remplace
/// **entièrement** ce formulaire : aucun champ n'est alors rendu deux fois.
typedef ZFlashcardCardFormBuilder = Widget Function(
  BuildContext context,
  ZFlashcardCardFormSlot slot,
);

/// Règle de validité d'une carte du lot : message d'invalidité, ou `null` si
/// la carte est valide.
///
/// Une carte invalide **bloque le commit** du lot entier et le message est
/// rapporté à l'écran. Absente, la règle du socle s'applique (énoncé requis ;
/// un QCM exige au moins deux choix dont au moins un correct).
typedef ZFlashcardCardValidator = String? Function(ZFlashcard card);

/// Un champ commun applicable à la sélection — déclaré en données.
///
/// [spec] porte les validateurs (dérivés par `applyCommonField` via
/// `ZValidatorCompiler.compile` — mêmes validateurs que le formulaire
/// unitaire, invariant AD-3) ; [label] est le libellé localisé injecté (i18n) ;
/// [apply] mappe la valeur candidate sur la carte (édition in memory par
/// `copyWith`, jamais un store).
@immutable
class ZMultiFlashcardCommonField {
  /// Construit un champ commun applicable à la sélection.
  const ZMultiFlashcardCommonField({
    required this.spec,
    required this.label,
    required this.apply,
  });

  /// Spec du champ (source unique des validateurs, invariant AD-3).
  final ZFieldSpec spec;

  /// Libellé LOCALISÉ INJECTÉ du champ (i18n).
  final String label;

  /// Mappe la valeur candidate sur la carte (in-memory `copyWith`).
  final ZFlashcard Function(ZFlashcard card, String? value) apply;
}

/// Configuration optionnelle du flux de génération IA intégré au
/// multi-éditeur. Absente ⇒ l'option « Générer » est absente de l'arbre
/// (jamais grisée — patron `ZFlashcardGenerationLauncher`).
@immutable
class ZMultiFlashcardGeneration {
  /// Construit la configuration de génération.
  const ZMultiFlashcardGeneration({
    required this.port,
    required this.messages,
    required this.labels,
    required this.sources,
    required this.launcherLabel,
    this.suggestedTags = const <ZSuggestedTag>[],
    this.existingTags = const <ZFlashcardTag>[],
    this.languageTag,
    this.initialModelId,
  });

  /// Port advisory/faillible (injecté par l'application hôte).
  final ZFlashcardGenerationPort port;

  /// Messages d'échec injectés (transmis à la feuille).
  final ZFlashcardGenerationMessages messages;

  /// Libellés injectés de la feuille de génération.
  final ZFlashcardGenerationLabels labels;

  /// Options de source (construites depuis `ZSourceRegistry`).
  final List<ZGenerationSourceOption> sources;

  /// Libellé LOCALISÉ du point d'entrée « Générer avec l'IA ».
  final String launcherLabel;

  /// Tags suggérés (pré-cochés à la confirmation).
  final List<ZSuggestedTag> suggestedTags;

  /// Tags existants (garde anti-doublon de l'éditeur de tags).
  final List<ZFlashcardTag> existingTags;

  /// Langue souhaitée (BCP-47), transmise verbatim.
  final String? languageTag;

  /// `modelId` OPAQUE pré-rempli.
  final String? initialModelId;
}

/// Libellés localisés injectés du multi-éditeur (i18n — invariant AD-13 /
/// invariant FR-26 : aucun libellé en dur).
@immutable
class ZMultiFlashcardEditorLabels {
  /// Construit les libellés injectés.
  const ZMultiFlashcardEditorLabels({
    required this.addCardLabel,
    required this.deleteSelectedLabel,
    required this.commitLabel,
    required this.applyCommonLabel,
    required this.selectAllLabel,
    required this.emptyState,
    required this.detailPlaceholder,
    required this.backToListLabel,
    required this.questionLabel,
    required this.answerLabel,
    required this.explanationLabel,
    required this.hintLabel,
    required this.typeLabel,
    required this.commonFieldPickerLabel,
    required this.commonValueLabel,
    required this.previewTitle,
    required this.commitSucceeded,
    required this.commitFailed,
    required this.selectCardSemanticLabel,
    required this.countLabelBuilder,
    required this.applyReportBuilder,
    this.typeLabels = const <ZFlashcardType, String>{},
    this.choicesLabel,
    this.addChoiceLabel,
    this.trueFalseLabel,
    this.trueLabel,
    this.falseLabel,
    this.tagsLabel,
    this.editionMessages,
    this.discardTitle,
    this.discardMessage,
    this.discardConfirmLabel,
    this.discardCancelLabel,
  });

  /// Bouton « ajouter une carte vierge ».
  final String addCardLabel;

  /// Bouton « supprimer la sélection ».
  final String deleteSelectedLabel;

  /// Bouton « enregistrer le lot » (commit unique).
  final String commitLabel;

  /// Bouton « appliquer à la sélection » (champ commun).
  final String applyCommonLabel;

  /// Libellé a11y du bouton « tout sélectionner ».
  final String selectAllLabel;

  /// Message d'état vide (aucune carte).
  final String emptyState;

  /// Message du volet détail quand aucune carte n'est sélectionnée.
  final String detailPlaceholder;

  /// Libellé a11y du retour à la liste (navigation mobile).
  final String backToListLabel;

  /// Libellé du champ « question ».
  final String questionLabel;

  /// Libellé du champ « réponse ».
  final String answerLabel;

  /// Libellé du champ « explication ».
  final String explanationLabel;

  /// Libellé du champ « indice ».
  final String hintLabel;

  /// Libellé du sélecteur de type.
  final String typeLabel;

  /// Libellé du sélecteur de champ commun.
  final String commonFieldPickerLabel;

  /// Libellé du champ de valeur commune.
  final String commonValueLabel;

  /// Titre de l'aire d'aperçu.
  final String previewTitle;

  /// Message de succès du commit.
  final String commitSucceeded;

  /// Message d'échec du commit (préfixe ; la cause `ZFailure` peut le compléter).
  final String commitFailed;

  /// Libellé a11y de la case de sélection d'une carte (indexée à partir de 1).
  final String Function(int oneBasedIndex) selectCardSemanticLabel;

  /// Libellé LOCALISÉ du badge compteur de sélection.
  final String Function(int selectedCount) countLabelBuilder;

  /// Message LOCALISÉ résumant un `ZBatchReport` d'application de champ commun.
  final String Function(ZBatchReport report) applyReportBuilder;

  /// Libellés par type de carte (repli `type.name` si absent).
  final Map<ZFlashcardType, String> typeLabels;

  // Libellés des champs que le formulaire de carte monte selon le type. Ils
  // sont NULLABLES et non défaillis ici à dessein : omettre un libellé laisse
  // s'appliquer le défaut du widget d'édition correspondant — un libellé de
  // repli écrit ici serait un libellé en dur de plus (invariant FR-26).

  /// Libellé du champ d'édition des choix (QCM).
  final String? choicesLabel;

  /// Libellé de l'action « ajouter un choix » (QCM).
  final String? addChoiceLabel;

  /// Libellé du champ vrai/faux.
  final String? trueFalseLabel;

  /// Libellé de l'option « vrai ».
  final String? trueLabel;

  /// Libellé de l'option « faux ».
  final String? falseLabel;

  /// Libellé du champ des balises.
  final String? tagsLabel;

  /// Messages d'invalidité de carte (énoncé requis, règles du QCM) rapportés
  /// quand le commit est refusé.
  final ZFlashcardEditionMessages? editionMessages;

  /// Titre du dialogue d'abandon de la saisie.
  final String? discardTitle;

  /// Message du dialogue d'abandon de la saisie.
  final String? discardMessage;

  /// Libellé de confirmation du dialogue d'abandon.
  final String? discardConfirmLabel;

  /// Libellé d'annulation du dialogue d'abandon.
  final String? discardCancelLabel;
}

/// Éditeur d'un lot de flashcards en régime brouillon.
class ZMultiFlashcardEditor extends StatefulWidget {
  /// Construit le multi-éditeur.
  ///
  /// - [initialCards] : lot initial (souvent vide, ou un lot rentré pour édition) ;
  /// - [onCommit] : seul franchissement de la frontière de persistance ;
  /// - [labels] : libellés localisés injectés (i18n) ;
  /// - [commonFields] : champs communs applicables à la sélection ;
  /// - [generation] : configuration optionnelle du flux de génération ;
  /// - [newCardBuilder] : fabrique de carte vierge (défaut : question vide,
  ///   `id == null` ⇒ éphémère) ;
  /// - [selection] : contrôleur de sélection injecté (sinon créé et possédé —
  ///   propriétaire unique de son cycle de vie) ;
  /// - [rowContentBuilder] : slot de rendu du RÉSUMÉ de ligne (défaut : la
  ///   question thématisée) — hissé pour la garde SM-1 (compteur de builds) ;
  /// - [fieldBuilders] : slots de rendu des champs texte du formulaire de carte
  ///   (défaut : le champ de texte simple pour chacun) ;
  /// - [cardFormBuilder] : slot de rendu du formulaire de carte ENTIER (défaut :
  ///   le formulaire du multi-éditeur) ;
  /// - [cardValidator] : règle de validité d'une carte, qui conditionne le
  ///   commit (défaut : la règle du socle).
  const ZMultiFlashcardEditor({
    required this.onCommit,
    required this.labels,
    this.initialCards = const <ZFlashcard>[],
    this.commonFields = const <ZMultiFlashcardCommonField>[],
    this.generation,
    this.newCardBuilder,
    this.selection,
    this.rowContentBuilder,
    this.fieldBuilders,
    this.cardFormBuilder,
    this.cardValidator,
    super.key,
  });

  /// Lot initial (snapshot de référence du *dirty*).
  final List<ZFlashcard> initialCards;

  /// Commit unique injecté.
  final ZFlashcardBatchCommit onCommit;

  /// Libellés LOCALISÉS injectés.
  final ZMultiFlashcardEditorLabels labels;

  /// Champs communs applicables à la sélection.
  final List<ZMultiFlashcardCommonField> commonFields;

  /// Configuration optionnelle de génération IA.
  final ZMultiFlashcardGeneration? generation;

  /// Fabrique de carte vierge éphémère (défaut : question vide).
  final ZFlashcard Function()? newCardBuilder;

  /// Contrôleur de sélection INJECTÉ (sinon créé/possédé). Propriétaire UNIQUE.
  final ZListSelectionController? selection;

  /// Slot de rendu du résumé de ligne (défaut : question thématisée).
  final Widget Function(BuildContext context, ZFlashcard card)? rowContentBuilder;

  /// Slots de rendu des champs texte du formulaire de carte, par champ.
  ///
  /// Une entrée absente (ou la table entière absente) ⇒ le champ de texte
  /// simple est rendu, inchangé. Une entrée présente remplace ce champ par le
  /// widget que l'application construit : c'est le point d'injection d'un
  /// éditeur riche (Markdown, formules, tableaux) sans qu'aucune dépendance
  /// d'édition riche n'entre dans ce package.
  ///
  /// Le widget injecté reçoit le controller STABLE du champ ; l'éditeur
  /// l'écoute, donc tout texte qu'il y écrit est publié dans le brouillon
  /// (cf. [ZFlashcardFieldSlot]).
  final Map<ZFlashcardEditorField, ZFlashcardFieldBuilder>? fieldBuilders;

  /// Slot de rendu du formulaire de carte ENTIER.
  ///
  /// Absent ⇒ le formulaire du multi-éditeur est rendu. Présent ⇒ il le
  /// **remplace** : l'application monte son propre formulaire dans l'ossature
  /// de lot (liste, sélection, suppression groupée, aperçu, commit unique),
  /// et le socle ne rend alors aucun champ lui-même — jamais de doublon.
  ///
  /// Ce slot l'emporte sur [fieldBuilders] : rendre un formulaire entier rend
  /// sans objet la substitution champ par champ.
  final ZFlashcardCardFormBuilder? cardFormBuilder;

  /// Règle de validité d'une carte, appliquée à **toutes** les cartes du lot
  /// avant le commit. Une carte invalide bloque le commit, focalise la carte
  /// fautive et rapporte le message à l'écran.
  ///
  /// Absente ⇒ la règle du socle (énoncé requis ; un QCM exige au moins deux
  /// choix dont au moins un correct). Une application qui porte ses propres
  /// règles la remplace ; `(card) => null` désactive tout blocage.
  final ZFlashcardCardValidator? cardValidator;

  /// Clé de test du volet liste.
  static const ValueKey<String> listPaneKey =
      ValueKey<String>('z-multi-editor-list');

  /// Clé de test du volet détail.
  static const ValueKey<String> detailPaneKey =
      ValueKey<String>('z-multi-editor-detail');

  /// Clé de test du bouton de commit.
  static const ValueKey<String> commitButtonKey =
      ValueKey<String>('z-multi-editor-commit');

  /// Clé de test du bouton « ajouter une carte ».
  static const ValueKey<String> addButtonKey =
      ValueKey<String>('z-multi-editor-add');

  @override
  State<ZMultiFlashcardEditor> createState() => _ZMultiFlashcardEditorState();
}

class _ZMultiFlashcardEditorState extends State<ZMultiFlashcardEditor> {
  late final ZMultiFlashcardDraftController _draft;
  late final ZListSelectionController _selection;
  bool _ownsSelection = false;

  /// Clé de travail de la carte affichée dans le volet détail (`null` = aucune).
  late final ValueNotifier<String?> _focusedKey;

  /// Place du formulaire de la carte affichée. Changer de disposition (rotation)
  /// le déplace sans vider ce qui y est tapé ; changer de carte le recrée.
  GlobalKey _formPlace = GlobalKey();

  /// Une valeur commune vient d'être appliquée : le formulaire affiché relit sa
  /// carte.
  final ValueNotifier<int> _commonApplied = ValueNotifier<int>(0);

  late final Listenable _detailPane =
      Listenable.merge(<Listenable>[_focusedKey, _commonApplied]);

  /// Jeton de rafraîchissement de l'aperçu (bump à la fin d'édition d'un champ) —
  /// l'aperçu ne se reconstruit PAS à chaque frappe (SM-1).
  late final ValueNotifier<int> _previewTick;

  /// Message transitoire (commit / application de champ commun) — région live a11y.
  late final ValueNotifier<String?> _statusMessage;

  /// Index du champ commun sélectionné dans le panneau « appliquer ».
  late final ValueNotifier<int> _commonFieldIndex;

  /// Controller stable de la valeur commune (créé une fois — invariant AD-2).
  late final TextEditingController _commonValueController;

  /// Porte la saisie de carte affichée et pas encore publiée. Aucun champ n'y
  /// écrit de valeur : le brouillon reste [_draft].
  final ZFormController _pending = ZFormController();

  /// Cartes modifiées, ou saisie pas encore publiée.
  final ValueNotifier<bool> _unsaved = ValueNotifier<bool>(false);

  /// Garde de commit en vol : un second tap pendant qu'un commit est
  /// en cours est ignoré ⇒ exactement une salve par intention utilisateur.
  bool _isCommitting = false;

  @override
  void initState() {
    super.initState();
    _draft = ZMultiFlashcardDraftController(initialCards: widget.initialCards);
    final injected = widget.selection;
    if (injected != null) {
      _selection = injected;
    } else {
      _selection =
          ZListSelectionController(mode: ZListSelectionMode.multiple);
      _ownsSelection = true;
    }
    _focusedKey = ValueNotifier<String?>(null);
    _previewTick = ValueNotifier<int>(0);
    _statusMessage = ValueNotifier<String?>(null);
    _commonFieldIndex = ValueNotifier<int>(0);
    _commonValueController = TextEditingController();
    _draft.orderKeys.addListener(_reconcileFocus);
    _draft.isDirty.addListener(_syncUnsaved);
    _pending.hasPendingInput.addListener(_syncUnsaved);
    // Avant que le volet ne change de carte : le champ est encore monté.
    _focusedKey.addListener(_pending.commitPendingInputs);
    _focusedKey.addListener(_renewFormPlace);
  }

  void _renewFormPlace() => _formPlace = GlobalKey();

  void _syncUnsaved() =>
      _unsaved.value = _draft.isDirty.value || _pending.hasPendingInput.value;

  void _setPendingInput(ZPendingInput? input) => zRunOutsideBuild(
      () => _pending.setPendingInput('card', this, input));

  /// Si la carte focalisée a disparu (suppression), retombe sur « aucune »
  /// (invariant AD-10).
  void _reconcileFocus() {
    final key = _focusedKey.value;
    if (key != null && _draft.cardOf(key) == null) {
      _focusedKey.value = null;
    }
  }

  @override
  void dispose() {
    _draft.orderKeys.removeListener(_reconcileFocus);
    _draft.dispose();
    _pending.dispose();
    _unsaved.dispose();
    if (_ownsSelection) _selection.dispose();
    _focusedKey.dispose();
    _commonApplied.dispose();
    _previewTick.dispose();
    _statusMessage.dispose();
    _commonFieldIndex.dispose();
    _commonValueController.dispose();
    super.dispose();
  }

  ZFlashcard _blankCard() =>
      widget.newCardBuilder?.call() ?? const ZFlashcard(question: '');

  void _addCard() {
    final key = _draft.addBlank(_blankCard());
    _focusedKey.value = key; // navigue vers le formulaire (mobile) / focalise.
  }

  void _deleteSelected() {
    final selected = _selection.selectedIds.value;
    if (selected.isEmpty) return;
    _draft.removeKeys(selected);
    _selection.clearSelection();
  }

  /// Message d'invalidité de [card] selon la règle effective (celle injectée
  /// par l'application, à défaut celle du socle).
  String? _cardError(ZFlashcard card) {
    final injected = widget.cardValidator;
    if (injected != null) return injected(card);
    // Règle du socle : source unique partagée avec le formulaire unitaire —
    // aucune règle réécrite ici.
    final errors = ZFlashcardEditionValidator.validate(
      <String, Object?>{
        'question': card.question,
        'type': card.type,
        'choices': card.choices,
      },
      messages: widget.labels.editionMessages ??
          ZFlashcardEditionValidator.defaultMessages,
    );
    return errors.isEmpty ? null : errors.values.first;
  }

  Future<void> _commit() async {
    // Garde de ré-entrance — un double-tap ne déclenche qu'une salve.
    if (_isCommitting) return;
    _isCommitting = true;
    _pending.commitPendingInputs();
    try {
      // Une carte invalide ne franchit jamais la frontière de persistance : le
      // lot entier est retenu, la carte fautive est focalisée et la cause est
      // rapportée. Le brouillon reste intact (aucune perte).
      for (final key in _draft.keys) {
        final card = _draft.cardOf(key);
        if (card == null) continue;
        final error = _cardError(card);
        if (error != null) {
          _focusedKey.value = key;
          _statusMessage.value = error;
          return;
        }
      }
      final result = await _draft.commit(widget.onCommit);
      if (!mounted) return;
      // Message d'échec localisé seul — on n'accole pas la
      // `ZFailure.message` brute (non localisée, pouvant porter une trace
      // technique). Le contrôleur préserve la liste ⇒ aucune perte.
      _statusMessage.value = result.fold(
        (failure) => widget.labels.commitFailed,
        (_) => widget.labels.commitSucceeded,
      );
    } finally {
      _isCommitting = false;
    }
  }

  Future<void> _applyCommonField() async {
    final fields = widget.commonFields;
    if (fields.isEmpty) return;
    final index = _commonFieldIndex.value.clamp(0, fields.length - 1);
    final field = fields[index];
    final value = _commonValueController.text;
    // Validateurs dérivés du `ZFieldSpec` (source unique, invariant AD-3). Le
    // seam `writeRoot` écrit la liste en mémoire (jamais un store). Le défaut
    // `clearSucceededFromSelection: false` : édition in-place ⇒ la sélection
    // est conservée pour enchaîner un deuxième champ.
    final report = await _selection.applyCommonField(
      field: field.spec,
      value: value,
      writeRoot: (key, _, candidate) =>
          _draft.writeRootInMemory(key, (card) => field.apply(card, candidate)),
    );
    if (!mounted) return;
    _commonApplied.value++;
    _statusMessage.value = widget.labels.applyReportBuilder(report);
  }

  void _openGeneration() {
    final generation = widget.generation;
    if (generation == null) return;
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
        ),
        child: ZFlashcardGenerationSheet(
          port: generation.port,
          messages: generation.messages,
          labels: generation.labels,
          sources: generation.sources,
          suggestedTags: generation.suggestedTags,
          existingTags: generation.existingTags,
          languageTag: generation.languageTag,
          initialModelId: generation.initialModelId,
          // Le lot éphémère est ajouté à la liste de travail — jamais
          // persisté. Un lot vide (échec / Right([])) est un no-op.
          onGenerated: (cards, _) {
            _draft.addGenerated(cards);
            Navigator.of(sheetContext).pop();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Sortie gardée par `ZDiscardChangesGuard` existant (jamais réécrit).
    return ZDiscardChangesGuard(
      isDirty: _unsaved,
      onDiscard: _draft.discardToSnapshot,
      // Libellés du dialogue d'abandon : relayés tels quels. Un libellé absent
      // reste `null` et laisse s'appliquer le repli neutre de la garde — aucun
      // libellé de repli n'est écrit ici (invariant FR-26).
      title: widget.labels.discardTitle,
      message: widget.labels.discardMessage,
      confirmLabel: widget.labels.discardConfirmLabel,
      cancelLabel: widget.labels.discardCancelLabel,
      // Split-view responsive via `ZResponsiveLayout` (aucun breakpoint
      // réécrit). Compact (< 600) : navigation liste ↔ formulaire ; medium/
      // expanded (≥ 600) : les deux volets simultanés.
      child: ZResponsiveLayout(
        compact: _buildMobile,
        medium: _buildSplit,
        expanded: _buildSplit,
      ),
    );
  }

  Widget _buildSplit(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Expanded(child: _buildListPane(context)),
        SizedBox(width: theme.gapM),
        Expanded(child: _buildDetailPane(context, showBack: false)),
      ],
    );
  }

  Widget _buildMobile(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: _focusedKey,
      builder: (context, focused, _) => focused == null
          ? _buildListPane(context)
          : _buildDetailPane(context, showBack: true),
    );
  }

  // ---------------------------------------------------------------------------
  // Volet LISTE (sélection + actions de lot + champ commun).
  // ---------------------------------------------------------------------------

  Widget _buildListPane(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    final labels = widget.labels;
    return Column(
      key: ZMultiFlashcardEditor.listPaneKey,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildActionRow(theme, labels),
        SizedBox(height: theme.gapS),
        ZBatchActionBar(
          controller: _selection,
          countLabelBuilder: labels.countLabelBuilder,
          selectAllLabel: labels.selectAllLabel,
          onSelectAll: () => _selection.selectAll(_draft.keys),
          actions: <ZBatchAction>[
            ZBatchAction(
              kind: ZBatchActionKind.delete,
              label: labels.deleteSelectedLabel,
              icon: Icons.delete,
              onSelected: _deleteSelected,
            ),
          ],
        ),
        if (widget.commonFields.isNotEmpty) _buildCommonFieldPanel(theme, labels),
        _buildStatusMessage(theme),
        SizedBox(height: theme.gapS),
        Expanded(child: _buildList(theme, labels)),
      ],
    );
  }

  Widget _buildActionRow(ZcrudTheme theme, ZMultiFlashcardEditorLabels labels) {
    return Wrap(
      spacing: theme.gapM,
      runSpacing: theme.gapS,
      children: <Widget>[
        _minTarget(
          ElevatedButton.icon(
            key: ZMultiFlashcardEditor.addButtonKey,
            onPressed: _addCard,
            icon: const Icon(Icons.add),
            label: Text(labels.addCardLabel, textAlign: TextAlign.center),
          ),
        ),
        _minTarget(
          ElevatedButton.icon(
            key: ZMultiFlashcardEditor.commitButtonKey,
            onPressed: _commit,
            icon: const Icon(Icons.save_alt),
            label: Text(labels.commitLabel, textAlign: TextAlign.center),
          ),
        ),
        if (widget.generation != null)
          // Invariant AD-13 : cible ≥ 48 dp comme les autres actions de la barre.
          _minTarget(
            ZFlashcardGenerationLauncher(
              label: widget.generation!.launcherLabel,
              port: widget.generation!.port,
              onPressed: (_) => _openGeneration(),
            ),
          ),
      ],
    );
  }

  Widget _buildCommonFieldPanel(
      ZcrudTheme theme, ZMultiFlashcardEditorLabels labels) {
    final fields = widget.commonFields;
    return Padding(
      padding: EdgeInsetsDirectional.only(top: theme.gapS),
      child: Row(
        children: <Widget>[
          ValueListenableBuilder<int>(
            valueListenable: _commonFieldIndex,
            builder: (context, index, _) => DropdownButton<int>(
              key: const ValueKey<String>('z-multi-editor-common-picker'),
              value: index.clamp(0, fields.length - 1),
              onChanged: (v) {
                if (v != null) _commonFieldIndex.value = v;
              },
              items: <DropdownMenuItem<int>>[
                for (var i = 0; i < fields.length; i++)
                  DropdownMenuItem<int>(
                    value: i,
                    child: Text(fields[i].label, textAlign: TextAlign.start),
                  ),
              ],
            ),
          ),
          SizedBox(width: theme.gapM),
          Expanded(
            child: TextField(
              key: const ValueKey<String>('z-multi-editor-common-value'),
              controller: _commonValueController,
              textAlign: TextAlign.start,
              decoration: InputDecoration(labelText: labels.commonValueLabel),
            ),
          ),
          SizedBox(width: theme.gapM),
          _minTarget(
            ElevatedButton(
              key: const ValueKey<String>('z-multi-editor-apply-common'),
              onPressed: _applyCommonField,
              child: Text(labels.applyCommonLabel, textAlign: TextAlign.center),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusMessage(ZcrudTheme theme) {
    return ValueListenableBuilder<String?>(
      valueListenable: _statusMessage,
      builder: (context, message, _) {
        if (message == null || message.isEmpty) return const SizedBox.shrink();
        return Padding(
          padding: EdgeInsetsDirectional.only(top: theme.gapS),
          child: Semantics(
            liveRegion: true,
            child: Text(
              message,
              key: const ValueKey<String>('z-multi-editor-status'),
              textAlign: TextAlign.start,
            ),
          ),
        );
      },
    );
  }

  Widget _buildList(ZcrudTheme theme, ZMultiFlashcardEditorLabels labels) {
    // SM-1 : la liste n'écoute QUE la tranche STRUCTURELLE `orderKeys` — éditer
    // un champ (`updateCard`) ne l'émet PAS ⇒ la liste ne se reconstruit pas à la
    // frappe. Ajout/suppression/champ commun/lot généré l'émettent (recalcul).
    return ValueListenableBuilder<List<String>>(
      valueListenable: _draft.orderKeys,
      builder: (context, keys, _) {
        if (keys.isEmpty) {
          return Align(
            alignment: AlignmentDirectional.topStart,
            child: Text(
              labels.emptyState,
              key: const ValueKey<String>('z-multi-editor-empty'),
              textAlign: TextAlign.start,
            ),
          );
        }
        return ListView.builder(
          itemCount: keys.length,
          itemBuilder: (context, i) => _buildRow(theme, labels, keys[i], i),
        );
      },
    );
  }

  Widget _buildRow(
    ZcrudTheme theme,
    ZMultiFlashcardEditorLabels labels,
    String key,
    int index,
  ) {
    final card = _draft.cardOf(key);
    if (card == null) return const SizedBox.shrink();
    final content = widget.rowContentBuilder?.call(context, card) ??
        Text(card.question, textAlign: TextAlign.start);
    // Invariant AD-13 : la ligne porte deux actionnables indépendants — la
    // bascule de sélection (Checkbox) et l'ouverture du volet détail (InkWell).
    // On ne les fusionne pas (pas de `MergeSemantics`) : la fusion masquerait
    // l'une des deux actions de tap au lecteur d'écran (une seule survivrait).
    // Chaque nœud reste annoncé et actionnable séparément. Le libellé de la
    // case reste explicite.
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: _kMinTapTarget),
      child: Row(
        children: <Widget>[
          ValueListenableBuilder<Set<String>>(
            valueListenable: _selection.selectedIds,
            builder: (context, selected, _) => Semantics(
              label: labels.selectCardSemanticLabel(index + 1),
              child: Checkbox(
                value: selected.contains(key),
                onChanged: (_) => _selection.toggle(key),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: () => _focusedKey.value = key,
              child: Padding(
                padding: EdgeInsetsDirectional.symmetric(
                  vertical: theme.gapS,
                  horizontal: theme.gapS,
                ),
                child: content,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Volet détail (formulaire de carte + aperçu).
  // ---------------------------------------------------------------------------

  Widget _buildDetailPane(BuildContext context, {required bool showBack}) {
    final theme = ZcrudTheme.of(context);
    final labels = widget.labels;
    return ListenableBuilder(
      listenable: _detailPane,
      builder: (context, _) {
        final key = _focusedKey.value;
        final card = key == null ? null : _draft.cardOf(key);
        if (key == null || card == null) {
          return Align(
            key: ZMultiFlashcardEditor.detailPaneKey,
            alignment: AlignmentDirectional.topStart,
            child: Text(labels.detailPlaceholder, textAlign: TextAlign.start),
          );
        }
        return SingleChildScrollView(
          key: ZMultiFlashcardEditor.detailPaneKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              if (showBack)
                _minTarget(
                  TextButton.icon(
                    onPressed: () => _focusedKey.value = null,
                    icon: const Icon(Icons.arrow_back),
                    label: Text(labels.backToListLabel,
                        textAlign: TextAlign.center),
                  ),
                ),
              _ZCardForm(
                // Changer de carte RECRÉE l'état (controllers re-seedés) ; taper
                // DANS une carte, ou tourner l'écran, le garde.
                key: _formPlace,
                initialCard: card,
                // Base vivante relue à chaque `_rebuild` (jamais le
                // snapshot figé `initialCard`). Un champ commun appliqué hors
                // formulaire (folderId/tags/type) mute `_draft.cardOf(key)` sans
                // reconstruire ce volet ; sans cette relecture, la frappe suivante
                // repartirait de la base périmée et écraserait la valeur appliquée.
                baseCardOf: () => _draft.cardOf(key) ?? card,
                labels: labels,
                fieldBuilders: widget.fieldBuilders,
                cardFormBuilder: widget.cardFormBuilder,
                // Même règle que celle qui conditionne le commit : le
                // formulaire ne peut pas diverger de la porte de sortie.
                validateCard: _cardError,
                onChanged: (updated) => _draft.updateCard(key, updated),
                onEditingComplete: () => _previewTick.value++,
                setPendingInput: _setPendingInput,
              ),
              SizedBox(height: theme.gapM),
              _buildPreview(theme, labels, key),
            ],
          ),
        );
      },
    );
  }

  Widget _buildPreview(
    ZcrudTheme theme,
    ZMultiFlashcardEditorLabels labels,
    String key,
  ) {
    // L'aperçu réutilise `ZFlashcardReviewCard` — jamais un rendu
    // parallèle du contenu de carte. Rafraîchi au jeton (fin d'édition), pas à
    // chaque frappe (invariant AD-2).
    return ValueListenableBuilder<int>(
      valueListenable: _previewTick,
      builder: (context, _, __) {
        final card = _draft.cardOf(key);
        if (card == null) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(labels.previewTitle, textAlign: TextAlign.start),
            SizedBox(height: theme.gapS),
            ZFlashcardReviewCard(
              key: const ValueKey<String>('z-multi-editor-preview'),
              card: card,
            ),
          ],
        );
      },
    );
  }

  Widget _minTarget(Widget child) => ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: _kMinTapTarget,
          minHeight: _kMinTapTarget,
        ),
        child: child,
      );
}

/// Formulaire d'édition d'une carte (volet détail) — controllers stables
/// (invariant AD-2).
///
/// Chaque `TextField` porte un `TextEditingController` créé une fois en
/// `initState` (jamais recréé au rebuild) ⇒ taper ne perd jamais le focus. Le type
/// est une tranche `ValueListenable` isolée (enum, pas un booléen). Aucune frappe
/// ne reconstruit la liste (l'édition passe par `updateCard`, hors tranche
/// structurelle).
/// Tranches non textuelles du formulaire de carte, pour distinguer celles que
/// la saisie a réellement touchées de celles laissées à la base vivante.
enum _ZCardSlice {
  choices,
  isTrue,
  tagIds,
}

class _ZCardForm extends StatefulWidget {
  const _ZCardForm({
    required this.initialCard,
    required this.baseCardOf,
    required this.labels,
    required this.onChanged,
    required this.onEditingComplete,
    required this.validateCard,
    required this.setPendingInput,
    this.fieldBuilders,
    this.cardFormBuilder,
    super.key,
  });

  /// Carte de seed des controllers (une seule fois, en `initState` —
  /// invariant AD-2).
  final ZFlashcard initialCard;

  /// Lit la carte vivante (base à jour) au moment de reconstruire l'édit. Sert de
  /// base au `copyWith` de `_rebuild` : préserve tout champ muté hors formulaire
  /// (champ commun appliqué à la sélection).
  final ZFlashcard Function() baseCardOf;

  final ZMultiFlashcardEditorLabels labels;

  /// Slots de rendu des champs (table vide/absente ⇒ champs par défaut).
  final Map<ZFlashcardEditorField, ZFlashcardFieldBuilder>? fieldBuilders;

  /// Slot de rendu du formulaire ENTIER (absent ⇒ formulaire du socle).
  final ZFlashcardCardFormBuilder? cardFormBuilder;

  /// Règle de validité effective (identique à celle qui garde le commit).
  final ZFlashcardCardValidator validateCard;

  final ValueChanged<ZFlashcard> onChanged;
  final VoidCallback onEditingComplete;
  final ValueChanged<ZPendingInput?> setPendingInput;

  @override
  State<_ZCardForm> createState() => _ZCardFormState();
}

class _ZCardFormState extends State<_ZCardForm> {
  late final TextEditingController _question;
  late final TextEditingController _answer;
  late final TextEditingController _explanation;
  late final TextEditingController _hint;
  late final ValueNotifier<ZFlashcardType> _type;

  /// Tranches des champs non textuels de la carte — une par champ (invariant
  /// AD-2 : un champ = une tranche, jamais un rebuild de tout le formulaire).
  late final ValueNotifier<List<ZChoice>?> _choices;
  late final ValueNotifier<bool?> _isTrue;
  late final ValueNotifier<List<String>> _tagIds;

  /// Champs non textuels effectivement TOUCHÉS dans ce formulaire.
  ///
  /// `_rebuild` ne réécrit un tel champ que s'il a été touché : sans cela, une
  /// valeur posée hors formulaire (champ commun appliqué à la sélection)
  /// serait écrasée par la tranche seedée au montage, dès la frappe suivante.
  final Set<_ZCardSlice> _touched = <_ZCardSlice>{};

  /// Champs actuellement rendus par un slot injecté — donc ÉCOUTÉS.
  ///
  /// Le chemin par défaut n'est JAMAIS écouté : son `TextField.onChanged`
  /// publie déjà. Écouter les deux doublerait la notification à chaque frappe
  /// (garde d'inertie : le compteur d'appels doit rester inchangé sans slot).
  final Set<ZFlashcardEditorField> _listened = <ZFlashcardEditorField>{};

  /// Dernier texte publié par champ écouté — un `TextEditingController` notifie
  /// aussi sur un simple déplacement du curseur ; sans ce garde-fou, poser le
  /// curseur publierait une carte identique et ferait travailler le brouillon
  /// pour rien.
  final Map<ZFlashcardEditorField, String> _lastText =
      <ZFlashcardEditorField, String>{};

  @override
  void initState() {
    super.initState();
    final card = widget.initialCard;
    _question = TextEditingController(text: card.question);
    _answer = TextEditingController(text: card.answer ?? '');
    _explanation = TextEditingController(text: card.explanation ?? '');
    _hint = TextEditingController(text: card.hint ?? '');
    _type = ValueNotifier<ZFlashcardType>(card.type);
    _choices = ValueNotifier<List<ZChoice>?>(card.choices);
    _isTrue = ValueNotifier<bool?>(card.isTrue);
    _tagIds = ValueNotifier<List<String>>(List<String>.of(card.tagIds));
    _syncListeners();
  }

  @override
  void didUpdateWidget(covariant _ZCardForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    // La table de slots peut changer d'une reconstruction à l'autre (un hôte
    // qui bascule son éditeur riche). Réaligner l'écoute : sinon un champ
    // redevenu par défaut resterait écouté ⇒ double notification.
    _syncListeners();
    _followLiveCard();
  }

  /// Reprend ce qui a changé **hors** du formulaire (valeur commune appliquée à
  /// la sélection) : sans cela, l'écran montrerait l'ancienne valeur, et la
  /// première saisie la réécrirait. Chaque frappe étant publiée aussitôt, rien
  /// d'autre ne diffère : le curseur ne bouge pas (invariant AD-2).
  void _followLiveCard() {
    final card = widget.baseCardOf();
    _followText(ZFlashcardEditorField.question, card.question);
    _followText(ZFlashcardEditorField.answer, card.answer);
    _followText(ZFlashcardEditorField.explanation, card.explanation);
    _followText(ZFlashcardEditorField.hint, card.hint);
    _type.value = card.type;
    _choices.value = card.choices;
    _isTrue.value = card.isTrue;
    if (!listEquals(_tagIds.value, card.tagIds)) {
      _tagIds.value = List<String>.of(card.tagIds);
    }
  }

  void _followText(ZFlashcardEditorField field, String? value) {
    final controller = _controllerOf(field);
    final text = value ?? '';
    if (controller.text == text) return;
    // Un champ écouté ne republie pas ce qu'il vient de recevoir.
    if (_listened.contains(field)) _lastText[field] = text;
    controller.text = text;
  }

  @override
  void dispose() {
    widget.setPendingInput(null);
    for (final field in _listened) {
      _controllerOf(field).removeListener(_onSlotTextChanged);
    }
    _listened.clear();
    _question.dispose();
    _answer.dispose();
    _explanation.dispose();
    _hint.dispose();
    _type.dispose();
    _choices.dispose();
    _isTrue.dispose();
    _tagIds.dispose();
    super.dispose();
  }

  TextEditingController _controllerOf(ZFlashcardEditorField field) {
    switch (field) {
      case ZFlashcardEditorField.question:
        return _question;
      case ZFlashcardEditorField.answer:
        return _answer;
      case ZFlashcardEditorField.explanation:
        return _explanation;
      case ZFlashcardEditorField.hint:
        return _hint;
    }
  }

  /// Aligne l'écoute sur la table de slots : un champ rendu par l'hôte est
  /// écouté (sa seule voie de publication), un champ par défaut ne l'est pas.
  void _syncListeners() {
    final builders = widget.fieldBuilders;
    // Un formulaire ENTIER fourni par l'application rend les quatre champs :
    // les quatre controllers sont alors sa seule voie de publication, donc
    // tous écoutés. Le chemin par défaut, lui, publie par `onChanged`.
    final wholeForm = widget.cardFormBuilder != null;
    for (final field in ZFlashcardEditorField.values) {
      final wanted = wholeForm || (builders != null && builders[field] != null);
      final controller = _controllerOf(field);
      if (wanted && _listened.add(field)) {
        _lastText[field] = controller.text;
        controller.addListener(_onSlotTextChanged);
      } else if (!wanted && _listened.remove(field)) {
        _lastText.remove(field);
        controller.removeListener(_onSlotTextChanged);
      }
    }
  }

  /// Publie la saisie faite par un widget injecté — sans lui, le texte écrit
  /// dans le controller n'atteindrait jamais la carte (perte silencieuse).
  void _onSlotTextChanged() {
    var changed = false;
    for (final field in _listened) {
      final text = _controllerOf(field).text;
      if (_lastText[field] != text) {
        _lastText[field] = text;
        changed = true;
      }
    }
    if (changed) _notify();
  }

  /// Reconstruit la carte depuis les controllers (édition in memory, `id`
  /// préservé — une carte éphémère reste éphémère, une persistée garde son `id`).
  ///
  /// La base est la carte vivante ([ZMultiFlashcardEditor] la relit via
  /// `baseCardOf`), pas le snapshot figé — sinon un champ commun appliqué hors
  /// formulaire serait écrasé à la frappe suivante.
  ZFlashcard _rebuild() {
    var card = widget.baseCardOf().copyWith(
          question: _question.text,
          answer: _answer.text.isEmpty ? null : _answer.text,
          explanation: _explanation.text.isEmpty ? null : _explanation.text,
          hint: _hint.text.isEmpty ? null : _hint.text,
          type: _type.value,
        );
    // Champs non textuels : réécrits SEULEMENT s'ils ont été touchés ici,
    // sinon la base vivante l'emporte (cf. `_touched`).
    if (_touched.contains(_ZCardSlice.choices)) {
      card = card.copyWith(choices: _choices.value);
    }
    if (_touched.contains(_ZCardSlice.isTrue)) {
      card = card.copyWith(isTrue: _isTrue.value);
    }
    if (_touched.contains(_ZCardSlice.tagIds)) {
      card = card.copyWith(tagIds: _tagIds.value);
    }
    return card;
  }

  void _notify() => widget.onChanged(_rebuild());

  /// Publie le texte [value] dans le champ [field] puis republie la carte.
  ///
  /// L'écriture passe par le controller STABLE (source unique du texte) : un
  /// widget d'application qui l'affiche voit donc la valeur, et l'écoute
  /// publie. Le `_notify()` final rend l'appel sûr même si le texte n'a pas
  /// changé (republier une carte identique est inoffensif).
  void _setText(ZFlashcardEditorField field, String value) {
    final controller = _controllerOf(field);
    if (controller.text != value) controller.text = value;
    _notify();
  }

  void _setChoices(List<ZChoice>? value) {
    _touched.add(_ZCardSlice.choices);
    _choices.value = value;
    _notify();
  }

  void _setIsTrue(bool? value) {
    _touched.add(_ZCardSlice.isTrue);
    _isTrue.value = value;
    _notify();
  }

  void _setTagIds(List<String> value) {
    // L'éditeur se ferme : une étiquette tapée arrive après coup.
    if (!mounted) return;
    _touched.add(_ZCardSlice.tagIds);
    _tagIds.value = value;
    _notify();
  }

  void _setType(ZFlashcardType value) {
    _type.value = value;
    _notify();
    widget.onEditingComplete();
  }

  /// Contexte remis au slot de formulaire ENTIER.
  ZFlashcardCardFormSlot _formSlot() => ZFlashcardCardFormSlot(
        card: widget.baseCardOf(),
        controllerOf: _controllerOf,
        type: _type,
        choices: _choices,
        isTrue: _isTrue,
        tagIds: _tagIds,
        labels: widget.labels,
        onQuestionChanged: (v) => _setText(ZFlashcardEditorField.question, v),
        onAnswerChanged: (v) =>
            _setText(ZFlashcardEditorField.answer, v ?? ''),
        onExplanationChanged: (v) =>
            _setText(ZFlashcardEditorField.explanation, v ?? ''),
        onHintChanged: (v) => _setText(ZFlashcardEditorField.hint, v ?? ''),
        onTypeChanged: _setType,
        onChoicesChanged: _setChoices,
        onIsTrueChanged: _setIsTrue,
        onTagIdsChanged: _setTagIds,
        onEditingComplete: _endEditing,
        validate: () => widget.validateCard(_rebuild()),
      );

  @override
  Widget build(BuildContext context) {
    final wholeForm = widget.cardFormBuilder;
    if (wholeForm != null) {
      // Le formulaire de l'application REMPLACE celui du socle : aucun champ
      // n'est rendu deux fois. `KeyedSubtree` donne au sous-arbre injecté une
      // identité stable d'une reconstruction à l'autre.
      return KeyedSubtree(
        key: const ValueKey<String>('z-card-form-slot'),
        child: wholeForm(context, _formSlot()),
      );
    }
    final theme = ZcrudTheme.of(context);
    final labels = widget.labels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _field(ZFlashcardEditorField.question, 'z-card-question', _question,
            labels.questionLabel),
        SizedBox(height: theme.gapS),
        _field(ZFlashcardEditorField.answer, 'z-card-answer', _answer,
            labels.answerLabel),
        SizedBox(height: theme.gapS),
        _field(ZFlashcardEditorField.explanation, 'z-card-explanation',
            _explanation, labels.explanationLabel),
        SizedBox(height: theme.gapS),
        _field(
            ZFlashcardEditorField.hint, 'z-card-hint', _hint, labels.hintLabel),
        SizedBox(height: theme.gapS),
        ValueListenableBuilder<ZFlashcardType>(
          valueListenable: _type,
          builder: (context, type, _) => Row(
            children: <Widget>[
              Text(labels.typeLabel, textAlign: TextAlign.start),
              SizedBox(width: theme.gapM),
              DropdownButton<ZFlashcardType>(
                key: const ValueKey<String>('z-card-type'),
                value: type,
                onChanged: (v) {
                  if (v == null) return;
                  _setType(v);
                },
                items: <DropdownMenuItem<ZFlashcardType>>[
                  for (final t in ZFlashcardType.values)
                    DropdownMenuItem<ZFlashcardType>(
                      value: t,
                      child: Text(labels.typeLabels[t] ?? t.name,
                          textAlign: TextAlign.start),
                    ),
                ],
              ),
            ],
          ),
        ),
        SizedBox(height: theme.gapS),
        // Place STABLE du champ conditionné par le type (invariant AD-2) : le
        // champ apparaît et disparaît toujours au même endroit du formulaire.
        ValueListenableBuilder<ZFlashcardType>(
          valueListenable: _type,
          builder: (context, type, _) => _typedField(type),
        ),
        SizedBox(height: theme.gapS),
        ValueListenableBuilder<List<String>>(
          valueListenable: _tagIds,
          builder: (context, tags, _) => ZTagsFieldWidget(
            key: const ValueKey<String>('z-card-tags'),
            field: ZFlashcardEditionFields.tags(label: labels.tagsLabel),
            value: tags,
            onChanged: _setTagIds,
            setPendingInput: widget.setPendingInput,
          ),
        ),
      ],
    );
  }

  /// Champ d'édition propre au type courant — les widgets d'édition du socle
  /// (jamais un éditeur réécrit ici). Un type sans champ dédié rend un espace
  /// vide : la place reste occupée, l'ordre du formulaire ne bouge pas.
  Widget _typedField(ZFlashcardType type) {
    switch (type) {
      case ZFlashcardType.multipleChoice:
        return ValueListenableBuilder<List<ZChoice>?>(
          valueListenable: _choices,
          builder: (context, choices, _) => _choicesEditor(choices),
        );
      case ZFlashcardType.trueOrFalse:
        return ValueListenableBuilder<bool?>(
          valueListenable: _isTrue,
          builder: (context, value, _) => _trueFalseEditor(value),
        );
      case ZFlashcardType.openQuestion:
      case ZFlashcardType.exercise:
      case ZFlashcardType.fillBlank:
      case ZFlashcardType.shortAnswer:
        return const SizedBox.shrink();
    }
  }

  // Les libellés absents ne sont PAS remplacés par une chaîne écrite ici
  // (invariant FR-26) : on omet le paramètre, et le défaut audité du widget
  // d'édition s'applique. D'où les branches ci-dessous, plutôt qu'un `??`.

  Widget _choicesEditor(List<ZChoice>? choices) {
    final ctx = ZFieldWidgetContext(
      field: ZFlashcardEditionFields.choices(label: widget.labels.choicesLabel),
      value: choices,
      // Défensif (invariant AD-10) : une valeur d'un autre type ne fait pas
      // échouer le formulaire, elle vaut « aucun choix ».
      onChanged: (value) =>
          _setChoices(value is List<ZChoice> ? value : null),
    );
    final messages = widget.labels.editionMessages ??
        ZFlashcardEditionValidator.defaultMessages;
    final addLabel = widget.labels.addChoiceLabel;
    const key = ValueKey<String>('z-card-choices');
    return addLabel == null
        ? ZChoicesFieldWidget(key: key, ctx: ctx, messages: messages)
        : ZChoicesFieldWidget(
            key: key,
            ctx: ctx,
            messages: messages,
            addChoiceLabel: addLabel,
          );
  }

  Widget _trueFalseEditor(bool? value) {
    final ctx = ZFieldWidgetContext(
      field: ZFlashcardEditionFields.trueFalse(
        label: widget.labels.trueFalseLabel,
      ),
      value: value,
      onChanged: (v) => _setIsTrue(v is bool ? v : null),
    );
    final trueLabel = widget.labels.trueLabel;
    final falseLabel = widget.labels.falseLabel;
    const key = ValueKey<String>('z-card-true-false');
    if (trueLabel != null && falseLabel != null) {
      return ZTrueFalseFieldWidget(
        key: key,
        ctx: ctx,
        trueLabel: trueLabel,
        falseLabel: falseLabel,
      );
    }
    if (trueLabel != null) {
      return ZTrueFalseFieldWidget(key: key, ctx: ctx, trueLabel: trueLabel);
    }
    if (falseLabel != null) {
      return ZTrueFalseFieldWidget(key: key, ctx: ctx, falseLabel: falseLabel);
    }
    return ZTrueFalseFieldWidget(key: key, ctx: ctx);
  }

  /// Fin de saisie d'un champ : publie la valeur ET rafraîchit l'aperçu.
  void _endEditing() {
    _notify();
    widget.onEditingComplete();
  }

  Widget _field(
    ZFlashcardEditorField field,
    String keyId,
    TextEditingController controller,
    String label,
  ) {
    final builder = widget.fieldBuilders?[field];
    if (builder != null) {
      // `KeyedSubtree` : l'élément du slot garde une identité stable d'une
      // reconstruction à l'autre (même rôle que la `ValueKey` du champ par
      // défaut). Le chemin par défaut, lui, reste rendu à l'identique — aucun
      // widget d'enveloppe n'y est ajouté (garde d'inertie).
      return KeyedSubtree(
        key: ValueKey<String>(keyId),
        child: builder(
          context,
          ZFlashcardFieldSlot(
            field: field,
            controller: controller,
            label: label,
            onEditingComplete: _endEditing,
          ),
        ),
      );
    }
    return TextField(
      key: ValueKey<String>(keyId),
      controller: controller,
      textAlign: TextAlign.start,
      onChanged: (_) => _notify(),
      onEditingComplete: _endEditing,
      decoration: InputDecoration(labelText: label),
    );
  }
}
