/// Réponse courte, hors du fil de conversation.
library;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:zcrud_chat_kernel/zcrud_chat_kernel.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../z_chat_plain_text.dart';
import 'z_chat_labels.dart';

/// Une réponse rendue **en bref**, là où le fil de conversation n'est pas
/// monté : au-dessus d'une barre de question, dans une carte, une feuille.
///
/// Le texte de la réponse est mis à plat (Markdown retiré, appels de citation
/// `[n]` conservés mais sans geste) et borné à [maxLines] lignes ; les
/// [maxSources] premières sources suivent sur une rangée compacte, puis le
/// créneau [action] de l'hôte — la place d'un « Ouvrir dans la
/// conversation ». Le rendu riche (tableaux, blocs, citations cliquables)
/// reste celui de la conversation.
///
/// Le widget ne dépend d'aucun contrôleur : l'hôte lui passe la réponse
/// établie ([message]) ou, pendant le flux, le texte en cours
/// ([streamingText]).
///
/// ```dart
/// ZChatQuickAnswer(
///   isStreaming: streaming,
///   streamingText: controller.streamText(requestId),
///   message: lastAnswer,
///   action: TextButton(onPressed: openThread, child: Text(openLabel)),
/// )
/// ```
class ZChatQuickAnswer extends StatelessWidget {
  /// Construit la réponse courte.
  const ZChatQuickAnswer({
    this.message,
    this.streamingText,
    this.isStreaming = false,
    this.maxLines = 5,
    this.maxSources = 3,
    this.sourceLabelOf,
    this.plainTextOf,
    this.action,
    super.key,
  }) : assert(maxLines > 0),
       assert(maxSources >= 0);

  /// La réponse établie. Son texte et ses sources sont rendus quand
  /// [isStreaming] est `false`.
  final ZChatMessage? message;

  /// Le texte de la réponse en cours. Écouté seulement quand [isStreaming]
  /// est `true` : une frappe du flux ne reconstruit que la ligne de texte.
  final ValueListenable<String>? streamingText;

  /// `true` pendant le flux : le texte suit [streamingText], l'état « en
  /// cours » est annoncé, et ni les sources ni [action] ne sont montés.
  final bool isStreaming;

  /// Nombre maximal de lignes du texte ; au-delà, il est coupé par une
  /// ellipse.
  final int maxLines;

  /// Nombre maximal de sources rendues. `0` masque la rangée.
  final int maxSources;

  /// Libellé d'une source. `null` signifie son `displayText`.
  final String Function(ZChatSource source)? sourceLabelOf;

  /// Mise à plat du texte. `null` signifie [zChatFlattenMarkdown].
  final String Function(String text)? plainTextOf;

  /// Créneau d'action de l'hôte, sous les sources. `null` signifie absent.
  final Widget? action;

  String _plain(String text) => (plainTextOf ?? zChatFlattenMarkdown)(text);

  /// Le texte d'une réponse établie : ses blocs de texte, dans l'ordre. Un
  /// message sans bloc de texte retombe sur son résumé accessible — un
  /// tableau seul n'est pas rendu vide.
  String _settledText(ZChatMessage message) {
    final String text = <String>[
      for (final ZContentBlock block in message.contentBlocks)
        if (block is ZTextBlock && block.text.trim().isNotEmpty) block.text,
    ].join('\n');
    return text.isEmpty ? zChatAccessibleTextOf(message.contentBlocks) : text;
  }

  Widget _text(String text) => Text(
    _plain(text),
    maxLines: maxLines,
    overflow: TextOverflow.ellipsis,
    textAlign: TextAlign.start,
  );

  @override
  Widget build(BuildContext context) {
    final ZcrudTheme theme = ZcrudTheme.of(context);
    final ValueListenable<String>? live = streamingText;
    if (isStreaming) {
      return Semantics(
        container: true,
        liveRegion: true,
        label: zChatLabel(context, kZChatLabelStreaming),
        child: live == null
            ? const SizedBox.shrink()
            : ValueListenableBuilder<String>(
                valueListenable: live,
                builder: (BuildContext context, String text, Widget? _) =>
                    _text(text),
              ),
      );
    }
    final ZChatMessage? settled = message;
    if (settled == null) return const SizedBox.shrink();
    final List<ZChatSource> sources = (settled.sources ?? const <ZChatSource>[])
        .take(maxSources)
        .toList();
    final Widget? slot = action;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        _text(_settledText(settled)),
        if (sources.isNotEmpty) ...<Widget>[
          SizedBox(height: theme.gapS),
          Semantics(
            container: true,
            label: zChatLabel(context, kZChatLabelSources),
            child: Wrap(
              spacing: theme.gapM,
              runSpacing: theme.gapS,
              children: <Widget>[
                for (final ZChatSource source in sources)
                  Text(
                    sourceLabelOf?.call(source) ?? source.displayText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.start,
                    style: DefaultTextStyle.of(
                      context,
                    ).style.copyWith(fontStyle: FontStyle.italic),
                  ),
              ],
            ),
          ),
        ],
        if (slot != null) ...<Widget>[
          SizedBox(height: theme.gapS),
          Align(
            // AD-13 : alignement DIRECTIONNEL.
            alignment: AlignmentDirectional.centerStart,
            child: slot,
          ),
        ],
      ],
    );
  }
}
