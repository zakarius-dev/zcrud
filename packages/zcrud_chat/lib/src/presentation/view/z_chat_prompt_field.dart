part of 'z_chat_composer.dart';

/// Champ de question **d'amorce** : la zone de saisie du composer, sans
/// conversation.
///
/// Il se pose là où une conversation n'existe pas encore — un accueil, une
/// barre de recherche, une feuille — et rend la même surface, la même saisie,
/// la même politique de soumission et la même cible d'envoi que
/// [ZChatComposer]. Il n'a besoin d'aucun `ZChatController`, d'aucun port de
/// flux ni d'aucun identifiant de requête : la question remonte par
/// [onSubmit], et l'hôte décide de ce qu'elle ouvre.
///
/// ```dart
/// ZChatPromptField(
///   cursorColor: Theme.of(context).colorScheme.primary,
///   hintText: 'Posez votre question…',
///   sendGlyph: const Icon(Icons.arrow_upward),
///   onSubmit: (question) => openConversation(seed: question),
/// )
/// ```
///
/// ## Soumission
///
/// Le toucher de la cible d'envoi et le raccourci clavier de [submitPolicy]
/// empruntent le même chemin. Une saisie vide, ou faite d'espaces, n'est pas
/// soumise. Une question soumise ne l'est pas une seconde fois tant que la
/// saisie n'a pas changé : deux appuis rapprochés donnent **un** appel à
/// [onSubmit]. Par défaut la saisie est vidée après l'appel
/// ([clearOnSubmit]).
///
/// ## Propriété des objets
///
/// Un [controller] ou un [focusNode] fourni reste à l'appelant, qui le
/// libère ; sans eux, le champ crée les siens une fois et les libère à son
/// démontage.
class ZChatPromptField extends StatefulWidget {
  /// Construit le champ d'amorce.
  const ZChatPromptField({
    required this.onSubmit,
    required this.cursorColor,
    this.controller,
    this.focusNode,
    this.hintText,
    this.hint,
    this.leading,
    this.sendGlyph,
    this.chrome,
    this.backgroundColor,
    this.borderColor,
    this.clipBehavior = Clip.none,
    this.submitPolicy = ZChatComposerSubmitPolicy.standard,
    this.minLines = ZChatComposerReference.fieldMinLines,
    this.maxLines = ZChatComposerReference.fieldMaxLines,
    this.clearOnSubmit = true,
    super.key,
  }) : assert(hintText == null || hint == null);

  /// Reçoit la question soumise, sans ses espaces de début et de fin.
  final ValueChanged<String> onSubmit;

  /// Couleur du curseur — fournie par l'hôte, comme pour [ZChatComposer].
  final Color cursorColor;

  /// Contrôleur de saisie de l'appelant (`null` ⇒ le champ crée et libère le
  /// sien).
  final TextEditingController? controller;

  /// Nœud de focus de l'appelant (`null` ⇒ le champ crée et libère le sien).
  final FocusNode? focusNode;

  /// Invite affichée tant que la saisie est vide, déjà localisée par l'hôte,
  /// et libellé du champ pour un lecteur d'écran. Exclusive de [hint] ;
  /// `null` de part et d'autre signifie l'invite par défaut du composer.
  final String? hintText;

  /// Invite d'hôte en widget — par exemple un `ZChatComposerAnimatedHint`.
  /// Décorative : elle est retirée de l'arbre sémantique et ne reçoit aucun
  /// geste. Exclusive de [hintText].
  final Widget? hint;

  /// Créneau d'hôte posé avant le champ. `null` signifie absent.
  final Widget? leading;

  /// Glyphe d'envoi de l'hôte. `null` signifie le libellé localisé
  /// « envoyer ».
  final Widget? sendGlyph;

  /// Réglage de chrome — `null` signifie jetons puis référence.
  final ZChatComposerChrome? chrome;

  /// Fond de la surface. `null` signifie celui du chrome.
  final Color? backgroundColor;

  /// Filet de la surface. `null` signifie celui du chrome.
  final Color? borderColor;

  /// Découpe de la surface.
  final Clip clipBehavior;

  /// Ce que la touche Entrée fait dans le champ — la même politique que
  /// [ZChatComposer.submitPolicy].
  final ZChatComposerSubmitPolicy submitPolicy;

  /// Hauteur minimale du champ, en lignes.
  final int minLines;

  /// Hauteur maximale du champ, en lignes.
  final int maxLines;

  /// `true` — le défaut — vide la saisie après [onSubmit]. `false` la laisse
  /// en place ; elle ne sera soumise à nouveau qu'une fois modifiée.
  final bool clearOnSubmit;

  @override
  State<ZChatPromptField> createState() => _ZChatPromptFieldState();
}

class _ZChatPromptFieldState extends State<ZChatPromptField> {
  // Possédés : créés une fois, jamais au `build`, libérés au démontage.
  // `null` tant que l'appelant fournit les siens.
  TextEditingController? _ownedInput;
  FocusNode? _ownedFocus;

  /// « Il y a quelque chose à soumettre » — ne notifie qu'aux bascules, donc
  /// une frappe ne reconstruit pas la cible d'envoi.
  final ValueNotifier<bool> _canSubmit = ValueNotifier<bool>(false);

  /// La dernière saisie soumise, tant qu'elle n'a pas changé : c'est elle qui
  /// refuse le second appui.
  String? _submitted;

  TextEditingController get _input => widget.controller ?? _ownedInput!;
  FocusNode get _focus => widget.focusNode ?? _ownedFocus!;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) _ownedInput = TextEditingController();
    if (widget.focusNode == null) _ownedFocus = FocusNode();
    _input.addListener(_onInput);
    _onInput();
  }

  @override
  void didUpdateWidget(ZChatPromptField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.controller, widget.controller)) {
      final TextEditingController previous =
          oldWidget.controller ?? _ownedInput!;
      previous.removeListener(_onInput);
      if (widget.controller == null) {
        // L'appelant retire son contrôleur : la saisie en cours suit.
        _ownedInput = TextEditingController.fromValue(previous.value);
      } else if (_ownedInput != null) {
        _ownedInput!.dispose();
        _ownedInput = null;
      }
      _input.addListener(_onInput);
      _onInput();
    }
    if (widget.focusNode == null && _ownedFocus == null) {
      _ownedFocus = FocusNode();
    } else if (widget.focusNode != null && _ownedFocus != null) {
      _ownedFocus!.dispose();
      _ownedFocus = null;
    }
  }

  @override
  void dispose() {
    _input.removeListener(_onInput);
    _ownedInput?.dispose();
    _ownedFocus?.dispose();
    _canSubmit.dispose();
    super.dispose();
  }

  void _onInput() {
    final String text = _input.text;
    // La saisie a changé depuis la dernière soumission : elle peut repartir.
    if (_submitted != null && text != _submitted) _submitted = null;
    _canSubmit.value = text.trim().isNotEmpty && _submitted == null;
  }

  /// L'unique site de soumission : la cible d'envoi et le raccourci clavier
  /// l'appellent tous les deux.
  void _submit() {
    final String text = _input.text;
    final String question = text.trim();
    if (question.isEmpty || _submitted != null) return;
    // Posé AVANT l'appel : un second appui pendant que l'hôte traite le
    // premier est déjà refusé.
    _submitted = text;
    _canSubmit.value = false;
    widget.onSubmit(question);
    // La saisie vidée ici est celle de CE champ, qui n'a pas de contrôleur de
    // conversation pour le faire : c'est l'équivalent du vidage que `send()`
    // fait sur la saisie d'une conversation, pas un chemin d'écriture de plus
    // dans celle-ci.
    if (widget.clearOnSubmit && mounted) _input.clear();
  }

  @override
  Widget build(BuildContext context) {
    final ZChatComposerChromeStyle style = zChatComposerChromeOf(
      context,
      chrome: widget.chrome,
    );
    final String? hintText = widget.hintText;
    final Widget? leading = widget.leading;
    return ZChatComposerSurface(
      chrome: widget.chrome,
      backgroundColor: widget.backgroundColor,
      borderColor: widget.borderColor,
      clipBehavior: widget.clipBehavior,
      child: Semantics(
        container: true,
        explicitChildNodes: true,
        label: zChatLabel(context, kZChatLabelComposer),
        child: Padding(
          padding: style.fieldContentPadding,
          child: Row(
            // Les affordances suivent le BAS du champ quand il grandit.
            crossAxisAlignment: CrossAxisAlignment.end,
            children: <Widget>[
              if (leading != null) _ZChatComposerTarget(child: leading),
              Expanded(
                child: _ZChatComposerField(
                  composer: _input,
                  focusNode: _focus,
                  cursorColor: widget.cursorColor,
                  minLines: widget.minLines,
                  maxLines: widget.maxLines,
                  hint:
                      widget.hint ??
                      (hintText == null
                          ? null
                          : Text(hintText, textAlign: TextAlign.start)),
                  semanticLabel: hintText,
                  onSubmit: _submit,
                  submitPolicy: widget.submitPolicy,
                ),
              ),
              _ZChatComposerTarget(
                child: ZChatPromptSendTarget(
                  enabled: _canSubmit,
                  onSubmit: _submit,
                  chrome: widget.chrome,
                  child:
                      widget.sendGlyph ??
                      Text(
                        zChatLabel(context, kZChatLabelSend),
                        textAlign: TextAlign.start,
                      ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
