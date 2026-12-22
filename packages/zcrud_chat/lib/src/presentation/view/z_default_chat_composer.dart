/// L'assemblage par défaut du composer : le socle ne livre plus seulement
/// les pièces, il livre la barre, personnalisable pièce par pièce.
///
/// ## Pourquoi un widget nouveau, pas un défaut de `ZChatComposer`
///
/// L'arbre de `ZChatComposer` reste inchangé pour tout hôte qui l'utilise
/// déjà tel quel : un composer existant ne bouge pas d'un widget ;
/// l'assemblé est opt-in — strictement additif.
///
/// ## Quatre défauts d'assemblage rendus inexprimables ou détectables
///
/// | # | Le défaut évité | Ici |
/// |---|---|---|
/// | ① | une feuille de réglages montée inline dans une bande d'accessoires — débordement visuel | le créneau `tools` de l'assemblé est une bande ; le déclencheur « outils » ouvre la feuille ([onOpenTools]) — et un override qui rendrait une `ZChatSettingsSheet` inline est détecté (assertion en debug + garde d'arbre) |
/// | ② | un paramètre de réglages oublié à l'appel, silencieusement | [settings] est requis et non nullable : l'oubli ne compile pas |
/// | ③ | un badge positionné en dehors de la cible tactile du bouton, volant le tap | le badge vit dans la cible du bouton « outils » ([ZChatComposerToolsTrigger]) : le tap passe |
/// | ④ | plusieurs puces distinctes pour un même axe de réglage | la pièce par défaut est le déclencheur unique à menu ([ZChatComposerEffortSelector]) |
///
/// ## Ce que l'assemblé monte
///
/// ```
/// [ bandeau d'edition -- quand 'editing' porte une session ]
/// +------------------------------------------------+
/// | champ (1..5 lignes, placeholder anime) [stop|envoi] |
/// | [+] [reflechir.n] [internet] [outils.n]  [effort] [modele] |
/// +------------------------------------------------+ radius 12
/// ```
///
/// Sous [ZChatComposerChromeStyle.mobileBreakpoint], les libellés des pièces
/// sont masqués, les badges gardés.
///
/// ## Règle des trois cas — un slot par pièce
///
/// Chaque pièce a son builder nullable ([ZChatComposerSlotBuilder]) : absent
/// donne le défaut du socle ; fourni et rend un widget, il remplace ; fourni
/// et rend `null`, la pièce est absente (invariant AD-4). Chrome : paramètre
/// > jeton > référence partout.
///
/// ## Invariant AD-2
///
/// La bande ne s'abonne à aucune tranche de flux — sauf le bouton d'arrêt
/// (`activeRequests`), qui est précisément la pièce dont c'est l'état. Les
/// bascules n'écoutent que `settings`, le bandeau n'écoute que `editing`.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart' show ZChatSuggestion;

import '../attachment/z_chat_attachment_controller.dart';
import '../settings/z_chat_settings_controller.dart';
import '../z_chat_assembly_contract.dart';
import '../z_chat_controller.dart';
import 'z_chat_attachment_strip.dart';
import 'z_chat_composer.dart';
import 'z_chat_composer_band.dart';
import 'z_chat_composer_chrome.dart';
import 'z_chat_composer_keys.dart';
import 'z_chat_composer_model_selector.dart';
import 'z_chat_composer_reference.dart';
import 'z_chat_labels.dart';
import 'z_chat_settings_sheet.dart' show ZChatSettingsSheet;

/// L'assemblage par défaut du composer — opt-in, surchargeable pièce par
/// pièce, chrome paramètre > jeton > référence partout.
class ZDefaultChatComposer extends StatelessWidget {
  /// Construit l'assemblé.
  ///
  /// [settings] est requis : ce qui rend inexprimable le défaut de réglages
  /// réglés puis jetés avant l'envoi — l'assemblé câble d'office le
  /// contrôleur de réglages sur le `send()` du composer.
  const ZDefaultChatComposer({
    required this.controller,
    required this.settings,
    required this.cursorColor,
    this.chrome,
    this.backgroundColor,
    this.borderColor,
    this.activeAccent,
    this.clipBehavior = Clip.none,
    this.focusNode,
    this.hints = const <String>[],
    this.submitPolicy = ZChatComposerSubmitPolicy.standard,
    this.pickers = const <ZChatComposerPickerAction>[],
    this.pickersEnabled = true,
    this.onOpenTools,
    this.toolsBadge,
    this.showToolsBadge = true,
    this.modelOptions = const <ZChatModelOption>[],
    this.modelActiveId,
    this.onSelectModel,
    this.onSelectLockedModel,
    this.modelLockedMark,
    this.showThinkingToggle = true,
    this.showWebSearchToggle = true,
    this.showEffortSelector = true,
    this.pickerGlyph,
    this.pickerMenuBuilder,
    this.thinkingGlyph,
    this.webSearchGlyph,
    this.toolsGlyph,
    this.effortGlyph,
    this.effortSelectionMark,
    this.modelSelectionMark,
    this.stopGlyph,
    this.sendGlyph,
    this.editingGlyph,
    this.editingCancelGlyph,
    this.hintLeading,
    this.dictation,
    this.onDictate,
    this.dictationListening,
    this.dictationGlyph,
    this.dictationListeningGlyph,
    this.dictationBuilder,
    this.attachments,
    this.attachmentThumbnailBuilder,
    this.onScanAttachment,
    this.attachmentsBuilder,
    this.progressBuilder,
    this.editingBannerBuilder,
    this.onSelectSuggestion,
    this.suggestionGlyphBuilder,
    this.suggestionsBuilder,
    this.draftNoticeGlyph,
    this.draftNoticeBuilder,
    this.plusBuilder,
    this.thinkingBuilder,
    this.webSearchBuilder,
    this.toolsBuilder,
    this.effortBuilder,
    this.modelBuilder,
    this.stopBuilder,
    this.sendBuilder,
    this.hintBuilder,
    this.leadingBuilder,
    this.restLayout = ZChatComposerRestLayout.stacked,
    this.sendInBand = false,
    super.key,
  });

  /// Le contrôleur de conversation — ni créé ni disposé ici (invariant AD-2).
  final ZChatController controller;

  /// Le contrôleur de réglages, câblé d'office sur le composer : la feuille
  /// (ouverte par [onOpenTools]) et la bande écrivent dedans, et `send()` le
  /// lit — un réglage oublié à l'appel ne compile pas ici.
  final ZChatSettingsController settings;

  /// Couleur du curseur — fournie par l'hôte, même arbitrage que
  /// `ZChatComposer.cursorColor`.
  final Color cursorColor;

  /// Réglage de chrome — `null` signifie jetons puis référence.
  final ZChatComposerChrome? chrome;

  /// Fond du conteneur. `null` signifie jeton `surfaceColor`, sinon aucun
  /// fond (le socle n'invente aucune couleur).
  final Color? backgroundColor;

  /// Couleur du filet du conteneur — un rôle de thème que l'hôte fournit.
  /// `null` signifie jeton `chatComposerBorderColor`, sinon aucun filet
  /// (invariant AD-4). L'épaisseur vient de la chaîne du chrome (référence
  /// 1).
  final Color? borderColor;

  /// Teinte d'état **ACTIF** des bascules de la bande (« réfléchir »,
  /// « internet », dictée). `null` signifie jeton `chatComposerActiveAccent`,
  /// sinon aucune teinte (invariant AD-4).
  ///
  /// Ce canal chromatique s'AJOUTE au libellé emphasé et à
  /// `Semantics(toggled:)` : il rend l'état perceptible en mode compact sans
  /// jamais devenir le seul porteur de l'information (invariant AD-13).
  final Color? activeAccent;

  /// Rognage du contenu au rayon du conteneur. `Clip.none` par défaut — cf.
  /// [ZChatComposerSurface.clipBehavior] (mesuré : aujourd'hui inutile,
  /// nécessaire dès qu'un enfant d'hôte peint jusqu'au bord).
  final Clip clipBehavior;

  /// Nœud de focus de l'hôte. `null` signifie celui du composer.
  final FocusNode? focusNode;

  /// Suggestions du placeholder animé, déjà localisées par l'hôte. Vide
  /// signifie l'invite par défaut du composer (pas d'animation).
  final List<String> hints;

  /// Ce que la touche Entrée fait — cf. [ZChatComposer.submitPolicy].
  final ZChatComposerSubmitPolicy submitPolicy;

  /// Glyphe de tête du placeholder animé.
  final Widget? hintLeading;

  /// Le catalogue du menu `+` — contrat opaque : libellés, icônes et gestes
  /// d'hôte. Vide signifie le `+` absent (invariant AD-4).
  final List<ZChatComposerPickerAction> pickers;

  /// `false` force le menu `+` désactivé. Au repos, il l'est aussi tant
  /// qu'une requête du [controller] est en vol.
  final bool pickersEnabled;

  /// Ouvre la feuille de réglages — modale, page, panneau : l'hôte décide.
  /// `null` signifie le bouton « outils » absent (invariant AD-4). Le
  /// créneau `tools` de l'assemblé est une bande : la feuille n'y est
  /// jamais montée inline.
  final VoidCallback? onOpenTools;

  /// Badge compteur d'HÔTE du bouton « outils » — rendu dans la cible
  /// tactile. `null` signifie le badge par défaut du socle, qui rend
  /// `ZChatSettingsController.activeCount`.
  final Widget? toolsBadge;

  /// Présence du badge par défaut (le compte des réglages actifs).
  ///
  /// `true` par défaut : le déclencheur d'outils porte le nombre de réglages
  /// actifs, rien tant qu'il vaut zéro. `false` retire ce canal — un
  /// [toolsBadge] d'hôte, lui, reste rendu quoi qu'il arrive.
  final bool showToolsBadge;

  /// Catalogue du sélecteur de modèle. Vide signifie sélecteur absent
  /// (invariant AD-4).
  final List<ZChatModelOption> modelOptions;

  /// Id du modèle actif, ou `null`.
  final String? modelActiveId;

  /// La sélection de modèle remonte ici — l'hôte la range où il veut.
  final ValueChanged<String>? onSelectModel;

  /// Appelé avec l'id d'une option de modèle `locked` que l'utilisateur a
  /// touchée. `null` — le défaut — rend les options verrouillées inertes.
  /// Cf. [ZChatComposerModelSelector.onLockedSelect].
  final ValueChanged<String>? onSelectLockedModel;

  /// Glyphe d'hôte marquant une option de modèle verrouillée. `null` signifie
  /// le libellé localisé du socle.
  final Widget? modelLockedMark;

  /// Présence de la bascule « réfléchir » en bande — la présence est un
  /// paramètre d'hôte ; la tuile de la feuille, elle, reste toujours
  /// disponible.
  final bool showThinkingToggle;

  /// Présence de la bascule « internet » en bande — même régime.
  final bool showWebSearchToggle;

  /// Présence du déclencheur d'effort à menu — même régime.
  final bool showEffortSelector;

  /// Glyphes d'hôte des pièces — `null` signifie libellé résolu (le socle
  /// n'invente aucun glyphe).
  final Widget? pickerGlyph;

  /// Habillage du menu `+` monté par le catalogue [pickers]. `null` : la
  /// surface du socle. Sans ce relais, l'hôte doit remonter le déclencheur
  /// lui-même et refaire le suivi des requêtes en vol.
  final Widget Function(BuildContext context, VoidCallback close)?
  pickerMenuBuilder;

  /// Glyphe de la bascule « réfléchir ».
  final Widget? thinkingGlyph;

  /// Glyphe de la bascule « internet ».
  final Widget? webSearchGlyph;

  /// Glyphe du bouton « outils ».
  final Widget? toolsGlyph;

  /// Glyphe du déclencheur d'effort.
  final Widget? effortGlyph;

  /// Coche du palier actif du menu d'effort.
  final Widget? effortSelectionMark;

  /// Coche du modèle actif du menu de modèle.
  final Widget? modelSelectionMark;

  /// Glyphe du bouton d'arrêt.
  final Widget? stopGlyph;

  /// Glyphe du bouton d'envoi. `null` signifie le libellé résolu (le rendu
  /// pixel-perfect d'un design system particulier est l'affaire du
  /// satellite qui le porte).
  final Widget? sendGlyph;

  /// Glyphe du bandeau d'édition (le crayon).
  final Widget? editingGlyph;

  /// Glyphe de la sortie d'édition.
  final Widget? editingCancelGlyph;

  /// Créneau libre au-dessus du champ (une bande de capture d'hôte, par
  /// exemple `ZChatCaptureBar`). `null` signifie absent (invariant AD-4).
  ///
  /// Ce n'est pas le déclencheur compact de dictée : c'est [onDictate] qui
  /// le monte, dans la bande. Ce créneau reste inchangé pour l'hôte qui s'en
  /// sert déjà.
  final ZChatComposerSlotBuilder? dictation;

  /// Le geste de dictée — démarrer/arrêter : le socle ne sait pas lequel, il
  /// n'a pas le moteur. `null` signifie le déclencheur compact absent de la
  /// bande (invariant AD-4), jamais un micro inerte.
  final VoidCallback? onDictate;

  /// La tranche d'écoute injectée par l'hôte (typiquement
  /// `ZChatCaptureController.listening`). `null` signifie toujours au repos.
  final ValueListenable<bool>? dictationListening;

  /// Glyphe d'hôte du déclencheur au repos (le micro).
  final Widget? dictationGlyph;

  /// Glyphe d'hôte du déclencheur pendant l'écoute.
  final Widget? dictationListeningGlyph;

  /// Remplace le déclencheur de dictée (règle des trois cas).
  final ZChatComposerSlotBuilder? dictationBuilder;

  /// Le contrôleur de pièces jointes — ni créé ni disposé ici (invariant
  /// AD-2). `null` signifie qu'aucune pièce de pièce jointe n'entre dans
  /// l'arbre : ni l'aperçu du rang 4, ni la progression du rang 2.
  ///
  /// Fourni, il est aussi distribué aux créneaux d'hôte par
  /// [ZChatComposerSlot.attachments] : un builder d'hôte n'a pas à se le
  /// faire passer une seconde fois.
  final ZChatAttachmentController? attachments;

  /// Couture d'aperçu des vignettes — passée telle quelle à
  /// [ZChatAttachmentStrip.thumbnailBuilder]. `null` signifie aucune
  /// vignette : le socle ne décode aucune image.
  final ZChatAttachmentThumbnailBuilder? attachmentThumbnailBuilder;

  /// Le geste de **relecture de texte** offert sur une vignette d'image.
  ///
  /// Le socle propose l'affordance, l'hôte l'exécute (il détient le moteur
  /// `ZChatOcrPort` et décide de ce que devient le texte reconnu). `null`
  /// signifie aucune affordance (invariant AD-4).
  final ZChatAttachmentScanCallback? onScanAttachment;

  /// Remplace l'aperçu des pièces jointes du rang 4 (règle des trois cas).
  final ZChatComposerSlotBuilder? attachmentsBuilder;

  /// Remplace la progression du rang 2 (règle des trois cas).
  ///
  /// Le défaut du socle ANNONCE qu'un téléversement tourne ; il n'affiche
  /// aucun pourcentage, faute de compteur d'octets. Un hôte qui en a un
  /// remplace la pièce entière par ce builder.
  final ZChatComposerSlotBuilder? progressBuilder;

  /// Overrides pièce par pièce — règle des trois cas (absent donne le
  /// défaut ; widget rendu remplace ; `null` rendu donne une pièce absente,
  /// invariant AD-4).
  final ZChatComposerSlotBuilder? editingBannerBuilder;

  /// Remplace le `+` des pickers.
  final ZChatComposerSlotBuilder? plusBuilder;

  /// Remplace la bascule « réfléchir ».
  final ZChatComposerSlotBuilder? thinkingBuilder;

  /// Remplace la bascule « internet ».
  final ZChatComposerSlotBuilder? webSearchBuilder;

  /// Remplace le bouton « outils » (le déclencheur — jamais la feuille :
  /// rendre une `ZChatSettingsSheet` ici est détecté).
  final ZChatComposerSlotBuilder? toolsBuilder;

  /// Remplace le déclencheur d'effort.
  final ZChatComposerSlotBuilder? effortBuilder;

  /// Remplace le sélecteur de modèle.
  final ZChatComposerSlotBuilder? modelBuilder;

  /// Remplace le bouton d'arrêt.
  final ZChatComposerSlotBuilder? stopBuilder;

  /// Remplace la cible d'envoi.
  final ZChatComposerSlotBuilder? sendBuilder;

  /// Remplace le placeholder (créneau `hint` du composer).
  final ZChatComposerSlotBuilder? hintBuilder;

  /// Créneau d'hôte posé **avant le champ**, dans sa rangée.
  ///
  /// `null` — le défaut — signifie qu'aucun nœud n'est inséré. En disposition
  /// [ZChatComposerRestLayout.singleLine], il précède le `+` tant que la
  /// saisie est vide.
  final ZChatComposerSlotBuilder? leadingBuilder;

  /// Disposition de la zone de saisie tant que la saisie est vide.
  ///
  /// [ZChatComposerRestLayout.stacked] — le défaut — garde la bande
  /// d'accessoires sous le champ en permanence.
  /// [ZChatComposerRestLayout.singleLine] range, saisie vide, le `+` avant le
  /// champ et la dictée, l'arrêt et l'envoi après lui : tout tient sur une
  /// ligne. Au premier caractère, la bande reprend sa place sous le champ.
  final ZChatComposerRestLayout restLayout;

  /// Range l'arrêt et l'envoi **en fin de bande**, plutôt qu'à côté du champ,
  /// quand la bande est sous le champ. Défaut `false` : l'envoi reste à côté
  /// du champ.
  ///
  /// L'envoi reste [ZChatComposerSlot.submit], l'unique chemin d'envoi du
  /// composer : seule sa place change.
  final bool sendInBand;

  /// Applique la règle des trois cas à une pièce — et détecte en debug
  /// l'erreur d'assemblage où une `ZChatSettingsSheet` serait rendue dans la
  /// bande (le créneau est une bande, la feuille une page).
  Widget? _piece(
    BuildContext context,
    ZChatComposerSlot slot,
    ZChatComposerSlotBuilder? override,
    Widget? Function() fallback,
  ) {
    final Widget? built = override == null
        ? fallback()
        : override(context, slot);
    // Le message vit hors des fichiers de rendu (aucun littéral porteur de
    // mot ici — cf. `z_chat_assembly_contract.dart`).
    assert(built is! ZChatSettingsSheet, kZChatBandSheetAssertMessage);
    return built;
  }

  @override
  Widget build(BuildContext context) {
    final ZChatComposerChromeStyle style = zChatComposerChromeOf(
      context,
      chrome: chrome,
    );
    return ZChatComposerSurface(
      chrome: chrome,
      backgroundColor: backgroundColor,
      borderColor: borderColor,
      clipBehavior: clipBehavior,
      // La surface ne dépend pas de la disposition : seule la zone de saisie
      // change de forme quand la saisie se vide ou se remplit.
      child: restLayout == ZChatComposerRestLayout.stacked
          ? _composer(style, atRest: false)
          : _ZChatComposerRestSwitch(
              composer: controller.composer,
              builder: (BuildContext context, bool atRest) =>
                  _composer(style, atRest: atRest),
            ),
    );
  }

  /// La zone de saisie. [atRest] vaut `true` quand la disposition « une
  /// ligne » s'applique : le `+`, la dictée, l'arrêt et l'envoi entourent
  /// alors le champ et la bande n'est pas montée.
  Widget _composer(ZChatComposerChromeStyle style, {required bool atRest}) {
    return ZChatComposer(
      controller: controller,
      cursorColor: cursorColor,
      // Le contrôleur de réglages est câblé d'office — la feuille et la
      // bande écrivent dans ce contrôleur, `send()` le lit.
      settings: settings,
      focusNode: focusNode,
      minLines: ZChatComposerReference.fieldMinLines,
      maxLines: ZChatComposerReference.fieldMaxLines,
      submitPolicy: submitPolicy,
      padding: style.fieldContentPadding,
      attachmentController: attachments,
      hint: _hintSlot(),
      // LES RANGS, dans l'ordre du cadre. Le bandeau d'édition vit au rang
      // 1 — son rang —, plus dans le créneau `capture` : monté aux deux, un
      // hôte qui fournit `editingBanner` le verrait DEUX FOIS.
      status: _draftNoticeSlot(),
      editingBanner: _editingBannerSlot(),
      progress: _progressSlot(),
      suggestions: _suggestionsSlot(),
      attachments: _attachmentsSlot(),
      capture: _captureSlot(),
      leading: atRest ? _restLeadingSlot() : leadingBuilder,
      trailing: atRest
          ? _restTrailingSlot()
          : (sendInBand ? null : _trailingSlot()),
      tools: atRest ? null : _bandSlotOrNull(style),
    );
  }

  /// Ce que taper une proposition du rang 3 déclenche. `null` ⇒ le rang 3
  /// n'est pas monté.
  ///
  /// Le socle ne choisit pas la politique : semer le texte dans la saisie
  /// (`controller.seedDraft(suggestion.content)`) et exécuter l'action portée
  /// par la proposition sont deux réponses également légitimes.
  final void Function(ZChatSuggestion suggestion)? onSelectSuggestion;

  /// Glyphe d'HÔTE par proposition. `null` ⇒ aucun glyphe (AD-4).
  final Widget? Function(BuildContext context, ZChatSuggestion suggestion)?
  suggestionGlyphBuilder;

  /// Remplace le rang 3 entier.
  final ZChatComposerSlotBuilder? suggestionsBuilder;

  /// Glyphe d'HÔTE de l'indicateur de brouillon restitué.
  final Widget? draftNoticeGlyph;

  /// Remplace le rang 0 entier.
  final ZChatComposerSlotBuilder? draftNoticeBuilder;

  /// Créneau `hint` : le placeholder animé quand l'hôte fournit des
  /// suggestions — sinon l'invite par défaut du composer.
  ZChatComposerSlotBuilder? _hintSlot() {
    if (hintBuilder != null) return hintBuilder;
    if (hints.isEmpty) return null;
    return (BuildContext context, ZChatComposerSlot slot) =>
        ZChatComposerAnimatedHint(
          hints: hints,
          leading: hintLeading,
          chrome: chrome,
        );
  }

  /// Créneau `editingBanner` — LE RANG 1, celui des annonces.
  ///
  /// Le bandeau n'est monté qu'ICI. Un second montage dans `capture` (son
  /// ancien créneau) ferait apparaître deux bandeaux dès qu'un hôte
  /// fournirait le rang 1 lui-même.
  ZChatComposerSlotBuilder _editingBannerSlot() {
    return (BuildContext context, ZChatComposerSlot slot) => _piece(
      context,
      slot,
      editingBannerBuilder,
      () => ZChatComposerEditingBanner(
        controller: controller,
        glyph: editingGlyph,
        cancelGlyph: editingCancelGlyph,
      ),
    );
  }

  /// Créneau `capture` (rang 5, au-dessus du champ) : le slot de dictée
  /// d'hôte, et lui seul.
  ///
  /// `null` quand l'hôte n'en fournit pas : le créneau est alors absent de
  /// l'arbre (invariant AD-4), jamais une `Column` à un enfant vide.
  ZChatComposerSlotBuilder? _captureSlot() => dictation;

  /// Créneau `progress` — LE RANG 2.
  ///
  /// `null` quand aucun contrôleur de pièces jointes n'est fourni : sans
  /// tranche à écouter, la pièce n'aurait rien à annoncer.
  ZChatComposerSlotBuilder? _progressSlot() {
    if (progressBuilder != null) return progressBuilder;
    final ZChatAttachmentController? source = attachments;
    if (source == null) return null;
    return (BuildContext context, ZChatComposerSlot slot) =>
        _ZChatUploadProgress(uploading: source.uploading);
  }

  /// Créneau `suggestions` — LE RANG 3, celui des propositions.
  ///
  /// Monté **seulement** si l'hôte a dit ce que taper une proposition fait
  /// ([onSelectSuggestion]) ou s'il rend le rang lui-même
  /// ([suggestionsBuilder]). Sans geste déclaré, la bande n'aurait rien à
  /// faire de ce qu'elle affiche : un hôte passif garde donc l'arbre d'avant,
  /// rang compris.
  ZChatComposerSlotBuilder? _suggestionsSlot() {
    if (suggestionsBuilder != null) return suggestionsBuilder;
    final void Function(ZChatSuggestion suggestion)? select =
        onSelectSuggestion;
    if (select == null) return null;
    return (BuildContext context, ZChatComposerSlot slot) =>
        ZChatComposerSuggestionsBand(
          suggestions: controller.suggestions,
          onSelect: select,
          glyphBuilder: suggestionGlyphBuilder,
        );
  }

  /// Créneau `status` — LE RANG 0, occupé par l'indicateur de brouillon
  /// restitué.
  ///
  /// Monté **seulement** si le contrôleur porte un `ZChatDraftStore`
  /// effectif : sans store, rien ne peut être restitué et le rang resterait
  /// muet à vie.
  ZChatComposerSlotBuilder? _draftNoticeSlot() {
    if (draftNoticeBuilder != null) return draftNoticeBuilder;
    if (!controller.persistsDraft) return null;
    return (BuildContext context, ZChatComposerSlot slot) =>
        ZChatComposerDraftNotice(
          restored: controller.draftRestored,
          onDismiss: controller.dismissRestoredDraft,
          glyph: draftNoticeGlyph,
        );
  }

  /// Créneau `attachments` — LE RANG 4, celui des propositions.
  ///
  /// C'est le fait d'être DANS le cadre, à ce rang, qui fait qu'une vignette
  /// ajoutée pousse le champ vers le bas au lieu de sortir de la boîte.
  ZChatComposerSlotBuilder? _attachmentsSlot() {
    if (attachmentsBuilder != null) return attachmentsBuilder;
    final ZChatAttachmentController? source = attachments;
    if (source == null) return null;
    return (BuildContext context, ZChatComposerSlot slot) =>
        ZChatAttachmentStrip(
          controller: source,
          thumbnailBuilder: attachmentThumbnailBuilder,
          onScanText: onScanAttachment,
        );
  }

  /// Créneau `trailing` : le bouton d'arrêt (pendant le flux — la pièce se
  /// masque seule) puis l'envoi. Le tap d'envoi reste
  /// [ZChatComposerSlot.submit] — le site unique du composer.
  ZChatComposerSlotBuilder _trailingSlot() {
    return (BuildContext context, ZChatComposerSlot slot) {
      final Widget? stop = _stopPiece(context, slot);
      final Widget? send = _sendPiece(context, slot);
      if (stop == null && send == null) return null;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[?stop, ?send],
      );
    };
  }

  /// Le bouton d'arrêt (règle des trois cas).
  Widget? _stopPiece(BuildContext context, ZChatComposerSlot slot) => _piece(
    context,
    slot,
    stopBuilder,
    () => ZChatComposerStopTarget(controller: controller, glyph: stopGlyph),
  );

  /// La cible d'envoi (règle des trois cas).
  Widget? _sendPiece(BuildContext context, ZChatComposerSlot slot) => _piece(
    context,
    slot,
    sendBuilder,
    () => ZChatComposerSendTarget(
      slot: slot,
      chrome: chrome,
      child:
          sendGlyph ??
          Text(
            zChatLabel(context, kZChatLabelSend),
            textAlign: TextAlign.start,
          ),
    ),
  );

  /// Le `+` des pickers (règle des trois cas).
  Widget? _plusPiece(BuildContext context, ZChatComposerSlot slot) => _piece(
    context,
    slot,
    plusBuilder,
    () => pickers.isEmpty
        ? null
        : ListenableBuilder(
            listenable: controller.activeRequests,
            builder: (BuildContext context, Widget? _) =>
                ZChatComposerPickerTrigger(
                  actions: pickers,
                  glyph: pickerGlyph,
                  menuBuilder: pickerMenuBuilder,
                  enabled:
                      pickersEnabled && controller.activeRequests.value.isEmpty,
                ),
          ),
  );

  /// Le déclencheur de dictée (règle des trois cas).
  Widget? _micPiece(
    BuildContext context,
    ZChatComposerSlot slot, {
    required bool labels,
  }) {
    final VoidCallback? dictate = onDictate;
    return _piece(
      context,
      slot,
      dictationBuilder,
      () => dictate == null
          ? null
          : ZChatComposerDictationTrigger(
              onTap: dictate,
              listening: dictationListening,
              glyph: dictationGlyph,
              listeningGlyph: dictationListeningGlyph,
              showLabel: labels,
              activeAccent: activeAccent,
            ),
    );
  }

  /// Disposition « une ligne », avant le champ : le créneau d'hôte puis le
  /// `+`. `null` rendu si aucune des deux pièces n'existe (invariant AD-4).
  ZChatComposerSlotBuilder _restLeadingSlot() {
    return (BuildContext context, ZChatComposerSlot slot) {
      final Widget? host = leadingBuilder?.call(context, slot);
      final Widget? plus = _plusPiece(context, slot);
      if (host == null && plus == null) return null;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[?host, ?plus],
      );
    };
  }

  /// Disposition « une ligne », après le champ : dictée, arrêt, envoi. La
  /// dictée y est sans libellé — la ligne n'a pas la place d'un mot.
  ZChatComposerSlotBuilder _restTrailingSlot() {
    return (BuildContext context, ZChatComposerSlot slot) {
      final Widget? mic = _micPiece(context, slot, labels: false);
      final Widget? stop = _stopPiece(context, slot);
      final Widget? send = _sendPiece(context, slot);
      if (mic == null && stop == null && send == null) return null;
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[?mic, ?stop, ?send],
      );
    };
  }

  /// La bande d'accessoires (créneau `tools`) — `+`, bascules, outils,
  /// effort, modèle. Sous [ZChatComposerChromeStyle.mobileBreakpoint], les
  /// libellés sont masqués et les badges gardés.
  /// `true` si, sans aucun override, la bande n'aurait aucune pièce — le
  /// créneau est alors absent de l'arbre (invariant AD-4), jamais une
  /// rangée vide.
  bool get _bandStructurallyEmpty =>
      pickers.isEmpty &&
      onDictate == null &&
      dictationBuilder == null &&
      !showThinkingToggle &&
      !showWebSearchToggle &&
      !showEffortSelector &&
      onOpenTools == null &&
      (modelOptions.isEmpty || onSelectModel == null) &&
      plusBuilder == null &&
      thinkingBuilder == null &&
      webSearchBuilder == null &&
      toolsBuilder == null &&
      effortBuilder == null &&
      modelBuilder == null;

  // Avec l'envoi en fin de bande, la bande n'est jamais structurellement
  // vide : elle porte au moins l'envoi.
  ZChatComposerSlotBuilder? _bandSlotOrNull(ZChatComposerChromeStyle style) =>
      _bandStructurallyEmpty && !sendInBand ? null : _bandSlot(style);

  ZChatComposerSlotBuilder _bandSlot(ZChatComposerChromeStyle style) {
    return (BuildContext context, ZChatComposerSlot slot) => LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        // La référence `mobileBreakpoint` est consommée par la chaîne du
        // chrome, donc réglable par l'hôte.
        final bool compact =
            constraints.hasBoundedWidth &&
            constraints.maxWidth < style.mobileBreakpoint;
        final bool labels = !compact;
        final Widget? plus = _plusPiece(context, slot);
        final Widget? mic = _micPiece(context, slot, labels: labels);
        final Widget? thinking = _piece(
          context,
          slot,
          thinkingBuilder,
          () => showThinkingToggle
              ? ZChatComposerThinkingToggle(
                  controller: settings,
                  glyph: thinkingGlyph,
                  showLabel: labels,
                  activeAccent: activeAccent,
                )
              : null,
        );
        final Widget? web = _piece(
          context,
          slot,
          webSearchBuilder,
          () => showWebSearchToggle
              ? ZChatComposerWebSearchToggle(
                  controller: settings,
                  glyph: webSearchGlyph,
                  showLabel: labels,
                  activeAccent: activeAccent,
                )
              : null,
        );
        final VoidCallback? openTools = onOpenTools;
        final Widget? tools = _piece(
          context,
          slot,
          toolsBuilder,
          () => openTools == null
              ? null
              : ZChatComposerToolsTrigger(
                  onOpen: openTools,
                  badge: toolsBadge,
                  // Le compte des réglages actifs est rendu PAR DÉFAUT : la
                  // tranche existait, elle n'était affichée nulle part. Sous
                  // le seuil compact, le badge remplace le libellé.
                  badgeCount: showToolsBadge ? settings.activeCount : null,
                  glyph: toolsGlyph,
                  showLabel: labels,
                ),
        );
        final ValueChanged<String>? selectModel = onSelectModel;
        final Widget? model = _piece(
          context,
          slot,
          modelBuilder,
          () => modelOptions.isEmpty || selectModel == null
              ? null
              : ZChatComposerModelSelector(
                  options: modelOptions,
                  activeId: modelActiveId,
                  onSelect: selectModel,
                  selectionMark: modelSelectionMark,
                  onLockedSelect: onSelectLockedModel,
                  lockedMark: modelLockedMark,
                ),
        );
        final Widget? effort = _piece(
          context,
          slot,
          effortBuilder,
          () => showEffortSelector
              ? ZChatComposerEffortSelector(
                  controller: settings,
                  glyph: effortGlyph,
                  selectionMark: effortSelectionMark,
                  showLabel: labels,
                )
              : null,
        );
        final List<Widget> leading = <Widget>[
          ?plus,
          ?mic,
          ?thinking,
          ?web,
          ?tools,
        ];
        final List<Widget> trailing = <Widget>[?effort, ?model];
        // L'envoi rangé dans la bande est ÉPINGLÉ en fin de bande, hors de la
        // zone qui défile : une bande trop large pour l'écran ne doit jamais
        // emporter l'envoi hors de vue.
        final Widget? stop = sendInBand ? _stopPiece(context, slot) : null;
        final Widget? send = sendInBand ? _sendPiece(context, slot) : null;
        final bool pinned = stop != null || send != null;
        // Les overrides peuvent avoir tout retiré (règle des trois cas) : la
        // bande rend alors le vide le plus discret possible — le retrait
        // structurel, lui, est décidé en amont (`_bandStructurallyEmpty`).
        if (leading.isEmpty && trailing.isEmpty && !pinned) {
          return const SizedBox.shrink();
        }
        // La bande défile horizontalement plutôt que de déborder : c'est
        // une rangée d'affordances, pas une page (invariant AD-10 : rien de
        // large ne la casse).
        Widget scroller(BoxConstraints box) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: box.hasBoundedWidth ? box.maxWidth : 0,
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Row(mainAxisSize: MainAxisSize.min, children: leading),
                Row(mainAxisSize: MainAxisSize.min, children: trailing),
              ],
            ),
          ),
        );
        if (!pinned) return scroller(constraints);
        return Row(
          children: <Widget>[
            Expanded(
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) =>
                    scroller(box),
              ),
            ),
            ?stop,
            ?send,
          ],
        );
      },
    );
  }
}

/// Disposition de la zone de saisie de [ZDefaultChatComposer] tant que la
/// saisie est vide.
enum ZChatComposerRestLayout {
  /// La bande d'accessoires reste sous le champ, saisie vide ou non.
  stacked,

  /// Saisie vide, tout tient sur une ligne : le `+` avant le champ, la
  /// dictée, l'arrêt et l'envoi après lui. Les autres accessoires (bascules,
  /// outils, effort, modèle) reviennent avec la bande, sous le champ, dès le
  /// premier caractère.
  singleLine,
}

/// Reconstruit la zone de saisie quand la saisie passe de vide à non vide, ou
/// l'inverse — et à aucun autre moment.
///
/// La saisie est le canal le plus bavard du composer : s'y abonner au-dessus
/// du champ n'est acceptable que parce que cet état n'en retient qu'un
/// booléen, et ne reconstruit que lorsqu'il bascule. Une frappe qui ne change
/// pas ce booléen ne reconstruit rien ici.
class _ZChatComposerRestSwitch extends StatefulWidget {
  const _ZChatComposerRestSwitch({
    required this.composer,
    required this.builder,
  });

  final TextEditingController composer;
  final Widget Function(BuildContext context, bool atRest) builder;

  @override
  State<_ZChatComposerRestSwitch> createState() =>
      _ZChatComposerRestSwitchState();
}

class _ZChatComposerRestSwitchState extends State<_ZChatComposerRestSwitch> {
  // Un booléen, pas la saisie : le notifieur ne prévient que lorsqu'il change
  // de valeur, donc une frappe qui ne vide ni ne remplit la saisie ne
  // reconstruit rien.
  late final ValueNotifier<bool> _atRest = ValueNotifier<bool>(
    widget.composer.text.isEmpty,
  );

  @override
  void initState() {
    super.initState();
    widget.composer.addListener(_onComposer);
  }

  @override
  void didUpdateWidget(_ZChatComposerRestSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.composer, widget.composer)) {
      oldWidget.composer.removeListener(_onComposer);
      widget.composer.addListener(_onComposer);
      _onComposer();
    }
  }

  @override
  void dispose() {
    widget.composer.removeListener(_onComposer);
    _atRest.dispose();
    super.dispose();
  }

  void _onComposer() => _atRest.value = widget.composer.text.isEmpty;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<bool>(
    valueListenable: _atRest,
    builder: (BuildContext context, bool atRest, Widget? _) =>
        widget.builder(context, atRest),
  );
}

/// L'annonce « un téléversement tourne » — la pièce par défaut du rang 2.
///
/// ## Ce qu'elle dit, et ce qu'elle ne dit pas
///
/// Elle annonce qu'un transfert est en cours. Elle n'affiche aucun
/// pourcentage : la couture de téléversement ne rend pas de compteur
/// d'octets, et inventer une barre qui n'avance pas serait mentir. Un hôte
/// qui a la mesure remplace la pièce entière (`progressBuilder`).
///
/// ## Ce qu'elle ne reconstruit pas
///
/// Elle n'écoute QUE la tranche de téléversement (invariant AD-2) : un octet
/// qui monte ne reconstruit ni le champ de saisie, ni la bande d'accessoires.
///
/// ## Aucune couleur, aucun glyphe inventé
///
/// Le rendu est un texte localisé dans la couleur ambiante (FR-26), annoncé
/// par une région live pour qu'un lecteur d'écran l'entende au lieu de le
/// rater (invariant AD-13).
class _ZChatUploadProgress extends StatelessWidget {
  const _ZChatUploadProgress({required this.uploading});

  final ValueListenable<bool> uploading;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: uploading,
      builder: (BuildContext context, bool busy, Widget? _) {
        // Au repos, RIEN — jamais une bande vide qui volerait sa hauteur au
        // champ de saisie (invariant AD-4).
        if (!busy) return const SizedBox.shrink();
        final String message = zChatLabel(context, kZChatLabelUploading);
        return Padding(
          padding: ZChatComposerReference.statusBandPadding,
          child: Semantics(
            liveRegion: true,
            label: message,
            excludeSemantics: true,
            child: Text(
              message,
              textAlign: TextAlign.start,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        );
      },
    );
  }
}
