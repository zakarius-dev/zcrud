/// Surface de saisie notée `ZFlashcardAnswerInput`.
///
/// ## L'arène des gestes — le point de conception principal
///
/// Sur le chemin d'usage documenté (`contentBuilder:
/// ZFlashcardMarkdownContent.builder()`), un `QuillEditor` gagnerait l'arène
/// des gestes contre l'`InkWell` de la carte d'affichage : le tap de
/// révélation ne recevrait rien, la réponse n'apparaissant jamais, y
/// compris avec une suite de tests par ailleurs entièrement verte. Le
/// correctif est un `IgnorePointer` sur le sous-arbre du slot de contenu
/// (`z_flashcard_review_card.dart`), légitime parce que ce sous-arbre est de
/// l'affichage.
///
/// Cette surface introduit la saisie : le contenu doit redevenir
/// interactif — mais pas n'importe où. Le conflit n'est ni arbitré par
/// priorité de geste, ni « réglé » en retirant le correctif de la carte
/// d'affichage : il est dissous par construction —
///
/// | Zone | Régime | Pourquoi |
/// |---|---|---|
/// | Contenu | [IgnorePointer] maintenu | c'est de l'affichage, même ici : sans cela un `QuillEditor` volerait le geste aux contrôles de saisie |
/// | Contrôles de saisie | seuls interactifs | ce sont les seuls capteurs de geste de la surface |
/// | Révélation par tap | absente | la correction est causée par la soumission, jamais par un tap |
///
/// « Répondre » et « dévoiler » sont mutuellement exclusifs. Un apprenant
/// noté ne peut pas dévoiler la réponse d'un tap — ce serait tricher et
/// voler le geste au contrôle de saisie. `ZFlashcardReviewCard` reste la
/// surface d'affichage avec sa révélation par tap ; celle-ci est la surface
/// de saisie, sans tap-to-reveal. Un hôte qui compose les deux les compose
/// en frères (sous-arbres disjoints), donc aucune arène commune.
///
/// Interdit : retirer ou affaiblir l'`IgnorePointer` du contenu ; poser un
/// `Dismissible`/`onHorizontalDrag` (le swipe appartient à
/// `ZSessionCardSwiper`).
///
/// ## Ce que cette surface n'écrit pas
///
/// Rien. Elle émet un fait ([ZFlashcardSubmission]) via `onSubmitted` ;
/// l'hôte branche `onQualitySelected` sur `ZSessionReviewer.reviewCard` —
/// l'unique voie d'écriture SRS du dépôt (invariant AD-9). Le danger est
/// local : `zcrud_flashcard` (dont ce package dépend) contient
/// `ZSm2Scheduler`, `ZSrsScheduler` et `ZRepetitionStore` — tous
/// atteignables d'ici. Une garde de pureté du paquet interdit de les
/// mentionner.
///
/// ## L'ordre d'attribution de la qualité
///
/// ```text
/// QCM/VF     → zEvaluateLocally (max/minQuality)  ─┐
/// rédigée    → clampQuality(port.suggestedQuality) ─┤
/// repli      → passThreshold                       ─┼→ zApplyHintCeiling(...) → quality
/// « Je ne sais pas » → minQuality                  ─┘   ▲ une seule voie, en dernier
/// ```
///
/// Aucune borne en dur : tout vient de [ZSrsConfig]. Le plafond est
/// appliqué en dernier, sur la valeur rendue — un port qui suggère dix
/// indices ne contourne pas le plafond.
library;

import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable, setEquals;
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
// `ZReviewMode` (kernel) est RÉEXPORTÉ par le barrel `zcrud_flashcard` : un
// import direct de `zcrud_study_kernel` serait redondant (et l'analyseur le
// signale). Aucune arête nouvelle dans les deux cas.
import 'package:zcrud_flashcard/zcrud_flashcard.dart';

import '../domain/z_flashcard_submission.dart';
import '../domain/z_learning_feedback.dart';
import 'z_answer_input_reference.dart';
import 'z_card_advance_behavior.dart';
import 'z_correction_visibility.dart';
import 'z_srs_quality_buttons.dart';
import 'z_timer_display.dart';

/// Construit le contenu visuel d'un choix de réponse.
///
/// Le builder reçoit le [ZChoice] complet afin qu'un hôte puisse rendre son
/// contenu riche sans que cette surface dépende d'un moteur d'édition.
typedef ZFlashcardChoiceContentBuilder =
    Widget Function(BuildContext context, ZChoice choice);

/// Construit le champ de réponse rédigée.
///
/// Le builder reçoit le `controller` et le `focusNode` **détenus par la
/// surface** : les réutiliser est obligatoire, sinon la valeur saisie ne part
/// pas au barème (la soumission lit ce controller-là, et lui seul). Le
/// `validator` est déjà localisé et mémoïsé ; `isSubmitted` porte le verrou
/// à appliquer au champ (le rendre inerte, sans le vider).
typedef ZFlashcardWrittenAnswerFieldBuilder =
    Widget Function(
      BuildContext context, {
      required TextEditingController controller,
      required FocusNode focusNode,
      required FormFieldValidator<String> validator,
      required bool isSubmitted,
    });

/// Représentation courante de la réponse en cours de saisie.
///
/// Instantané advisory : la surface reste propriétaire de son état. Écrire
/// dans cet objet ne change rien à la saisie.
@immutable
class ZFlashcardAnswerDraft {
  /// Construit un instantané de réponse.
  const ZFlashcardAnswerDraft({
    this.text = '',
    this.selectedChoiceIndexes = const <int>{},
    this.answeredTrue,
  });

  /// Texte rédigé courant (`''` hors carte à rédaction).
  final String text;

  /// Positions cochées d'un QCM (vide hors QCM).
  ///
  /// Ce sont des **positions**, jamais des identifiants : `ZChoice` n'en
  /// porte pas, et deux choix peuvent avoir le même contenu.
  final Set<int> selectedChoiceIndexes;

  /// Réponse d'un Vrai/Faux (`null` hors Vrai/Faux, et tant que rien n'est
  /// répondu).
  final bool? answeredTrue;

  @override
  bool operator ==(Object other) =>
      other is ZFlashcardAnswerDraft &&
      other.text == text &&
      other.answeredTrue == answeredTrue &&
      setEquals(other.selectedChoiceIndexes, selectedChoiceIndexes);

  @override
  int get hashCode => Object.hash(
    text,
    answeredTrue,
    Object.hashAllUnordered(selectedChoiceIndexes),
  );

  @override
  String toString() =>
      'ZFlashcardAnswerDraft(text: $text, '
      'selectedChoiceIndexes: $selectedChoiceIndexes, '
      'answeredTrue: $answeredTrue)';
}

/// Résultat **local** d'une soumission (état de correction affiché).
@immutable
class _Correction {
  const _Correction({
    required this.quality,
    this.isCorrect,
    this.feedback,
    this.answeredTrue,
    this.skipped = false,
  });

  final int quality;
  final bool? isCorrect;
  final String? feedback;

  /// La carte a été passée (« Je ne sais pas »), pas répondue faux.
  final bool skipped;

  /// Réponse donnée par l'utilisateur sur un Vrai/Faux (`null` hors V/F).
  ///
  /// Nécessaire au canal de correction (invariant AD-13) : sans elle, la
  /// surface ne pourrait pas distinguer « le bouton que vous avez tapé » de
  /// « l'autre » — les deux se griseraient à l'identique et l'apprenant
  /// n'apprendrait jamais qu'il s'était trompé.
  final bool? answeredTrue;
}

/// Surface de saisie notée d'une flashcard.
///
/// Ne pose aucun tap-to-reveal : la correction est causée par la soumission.
class ZFlashcardAnswerInput extends StatefulWidget {
  /// Construit la surface de saisie.
  const ZFlashcardAnswerInput({
    required this.card,
    required this.mode,
    this.srsConfig = const ZSrsConfig(),
    this.contentBuilder,
    this.choiceContentBuilder,
    this.writtenAnswerFieldBuilder,
    this.initialAnswer,
    this.onAnswerChanged,
    this.isSubmitted,
    this.evaluationPort,
    this.allowSkipEvaluation = false,
    this.hintPort,
    this.revealStoredHint = false,
    this.hintPolicy = const ZHintPenaltyPolicy(),
    this.timerDisplay = ZTimerDisplay.hidden,
    this.timeLimit,
    this.advanceBehavior,
    this.autoAdvanceDelay = const Duration(milliseconds: 200),
    this.correctionVisibility = ZCorrectionVisibility.immediate,
    this.onSubmitted,
    this.onQualitySelected,
    this.qualityLabelKeyFor = zDefaultQualityLabelKey,
    this.qualityColorKeyFor,
    this.qualityPreviewLabelFor,
    this.qualityPreviewLabelForCard,
    this.qualityEmphasis = ZSrsQualityEmphasis.none,
    this.onAdvance,
    this.onAdvanceWithQuality,
    this.onConfirm,
    this.confirmLabel,
    this.feedbackBuilder,
    this.feedbackTitleFor,
    this.explanationTitle,
    this.squareQualityButtons = false,
    this.markSkippedSubmissions = false,
    this.bottomInset,
    this.choiceLayout,
    this.actionsLayout,
    this.submitWidth,
    this.gradingVisibility,
    super.key,
  });

  /// Carte à répondre — jamais mutée : les indices générés sont éphémères,
  /// jamais persistés sur la carte.
  final ZFlashcard card;

  /// Mode de session — alimente la table unique [zDefaultAdvanceBehavior].
  final ZReviewMode mode;

  /// Configuration SRS — propriétaire de l'échelle.
  final ZSrsConfig srsConfig;

  /// Slot de rendu du contenu (`null` : défaut texte brut thématisé).
  final ZFlashcardContentBuilder? contentBuilder;

  /// Slot de rendu du contenu de chaque choix.
  ///
  /// `null` conserve le [Text] brut historique, au même emplacement dans la
  /// ligne. Le builder ne remplace ni la sélection, ni les sémantiques, ni la
  /// cible tactile : il ne produit que l'enfant du `Expanded` du libellé.
  final ZFlashcardChoiceContentBuilder? choiceContentBuilder;

  /// Slot de rendu du champ de réponse rédigée.
  ///
  /// `null` conserve le `TextFormField` historique. Le builder remplace le
  /// champ, et lui seul : les `Semantics` de la zone de saisie, le verrou de
  /// soumission et la place du champ dans la colonne restent ceux de la
  /// surface. Sans effet sur un QCM ou un Vrai/Faux, qui n'ont pas de champ.
  final ZFlashcardWrittenAnswerFieldBuilder? writtenAnswerFieldBuilder;

  /// Réponse rédigée préremplie, appliquée **une seule fois, au montage**.
  ///
  /// Jamais réinjectée ensuite : une valeur repoussée dans le controller à
  /// chaque build écraserait la sélection et le curseur de l'utilisateur en
  /// pleine frappe. Changer cette valeur sur une surface déjà montée est donc
  /// sans effet — pour repartir d'un autre brouillon, remontez la surface
  /// (`key` distincte).
  ///
  /// Un changement de carte remet le champ à vide, comme sans ce paramètre.
  final String? initialAnswer;

  /// Observe la réponse en cours (`null` : rien n'est observé).
  ///
  /// Émis à chaque changement de saisie : frappe dans le champ rédigé,
  /// (dé)cochage d'un choix, et tap d'un Vrai/Faux — dans ce dernier cas
  /// juste avant la soumission qu'il déclenche. Purement advisory : la
  /// surface reste propriétaire de son état.
  ///
  /// Jamais émis au montage, ni au changement de carte : la valeur initiale
  /// et la remise à zéro ne sont pas des saisies de l'utilisateur.
  ///
  /// Ne reconstruit rien : la notification part d'un écouteur, pas d'un
  /// `setState`. Ce que l'hôte fait de la valeur reçue lui appartient — la
  /// remonter dans son propre état reconstruira son arbre à lui, à chaque
  /// frappe.
  final ValueChanged<ZFlashcardAnswerDraft>? onAnswerChanged;

  /// Verrou de soumission imposé (`null` : la correction locale décide).
  ///
  /// `true` rend la saisie inerte — choix, boutons Vrai/Faux, champ rédigé,
  /// « Indice » et « Je ne sais pas » — exactement comme après une
  /// soumission interne, mais **sans peindre de correction** : la surface
  /// n'en a pas fabriqué. Utile à un hôte qui gouverne lui-même la fin de
  /// réponse (examen minuté, remise groupée).
  ///
  /// `false` maintient les affordances visibles, mais ne rouvre pas une
  /// soumission déjà consommée : le verrou interne « une carte, au plus une
  /// soumission » reste seul maître de ce qui part au barème.
  final bool? isSubmitted;

  /// Port d'évaluation advisory (`null` : repli qualité neutre).
  ///
  /// Jamais appelé pour un QCM/Vrai-Faux : l'évaluation locale y est
  /// déterministe et n'a pas besoin d'un port.
  final ZFlashcardAnswerEvaluationPort? evaluationPort;

  /// Offre, à chaque soumission, une voie « évaluer sans IA » qui n'appelle
  /// pas [evaluationPort]. `false` par défaut.
  ///
  /// Le choix avec/sans IA peut être modélisé comme une propriété de
  /// construction (port fourni ou non) ; un hôte qui l'offre comme
  /// affordance d'interaction — bouton d'auto-évaluation à côté du bouton
  /// IA — a besoin, lui, de ne pas remonter le widget entier à chaque
  /// bascule. Les deux modèles sont cohérents ; ce drapeau permet le second.
  ///
  /// Sans effet si [evaluationPort] est `null` (il n'y a alors rien à esquiver).
  final bool allowSkipEvaluation;

  /// Clé du bouton « évaluer sans IA », pour la testabilité.
  static const ValueKey<String> skipEvaluationKey = ValueKey<String>(
    'zSkipEvaluation',
  );

  /// Marque `ZFlashcardSubmission.skipped` sur la soumission émise par « Je
  /// ne sais pas ».
  ///
  /// - `false` (défaut) : la soumission est en tout point celle d'avant
  ///   l'existence de ce drapeau — note à la borne basse, `isCorrect: false`,
  ///   `skipped: false` ;
  /// - `true` : la même note et le même verdict sont émis, plus le fait que
  ///   la carte a été **passée**. Un hôte peut alors séparer « s'est
  ///   trompé » de « n'a pas essayé » dans ses statistiques et son retour
  ///   pédagogique (seau `ZFeedbackTier.skipped`).
  ///
  /// Ne concerne **que** « Je ne sais pas ». « Évaluer sans IA »
  /// ([allowSkipEvaluation]) reste une soumission ordinaire : la réponse est
  /// bien produite, seul le barème distant est esquivé.
  ///
  /// Rien d'autre ne change : ni la note, ni le verrou de soumission, ni la
  /// correction affichée, ni l'auto-passage.
  final bool markSkippedSubmissions;

  /// Port d'indices (`null` : bouton « Indice » absent après épuisement du
  /// stocké — absent si non fourni, jamais grisé).
  final ZFlashcardHintPort? hintPort;

  /// Sert l'indice stocké de la carte d'emblée, sans geste. `false` par
  /// défaut — le bouton « Indice » reste l'unique voie.
  ///
  /// L'indice est une ressource consommée et pénalisée par défaut, mais sa
  /// visibilité est une décision distincte : ce drapeau permet le modèle
  /// « aide toujours offerte », courant dans les jeux de cartes, sans faire
  /// disparaître de l'écran un contenu que l'hôte veut afficher.
  ///
  /// La pénalité reste gouvernée par [hintPolicy], indépendamment de ce
  /// drapeau : un indice révélé d'emblée est compté (`hintsUsed`) et
  /// plafonne la qualité comme tout autre. Pour l'offrir sans coût,
  /// neutralisez le plafond (`ZHintPenaltyPolicy(floor: config.maxQuality)`) —
  /// visibilité et pénalité restent deux décisions distinctes, jamais
  /// couplées en douce.
  final bool revealStoredHint;

  /// Politique de plafond d'indices (plancher dérivé par défaut).
  final ZHintPenaltyPolicy hintPolicy;

  /// Mode d'affichage du minuteur (défaut `hidden`).
  ///
  /// Le temps est toujours mesuré, même en `hidden`.
  final ZTimerDisplay timerDisplay;

  /// Limite de temps — requise par `countdown` ; `null` dégrade en
  /// `elapsed` (invariant AD-10 : jamais de rebours depuis `null`).
  final Duration? timeLimit;

  /// Comportement d'avance — `null` : table unique [zDefaultAdvanceBehavior].
  final ZCardAdvanceBehavior? advanceBehavior;

  /// Délai d'auto-passage (défaut 200 ms).
  final Duration autoAdvanceDelay;

  /// Régime d'apparition de la correction — défaut
  /// [ZCorrectionVisibility.immediate], comportement historique inchangé.
  ///
  /// Gate de rendu uniquement : en [ZCorrectionVisibility.deferred], la
  /// correction est posée (donc la saisie est verrouillée : `onTap`/
  /// `onPressed` à `null`, bouton de soumission retiré, `_submitLocked`
  /// armé) mais jamais peinte. Voir la dartdoc de [ZCorrectionVisibility] :
  /// mêler ce gate au verrou rouvrirait la double soumission.
  final ZCorrectionVisibility correctionVisibility;

  /// Émis à la soumission (advisory : cette surface n'écrit rien).
  final ValueChanged<ZFlashcardSubmission>? onSubmitted;

  /// Voie unique de notation — `null` : rangée SRS absente, jamais un
  /// booléen `showQualityButtons`.
  final ValueChanged<int>? onQualitySelected;

  /// Seam de clé de libellé l10n d'un cran de notation.
  ///
  /// Relayé tel quel à [ZSrsQualityButtons.labelKeyFor]. Le défaut
  /// [zDefaultQualityLabelKey] rend le libellé historique (`zcrud.srs.quality.<q>`,
  /// repli sur le numéro du cran). Retourne une CLÉ l10n, jamais un libellé
  /// utilisateur littéral.
  final ZQualityLabelKeyResolver qualityLabelKeyFor;

  /// Seam de clé de couleur d'un cran de notation.
  ///
  /// Relayé tel quel à [ZSrsQualityButtons.colorKeyFor]. `null` (défaut) laisse
  /// la rangée dériver réussite/lapse de `srsConfig.passThreshold`. Retourne une
  /// clé de couleur neutre résolue par le thème — jamais une valeur chromatique.
  final ZQualityColorKeyResolver? qualityColorKeyFor;

  /// Seam d'aperçu d'intervalle prévisionnel sous chaque cran, SANS la carte.
  ///
  /// `null` (défaut) : aucun aperçu. Typiquement une projection PURE du
  /// planificateur (`simulate`), sans écriture SRS : cette surface n'écrit
  /// jamais l'état de répétition.
  ///
  /// Ne convient qu'à un aperçu indépendant de la carte affichée. Un
  /// intervalle SM-2 dépend de l'état de répétition de la carte : passer par
  /// [qualityPreviewLabelForCard] évite alors à l'appelant de tenir en
  /// parallèle un miroir de la file pour retrouver la carte de devant.
  ///
  /// Ordre de résolution de l'aperçu effectivement rendu :
  /// 1. [qualityPreviewLabelForCard] s'il est fourni ;
  /// 2. sinon [qualityPreviewLabelFor] ;
  /// 3. sinon aucun aperçu.
  final String Function(int quality)? qualityPreviewLabelFor;

  /// Seam d'aperçu d'intervalle prévisionnel recevant la CARTE affichée.
  ///
  /// Même contrat que [qualityPreviewLabelFor] — une projection pure, jamais
  /// une écriture SRS — mais la carte de devant est fournie à l'appel, si
  /// bien qu'un aperçu SM-2 peut être calculé depuis l'état de répétition
  /// réel sans que l'appelant ait à le retrouver lui-même.
  ///
  /// La carte passée est celle rendue AU MOMENT DE L'APPEL : après un
  /// changement de carte, l'aperçu porte sur la nouvelle.
  ///
  /// Prioritaire sur [qualityPreviewLabelFor] quand les deux sont fournis
  /// (voir l'ordre de résolution documenté sur ce dernier).
  final String Function(ZFlashcard card, int quality)?
  qualityPreviewLabelForCard;

  /// Affordance d'emphase des crans de notation (dimensions seules).
  ///
  /// Relayée telle quelle à [ZSrsQualityButtons.emphasis]. Le défaut
  /// [ZSrsQualityEmphasis.none] rend la rangée historique à l'identique
  /// (fond plein, aucun bord).
  final ZSrsQualityEmphasis qualityEmphasis;

  /// Demande d'avance à la carte suivante (cette surface ne navigue pas
  /// elle-même).
  final VoidCallback? onAdvance;

  /// Avance typée ; prioritaire sur le rappel historique sans argument.
  final ValueChanged<int>? onAdvanceWithQuality;

  /// Confirmation asynchrone. `false` laisse la réponse disponible pour réessai.
  final Future<bool> Function(int quality)? onConfirm;

  /// Libellé du bouton de confirmation.
  final String? confirmLabel;

  /// Rendu optionnel du retour pédagogique typé.
  final Widget Function(BuildContext context, ZLearningFeedback feedback)? feedbackBuilder;

  /// Titre pédagogique par palier.
  final String Function(int quality)? feedbackTitleFor;

  /// Titre de la section d'explication du retour pédagogique.
  final String? explanationTitle;

  /// Boutons de paliers carrés et aperçu en puce.
  final bool squareQualityButtons;

  /// Réserve d'espace sous la surface, en dp.
  ///
  /// - `null` (défaut) : l'inset système du bas
  ///   (`MediaQuery.paddingOf(context).bottom`) — les derniers contrôles de la
  ///   surface (« valider », « indice », « je ne sais pas », rangée de notation)
  ///   restent donc atteignables au doigt quand la surface est posée au bas
  ///   d'un écran à barre de navigation système. Cette valeur est **déjà à
  ///   zéro** sous un `SafeArea` ancêtre (qui l'a consommée) : aucune seconde
  ///   gouttière ne peut apparaître ;
  /// - une valeur explicite : celle-là, pour un hôte qui gouverne lui-même son
  ///   inset. `0` retire toute réserve.
  ///
  /// La surface est **propriétaire de l'inset de tout son sous-arbre** : elle
  /// le consomme pour ses descendants, si bien que la rangée de notation
  /// qu'elle contient ne le réserve pas une seconde fois (jamais de gouttière
  /// double).
  ///
  /// Aucune réserve n'est rendue quand la valeur effective est nulle et
  /// qu'aucun inset système n'est déclaré : l'arbre est alors exactement celui
  /// d'avant l'existence de ce paramètre.
  final double? bottomInset;

  /// Clé de la réserve d'inset — présente seulement quand elle est non nulle.
  static const ValueKey<String> bottomInsetKey = ValueKey<String>(
    'zAnswerInputBottomInset',
  );

  /// Disposition d'une ligne de choix (QCM et Vrai/Faux).
  ///
  /// `null` (défaut) ⇒ le jeton [ZcrudTheme.answerInputChoiceLayout], puis la
  /// référence ([ZAnswerChoiceLayout.compact]). Nullable **par contrat** :
  /// sans cela, « posé au défaut » et « non posé » seraient indistinguables et
  /// la chaîne à trois maillons deviendrait inexprimable.
  final ZAnswerChoiceLayout? choiceLayout;

  /// Disposition des deux contrôles d'aide (« indice », « je ne sais pas »).
  ///
  /// `null` (défaut) ⇒ le jeton [ZcrudTheme.answerInputActionsLayout], puis la
  /// référence ([ZAnswerActionsLayout.stacked]).
  final ZAnswerActionsLayout? actionsLayout;

  /// Largeur du contrôle de soumission.
  ///
  /// `null` (défaut) ⇒ le jeton [ZcrudTheme.answerInputSubmitWidth], puis la
  /// référence ([ZAnswerSubmitWidth.content]).
  final ZAnswerSubmitWidth? submitWidth;

  /// Moment d'apparition de la rangée de paliers de notation.
  ///
  /// `null` (défaut) ⇒ le jeton [ZcrudTheme.answerInputGradingVisibility],
  /// puis la référence ([ZAnswerGradingVisibility.afterSubmit]).
  ///
  /// 🔴 En [ZAnswerGradingVisibility.always], la rangée est montée et active
  /// AVANT toute réponse, et **un palier tapé avant d'avoir répondu EST une
  /// notation manuelle** : elle part par [onQualitySelected] — la voie de
  /// notation habituelle, aucune autre — et **verrouille** la surface (saisie
  /// inerte, contrôle de soumission retiré, contrôles d'aide retirés). Une
  /// carte notée à la main produit donc **exactement une** notation, jamais
  /// deux.
  ///
  /// Sans [onQualitySelected], aucune rangée n'est montée avant la réponse :
  /// il n'y aurait aucune voie par où la notation pourrait partir.
  ///
  /// En régime de correction reportée, rien n'est peint — ni avant, ni après
  /// la soumission : c'est l'hôte qui révèle en fin d'examen.
  final ZAnswerGradingVisibility? gradingVisibility;

  /// Clé de la ligne des deux contrôles d'aide — présente seulement en
  /// [ZAnswerActionsLayout.sideBySide].
  static const ValueKey<String> actionsRowKey = ValueKey<String>(
    'zAnswerActionsRow',
  );

  /// Clé de l'étirement du contrôle de soumission — présente seulement en
  /// [ZAnswerSubmitWidth.full] **et** sous une largeur bornée.
  static const ValueKey<String> submitFullWidthKey = ValueKey<String>(
    'zAnswerSubmitFullWidth',
  );

  /// Clé de couleur du pourtour du contrôle « indice » en disposition côte à
  /// côte — résolue par le seam de clés du cœur, jamais par une valeur.
  static const String hintOutlineColorKey = 'zcrud.answerInput.hint';

  /// Clé de couleur du pourtour du contrôle « je ne sais pas » en disposition
  /// côte à côte — résolue par le seam de clés du cœur, jamais par une valeur.
  static const String dontKnowOutlineColorKey = 'zcrud.answerInput.dontKnow';

  /// Voie unique de résolution du builder du slot de contenu.
  ///
  /// Tear-off statique, jamais `?? (c, s) => …` : une closure serait
  /// réallouée à chaque build, changerait d'identité et casserait la
  /// stabilité des rebuilds.
  ///
  /// Publique (`@visibleForTesting`) pour qu'un test puisse observer que le
  /// builder résolu est `identical()` entre deux builds — un accesseur
  /// privé serait invérifiable depuis l'extérieur du `State`.
  @visibleForTesting
  static ZFlashcardContentBuilder resolveContentBuilder(
    ZFlashcardContentBuilder? injected,
  ) => injected ?? ZFlashcardDefaultContent.builder;

  @override
  State<ZFlashcardAnswerInput> createState() => _ZFlashcardAnswerInputState();
}

class _ZFlashcardAnswerInputState extends State<ZFlashcardAnswerInput> {
  /// Mesure de temps toujours armée, y compris en `ZTimerDisplay.hidden` :
  /// l'affichage est un réglage d'UI, pas une condition de mesure.
  /// `timeTaken` est lu ici à la soumission.
  final Stopwatch _stopwatch = Stopwatch();

  /// Ticker d'affichage — armé uniquement si le minuteur est visible (en
  /// `hidden`, un tick réveillerait l'arbre pour rien). `cancel()` au dispose.
  ///
  /// Ré-examiné à chaque `didUpdateWidget` ([_syncTicker]) : `timerDisplay`
  /// est une prop mutable, pas une constante de montage. Sans ce ré-examen,
  /// une bascule `hidden → elapsed` à chaud figerait l'affichage à `00:00`
  /// pour toujours pendant que [_stopwatch] compterait et que `timeTaken`
  /// partirait au barème — l'apprenant chronométré sans le voir.
  Timer? _ticker;

  /// Période du ticker d'affichage (granularité de la seconde).
  static const Duration _tickPeriod = Duration(seconds: 1);

  /// Timer d'auto-passage — `cancel()` au dispose et garde `mounted`.
  Timer? _advanceTimer;

  /// Temps affiché, cumulé par le ticker — tranche du minuteur : un tick ne
  /// reconstruit que le `ValueListenableBuilder` abonné, jamais la carte,
  /// jamais le champ.
  ///
  /// L'affichage cumule les ticks plutôt que de relire [_stopwatch] à
  /// chaque tick : ce sont deux besoins distincts. La mesure (`timeTaken`,
  /// envoyée au barème) doit être exacte, d'où [_stopwatch], qui lit
  /// l'horloge réelle. L'affichage, lui, n'a besoin que de progresser à la
  /// seconde et est piloté par le ticker : le lier à l'horloge réelle à
  /// chaque tick le rendrait invérifiable en test (le temps virtuel d'un
  /// test fait avancer les `Timer`, mais pas un `Stopwatch`, qui n'est pas
  /// simulable).
  ///
  /// [_stopwatch] reste néanmoins la source de mesure unique : l'affichage
  /// en dérive à chaque (ré)armement du ticker ([_syncTicker] :
  /// `_elapsed = _stopwatch.elapsed`). Sans cette resynchronisation, un
  /// ticker annulé pendant un masquage puis ré-armé reprendrait là où il
  /// s'était arrêté et mentirait sur le temps écoulé. Entre deux
  /// armements, la dérive est bornée par les ticks manqués (jank,
  /// arrière-plan).
  final ValueNotifier<Duration> _elapsed = ValueNotifier<Duration>(
    Duration.zero,
  );

  /// Sélection QCM — positions (`ZChoice` ne porte aucun `id` : deux choix
  /// peuvent avoir le même `content`, la position est la seule identité
  /// fiable).
  final ValueNotifier<Set<int>> _selected = ValueNotifier<Set<int>>(<int>{});

  /// Indices déjà montrés (stocké inclus) — cumulatif, anti-répétition.
  final ValueNotifier<List<String>> _shownHints = ValueNotifier<List<String>>(
    const <String>[],
  );

  /// Message d'erreur d'indice (l10n) — un échec n'est jamais silencieux,
  /// et n'incrémente pas [_shownHints] (un indice non obtenu ne pénalise pas).
  final ValueNotifier<String?> _hintError = ValueNotifier<String?>(null);

  /// Correction affichée après soumission (`null` : pas encore soumis).
  final ValueNotifier<_Correction?> _correction = ValueNotifier<_Correction?>(
    null,
  );

  /// Une soumission rédigée a-t-elle été REFUSÉE faute de saisie ?
  ///
  /// Refuser n'est pas soumettre : ce drapeau n'entre ni dans
  /// [_submitLocked] ni dans [_correction] — la carte reste ouverte, le champ
  /// reste éditable, rien n'est émis. Il ne sert qu'à faire APPARAÎTRE le
  /// message du validateur sur un champ que l'utilisateur n'a jamais touché :
  /// `AutovalidateMode.onUserInteraction` n'affiche rien tant qu'aucune
  /// frappe n'a eu lieu — ce qui est exactement le cas d'une copie blanche.
  final ValueNotifier<bool> _emptyAnswerRefused = ValueNotifier<bool>(false);

  /// Controller stable (invariant AD-2) : créé une fois ici, disposé
  /// ci-dessous. Jamais recréé dans `build()` — ce serait le bug historique
  /// que zcrud existe pour corriger (perte de focus et de curseur à chaque
  /// frappe).
  final TextEditingController _answerController = TextEditingController();

  /// `FocusNode` stable — même raison.
  final FocusNode _answerFocus = FocusNode();

  /// Jeton de fraîcheur — incrémenté à chaque changement de carte.
  ///
  /// Capturé avant tout `await` de port et re-comparé au retour : un
  /// résultat qui revient après un changement de carte est périmé et
  /// ignoré.
  ///
  /// `mounted` seul ne suffit pas : quand la carte change, seul le widget
  /// est remplacé — l'`Element` et le `State` survivent, `mounted` reste
  /// `true`. Sans ce jeton, le feedback et la note de la carte A
  /// atterriraient silencieusement sur la carte B ; une fois `onSubmitted`
  /// branché sur `ZSessionReviewer.reviewCard`, ce serait un SRS faux écrit
  /// sur la mauvaise carte, par la voie légitime.
  int _generation = 0;

  /// Verrou de soumission one-shot — une carte, au plus une soumission.
  ///
  /// Posé à l'entrée de chacun des trois chemins (rédigée, QCM/VF
  /// auto-soumis, « Je ne sais pas »), il couvre la fenêtre `await` que le
  /// seul gating par `_correction` ne ferme pas (la correction n'arrive
  /// qu'après la réponse du port). Sans lui, un double-tap facturerait deux
  /// appels IA et émettrait deux `onSubmitted` — et un tap sur « Je ne sais
  /// pas » après une bonne réponse ré-émettrait une note basse par-dessus,
  /// fabriquant un lapse sur une réponse exacte.
  bool _submitLocked = false;

  /// Palier tapé À LA MAIN avant toute réponse (`null` : aucun).
  ///
  /// Ne vaut QUE pour le régime où la rangée de paliers est montée avant la
  /// soumission. Dans le régime de référence, ce champ reste `null` pour
  /// toujours : rien de ce qui le lit ne s'exécute, et la surface rend
  /// strictement ce qu'elle rendait avant son existence.
  int? _manualQuality;

  /// Verrou d'indice one-shot (même discipline) — une demande en vol
  /// interdit la suivante.
  ///
  /// Sans lui, deux demandes concurrentes capturaient le même
  /// `shownHints`, la seconde réponse écrasant la première : un indice
  /// payé puis jeté, `hintsUsed` sous-comptant les appels réels, faussant
  /// le plafond et rendant l'anti-répétition aveugle.
  bool _hintInFlight = false;

  /// Coupe l'observation pendant une écriture qui n'est pas une saisie de
  /// l'utilisateur (amorçage, remise à zéro d'une nouvelle carte).
  ///
  /// Sans elle, `_answerController.clear()` et `_selected.value = {}` du
  /// changement de carte partiraient à `onAnswerChanged` comme si
  /// l'utilisateur avait effacé sa réponse — un hôte qui persiste ce qu'il
  /// reçoit écraserait le brouillon de la carte précédente par du vide, au
  /// moment précis où elle disparaît de l'écran.
  bool _muteAnswerNotifications = false;

  @override
  void initState() {
    super.initState();
    _stopwatch.start();
    // Ticker armé uniquement si le minuteur est affiché — la mesure, elle,
    // tourne toujours (`_stopwatch` ci-dessus). Pas de resynchronisation au
    // montage : `_stopwatch` vient de démarrer, `_elapsed` est déjà exact
    // (zéro).
    _syncTicker(resync: false);
    _maybeRevealStoredHint();
    _applyInitialAnswer();
    // Abonnements posés APRÈS l'amorçage : la valeur initiale n'est pas une
    // saisie, elle ne doit donc rien notifier. L'observation passe par des
    // écouteurs, jamais par un `setState` — la frappe ne reconstruit toujours
    // que l'`EditableText` (invariant AD-2).
    _answerController.addListener(_onAnswerTextChanged);
    _selected.addListener(_notifyAnswerChanged);
  }

  /// Dernier texte notifié — voir [_onAnswerTextChanged].
  String _lastAnswerText = '';

  /// Filtre les notifications du controller qui ne changent pas la réponse.
  ///
  /// Un `TextEditingController` notifie aussi sur la sélection et le curseur :
  /// le seul fait de poser le focus dans le champ (la sélection passe d'un
  /// offset invalide à zéro) émettrait une « saisie » vide avant la première
  /// frappe, et chaque déplacement de curseur en émettrait une identique à la
  /// précédente.
  void _onAnswerTextChanged() {
    final text = _answerController.text;
    if (text == _lastAnswerText) return;
    _lastAnswerText = text;
    _notifyAnswerChanged();
  }

  /// Préremplit le champ rédigé — une fois, au montage.
  ///
  /// La sélection est posée en fin de texte : sans elle, `TextEditingValue`
  /// laisserait un `offset` de `-1`, et le premier tap dans le champ ferait
  /// sauter le curseur au début.
  void _applyInitialAnswer() {
    final initial = widget.initialAnswer;
    if (initial == null || initial.isEmpty) return;
    _answerController.value = TextEditingValue(
      text: initial,
      selection: TextSelection.collapsed(offset: initial.length),
    );
    _lastAnswerText = initial;
  }

  /// Voie unique de notification de la réponse courante.
  void _notifyAnswerChanged({bool? answeredTrue}) {
    if (_muteAnswerNotifications) return;
    final observer = widget.onAnswerChanged;
    if (observer == null) return;
    observer(
      ZFlashcardAnswerDraft(
        text: _answerController.text,
        // Copie défensive : l'hôte reçoit un instantané, jamais le `Set`
        // vivant que la surface remplace à chaque tap.
        selectedChoiceIndexes: Set<int>.unmodifiable(_selected.value),
        answeredTrue: answeredTrue,
      ),
    );
  }

  /// Sert l'indice stocké d'emblée quand l'hôte le demande.
  ///
  /// Passe par la même voie que le bouton (`_shownHints`) : l'indice est
  /// donc compté (`hintsUsed`) et plafonne la qualité exactement comme s'il
  /// avait été demandé. Un chemin parallèle qui l'afficherait sans le
  /// compter ferait diverger la pénalité de ce que l'utilisateur a
  /// réellement vu.
  void _maybeRevealStoredHint() {
    if (!widget.revealStoredHint) return;
    if (!_hasUnservedStoredHint) return;
    _shownHints.value = <String>[widget.card.hint!];
  }

  @override
  void didUpdateWidget(covariant ZFlashcardAnswerInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    // La carte est une prop mutable : sans réinitialisation, `_selected`,
    // `_shownHints`, `_correction`, `_answerController` et `_stopwatch`
    // fuiraient sur la carte suivante. Deux dégâts possibles : l'indice
    // stocké de la nouvelle carte ne serait jamais servi
    // (`_hasUnservedStoredHint` court-circuité à jamais) et le port
    // recevrait le contenu de l'ancienne carte dans le prompt de la nouvelle.
    if (oldWidget.card != widget.card) _resetForNewCard();
    // `timerDisplay`/`timeLimit` sont eux aussi des props mutables.
    _syncTicker(resync: true);
  }

  /// Réinitialise tout l'état de réponse pour une nouvelle carte.
  void _resetForNewCard() {
    // Une remise à zéro n'est pas une saisie (voir [_muteAnswerNotifications]).
    _muteAnswerNotifications = true;
    try {
      _resetStateForNewCard();
    } finally {
      _muteAnswerNotifications = false;
    }
  }

  void _resetStateForNewCard() {
    // Périme tout appel de port en vol (voir [_generation]).
    _generation++;
    _submitLocked = false;
    _manualQuality = null;
    _hintInFlight = false;
    _selected.value = <int>{};
    _shownHints.value = const <String>[];
    // La nouvelle carte doit servir son indice stocké d'emblée.
    _maybeRevealStoredHint();
    _hintError.value = null;
    _correction.value = null;
    // La carte suivante repart sans le refus de la précédente : sinon son
    // champ vierge afficherait « réponse requise » avant tout geste.
    _emptyAnswerRefused.value = false;
    _answerController.clear();
    // L'auto-passage de la carte précédente ne doit pas faire avancer la
    // nouvelle.
    _advanceTimer?.cancel();
    _advanceTimer = null;
    _stopwatch
      ..reset()
      ..start();
    _elapsed.value = Duration.zero;
    _ticker?.cancel();
    _ticker = null;
  }

  /// Le rebours est-il épuisé ? (Le ticker n'a alors plus rien à afficher.)
  bool get _countdownExhausted {
    if (_effectiveTimerDisplay != ZTimerDisplay.countdown) return false;
    final limit = widget.timeLimit;
    return limit != null && _elapsed.value >= limit;
  }

  /// Voie unique d'(dés)armement du ticker d'affichage — appelée au montage
  /// et à chaque `didUpdateWidget`.
  ///
  /// - `hidden` : ticker annulé, sans quoi il survivrait au masquage et
  ///   tirerait sans aucun abonné ;
  /// - `countdown` épuisé : ticker annulé (il reconstruirait indéfiniment
  ///   un `00:00` immuable et ferait croître `_elapsed` sans borne) ;
  /// - (ré)armement : l'affichage est resynchronisé sur [_stopwatch], la
  ///   source de mesure unique. Sans ce `resync`, corriger le ré-armement
  ///   seul rendrait l'affichage faux : il repartirait de la valeur d'avant
  ///   le masquage, en ignorant le temps réellement écoulé.
  void _syncTicker({required bool resync}) {
    if (_effectiveTimerDisplay == ZTimerDisplay.hidden || _countdownExhausted) {
      _ticker?.cancel();
      _ticker = null;
      return;
    }
    // Déjà armé : ne pas ré-armer (ce serait resynchroniser à chaque
    // rebuild de l'hôte, pour rien).
    if (_ticker != null) return;
    if (resync) _elapsed.value = _stopwatch.elapsed;
    _ticker = Timer.periodic(_tickPeriod, (_) {
      _elapsed.value += _tickPeriod;
      if (_countdownExhausted) {
        _ticker?.cancel();
        _ticker = null;
      }
    });
  }

  @override
  void dispose() {
    // Aucun tick, aucune avance après démontage : un `Timer` survivant
    // appellerait `onAdvance` sur un arbre mort.
    _ticker?.cancel();
    _advanceTimer?.cancel();
    _stopwatch.stop();
    _elapsed.dispose();
    _selected.dispose();
    _shownHints.dispose();
    _hintError.dispose();
    _correction.dispose();
    _emptyAnswerRefused.dispose();
    _answerController.dispose();
    _answerFocus.dispose();
    super.dispose();
  }

  /// Slot de contenu — délègue à
  /// [ZFlashcardAnswerInput.resolveContentBuilder], la voie unique de
  /// résolution.
  ZFlashcardContentBuilder get _contentBuilder =>
      ZFlashcardAnswerInput.resolveContentBuilder(widget.contentBuilder);

  /// `countdown` sans `timeLimit` dégrade en `elapsed` (invariant AD-10 :
  /// jamais d'exception, jamais un rebours depuis `null`).
  ZTimerDisplay get _effectiveTimerDisplay =>
      widget.timerDisplay == ZTimerDisplay.countdown && widget.timeLimit == null
      ? ZTimerDisplay.elapsed
      : widget.timerDisplay;

  /// Table unique — une valeur explicite de l'hôte prime.
  ZCardAdvanceBehavior get _advanceBehavior =>
      widget.advanceBehavior ?? zDefaultAdvanceBehavior(widget.mode);

  int get _hintsUsed => _shownHints.value.length;

  /// Seam d'aperçu effectivement relayé à la rangée de notation.
  ///
  /// Le seam qui reçoit la carte prime sur celui qui ne la reçoit pas ; à
  /// défaut des deux, aucun aperçu n'est rendu — la rangée en décide seule
  /// avec `null`.
  String Function(int quality)? get _previewLabelFor {
    final withCard = widget.qualityPreviewLabelForCard;
    if (withCard == null) return widget.qualityPreviewLabelFor;
    // `widget.card` est lu à l'APPEL, jamais capturé à la construction de la
    // closure : le `State` survit au changement de carte, et un aperçu figé
    // sur la carte précédente afficherait un intervalle qui n'est celui de
    // personne.
    return (int quality) => withCard(widget.card, quality);
  }

  /// La carte porte-t-elle un indice stocké exploitable ?
  bool get _hasStoredHint {
    final stored = widget.card.hint;
    return stored != null && stored.isNotEmpty;
  }

  /// L'indice stocké est-il encore à servir ? (Le stocké passe toujours
  /// avant le port.)
  ///
  /// Dépend de `_shownHints.value`, donc ne doit jamais être lu depuis
  /// `build()` : le `build()` de la surface ne se rejoue pas quand un
  /// indice s'ajoute (rebuild granulaire). Il est lu dans les callbacks, et
  /// la disponibilité affichée est recalculée dans le
  /// `ValueListenableBuilder` de `_HintSection` — sinon le bouton « Indice »
  /// resterait visible après épuisement.
  bool get _hasUnservedStoredHint =>
      _hasStoredHint && _shownHints.value.isEmpty;

  /// Voie unique d'attribution : le plafond d'indices est appliqué en
  /// dernier, sur la valeur rendue, sur tous les chemins.
  int _finalQuality(int rawQuality) => zApplyHintCeiling(
    rawQuality: rawQuality,
    hintsUsed: _hintsUsed,
    config: widget.srsConfig,
    policy: widget.hintPolicy,
  );

  /// Émet la soumission advisory et arme l'auto-passage éventuel.
  ///
  /// N'écrit rien et n'appelle pas `onQualitySelected` : soumettre n'est
  /// pas noter. Le port suggère, la rangée SRS montre, et seul le tap de
  /// l'utilisateur note.
  void _emit(_Correction correction) {
    _correction.value = correction;
    widget.onSubmitted?.call(
      ZFlashcardSubmission(
        quality: correction.quality,
        timeTaken: _stopwatch.elapsed,
        hintsUsed: _hintsUsed,
        isCorrect: correction.isCorrect,
        feedback: correction.feedback,
        skipped: correction.skipped,
      ),
    );
    if (_advanceBehavior == ZCardAdvanceBehavior.auto) {
      _advanceTimer?.cancel();
      _advanceTimer = Timer(widget.autoAdvanceDelay, () {
        // `mounted` : ne jamais tirer sur un arbre démonté.
        if (mounted) {
          final typed = widget.onAdvanceWithQuality;
          if (typed != null) { typed(correction.quality); } else { widget.onAdvance?.call(); }
        }
      });
    }
  }

  /// Soumission d'un QCM / Vrai-Faux — locale, le port n'est jamais appelé.
  void _submitLocal({bool? answeredTrue}) {
    // One-shot (voir [_submitLocked]) — le V/F s'auto-soumet au tap : rien
    // n'empêcherait deux taps d'émettre deux soumissions.
    if (_submitLocked) return;
    final raw = zEvaluateLocally(
      card: widget.card,
      selectedChoiceIndexes: _selected.value,
      answeredTrue: answeredTrue,
      config: widget.srsConfig,
    );
    // Carte malformée (invariant AD-10) : aucune saisie n'était offerte,
    // donc rien à soumettre. Le verrou n'est posé qu'après : ne rien
    // soumettre ne « consomme » pas la soumission unique de la carte.
    if (raw == null) return;
    _submitLocked = true;
    _emit(
      _Correction(
        quality: _finalQuality(raw),
        isCorrect: raw >= widget.srsConfig.passThreshold,
        answeredTrue: answeredTrue,
      ),
    );
  }

  /// Soumission d'une réponse rédigée — port advisory + replis défensifs.
  Future<void> _submitWritten({bool skipEvaluation = false}) async {
    // Propriétaire unique de la décision de routage, et le seul point du
    // code d'où le port est atteignable : la fonction du domaine décide,
    // et elle seule, plutôt qu'une table redondante ici.
    if (zIsLocallyEvaluatedType(widget.card.type)) {
      _submitLocal();
      return;
    }
    // One-shot (voir [_submitLocked]) : posé avant l'`await`, il ferme la
    // fenêtre que le gating par `_correction` ne ferme pas (la correction
    // n'arrive qu'après la réponse du port, et le bouton n'a aucun
    // indicateur de charge).
    if (_submitLocked) return;
    // Une copie blanche n'est pas une réponse : la soumission est REFUSÉE
    // avant que quoi que ce soit ne parte — ni appel au port d'évaluation,
    // ni `onSubmitted`. Le refus est un NON-ÉVÈNEMENT (AD-10 : on refuse, on
    // ne lève pas) : aucun verrou posé, aucune correction, aucune note.
    // L'apprenant corrige et resoumet.
    //
    // La voie délibérée « je passe » existe et reste DISTINCTE : c'est
    // « Je ne sais pas » ([_submitDontKnow]), qui note à la borne basse et
    // marque la soumission. Refuser la copie blanche ne la ferme donc pas.
    //
    // Le refus vaut pour les DEUX voies de soumission rédigée, y compris
    // celle qui n'appelle pas le port (`skipEvaluation`) : la vacuité est une
    // propriété de la SAISIE, pas du barème — sans quoi la voie sans IA
    // noterait une copie blanche au seuil de passage.
    if (_answerController.text.trim().isEmpty) {
      _emptyAnswerRefused.value = true;
      return;
    }
    _emptyAnswerRefused.value = false;
    _submitLocked = true;
    // Jeton de fraîcheur capturé avant l'`await` (voir [_generation]).
    final generation = _generation;

    // `skipEvaluation` est une décision de soumission (affordance), pas de
    // construction : l'hôte peut offrir « évaluer sans IA » à côté du
    // bouton IA sans remonter le widget.
    final port = skipEvaluation ? null : widget.evaluationPort;
    ZFlashcardAnswerEvaluation? evaluation;

    if (port != null) {
      try {
        final result = await port.evaluateAnswer(
          ZFlashcardAnswerEvaluationRequest(
            question: widget.card.question,
            userAnswer: _answerController.text,
            cardType: widget.card.type,
            expectedAnswer: widget.card.answer,
            explanation: widget.card.explanation,
            timeTaken: _stopwatch.elapsed,
            // Informatif : le port n'en tire aucune pénalité — le plafond
            // local est l'unique propriétaire.
            hintsUsed: _hintsUsed,
          ),
        );
        evaluation = result.fold(
          // Un échec fait retomber sur un repli neutre, aucun nouveau
          // canal d'erreur.
          (_) => null,
          (value) => value,
        );
      } on Object {
        // Jamais d'exception (invariant AD-10). Le repli couvre aussi le
        // `throw` d'une implémentation hôte hostile, pas seulement l'échec
        // typé : une session ne doit jamais mourir parce qu'un routeur IA a
        // paniqué. Ce n'est pas un `try-catch` nu de repository : c'est la
        // frontière défensive d'une surface face à du code tiers injecté.
        evaluation = null;
      }
    }

    // `mounted` ne suffit pas : la carte a pu changer sous le `State` (qui,
    // lui, survit). Un résultat périmé est ignoré, jamais écrit sur la
    // carte suivante.
    if (!mounted || generation != _generation) return;

    final int raw;
    final String feedback;
    if (evaluation == null) {
      // Qualité neutre = `passThreshold`, jamais un littéral en dur : c'est
      // le seuil de passage qui fait autorité.
      raw = widget.srsConfig.passThreshold;
      // L'échec n'est jamais silencieux : jamais un blanc.
      feedback = label(
        context,
        'zcrud.flashcard.evaluationUnavailable',
        fallback: 'Évaluation indisponible — note neutre proposée.',
      );
    } else {
      // `clampQuality` : unique voie de clamp, jamais un `.clamp(0, 5)` en
      // dur, jamais une seconde échelle.
      raw = widget.srsConfig.clampQuality(evaluation.suggestedQuality);
      feedback = evaluation.feedback;
    }

    _emit(
      _Correction(
        // Clamp puis plafond — l'ordre imposé.
        quality: _finalQuality(raw),
        isCorrect: evaluation?.isCorrect,
        feedback: feedback,
      ),
    );
  }

  /// « Je ne sais pas » — borne basse, sans appel au port.
  ///
  /// `minQuality` est la borne basse : `0` par défaut, `1` si l'application
  /// configure `ZSrsConfig(minQuality: 1)`.
  void _submitDontKnow() {
    // One-shot (voir [_submitLocked]) : sans lui, le bouton resterait actif
    // après la correction, et une bonne réponse déjà notée pourrait être
    // ré-émise à la borne basse pour une seule carte répondue juste.
    if (_submitLocked) return;
    _submitLocked = true;
    _emit(
      _Correction(
        quality: _finalQuality(widget.srsConfig.minQuality),
        isCorrect: false,
        // Fait déclaré par l'hôte, jamais dérivé de la note : sans le
        // drapeau, la soumission émise est celle d'avant son existence.
        skipped: widget.markSkippedSubmissions,
      ),
    );
  }

  /// Demande d'indice — stocké d'abord, port après épuisement.
  Future<void> _requestHint() async {
    // One-shot (voir [_hintInFlight]) — une demande en vol interdit la
    // suivante.
    if (_hintInFlight) return;
    _hintError.value = null;

    // 1) L'indice stocké d'abord — le port n'est pas appelé : la carte
    // porte déjà son indice, appeler le port serait un aller IA superflu.
    if (_hasUnservedStoredHint) {
      _shownHints.value = <String>[widget.card.hint!];
      return;
    }

    // 2) Le port, seulement après épuisement, avec les indices déjà
    // montrés (anti-répétition : sans eux, le barème paraphraserait le
    // même indice).
    final port = widget.hintPort;
    if (port == null) return; // bouton absent — défensif (invariant AD-10).

    _hintInFlight = true;
    // Jeton de fraîcheur capturé avant l'`await` (voir [_generation]) : un
    // indice qui revient après un changement de carte est périmé — l'afficher
    // fuirait le contenu de la carte précédente sur la nouvelle et la
    // plafonnerait à tort.
    final generation = _generation;
    final shown = List<String>.unmodifiable(_shownHints.value);
    try {
      final result = await port.generateHint(
        ZFlashcardHintRequest(
          question: widget.card.question,
          cardType: widget.card.type,
          expectedAnswer: widget.card.answer,
          shownHints: shown,
        ),
      );
      if (!mounted || generation != _generation) return;
      result.fold(
        (_) => _hintError.value = label(
          context,
          'zcrud.flashcard.hintUnavailable',
          fallback: 'Indice indisponible.',
        ),
        (hint) {
          // Éphémère : ajouté à l'état de session, jamais persisté sur la
          // carte — `widget.card` n'est pas mutée, aucune écriture n'a lieu.
          // Cumul lu au dernier moment (jamais depuis la copie pré-`await`) :
          // une accumulation depuis `shown` écraserait tout indice arrivé
          // entre-temps.
          _shownHints.value = <String>[..._shownHints.value, hint];
        },
      );
    } on Object {
      // Aucune exception ne franchit la surface (invariant AD-10). Le
      // compteur d'indices reste inchangé — un indice non obtenu ne
      // pénalise pas.
      if (!mounted || generation != _generation) return;
      _hintError.value = label(
        context,
        'zcrud.flashcard.hintUnavailable',
        fallback: 'Indice indisponible.',
      );
    } finally {
      // Le verrou est libéré même sur échec : un indice non obtenu doit
      // pouvoir être redemandé (le compteur, lui, reste inchangé).
      if (mounted && generation == _generation) _hintInFlight = false;
    }
  }

  /// Verrou effectif de la surface.
  ///
  /// Le verrou imposé par l'hôte prime ; à défaut, une notation manuelle
  /// (palier tapé avant d'avoir répondu) verrouille elle aussi ; sinon la
  /// correction locale décide seule, comme toujours.
  ///
  /// Sans notation manuelle — donc TOUJOURS dans le régime de référence —
  /// cette valeur est LITTÉRALEMENT `widget.isSubmitted` : la surface reçoit
  /// exactement ce qu'elle recevait avant l'existence de ce chemin.
  bool? get _effectiveSubmitted =>
      _manualQuality != null ? true : widget.isSubmitted;

  /// Notation MANUELLE — palier tapé avant toute réponse.
  ///
  /// Une seule écriture, jamais deux : le verrou de soumission one-shot est
  /// posé ICI, sur le même champ que les trois chemins de soumission, si bien
  /// qu'aucune soumission ultérieure ne peut plus partir au barème. Et il est
  /// LU en entrée, si bien qu'un second tap n'émet rien non plus.
  ///
  /// La notation part par la voie habituelle (`onQualitySelected`) : aucune
  /// seconde voie n'est ouverte.
  void _handleManualGrade(int quality) {
    if (_submitLocked) return;
    _submitLocked = true;
    if (_advanceBehavior == ZCardAdvanceBehavior.confirm) {
      final selected = _finalQuality(quality);
      setState(() => _manualQuality = selected);
      _emit(_Correction(quality: selected));
      return;
    }
    // Un `setState` ici, et nulle part ailleurs : la notation manuelle est un
    // évènement TERMINAL (elle retire la saisie, les contrôles d'aide et la
    // soumission d'un coup), pas une frappe. La granularité SM-1 vise la
    // frappe — reconstruire la surface une fois, au moment où elle cesse
    // d'être saisissable, ne la met pas en cause. Ce chemin est de surcroît
    // inatteignable dans le régime de référence.
    setState(() => _manualQuality = quality);
    widget.onQualitySelected?.call(quality);
  }

  /// Applique la réserve d'inset et en transfère la PROPRIÉTÉ au sous-arbre.
  ///
  /// Deux gestes, jamais un seul :
  /// 1. la surface réserve l'inset effectif sous elle ;
  /// 2. elle le CONSOMME pour ses descendants, exactement comme le ferait un
  ///    `SafeArea` — sans quoi la rangée de notation imbriquée, qui lit le même
  ///    `MediaQuery`, réserverait une SECONDE fois et rendrait une gouttière
  ///    double.
  Widget _withBottomInset(BuildContext context, Widget child) {
    // Lu sur `padding`, jamais sur `viewPadding` : `padding` est ce qu'un
    // `SafeArea` ancêtre a déjà consommé (il le remet à zéro pour son
    // sous-arbre). Le lire sur `viewPadding` rendrait une seconde gouttière
    // chez tout hôte qui gère déjà son inset.
    final double systemInset = MediaQuery.paddingOf(context).bottom;
    final double inset = widget.bottomInset ?? systemInset;
    // Rien à réserver ET rien à consommer : l'arbre reste STRICTEMENT celui
    // d'avant l'existence du paramètre (aucun widget intercalé).
    if (inset <= 0 && systemInset <= 0) return child;
    final Widget owned = MediaQuery.removePadding(
      context: context,
      removeBottom: true,
      child: child,
    );
    // `bottomInset: 0` sous un inset système : l'hôte gouverne. On ne réserve
    // rien, mais on consomme quand même pour le sous-arbre — sinon la rangée
    // imbriquée réserverait ce que l'hôte a justement décidé de gouverner.
    if (inset <= 0) return owned;
    return Padding(
      key: ZFlashcardAnswerInput.bottomInsetKey,
      padding: EdgeInsetsDirectional.only(bottom: inset),
      child: owned,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    // Chaîne de résolution, identique pour les quatre : paramètre de la
    // surface > jeton de thème > référence. Les deux premiers maillons sont
    // nullables, donc « posé au défaut » reste distinguable de « non posé ».
    final ZAnswerActionsLayout actionsLayout =
        widget.actionsLayout ??
        theme.answerInputActionsLayout ??
        ZAnswerActionsLayout.stacked;
    final bool sideBySide = actionsLayout == ZAnswerActionsLayout.sideBySide;
    final ZAnswerGradingVisibility gradingVisibility =
        widget.gradingVisibility ??
        theme.answerInputGradingVisibility ??
        ZAnswerGradingVisibility.afterSubmit;
    return _withBottomInset(
      context,
      Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Slot de contenu sous `IgnorePointer` : le contenu est de
          // l'affichage, un `QuillEditor` injecté ne peut pas voler le tap
          // d'une case QCM. Les `Semantics` du sous-arbre restent lisibles :
          // c'est l'interactivité qui est neutralisée, pas l'accessibilité.
          IgnorePointer(child: _contentBuilder(context, widget.card.question)),
          SizedBox(height: theme.gapM),
          if (_effectiveTimerDisplay != ZTimerDisplay.hidden) ...<Widget>[
            _TimerSlot(
              elapsed: _elapsed,
              display: _effectiveTimerDisplay,
              timeLimit: widget.timeLimit,
            ),
            SizedBox(height: theme.gapM),
          ],
          _buildInput(context),
          SizedBox(height: theme.gapM),
          _HintSection(
            shownHints: _shownHints,
            hintError: _hintError,
            hasStoredHint: _hasStoredHint,
            hasPort: widget.hintPort != null,
            // Gaté sur la correction, comme les trois autres contrôles :
            // après soumission, un indice n'a plus d'effet sur la note déjà
            // émise — et déclencherait un appel IA facturé pour une carte
            // déjà corrigée.
            correction: _correction,
            submittedOverride: _effectiveSubmitted,
            onRequestHint: _requestHint,
            outlined: sideBySide,
            // En disposition côte à côte, le second contrôle rejoint le
            // premier DANS la ligne : il n'est donc plus monté ici. En
            // disposition de référence, ce créneau reste `null` et la colonne
            // est EXACTEMENT celle d'avant l'existence de ce chemin.
            trailingAction: sideBySide
                ? _DontKnowButton(
                    correction: _correction,
                    submittedOverride: _effectiveSubmitted,
                    onPressed: _submitDontKnow,
                    outlined: true,
                  )
                : null,
          ),
          if (!sideBySide) ...<Widget>[
            SizedBox(height: theme.gapM),
            _DontKnowButton(
              correction: _correction,
              submittedOverride: _effectiveSubmitted,
              onPressed: _submitDontKnow,
              outlined: false,
            ),
          ],
          SizedBox(height: theme.gapM),
          _CorrectionSection(
            correction: _correction,
            visibility: widget.correctionVisibility,
            onQualitySelected: widget.onQualitySelected,
            srsConfig: widget.srsConfig,
            qualityLabelKeyFor: widget.qualityLabelKeyFor,
            qualityColorKeyFor: widget.qualityColorKeyFor,
            qualityPreviewLabelFor: _previewLabelFor,
            qualityEmphasis: widget.qualityEmphasis,
            gradingVisibility: gradingVisibility,
            manualQuality: _manualQuality,
            onManualGrade: _handleManualGrade,
            confirm: _advanceBehavior == ZCardAdvanceBehavior.confirm,
            onConfirm: widget.onConfirm,
            onAdvanceWithQuality: widget.onAdvanceWithQuality,
            onAdvance: widget.onAdvance,
            confirmLabel: widget.confirmLabel,
            feedbackBuilder: widget.feedbackBuilder,
            feedbackTitleFor: widget.feedbackTitleFor,
            explanationTitle: widget.explanationTitle,
            squareQualityButtons: widget.squareQualityButtons,
            explanation: widget.card.explanation,
            finalQuality: _finalQuality,
          ),
        ],
      ),
    );
  }

  /// Table d'affordance de saisie par type — `switch` exhaustif sans
  /// `default` sur les six `ZFlashcardType` (une septième valeur casse la
  /// compilation).
  ///
  /// Un propriétaire chacun : cette table ne redécide pas la table
  /// d'affichage de `ZFlashcardReviewCard`. Deux tables, deux objets.
  Widget _buildInput(BuildContext context) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final ZAnswerChoiceLayout choiceLayout =
        widget.choiceLayout ??
        theme.answerInputChoiceLayout ??
        ZAnswerChoiceLayout.compact;
    final ZAnswerSubmitWidth submitWidth =
        widget.submitWidth ??
        theme.answerInputSubmitWidth ??
        ZAnswerSubmitWidth.content;
    return switch (widget.card.type) {
      ZFlashcardType.multipleChoice => _ChoicesInput(
        card: widget.card,
        selected: _selected,
        correction: _correction,
        visibility: widget.correctionVisibility,
        choiceContentBuilder: widget.choiceContentBuilder,
        submittedOverride: _effectiveSubmitted,
        onSubmit: _submitLocal,
        choiceLayout: choiceLayout,
        submitWidth: submitWidth,
      ),
      ZFlashcardType.trueOrFalse => _TrueFalseInput(
        card: widget.card,
        correction: _correction,
        visibility: widget.correctionVisibility,
        submittedOverride: _effectiveSubmitted,
        choiceLayout: choiceLayout,
        // Le tap vaut la soumission (auto-soumission, aucun second geste).
        // L'observation précède la soumission : l'hôte apprend ce qui a été
        // répondu avant d'apprendre que c'est parti au barème.
        onAnswer: (value) {
          _notifyAnswerChanged(answeredTrue: value);
          _submitLocal(answeredTrue: value);
        },
      ),
      ZFlashcardType.openQuestion ||
      ZFlashcardType.exercise ||
      ZFlashcardType.fillBlank ||
      ZFlashcardType.shortAnswer => _WrittenInput(
        controller: _answerController,
        focusNode: _answerFocus,
        correction: _correction,
        emptyRefused: _emptyAnswerRefused,
        validator: _requiredValidator(context),
        fieldBuilder: widget.writtenAnswerFieldBuilder,
        submittedOverride: _effectiveSubmitted,
        onSubmit: _submitWritten,
        onSubmitWithoutEvaluation:
            (widget.allowSkipEvaluation && widget.evaluationPort != null)
            ? () => _submitWritten(skipEvaluation: true)
            : null,
        submitWidth: submitWidth,
      ),
    };
  }

  /// Validateur mémoïsé du champ de rédaction (identité stable entre
  /// builds — une closure recréée à chaque build ferait retravailler le
  /// `FormField`).
  ///
  /// Vit ici plutôt qu'en `static` sur `_WrittenInput` : le message
  /// d'erreur est affiché à l'utilisateur (`errorText` sous le champ,
  /// `autovalidateMode: onUserInteraction`) — il doit donc être localisé,
  /// ce qui exige un `BuildContext`. Une version statique rendrait un
  /// littéral en dur, invariablement anglais ou français. La mémoïsation
  /// est préservée : la closure n'est reconstruite que si le libellé
  /// résolu change (changement de locale).
  FormFieldValidator<String> _requiredValidator(BuildContext context) {
    final text = label(
      context,
      'zcrud.flashcard.answerRequired',
      fallback: 'Réponse requise',
    );
    if (_cachedValidator == null || _cachedRequiredLabel != text) {
      _cachedRequiredLabel = text;
      _cachedValidator = (value) =>
          (value == null || value.trim().isEmpty) ? text : null;
    }
    return _cachedValidator!;
  }

  String? _cachedRequiredLabel;
  FormFieldValidator<String>? _cachedValidator;
}

/// Tranche minuteur isolée — seul ce sous-arbre se reconstruit au tick : ni
/// la carte, ni le champ de saisie.
class _TimerSlot extends StatelessWidget {
  const _TimerSlot({
    required this.elapsed,
    required this.display,
    required this.timeLimit,
  });

  final ValueListenable<Duration> elapsed;
  final ZTimerDisplay display;
  final Duration? timeLimit;

  /// Clé de test du texte du minuteur.
  static const ValueKey<String> timerKey = ValueKey<String>('zFlashcardTimer');

  static String _format(Duration d) {
    final minutes = d.inMinutes.remainder(60).toString().padLeft(2, '0');
    final seconds = d.inSeconds.remainder(60).toString().padLeft(2, '0');
    return '$minutes:$seconds';
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<Duration>(
    valueListenable: elapsed,
    builder: (context, value, _) {
      final text = switch (display) {
        // Ce sous-arbre n'est construit que si le minuteur est visible ;
        // `hidden` est ici par exhaustivité (aucun `default`).
        ZTimerDisplay.hidden => '',
        ZTimerDisplay.elapsed => _format(value),
        ZTimerDisplay.countdown => _format(
          // S'arrête à zéro, jamais de négatif (invariant AD-10).
          () {
            final remaining = (timeLimit ?? Duration.zero) - value;
            return remaining.isNegative ? Duration.zero : remaining;
          }(),
        ),
      };
      // Le sens est porté par le libellé (invariant AD-13) : « Minuteur,
      // 00:03 » ne dit pas s'il reste 3 s ou s'il en a été consommé 3 —
      // l'information décisive en examen blanc. Pas de `liveRegion` : une
      // annonce par seconde noierait le lecteur d'écran.
      final timerLabel = switch (display) {
        ZTimerDisplay.hidden => label(
          context,
          'zcrud.flashcard.timer',
          fallback: 'Minuteur',
        ),
        ZTimerDisplay.elapsed => label(
          context,
          'zcrud.flashcard.timer.elapsed',
          fallback: 'Temps écoulé',
        ),
        ZTimerDisplay.countdown => label(
          context,
          'zcrud.flashcard.timer.countdown',
          fallback: 'Temps restant',
        ),
      };
      return Semantics(
        label: timerLabel,
        value: text,
        child: Text(text, key: timerKey, textAlign: TextAlign.start),
      );
    },
  );
}

/// Saisie QCM — cases exclusives si un seul choix correct, cumulatives si
/// deux ou plus (mode déduit des données, jamais d'un champ/paramètre).
class _ChoicesInput extends StatelessWidget {
  const _ChoicesInput({
    required this.card,
    required this.selected,
    required this.correction,
    required this.visibility,
    required this.choiceContentBuilder,
    required this.submittedOverride,
    required this.onSubmit,
    required this.choiceLayout,
    required this.submitWidth,
  });

  final ZFlashcard card;
  final ValueNotifier<Set<int>> selected;
  final ValueListenable<_Correction?> correction;

  /// Régime d'apparition de la correction — rendu seul.
  final ZCorrectionVisibility visibility;
  final ZFlashcardChoiceContentBuilder? choiceContentBuilder;

  /// Verrou imposé par l'hôte (`null` : la correction décide seule).
  final bool? submittedOverride;
  final VoidCallback onSubmit;

  /// Disposition résolue d'une ligne de choix.
  final ZAnswerChoiceLayout choiceLayout;

  /// Largeur résolue du contrôle de soumission.
  final ZAnswerSubmitWidth submitWidth;

  /// Préfixe de clé d'un choix, pour la testabilité.
  static const String choiceKeyPrefix = 'zAnswerChoice_';

  @override
  Widget build(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    final choices = card.choices;
    // `choices` absent/vide ou sans aucun correct (invariant AD-10) :
    // aucune saisie offerte, et surtout aucun plantage — repli l10n,
    // jamais un `!`.
    if (choices == null ||
        choices.isEmpty ||
        zCorrectChoiceIndexes(card).isEmpty) {
      return _UnavailableInput(
        labelKey: 'zcrud.flashcard.noChoices',
        fallback: 'Aucun choix disponible',
      );
    }
    final single = zIsSingleChoiceQcm(card);

    return ValueListenableBuilder<_Correction?>(
      valueListenable: correction,
      builder: (context, corrected, _) => ValueListenableBuilder<Set<int>>(
        valueListenable: selected,
        builder: (context, current, _) {
          // Verrou effectif : l'imposition de l'hôte prime, sinon la
          // correction locale décide — jamais l'inverse, jamais un mélange
          // avec `visibility` (qui ne gouverne que la peinture).
          final locked = submittedOverride ?? corrected != null;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (var i = 0; i < choices.length; i++)
                _ChoiceRow(
                  key: ValueKey<String>('$choiceKeyPrefix$i'),
                  index: i,
                  choice: choices[i],
                  isSelected: current.contains(i),
                  // La correction n'apparaît qu'après soumission (causée par
                  // la soumission, jamais par un tap) — et, en `deferred`
                  // (examen blanc), jamais : l'hôte la révèle en fin
                  // d'examen. Polarité unique via `paintsCorrection`
                  // (`switch` exhaustif) — jamais une comparaison `==`
                  // recopiée site par site. Une soumission IMPOSÉE ne peint
                  // rien : la surface n'a fabriqué aucune correction.
                  showCorrection:
                      corrected != null && visibility.paintsCorrection,
                  single: single,
                  choiceContentBuilder: choiceContentBuilder,
                  layout: choiceLayout,
                  // Ne jamais mêler `visibility` à ce gate : il porte le
                  // verrou d'interaction, pas l'affichage. Le rendre sensible
                  // au report ferait re-taper un choix après soumission,
                  // donc un double `onSubmitted`.
                  onTap: locked
                      ? null
                      : () {
                          // Un seul correct : exclusif (cocher B décoche A) ;
                          // deux ou plus corrects : cumulatif.
                          if (single) {
                            selected.value = <int>{i};
                          } else {
                            final next = <int>{...current};
                            if (!next.remove(i)) next.add(i);
                            selected.value = next;
                          }
                        },
                ),
              SizedBox(height: theme.gapM),
              if (!locked)
                _SubmitButton(onPressed: onSubmit, width: submitWidth),
            ],
          );
        },
      ),
    );
  }
}

/// Une ligne de choix — `MergeSemantics` : le marqueur de correction est
/// associé à son choix (un marqueur détaché s'attacherait au mauvais choix
/// et enseignerait une erreur à un utilisateur non-voyant).
class _ChoiceRow extends StatelessWidget {
  const _ChoiceRow({
    required this.index,
    required this.choice,
    required this.isSelected,
    required this.showCorrection,
    required this.single,
    required this.choiceContentBuilder,
    required this.onTap,
    required this.layout,
    super.key,
  });

  final int index;
  final ZChoice choice;
  final bool isSelected;
  final bool showCorrection;
  final bool single;
  final ZFlashcardChoiceContentBuilder? choiceContentBuilder;
  final VoidCallback? onTap;

  /// Disposition résolue de la ligne.
  final ZAnswerChoiceLayout layout;

  /// Cible tap minimale (invariant AD-13).
  static const double minTarget = 48;

  @override
  Widget build(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    // Canal non-coloré (invariant AD-13) : une forme porte l'état, jamais
    // la seule couleur. Sélection : case cochée/décochée. Correction : ✓ / ✗.
    //
    // Deux informations, deux axes de forme : si l'icône ne portait que la
    // vérité (`check_circle`/`cancel`), elle effacerait le choix de
    // l'utilisateur — un choix faux coché et un choix faux non coché
    // deviendraient pixel-identiques, alors que le canal sémantique
    // conserverait `checked: isSelected`, rendant un utilisateur non-voyant
    // mieux informé qu'un voyant. L'invariant AD-13 exige la parité des
    // canaux, pas leur inversion. D'où : ✓/✗ = la vérité ; plein = « vous
    // l'aviez coché », contour = « vous ne l'aviez pas coché ». Les deux
    // axes sont des formes — aucune couleur n'est sollicitée.
    final IconData icon;
    if (showCorrection) {
      icon = choice.isCorrect
          ? (isSelected ? Icons.check_circle : Icons.check_circle_outline)
          : (isSelected ? Icons.cancel : Icons.cancel_outlined);
    } else if (single) {
      icon = isSelected ? Icons.radio_button_checked : Icons.radio_button_off;
    } else {
      icon = isSelected ? Icons.check_box : Icons.check_box_outline_blank;
    }
    final statusText = showCorrection
        ? (choice.isCorrect
              ? label(context, 'zcrud.flashcard.correct', fallback: 'correct')
              : label(
                  context,
                  'zcrud.flashcard.incorrect',
                  fallback: 'incorrect',
                ))
        : null;

    final bool tile = layout == ZAnswerChoiceLayout.tile;
    // Sous-arbre STRICTEMENT identique dans les deux dispositions : le glyphe
    // d'état, le contenu, la cible tactile et les `Semantics` ne bougent pas.
    // Seul un CADRE s'insère en disposition tuile — la parité des canaux
    // (sélection, correction) est donc structurelle, pas promise.
    final Widget body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: minTarget),
      child: InkWell(
        onTap: onTap,
        // `null` hors tuile : l'arbre et l'encre sont alors exactement ceux
        // d'avant l'existence de ce paramètre.
        borderRadius: tile ? _ChoiceTileFrame.radius : null,
        child: Padding(
          padding: theme.fieldPadding,
          child: Row(
            children: <Widget>[
              Icon(icon, color: theme.labelColor),
              SizedBox(width: theme.gapM),
              Expanded(
                child:
                    choiceContentBuilder?.call(context, choice) ??
                    Text(choice.content, textAlign: TextAlign.start),
              ),
            ],
          ),
        ),
      ),
    );
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: single,
        checked: isSelected,
        // Le statut de correction est porté par la MÊME node que le libellé du
        // choix ⇒ impossible de l'attacher au voisin.
        value: statusText,
        // Le cadre s'insère SOUS les `Semantics`, jamais au-dessus : au-dessus,
        // le premier objet de rendu de la ligne cesserait de porter la node du
        // choix, et toute lecture partant de la clé du choix remonterait
        // jusqu'au défilement — les gardes d'accessibilité de la puce
        // deviendraient inapplicables à la tuile, c'est-à-dire que la parité
        // annoncée serait invérifiable.
        child: tile
            ? _ChoiceTileFrame(selected: isSelected, child: body)
            : body,
      ),
    );
  }
}

/// Cadre de TUILE d'une ligne de choix — monté seulement en
/// [ZAnswerChoiceLayout.tile].
///
/// Aucune couleur en dur : fond et liseré sont des RÔLES du `ColorScheme`
/// (repli du thème injecté), la géométrie vient de la référence auditée.
/// La sélection épaissit le trait — une FORME, jamais la seule couleur
/// (invariant AD-13).
class _ChoiceTileFrame extends StatelessWidget {
  const _ChoiceTileFrame({required this.selected, required this.child});

  final bool selected;
  final Widget child;

  /// Rayon des coins de la tuile — source unique, lue par l'encre de
  /// l'`InkWell` qu'elle encadre (sans quoi l'éclaboussure déborderait des
  /// coins).
  static const BorderRadius radius = BorderRadius.all(
    ZAnswerInputReference.choiceTileRadius,
  );

  @override
  Widget build(BuildContext context) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final ColorScheme scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsetsDirectional.symmetric(
        vertical: ZAnswerInputReference.choiceTileGap,
      ),
      child: Material(
        color: theme.surfaceColor ?? scheme.surfaceContainerHighest,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: BorderSide(
            color: selected ? scheme.primary : scheme.outlineVariant,
            width: selected
                ? ZAnswerInputReference.choiceTileSelectedBorderWidth
                : ZAnswerInputReference.choiceTileBorderWidth,
          ),
        ),
        child: child,
      ),
    );
  }
}

/// Saisie Vrai/Faux — deux boutons à auto-soumission : le tap vaut la
/// soumission, aucun second geste.
class _TrueFalseInput extends StatelessWidget {
  const _TrueFalseInput({
    required this.card,
    required this.correction,
    required this.visibility,
    required this.submittedOverride,
    required this.onAnswer,
    required this.choiceLayout,
  });

  final ZFlashcard card;
  final ValueListenable<_Correction?> correction;

  /// Régime d'apparition de la correction — rendu seul.
  final ZCorrectionVisibility visibility;

  /// Verrou imposé par l'hôte (`null` : la correction décide seule).
  final bool? submittedOverride;
  final ValueChanged<bool> onAnswer;

  /// Disposition résolue des deux affordances.
  final ZAnswerChoiceLayout choiceLayout;

  /// Clé du bouton « Vrai ».
  static const ValueKey<String> trueKey = ValueKey<String>('zAnswerTrue');

  /// Clé du bouton « Faux ».
  static const ValueKey<String> falseKey = ValueKey<String>('zAnswerFalse');

  @override
  Widget build(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    // `isTrue == null` (invariant AD-10) : aucune saisie, aucun plantage.
    if (card.isTrue == null) {
      return _UnavailableInput(
        labelKey: 'zcrud.flashcard.noAnswer',
        fallback: 'Aucune réponse',
      );
    }
    final expected = card.isTrue!;
    if (choiceLayout == ZAnswerChoiceLayout.tile) {
      // Même affordance qu'un QCM à un seul correct : deux tuiles pleine
      // largeur, empilées, glyphe radio. L'auto-soumission est INCHANGÉE —
      // seule la forme change, jamais le geste.
      return ValueListenableBuilder<_Correction?>(
        valueListenable: correction,
        builder: (context, corrected, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            _tfTile(
              context,
              corrected: corrected,
              value: true,
              expected: expected,
            ),
            _tfTile(
              context,
              corrected: corrected,
              value: false,
              expected: expected,
            ),
          ],
        ),
      );
    }
    return ValueListenableBuilder<_Correction?>(
      valueListenable: correction,
      builder: (context, corrected, _) => Row(
        children: <Widget>[
          _tfButton(
            context,
            corrected: corrected,
            value: true,
            expected: expected,
          ),
          SizedBox(width: theme.gapM),
          _tfButton(
            context,
            corrected: corrected,
            value: false,
            expected: expected,
          ),
        ],
      ),
    );
  }

  /// Une tuile V/F — disposition [ZAnswerChoiceLayout.tile].
  ///
  /// Canaux à PARITÉ avec la puce : le glyphe radio dit ce que vous avez
  /// répondu, le marqueur ✓/✗ dit la vérité, et les deux sont annoncés
  /// (`checked` et `value`) — jamais une couleur seule (invariant AD-13).
  Widget _tfTile(
    BuildContext context, {
    required _Correction? corrected,
    required bool value,
    required bool expected,
  }) {
    final theme = ZcrudTheme.of(context);
    final answered = corrected?.answeredTrue;
    final isCorrect = value == expected;
    final picked = answered == value;
    final locked = submittedOverride ?? corrected != null;
    // Même gate que la puce : les deux canaux de correction (glyphe et
    // `Semantics.value`) apparaissent ensemble, ou pas du tout.
    final reveal = corrected != null && visibility.paintsCorrection;
    final IconData? statusIcon = !reveal
        ? null
        : (isCorrect
              ? (picked ? Icons.check_circle : Icons.check_circle_outline)
              : (picked ? Icons.cancel : Icons.cancel_outlined));
    final String? statusValue = !reveal
        ? null
        : (isCorrect
              ? label(context, 'zcrud.flashcard.correct', fallback: 'correct')
              : label(
                  context,
                  'zcrud.flashcard.incorrect',
                  fallback: 'incorrect',
                ));
    final String text = label(
      context,
      value ? 'zcrud.flashcard.true' : 'zcrud.flashcard.false',
      fallback: value ? 'Vrai' : 'Faux',
    );
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: !locked,
        inMutuallyExclusiveGroup: true,
        checked: picked,
        label: text,
        value: statusValue,
        // Cadre SOUS les `Semantics` — même raison que la ligne de choix.
        child: _ChoiceTileFrame(
          selected: picked,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: _ChoiceRow.minTarget),
            child: InkWell(
              key: value ? trueKey : falseKey,
              onTap: locked ? null : () => onAnswer(value),
              borderRadius: _ChoiceTileFrame.radius,
              child: Padding(
                padding: theme.fieldPadding,
                child: Row(
                  children: <Widget>[
                    Icon(
                      picked
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      color: theme.labelColor,
                    ),
                    SizedBox(width: theme.gapM),
                    Expanded(child: Text(text, textAlign: TextAlign.start)),
                    if (statusIcon != null) ...<Widget>[
                      SizedBox(width: theme.gapS),
                      Icon(statusIcon, color: theme.labelColor),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Un bouton V/F, avec son canal de correction (invariant AD-13).
  ///
  /// Sans canal de correction sur V/F — ni icône, ni `Semantics.value`, ni
  /// feedback — les deux boutons se griseraient, point : un apprenant qui
  /// répond faux verrait deux boutons gris sans jamais apprendre qu'il
  /// s'est trompé, et un lecteur d'écran annoncerait un bouton désactivé
  /// sans valeur. La carte serait pédagogiquement muette, alors que
  /// l'invariant AD-13 exige un canal non-coloré obligatoire (icône et
  /// `Semantics`).
  ///
  /// Aligné sur `_ChoiceRow` : ✓/✗ = la vérité de cette réponse ; plein =
  /// « c'est ce que vous avez répondu », contour = « ce n'est pas ce que
  /// vous avez répondu ». Deux axes de forme, aucune couleur.
  Widget _tfButton(
    BuildContext context, {
    required _Correction? corrected,
    required bool value,
    required bool expected,
  }) {
    final answered = corrected?.answeredTrue;
    final isCorrect = value == expected;
    final picked = answered == value;
    // Le canal de correction (icône ✓/✗ et `Semantics.value`) est peint si
    // et seulement si la correction est posée et le régime est `immediate`.
    // Les deux canaux suivent le même gate : les découpler annoncerait à un
    // lecteur d'écran une correction invisible à l'œil.
    // Polarité unique via `paintsCorrection` (`switch` exhaustif).
    final reveal = corrected != null && visibility.paintsCorrection;
    return _ControlButton(
      buttonKey: value ? trueKey : falseKey,
      labelKey: value ? 'zcrud.flashcard.true' : 'zcrud.flashcard.false',
      fallback: value ? 'Vrai' : 'Faux',
      statusIcon: !reveal
          ? null
          : (isCorrect
                ? (picked ? Icons.check_circle : Icons.check_circle_outline)
                : (picked ? Icons.cancel : Icons.cancel_outlined)),
      statusValue: !reveal
          ? null
          : (isCorrect
                ? label(context, 'zcrud.flashcard.correct', fallback: 'correct')
                : label(
                    context,
                    'zcrud.flashcard.incorrect',
                    fallback: 'incorrect',
                  )),
      // Verrou d'interaction gaté sur la correction (ou sur l'imposition de
      // l'hôte), jamais sur `visibility`. Une réponse V/F reste définitive en
      // `deferred`.
      onPressed: (submittedOverride ?? corrected != null)
          ? null
          : () => onAnswer(value),
    );
  }
}

/// Saisie rédigée — le cœur du rebuild granulaire, l'objectif produit
/// principal du dépôt.
///
/// `TextField` nu avec controller détenu par l'hôte, et non un widget de
/// champ générique du moteur d'édition : celui-ci exige un `ZFieldSpec`, un
/// concept dérivé d'un modèle, alors qu'une réponse d'apprenant n'est pas
/// un champ de modèle. Fabriquer un `ZFieldSpec` synthétique serait de la
/// cérémonie sans gain, et importerait le décor d'édition dans une surface
/// d'étude. Le patron (controller stable + `onUserInteraction`) est imité,
/// pas le widget.
///
/// Saisie à sens unique : aucune valeur n'est ré-injectée dans le
/// controller pendant la frappe — ce serait écraser la sélection ou le
/// curseur. Aucun `setState` ici : la frappe ne notifie que l'`EditableText`
/// interne, donc rien d'autre ne se reconstruit (ni la carte, ni le slot).
class _WrittenInput extends StatefulWidget {
  const _WrittenInput({
    required this.controller,
    required this.focusNode,
    required this.correction,
    required this.emptyRefused,
    required this.validator,
    required this.fieldBuilder,
    required this.submittedOverride,
    required this.onSubmit,
    required this.submitWidth,
    this.onSubmitWithoutEvaluation,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueListenable<_Correction?> correction;

  /// Une soumission a-t-elle été refusée faute de saisie ?
  ///
  /// Ne verrouille rien : la seule conséquence est de faire afficher au champ
  /// le message de [validator], que `AutovalidateMode.onUserInteraction`
  /// retient tant que l'utilisateur n'a rien tapé.
  final ValueListenable<bool> emptyRefused;

  /// Validateur résolu et mémoïsé par l'hôte (`_requiredValidator`) : son
  /// message est localisé et son identité est stable entre builds.
  final FormFieldValidator<String> validator;

  /// Slot du champ (`null` : `TextFormField` historique).
  final ZFlashcardWrittenAnswerFieldBuilder? fieldBuilder;

  /// Verrou imposé par l'hôte (`null` : la correction décide seule).
  final bool? submittedOverride;
  final VoidCallback onSubmit;

  /// Soumission qui n'appelle pas le port d'évaluation. `null` : bouton
  /// absent (patron d'absence structurelle du dépôt).
  final VoidCallback? onSubmitWithoutEvaluation;

  /// Largeur résolue du contrôle de soumission.
  final ZAnswerSubmitWidth submitWidth;

  /// Clé du champ de rédaction.
  static const ValueKey<String> fieldKey = ValueKey<String>('zAnswerField');

  @override
  State<_WrittenInput> createState() => _WrittenInputState();
}

/// L'abonnement à [_WrittenInput.emptyRefused] vit ICI, et non dans un
/// `ValueListenableBuilder` de plus : un nœud supplémentaire dans le
/// sous-arbre romprait l'inertie d'arbre du régime de référence, où aucun
/// refus n'a jamais lieu. L'`Element` reconstruit est le même que celui
/// qu'aurait reconstruit un builder — la granularité est identique, la frappe
/// n'y passe pas (le refus naît d'un tap, jamais d'un caractère).
class _WrittenInputState extends State<_WrittenInput> {
  @override
  void initState() {
    super.initState();
    widget.emptyRefused.addListener(_onRefusalChanged);
  }

  @override
  void didUpdateWidget(covariant _WrittenInput oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Le drapeau appartient au `State` de la surface, qui survit au
    // changement de carte : l'identité ne change en pratique jamais. On la
    // suit tout de même — un abonnement laissé sur l'ancien notifieur
    // rendrait le refus muet, sans rien casser d'autre (donc invisible).
    if (!identical(oldWidget.emptyRefused, widget.emptyRefused)) {
      oldWidget.emptyRefused.removeListener(_onRefusalChanged);
      widget.emptyRefused.addListener(_onRefusalChanged);
    }
  }

  @override
  void dispose() {
    widget.emptyRefused.removeListener(_onRefusalChanged);
    super.dispose();
  }

  void _onRefusalChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Semantics(
          textField: true,
          label: label(
            context,
            'zcrud.flashcard.yourAnswer',
            fallback: 'Votre réponse',
          ),
          child: ValueListenableBuilder<_Correction?>(
            valueListenable: widget.correction,
            builder: (context, corrected, _) {
              final locked = widget.submittedOverride ?? corrected != null;
              final injected = widget.fieldBuilder;
              // Le champ injecté remplace le champ, et rien d'autre : il
              // reçoit le controller et le focus de la surface (la
              // soumission lit ce controller-là), et le verrou déjà résolu.
              if (injected != null) {
                return injected(
                  context,
                  controller: widget.controller,
                  focusNode: widget.focusNode,
                  validator: widget.validator,
                  isSubmitted: locked,
                );
              }
              return TextFormField(
                key: _WrittenInput.fieldKey,
                controller: widget.controller,
                focusNode: widget.focusNode,
                // Verrou one-shot du champ rédigé, sur le même patron que les
                // autres contrôles (`_ChoiceRow` : `onTap: null` ; `_tfButton` :
                // `onPressed: null` ; `_DontKnowButton` : disparaît ;
                // `_HintSection` : gatée). Sans lui, le champ resterait vivant
                // après soumission : en `immediate` la correction peinte juste
                // en dessous dit « c'est fini », mais `deferred` retire ce
                // signal, et le seul indice de soumission deviendrait la
                // disparition silencieuse du bouton. L'apprenant continuerait
                // alors de peaufiner sa copie en croyant l'améliorer, alors
                // que sa qualité est déjà notée sur le texte soumis — et
                // `ZFlashcardSubmission` ne porte pas le texte : le verdict
                // de la révélation porterait sur une réponse qui n'existe
                // plus nulle part.
                //
                // `readOnly` (et non `enabled: false`) : le texte noté reste
                // lisible et sélectionnable — l'apprenant doit pouvoir relire
                // ce qui a été évalué.
                readOnly: locked,
                // Par champ. `onUserInteraction` ne montre le message qu'une
                // fois l'utilisateur passé par le champ ; une COPIE BLANCHE
                // n'y est jamais passée, et son refus resterait donc muet.
                // `always` est posé pour ce seul cas, et le message repart de
                // lui-même dès que la saisie redevient valide.
                autovalidateMode: widget.emptyRefused.value
                    ? AutovalidateMode.always
                    : AutovalidateMode.onUserInteraction,
                validator: widget.validator,
                textAlign: TextAlign.start,
                maxLines: null,
              );
            },
          ),
        ),
        SizedBox(height: theme.gapM),
        // One-shot, même patron que `_ChoicesInput`/`_TrueFalseInput` : le
        // bouton disparaît une fois la correction affichée. Le verrou
        // `_submitLocked` couvre en plus la fenêtre `await` (avant la
        // correction, le bouton est encore là et n'a aucun indicateur de
        // charge).
        ValueListenableBuilder<_Correction?>(
          valueListenable: widget.correction,
          builder: (context, corrected, _) =>
              (widget.submittedOverride ?? corrected != null)
              ? const SizedBox.shrink()
              : _actions(context),
        ),
      ],
    );
  }

  /// Ligne d'action de la saisie rédigée.
  ///
  /// En largeur de RÉFÉRENCE, l'arbre est celui d'avant l'existence du
  /// réglage : une ligne au plus juste, boutons à la largeur de leur contenu.
  ///
  /// En largeur entière, la ligne occupe toute la largeur offerte et ses
  /// boutons s'en partagent la place à parts égales — la voie « évaluer sans
  /// IA », quand elle existe, ne peut donc pas être poussée hors du cadre par
  /// un bouton de soumission étiré.
  Widget _actions(BuildContext context) {
    if (widget.submitWidth == ZAnswerSubmitWidth.content) {
      return _contentActions();
    }
    return LayoutBuilder(
      // Largeur NON BORNÉE : « toute la largeur » n'existe pas, et un enfant
      // à flex y lèverait une contrainte infinie. Repli sur la ligne de
      // référence (AD-10) — jamais une exception.
      builder: (BuildContext context, BoxConstraints constraints) =>
          constraints.hasBoundedWidth ? _fullWidthActions() : _contentActions(),
    );
  }

  /// Ligne d'action à la largeur du contenu — expression HISTORIQUE.
  Widget _contentActions() {
    final VoidCallback? skip = widget.onSubmitWithoutEvaluation;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _SubmitButton(onPressed: widget.onSubmit),
        // Voie « évaluer sans IA », offerte à chaque soumission
        // et non figée à la construction.
        if (skip != null) ...<Widget>[
          const SizedBox(width: 8),
          _ControlButton(
            buttonKey: ZFlashcardAnswerInput.skipEvaluationKey,
            labelKey: 'zcrud.flashcard.selfEvaluate',
            fallback: 'Évaluer sans IA',
            onPressed: skip,
          ),
        ],
      ],
    );
  }

  /// Ligne d'action occupant la largeur entière, ses boutons à parts égales.
  Widget _fullWidthActions() {
    final VoidCallback? skip = widget.onSubmitWithoutEvaluation;
    return Row(
      key: ZFlashcardAnswerInput.submitFullWidthKey,
      children: <Widget>[
        Expanded(child: _SubmitButton(onPressed: widget.onSubmit)),
        if (skip != null) ...<Widget>[
          const SizedBox(width: 8),
          Expanded(
            child: _ControlButton(
              buttonKey: ZFlashcardAnswerInput.skipEvaluationKey,
              labelKey: 'zcrud.flashcard.selfEvaluate',
              fallback: 'Évaluer sans IA',
              onPressed: skip,
            ),
          ),
        ],
      ],
    );
  }
}

/// Section indices — bouton absent (jamais grisé) si rien à servir.
class _HintSection extends StatelessWidget {
  const _HintSection({
    required this.shownHints,
    required this.hintError,
    required this.hasStoredHint,
    required this.hasPort,
    required this.correction,
    required this.submittedOverride,
    required this.onRequestHint,
    required this.outlined,
    required this.trailingAction,
  });

  final ValueListenable<List<String>> shownHints;
  final ValueListenable<String?> hintError;

  /// Correction émise (`null` ⇒ pas encore soumis) — gate le bouton.
  final ValueListenable<_Correction?> correction;

  /// La carte porte-t-elle un indice stocké exploitable ?
  final bool hasStoredHint;

  /// Un port d'indices est-il fourni ?
  final bool hasPort;

  /// Verrou imposé par l'hôte (`null` : la correction décide seule).
  final bool? submittedOverride;
  final VoidCallback onRequestHint;

  /// Le pourtour du contrôle est-il tracé ?
  final bool outlined;

  /// Second contrôle d'aide, à poser SUR LA MÊME LIGNE que celui-ci
  /// (`null` : il vit ailleurs dans la colonne, disposition de référence).
  final Widget? trailingAction;

  /// Le bouton « Indice » est-il offert ?
  ///
  /// Absent (jamais grisé) quand il n'y a plus rien à servir : le stocké
  /// est épuisé et aucun port n'est fourni — un bouton grisé promettrait
  /// une action qui n'existe pas.
  ///
  /// Calculé ici, à partir de [shownHints] observé : le calculer dans le
  /// `build()` de la surface le figerait à sa valeur initiale (ce `build()`
  /// ne se rejoue pas quand un indice s'ajoute, rebuild granulaire oblige)
  /// et le bouton survivrait à l'épuisement.
  bool _available(List<String> shown) =>
      (hasStoredHint && shown.isEmpty) || hasPort;

  /// Clé du bouton « Indice ».
  static const ValueKey<String> hintButtonKey = ValueKey<String>('zHintButton');

  @override
  Widget build(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        ValueListenableBuilder<List<String>>(
          valueListenable: shownHints,
          builder: (context, hints, _) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              for (final hint in hints)
                Padding(
                  padding: EdgeInsetsDirectional.only(bottom: theme.gapS),
                  child: Semantics(
                    label: label(
                      context,
                      'zcrud.flashcard.hint',
                      fallback: 'Indice',
                    ),
                    value: hint,
                    child: Text(hint, textAlign: TextAlign.start),
                  ),
                ),
              // Absent si plus rien à servir — recalculé sur `hints`
              // observé (jamais figé au premier build) — et absent une fois
              // la correction émise (un indice n'a plus d'effet sur une
              // note déjà acquise, et coûterait un appel IA facturé pour
              // rien).
              ValueListenableBuilder<_Correction?>(
                valueListenable: correction,
                builder: (context, corrected, _) {
                  final Widget? hintButton =
                      !(submittedOverride ?? corrected != null) &&
                          _available(hints)
                      ? _ControlButton(
                          buttonKey: hintButtonKey,
                          labelKey: 'zcrud.flashcard.hint',
                          fallback: 'Indice',
                          onPressed: onRequestHint,
                          outlineColorKey: outlined
                              ? ZFlashcardAnswerInput.hintOutlineColorKey
                              : null,
                          outlineSlotIndex: ZColorSlot.tertiary.index,
                        )
                      : null;
                  final Widget? trailing = trailingAction;
                  // Disposition de référence : EXACTEMENT l'expression
                  // d'avant l'existence de ce créneau.
                  if (trailing == null) {
                    return hintButton ?? const SizedBox.shrink();
                  }
                  // Plus rien à servir en indice : le second contrôle occupe
                  // seul la place, plutôt qu'une moitié de ligne vide.
                  if (hintButton == null) return trailing;
                  return LayoutBuilder(
                    // Largeur NON BORNÉE : aucune ligne à partager, et un
                    // enfant à flex y lèverait une contrainte infinie. Repli
                    // sur la colonne de référence (AD-10) — les deux
                    // contrôles restent atteignables, empilés.
                    builder:
                        (BuildContext context, BoxConstraints constraints) =>
                            constraints.hasBoundedWidth
                            ? Row(
                                key: ZFlashcardAnswerInput.actionsRowKey,
                                children: <Widget>[
                                  Expanded(child: hintButton),
                                  SizedBox(width: theme.gapM),
                                  Expanded(child: trailing),
                                ],
                              )
                            : Column(
                                mainAxisSize: MainAxisSize.min,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  hintButton,
                                  SizedBox(height: theme.gapM),
                                  trailing,
                                ],
                              ),
                  );
                },
              ),
            ],
          ),
        ),
        ValueListenableBuilder<String?>(
          valueListenable: hintError,
          builder: (context, error, _) => error == null
              ? const SizedBox.shrink()
              // `liveRegion` (invariant AD-13) : ce texte apparaît de façon
              // asynchrone, hors du focus (qui reste sur le bouton « Indice »).
              // Sans lui, l'échec ne serait non-silencieux que pour un
              // voyant : un utilisateur de lecteur d'écran n'entendrait
              // rien et ré-appuierait en boucle.
              : Semantics(
                  liveRegion: true,
                  child: Text(error, textAlign: TextAlign.start),
                ),
        ),
      ],
    );
  }
}

/// Bouton « Je ne sais pas » — borne basse, sans appel au port.
class _DontKnowButton extends StatelessWidget {
  const _DontKnowButton({
    required this.correction,
    required this.submittedOverride,
    required this.onPressed,
    required this.outlined,
  });

  final ValueListenable<_Correction?> correction;

  /// Verrou imposé par l'hôte (`null` : la correction décide seule).
  final bool? submittedOverride;
  final VoidCallback onPressed;

  /// Le pourtour du contrôle est-il tracé ?
  final bool outlined;

  /// Clé du bouton.
  static const ValueKey<String> dontKnowKey = ValueKey<String>('zDontKnow');

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<_Correction?>(
    valueListenable: correction,
    // One-shot : absent une fois la correction affichée — la réponse est
    // révélée, « je ne sais pas » n'a plus de sens et ré-émettrait la
    // borne basse par-dessus une note déjà acquise. Une soumission imposée
    // le retire pour la même raison : sans cela, ce bouton resterait la
    // seule voie ouverte pour envoyer une note basse au barème sur une carte
    // que l'hôte a déclarée close.
    builder: (context, corrected, _) => (submittedOverride ?? corrected != null)
        ? const SizedBox.shrink()
        : _ControlButton(
            buttonKey: dontKnowKey,
            labelKey: 'zcrud.flashcard.dontKnow',
            fallback: 'Je ne sais pas',
            onPressed: onPressed,
            outlineColorKey: outlined
                ? ZFlashcardAnswerInput.dontKnowOutlineColorKey
                : null,
            outlineSlotIndex: ZColorSlot.error.index,
          ),
  );
}

/// Section correction et rangée SRS pré-sélectionnée.
class _CorrectionSection extends StatefulWidget {
  const _CorrectionSection({
    required this.correction,
    required this.visibility,
    required this.onQualitySelected,
    required this.srsConfig,
    required this.qualityLabelKeyFor,
    required this.qualityColorKeyFor,
    required this.qualityPreviewLabelFor,
    required this.qualityEmphasis,
    required this.gradingVisibility,
    required this.manualQuality,
    required this.onManualGrade,
    required this.confirm,
    required this.onConfirm,
    required this.onAdvanceWithQuality,
    required this.onAdvance,
    required this.confirmLabel,
    required this.feedbackBuilder,
    required this.feedbackTitleFor,
    required this.explanationTitle,
    required this.squareQualityButtons,
    required this.explanation,
    required this.finalQuality,
  });

  final bool confirm;
  final Future<bool> Function(int quality)? onConfirm;
  final ValueChanged<int>? onAdvanceWithQuality;
  final VoidCallback? onAdvance;
  final String? confirmLabel;
  final Widget Function(BuildContext context, ZLearningFeedback feedback)? feedbackBuilder;
  final String Function(int quality)? feedbackTitleFor;
  final String? explanationTitle;
  final bool squareQualityButtons;
  final String? explanation;
  final int Function(int) finalQuality;

  final ValueListenable<_Correction?> correction;

  /// Régime d'apparition de la correction — rendu seul.
  final ZCorrectionVisibility visibility;
  final ValueChanged<int>? onQualitySelected;
  final ZSrsConfig srsConfig;

  // Seams de présentation de la rangée, transportés SANS ÊTRE INTERPRÉTÉS :
  // cette section n'en dérive aucune valeur par défaut, sans quoi la rangée
  // aurait deux propriétaires pour la même décision.
  final ZQualityLabelKeyResolver qualityLabelKeyFor;
  final ZQualityColorKeyResolver? qualityColorKeyFor;
  final String Function(int quality)? qualityPreviewLabelFor;
  final ZSrsQualityEmphasis qualityEmphasis;

  /// Moment résolu d'apparition de la rangée de paliers.
  final ZAnswerGradingVisibility gradingVisibility;

  /// Palier déjà tapé À LA MAIN avant toute réponse (`null` : aucun).
  final int? manualQuality;

  /// Notation manuelle — voie d'émission de la rangée montée avant la
  /// soumission.
  final ValueChanged<int> onManualGrade;

  @override
  State<_CorrectionSection> createState() => _CorrectionSectionState();
}

class _CorrectionSectionState extends State<_CorrectionSection> {
  int? _selectedQuality;
  bool _busy = false;
  bool _advanced = false;
  _Correction? _last;

  Future<void> _confirm(int quality) async {
    if (_busy || _advanced) return;
    setState(() => _busy = true);
    final original = _last;
    var succeeded = false;
    try {
      final handler = widget.onConfirm;
      if (handler != null) {
        succeeded = await handler(quality);
      } else {
        final typed = widget.onAdvanceWithQuality;
        if (typed != null) { typed(quality); } else { widget.onAdvance?.call(); }
        succeeded = true;
      }
    } finally {
      if (mounted && identical(original, widget.correction.value)) {
        setState(() { _busy = false; _advanced = succeeded; });
      }
    }
  }

  ValueListenable<_Correction?> get correction => widget.correction;
  ZCorrectionVisibility get visibility => widget.visibility;
  ValueChanged<int>? get onQualitySelected => widget.onQualitySelected;
  ZSrsConfig get srsConfig => widget.srsConfig;
  ZQualityLabelKeyResolver get qualityLabelKeyFor => widget.qualityLabelKeyFor;
  ZQualityColorKeyResolver? get qualityColorKeyFor => widget.qualityColorKeyFor;
  String Function(int)? get qualityPreviewLabelFor => widget.qualityPreviewLabelFor;
  ZSrsQualityEmphasis get qualityEmphasis => widget.qualityEmphasis;
  ZAnswerGradingVisibility get gradingVisibility => widget.gradingVisibility;
  int? get manualQuality => widget.manualQuality;
  ValueChanged<int> get onManualGrade => widget.onManualGrade;

  Widget _confirmation(BuildContext context, int quality) => FilledButton(
    key: const ValueKey<String>('zConfirmLearning'),
    style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
    onPressed: _busy || _advanced || (widget.onConfirm == null &&
        widget.onAdvanceWithQuality == null && widget.onAdvance == null)
        ? null : () => _confirm(quality),
    child: Text(widget.confirmLabel ?? label(context,
      'zcrud.study.session.confirm', fallback: 'Question suivante')),
  );

  /// Clé du bloc de feedback.
  static const ValueKey<String> feedbackKey = ValueKey<String>('zFeedback');

  @override
  Widget build(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    return ValueListenableBuilder<_Correction?>(
      valueListenable: correction,
      builder: (context, corrected, _) {
        if (!identical(_last, corrected)) {
          _last = corrected;
          _selectedQuality = null;
          _busy = false;
          _advanced = false;
        }
        if (corrected == null) return _beforeSubmission(context);
        // En `deferred` (examen blanc), la correction est posée (verrous
        // intacts) mais rien n'est peint : ni feedback, ni rangée SRS.
        // L'hôte révèle en fin d'examen, depuis les `ZFlashcardSubmission`
        // mémorisées.
        // Polarité unique via `paintsCorrection` (`switch` exhaustif) —
        // toute comparaison `== deferred` recopiée ici divergerait de la
        // polarité `== immediate` des autres sites.
        if (!visibility.paintsCorrection) {
          return widget.confirm
              ? _confirmation(context, corrected.quality)
              : const SizedBox.shrink();
        }
        final selectedQuality = widget.confirm
            ? (int q) { if (!_busy && !_advanced) setState(() => _selectedQuality = widget.finalQuality(q)); }
            : onQualitySelected;
        final quality = _selectedQuality ?? corrected.quality;
        final feedback = ZLearningFeedback(quality: quality, message: corrected.feedback ?? '', explanation: widget.explanation);
        // Aucune affordance de cette surface n'est animée, donc aucun
        // appel à `zReduceMotionOf` ici : sans animation, l'invariant AD-13
        // sur les animations est satisfait par vacuité.
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (widget.confirm || widget.feedbackBuilder != null)
              Semantics(liveRegion: true, child: widget.feedbackBuilder?.call(context, feedback) ??
                Card(child: Padding(padding: theme.fieldPadding, child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(widget.feedbackTitleFor?.call(quality) ?? label(context, qualityLabelKeyFor(quality)),
                      style: TextStyle(color: zResolveColorKeyOrSlot(context,
                        qualityColorKeyFor?.call(quality) ?? (quality >= srsConfig.passThreshold ? 'primary' : 'error'), slotIndex: quality).color)),
                    if (feedback.message.isNotEmpty) Text(feedback.message, key: feedbackKey),
                    if (feedback.explanation?.isNotEmpty ?? false) ...[
                      Text(widget.explanationTitle ?? label(context, 'zcrud.study.session.explanation', fallback: 'Explication'), style: Theme.of(context).textTheme.titleSmall),
                      Text(feedback.explanation!),
                    ],
                  ],
                )))),
            if (!widget.confirm && widget.feedbackBuilder == null && corrected.feedback != null)
              // `liveRegion` (invariant AD-13) : le feedback du barème est
              // le contenu pédagogique central de la carte et il apparaît
              // de façon asynchrone, hors du focus. Sans lui, il serait
              // rendu sans jamais être annoncé à un lecteur d'écran.
              Semantics(
                liveRegion: true,
                child: Text(
                  corrected.feedback!,
                  key: feedbackKey,
                  textAlign: TextAlign.start,
                ),
              ),
            // Rangée SRS absente si `onQualitySelected == null`, jamais un
            // booléen `showQualityButtons`.
            if (selectedQuality != null) ...<Widget>[
              SizedBox(height: theme.gapM),
              ZSrsQualityButtons(
                scale: ZQualityScale.fromConfig(srsConfig),
                passThreshold: srsConfig.passThreshold,
                // Advisory : le cran suggéré est pré-sélectionné, et c'est
                // le tap de l'utilisateur qui vaut notation.
                selectedQuality: quality,
                square: widget.squareQualityButtons,
                onQualitySelected: selectedQuality,
                // Seams relayés tels quels. Leurs défauts (résolveur de
                // libellé historique, `null`, `null`, `none`) reproduisent
                // EXACTEMENT le rendu d'avant leur existence : un hôte qui
                // n'en pose aucun ne voit aucune différence.
                labelKeyFor: qualityLabelKeyFor,
                colorKeyFor: qualityColorKeyFor,
                previewLabelFor: qualityPreviewLabelFor,
                emphasis: qualityEmphasis,
              ),
            ],
            if (widget.confirm)
              _confirmation(context, quality),
          ],
        );
      },
    );
  }

  /// Rangée de paliers montée AVANT la soumission.
  ///
  /// Absente dans le régime de référence — c'est la soumission qui la fait
  /// apparaître. Absente aussi sans voie de notation (`onQualitySelected`
  /// nul) : il n'existerait alors aucun chemin par où la note pourrait
  /// partir, et une rangée qui n'écrit nulle part serait un mensonge. Absente
  /// enfin quand le régime de correction ne peint rien : en examen blanc, la
  /// révélation appartient à l'hôte, en fin d'examen.
  ///
  /// 🔴 Ce qui est monté ici n'est PAS une pré-sélection : c'est une voie de
  /// notation ACTIVE. Un palier tapé ici vaut notation manuelle, part par
  /// `onQualitySelected` — la voie habituelle, aucune autre — et verrouille
  /// la surface. Une seule écriture, jamais deux.
  Widget _beforeSubmission(BuildContext context) {
    final ValueChanged<int>? emit = widget.confirm ? onManualGrade : onQualitySelected;
    if (gradingVisibility != ZAnswerGradingVisibility.always ||
        emit == null ||
        !visibility.paintsCorrection) {
      return const SizedBox.shrink();
    }
    return ZSrsQualityButtons(
      scale: ZQualityScale.fromConfig(srsConfig),
      passThreshold: srsConfig.passThreshold,
      // Aucun palier n'est marqué tant que rien n'a été tapé : marquer une
      // suggestion ici la ferait passer pour une note acquise alors qu'aucune
      // réponse n'a été donnée.
      selectedQuality: manualQuality,
      onQualitySelected: onManualGrade,
      labelKeyFor: qualityLabelKeyFor,
      colorKeyFor: qualityColorKeyFor,
      previewLabelFor: qualityPreviewLabelFor,
      emphasis: qualityEmphasis,
    );
  }
}

/// Repli l10n d'une saisie indisponible (invariant AD-10) — jamais un écran
/// vide.
class _UnavailableInput extends StatelessWidget {
  const _UnavailableInput({required this.labelKey, required this.fallback});

  final String labelKey;
  final String fallback;

  @override
  Widget build(BuildContext context) => Text(
    label(context, labelKey, fallback: fallback),
    textAlign: TextAlign.start,
  );
}

/// Bouton de soumission d'une saisie (QCM / rédigée).
class _SubmitButton extends StatelessWidget {
  const _SubmitButton({
    required this.onPressed,
    this.width = ZAnswerSubmitWidth.content,
  });

  final VoidCallback onPressed;

  /// Largeur résolue du contrôle.
  final ZAnswerSubmitWidth width;

  /// Clé du bouton de soumission.
  static const ValueKey<String> submitKey = ValueKey<String>('zSubmit');

  @override
  Widget build(BuildContext context) {
    final Widget button = _ControlButton(
      buttonKey: submitKey,
      labelKey: 'zcrud.flashcard.submit',
      fallback: 'Valider',
      onPressed: onPressed,
    );
    // Largeur de RÉFÉRENCE : l'arbre est exactement celui d'avant l'existence
    // de ce réglage — aucun nœud intercalé.
    if (width == ZAnswerSubmitWidth.content) return button;
    return LayoutBuilder(
      // Largeur NON BORNÉE (surface dans une ligne défilante horizontale) :
      // il n'existe aucune « largeur entière » à occuper, et l'étirement
      // lèverait une contrainte infinie. Repli sur la référence (AD-10).
      builder: (BuildContext context, BoxConstraints constraints) =>
          constraints.hasBoundedWidth
          ? SizedBox(
              key: ZFlashcardAnswerInput.submitFullWidthKey,
              width: double.infinity,
              child: button,
            )
          : button,
    );
  }
}

/// Bouton de contrôle générique — `Semantics` explicites et cible ≥ 48 dp
/// (invariant AD-13), libellé l10n, thème injecté, directionnel.
class _ControlButton extends StatelessWidget {
  const _ControlButton({
    required this.buttonKey,
    required this.labelKey,
    required this.fallback,
    required this.onPressed,
    this.statusIcon,
    this.statusValue,
    this.outlineColorKey,
    this.outlineSlotIndex = 0,
  });

  final ValueKey<String> buttonKey;
  final String labelKey;
  final String fallback;
  final VoidCallback? onPressed;

  /// Clé de couleur du pourtour tracé (`null` : aucun pourtour, rendu de
  /// référence).
  ///
  /// La teinte est RÉSOLUE par le seam de clés du cœur — jamais une valeur
  /// posée ici. Sans résolveur déclaré par l'hôte, la clé retombe sur un rôle
  /// du `ColorScheme` ([outlineSlotIndex]), donc sur une couleur dérivée.
  final String? outlineColorKey;

  /// Rôle du `ColorScheme` servant de repli à [outlineColorKey].
  final int outlineSlotIndex;

  /// Marqueur de correction **non-coloré** (✓/✗), `null` hors correction.
  final IconData? statusIcon;

  /// Statut de correction lu par un lecteur d'écran, `null` hors correction.
  final String? statusValue;

  /// Cible tap minimale (dp), invariant AD-13.
  static const double minTarget = 48;

  @override
  Widget build(BuildContext context) {
    final theme = ZcrudTheme.of(context);
    final text = label(context, labelKey, fallback: fallback);
    final icon = statusIcon;
    final String? key = outlineColorKey;
    // Le TRAIT seul est teinté : le fond et le libellé gardent leurs rôles,
    // donc le contraste du texte reste celui que garantit le thème — un
    // pourtour ne porte aucun texte.
    final BorderSide? outline = key == null
        ? null
        : BorderSide(
            color: zResolveColorKeyOrSlot(
              context,
              key,
              slotIndex: outlineSlotIndex,
            ).color,
            width: ZAnswerInputReference.actionOutlineWidth,
          );
    return Semantics(
      button: true,
      enabled: onPressed != null,
      label: text,
      // Porté par le même nœud que le libellé, donc impossible de
      // l'attacher au bouton voisin.
      value: statusValue,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          minWidth: minTarget,
          minHeight: minTarget,
        ),
        child: Material(
          color: theme.surfaceColor ?? Theme.of(context).colorScheme.surface,
          // Un seul des deux est posé (`Material` l'exige) : sans pourtour,
          // c'est LITTÉRALEMENT l'expression d'avant l'existence du réglage.
          borderRadius: outline == null
              ? BorderRadius.all(theme.radiusM)
              : null,
          shape: outline == null
              ? null
              : RoundedRectangleBorder(
                  borderRadius: BorderRadius.all(theme.radiusM),
                  side: outline,
                ),
          child: InkWell(
            key: buttonKey,
            onTap: onPressed,
            borderRadius: BorderRadius.all(theme.radiusM),
            child: Padding(
              padding: theme.fieldPadding,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: <Widget>[
                  if (icon != null) ...<Widget>[
                    Icon(icon, color: theme.labelColor),
                    SizedBox(width: theme.gapS),
                  ],
                  Flexible(
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color:
                            theme.labelColor ??
                            Theme.of(context).colorScheme.onSurface,
                      ),
                    ),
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
