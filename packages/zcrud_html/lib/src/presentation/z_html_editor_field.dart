/// Champ d'édition visuelle d'un HTML.
library;

import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../domain/z_html_commit_debouncer.dart';
import 'z_html_session.dart';
import 'z_html_surface.dart';

/// Mode de présentation de l'éditeur HTML (dérivé du `kind` par l'enrôlement).
enum ZHtmlFieldMode {
  /// Éditeur compact en place (`inlineHtml`).
  inline,

  /// Éditeur pleine hauteur (`html`).
  block,
}

/// Champ d'édition HTML natif, sans moteur web, lié à la tranche
/// `ctx.field.name`.
///
/// La valeur lue et écrite est une `String` HTML. Ouvrir un contenu ne l'écrit
/// jamais ; une modification n'écrit que les blocs touchés, et ce que
/// l'éditeur ne présente pas (tableau, image, classe, style) est réémis tel
/// quel.
///
/// Les contrôleurs vivent autant que l'état du champ : poser une clé stable est
/// à la charge de l'appelant. La saisie est remontée après un court délai, à la
/// perte du focus et à la destruction ; une valeur externe n'est chargée que
/// hors focus.
class ZHtmlEditorField extends StatefulWidget {
  /// Construit le champ d'édition pour [ctx]. [mode] fixe la hauteur.
  const ZHtmlEditorField({
    required this.ctx,
    this.mode = ZHtmlFieldMode.block,
    super.key,
  });

  /// Contexte du champ (`field`, `value`, `onChanged`).
  final ZFieldWidgetContext ctx;

  /// Mode de présentation.
  final ZHtmlFieldMode mode;

  @override
  State<ZHtmlEditorField> createState() => _ZHtmlEditorFieldState();
}

class _ZHtmlEditorFieldState extends State<ZHtmlEditorField> {
  late final ZHtmlEditorSession _session;
  late final ZHtmlCommitDebouncer _debouncer;

  String get _incoming {
    final Object? v = widget.ctx.value;
    return v is String ? v : '';
  }

  @override
  void initState() {
    super.initState();
    _debouncer = ZHtmlCommitDebouncer(
      onCommit: (String html) => widget.ctx.onChanged(html),
    )..markSynced(_incoming);
    _session = ZHtmlEditorSession(
      html: _incoming,
      onChanged: () => _debouncer.onContentEdited(() => _session.html),
    );
    _session.focus.addListener(_onFocus);
  }

  void _onFocus() =>
      _debouncer.onFocusChanged(hasFocus: _session.focus.hasFocus);

  @override
  void didUpdateWidget(covariant ZHtmlEditorField oldWidget) {
    super.didUpdateWidget(oldWidget);
    final String incoming = _incoming;
    if (_debouncer.shouldAcceptExternal(incoming)) {
      _session.load(incoming);
      _debouncer.markSynced(incoming);
    }
  }

  @override
  void dispose() {
    _session.focus.removeListener(_onFocus);
    // Le débouncer pousse d'abord la saisie en attente : il lui faut la
    // session encore vivante.
    _debouncer.dispose();
    _session.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ZFieldSpec field = widget.ctx.field;
    final String name = field.label ?? field.name;
    final String? hint = field.hintText;
    return SizedBox(
      height: widget.mode == ZHtmlFieldMode.inline ? 220 : 400,
      child: ZHtmlEditorSurface(
        session: _session,
        label: name,
        placeholder:
            hint == null ? name : label(context, hint, fallback: hint),
      ),
    );
  }
}
