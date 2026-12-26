/// Les renvois `[n]` d'une réponse : leur motif, et ce qu'un lecteur d'écran en
/// entend sous le résumé d'une tuile.
library;

import 'package:flutter/widgets.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';

/// Un renvoi `[n]` dans un texte.
final RegExp kZChatCitationPattern = RegExp(r'\[(\d+)\]');

/// Le bloc porte-t-il un renvoi rendu en lien ? Seul un bloc de texte en rend.
bool zChatHasCitation(ZContentBlock block) =>
    block is ZTextBlock && kZChatCitationPattern.hasMatch(block.text);

/// Le sous-arbre est dit par le résumé d'une tuile : son texte se tait, seuls
/// ses renvois restent exposés au lecteur d'écran.
class ZChatSummarizedScope extends InheritedWidget {
  /// Pose la portée sur [child].
  const ZChatSummarizedScope({
    required this.muted,
    required super.child,
    super.key,
  });

  /// `true` : le texte se tait.
  final bool muted;

  /// Le texte doit-il se taire ici ?
  static bool mutedOf(BuildContext context) =>
      context
          .dependOnInheritedWidgetOfExactType<ZChatSummarizedScope>()
          ?.muted ??
      false;

  @override
  bool updateShouldNotify(ZChatSummarizedScope oldWidget) =>
      muted != oldWidget.muted;
}

// L'annonce d'un segment muet : aucun texte, donc rien à traduire.
const String _kUnannounced = '';

/// Un segment de texte qui s'affiche sans être annoncé.
///
/// `TextSpan.semanticsLabel` viderait aussi `toPlainText()` : seule la collecte
/// sémantique est changée ici.
class ZChatMutedSpan extends TextSpan {
  /// Le segment [text].
  const ZChatMutedSpan(String text) : super(text: text);

  @override
  void computeSemanticsInformation(
    List<InlineSpanSemanticsInformation> collector, {
    Locale? inheritedLocale,
    bool inheritedSpellOut = false,
  }) {
    collector.add(
      InlineSpanSemanticsInformation(text!, semanticsLabel: _kUnannounced),
    );
  }
}
