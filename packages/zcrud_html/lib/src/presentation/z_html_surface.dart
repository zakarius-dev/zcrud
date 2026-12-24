/// Barre d'outils et zone d'édition d'un HTML.
library;

import 'dart:async';

import 'package:flutter_quill/flutter_quill.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:zcrud_core/zcrud_core.dart';

import '../data/z_html_document.dart';
import '../data/z_html_dom.dart';
import 'z_html_content.dart';
import 'z_html_dialogs.dart';
import 'z_html_labels.dart';
import 'z_html_session.dart';

/// Éditeur visuel posé sur une [ZHtmlEditorSession].
///
/// Remplit la hauteur que son parent lui donne.
class ZHtmlEditorSurface extends StatefulWidget {
  /// Construit la surface d'édition de [session], annoncée sous [label].
  const ZHtmlEditorSurface({
    required this.session,
    required this.label,
    this.placeholder,
    super.key,
  });

  /// Contrôleurs et contenu.
  final ZHtmlEditorSession session;

  /// Nom du champ.
  final String label;

  /// Indication affichée quand le contenu est vide.
  final String? placeholder;

  @override
  State<ZHtmlEditorSurface> createState() => _ZHtmlEditorSurfaceState();
}

class _ZHtmlEditorSurfaceState extends State<ZHtmlEditorSurface> {
  late final List<EmbedBuilder> _embeds = <EmbedBuilder>[
    _FragmentBuilder(widget.session),
  ];
  DefaultStyles? _styles;
  QuillSimpleToolbarConfig? _toolbar;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _styles = _themedStyles(context);
    _toolbar = _toolbarConfig(context);
  }

  static DefaultStyles _themedStyles(BuildContext context) {
    final DefaultStyles base = DefaultStyles.getInstance(context);
    final TextTheme text = Theme.of(context).textTheme;
    DefaultTextBlockStyle? merge(DefaultTextBlockStyle? block, TextStyle? s) =>
        block == null || s == null
            ? block
            : block.copyWith(style: block.style.merge(s));
    return base.merge(DefaultStyles(
      h1: merge(base.h1, text.headlineLarge),
      h2: merge(base.h2, text.headlineMedium),
      h3: merge(base.h3, text.headlineSmall),
      h4: merge(base.h4, text.titleLarge),
      h5: merge(base.h5, text.titleMedium),
      h6: merge(base.h6, text.titleSmall),
    ));
  }

  QuillSimpleToolbarConfig _toolbarConfig(BuildContext context) {
    final ZHtmlEditorSession session = widget.session;
    QuillToolbarCustomButtonOptions button(
      String key,
      IconData icon,
      FutureOr<void> Function() action,
    ) =>
        QuillToolbarCustomButtonOptions(
          icon: Icon(icon, key: ValueKey<String>(key)),
          tooltip: zHtmlLabel(context, key),
          onPressed: action,
        );
    return QuillSimpleToolbarConfig(
      toolbarSize: kZHtmlTapTarget,
      multiRowsDisplay: false,
      showAlignmentButtons: true,
      // Une case à cocher n'a pas d'écriture HTML relue à l'identique.
      showListCheck: false,
      showSearchButton: false,
      showDirection: true,
      // Remplacé ci-dessous : le bouton d'origine ignore la mise en forme que
      // l'éditeur conserve sans la présenter.
      showClearFormat: false,
      buttonOptions: const QuillSimpleToolbarButtonOptions(
        fontFamily: QuillToolbarFontFamilyButtonOptions(
          items: <String, String>{
            'Arial': 'Arial',
            'Courier New': 'Courier New',
            'Georgia': 'Georgia',
            'Helvetica': 'Helvetica',
            'Times New Roman': 'Times New Roman',
            'Verdana': 'Verdana',
          },
        ),
        fontSize: QuillToolbarFontSizeButtonOptions(
          items: <String, String>{
            '8': '8', '10': '10', '12': '12', '14': '14', '16': '16', //
            '18': '18', '24': '24', '36': '36',
          },
        ),
      ),
      customButtons: <QuillToolbarCustomButtonOptions>[
        button('z.html.clearFormat', Icons.format_clear, session.clearFormat),
        button('z.html.insertTable', Icons.table_chart_outlined, () async {
          final String? html = await showZHtmlNewTableDialog(this.context);
          if (html != null && mounted) session.insertBlock(html);
        }),
        button('z.html.insertImage', Icons.image_outlined, () async {
          final String? html = await showZHtmlImageDialog(this.context);
          if (html != null && mounted) session.insertInline(html);
        }),
        button('z.html.insertRule', Icons.horizontal_rule,
            () => session.insertBlock('<hr>')),
        button('z.html.source', Icons.code, () async {
          final String before = session.html;
          final String? html =
              await showZHtmlSourceDialog(this.context, before);
          if (html == null || html == before || !mounted) return;
          session
            ..load(html)
            ..onChanged();
        }),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final ZcrudTheme zTheme = ZcrudTheme.of(context);
    return Localizations.override(
      context: context,
      delegates: const <LocalizationsDelegate<dynamic>>[
        FlutterQuillLocalizations.delegate,
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            container: true,
            label: zHtmlLabel(context, 'z.html.toolbar'),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: kZHtmlTapTarget),
              child: QuillSimpleToolbar(
                controller: widget.session.quill,
                config: _toolbar!,
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              textField: true,
              label: widget.label,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border.all(
                    color: zTheme.fieldBorderColor ?? theme.colorScheme.outline,
                  ),
                  borderRadius: BorderRadius.all(zTheme.radiusM),
                ),
                child: Padding(
                  padding: zTheme.fieldPadding,
                  child: QuillEditor(
                    controller: widget.session.quill,
                    focusNode: widget.session.focus,
                    scrollController: widget.session.scroll,
                    config: QuillEditorConfig(
                      expands: true,
                      padding: EdgeInsetsDirectional.zero,
                      placeholder: widget.placeholder,
                      customStyles: _styles,
                      customStyleBuilder: _customStyle,
                      embedBuilders: _embeds,
                      unknownEmbedBuilder: const _UnknownBuilder(),
                      onLaunchUrl: zLaunchSafeUrl,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// Présente ce que l'éditeur ne connaît pas de lui-même : familles de police
  /// CSS et styles conservés (tailles en points, fonds abrégés…).
  static TextStyle _customStyle(Attribute<dynamic> attribute) {
    final Object? value = attribute.value;
    if (attribute.key == Attribute.font.key && value is String) {
      return zApplyCss(
          const TextStyle(), <String, String>{'font-family': value});
    }
    if (attribute.key == kZHtmlWrapKey && value is String) {
      return zApplyCss(const TextStyle(), zWrapStyles(value));
    }
    return const TextStyle();
  }
}

/// Ouvre [url] si son schéma est sans danger ; ignore toute autre adresse.
Future<void> zLaunchSafeUrl(String url) async {
  final Uri? uri = Uri.tryParse(url.trim());
  if (uri == null || !zIsSafeLink(uri)) return;
  try {
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  } on Object catch (_) {
    // Aucun gestionnaire disponible : rien à ouvrir.
  }
}

/// `true` pour les schémas qu'un lien de contenu peut ouvrir.
bool zIsSafeLink(Uri uri) => const <String>{'http', 'https', 'mailto', 'tel'}
    .contains(uri.scheme.toLowerCase());

class _UnknownBuilder extends EmbedBuilder {
  const _UnknownBuilder();

  @override
  String get key => 'z-html-unknown';

  @override
  Widget build(BuildContext context, EmbedContext embedContext) =>
      const SizedBox.shrink();
}

class _FragmentBuilder extends EmbedBuilder {
  const _FragmentBuilder(this.session);

  final ZHtmlEditorSession session;

  @override
  String get key => kZHtmlFragmentKey;

  // Un fragment en ligne partage sa ligne avec le texte ; seul sur la sienne,
  // il est rendu de la même manière.
  @override
  bool get expanded => false;

  @override
  Widget build(BuildContext context, EmbedContext embedContext) {
    final Embed node = embedContext.node;
    final ZHtmlFragment? fragment = ZHtmlFragment.tryParse(node.value.data);
    if (fragment == null) return const SizedBox.shrink();
    return _FragmentView(
      fragment: fragment,
      style: embedContext.textStyle,
      onReplace: (String html) =>
          session.replaceFragment(node.documentOffset, fragment, html),
    );
  }
}

class _FragmentView extends StatelessWidget {
  const _FragmentView({
    required this.fragment,
    required this.style,
    required this.onReplace,
  });

  final ZHtmlFragment fragment;
  final TextStyle style;
  final ValueChanged<String> onReplace;

  static final RegExp _hidden = RegExp(
    '^\\s*(<!--|<(${kZHtmlInvisibleTags.join('|')})[\\s>])',
    caseSensitive: false,
  );

  bool get _isTable =>
      RegExp(r'^\s*<table[\s>]', caseSensitive: false).hasMatch(fragment.html);

  Future<void> _edit(BuildContext context) async {
    final String? html = await (_isTable
        ? showZHtmlTableDialog(context, fragment.html)
        : showZHtmlSourceDialog(context, fragment.html));
    if (html != null && html != fragment.html) onReplace(html);
  }

  @override
  Widget build(BuildContext context) {
    final Widget content = ZHtmlContent(
      html: fragment.html,
      style: style.copyWith(decoration: TextDecoration.none),
      showHidden: true,
    );
    // Sans affichage, donc sans geste : il s'édite par le code du champ.
    if (_hidden.hasMatch(fragment.html)) return content;
    return Semantics(
      button: true,
      label: zHtmlLabel(
          context, _isTable ? 'z.html.editTable' : 'z.html.editElement'),
      child: InkWell(
        onTap: () => _edit(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minWidth: kZHtmlTapTarget,
            minHeight: kZHtmlTapTarget,
          ),
          child: IgnorePointer(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              widthFactor: fragment.block ? null : 1,
              heightFactor: 1,
              child: content,
            ),
          ),
        ),
      ),
    );
  }
}
