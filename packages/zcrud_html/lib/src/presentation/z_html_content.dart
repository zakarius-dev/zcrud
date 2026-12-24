/// Rendu natif d'un HTML, sans moteur web : aucun script ne s'exécute.
///
/// Sert la lecture ([ZHtmlContent] sous `ZHtmlView`) et l'aperçu des fragments
/// dans l'éditeur.
library;

import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:html/dom.dart' as dom;
import 'package:zcrud_core/zcrud_core.dart';

import '../data/z_html_dom.dart';
import 'z_html_labels.dart';

/// Affiche [html]. Un contenu malformé se rend au mieux, jamais par une
/// exception.
class ZHtmlContent extends StatefulWidget {
  /// Construit le rendu ; [style] remplace le style de texte courant.
  const ZHtmlContent({
    required this.html,
    this.style,
    this.showHidden = false,
    super.key,
  });

  /// HTML à rendre.
  final String html;

  /// Style de texte de base.
  final TextStyle? style;

  /// `true` pour signaler les éléments sans affichage (script, commentaire).
  final bool showHidden;

  @override
  State<ZHtmlContent> createState() => _ZHtmlContentState();
}

class _ZHtmlContentState extends State<ZHtmlContent> {
  late List<dom.Node> _nodes;

  /// Images intégrées décodées : une nouvelle liste d'octets à chaque
  /// reconstruction relancerait le décodage de l'image.
  final Map<String, Uint8List?> _images = <String, Uint8List?>{};

  @override
  void initState() {
    super.initState();
    _parse();
  }

  @override
  void didUpdateWidget(covariant ZHtmlContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.html != widget.html) _parse();
  }

  void _parse() {
    _images.clear();
    try {
      _nodes = zParseHtml(widget.html);
      if (!zWithinDepth(_nodes)) {
        _nodes = <dom.Node>[dom.Text(_plainText(_nodes))];
      }
    } on Object catch (_) {
      _nodes = <dom.Node>[dom.Text(widget.html)];
    }
  }

  static String _plainText(List<dom.Node> nodes) {
    final StringBuffer out = StringBuffer();
    final List<dom.Node> stack = nodes.reversed.toList();
    while (stack.isNotEmpty) {
      final dom.Node node = stack.removeLast();
      if (node is dom.Text) out.write(node.data);
      stack.addAll(node.nodes.reversed);
    }
    return out.toString();
  }

  Uint8List? _decode(String source) => _images.putIfAbsent(source, () {
        final int comma = source.indexOf(',');
        if (comma < 0 || !source.substring(0, comma).endsWith(';base64')) {
          return null;
        }
        try {
          return base64.decode(
            base64.normalize(
                source.substring(comma + 1).replaceAll(RegExp(r'\s'), '')),
          );
        } on FormatException {
          return null;
        }
      });

  @override
  Widget build(BuildContext context) {
    final TextStyle base = DefaultTextStyle.of(context).style.merge(
          widget.style ??
              Theme.of(context)
                  .textTheme
                  .bodyMedium
                  ?.copyWith(color: Theme.of(context).colorScheme.onSurface),
        );
    return _Renderer(context, _decode, showHidden: widget.showHidden)
        .column(_nodes, _Look(base));
  }
}

class _Look {
  const _Look(this.text, {this.align, this.keepSpaces = false});

  final TextStyle text;
  final TextAlign? align;
  final bool keepSpaces;

  _Look copyWith({TextStyle? text, TextAlign? align, bool? keepSpaces}) =>
      _Look(
        text ?? this.text,
        align: align ?? this.align,
        keepSpaces: keepSpaces ?? this.keepSpaces,
      );
}

/// Style de texte des déclarations CSS que le rendu connaît.
TextStyle zApplyCss(TextStyle base, Map<String, String> css) {
  TextStyle out = base;
  css.forEach((String property, String raw) {
    final String value = raw.trim().toLowerCase();
    switch (property) {
      case 'color':
        final int? argb = zCssColorToArgb(value);
        if (argb != null) out = out.copyWith(color: Color(argb));
      case 'background-color' || 'background':
        final int? argb = zCssColorToArgb(value);
        if (argb != null) out = out.copyWith(backgroundColor: Color(argb));
      case 'font-size':
        final double? size = _fontSize(value, base.fontSize ?? 14);
        if (size != null) out = out.copyWith(fontSize: size);
      case 'font-weight':
        final int? weight = switch (value) {
          'bold' || 'bolder' => 700,
          'normal' || 'lighter' => 400,
          _ => int.tryParse(value),
        };
        if (weight != null) {
          out = out.copyWith(
            fontWeight:
                FontWeight.values[((weight ~/ 100) - 1).clamp(0, 8)],
          );
        }
      case 'font-style':
        out = out.copyWith(
          fontStyle: value == 'italic' || value == 'oblique'
              ? FontStyle.italic
              : FontStyle.normal,
        );
      case 'font-family':
        final List<String> families = <String>[
          for (final String f in raw.split(','))
            f.trim().replaceAll(RegExp('^["\']|["\']\$'), ''),
        ].where((String f) => f.isNotEmpty).toList();
        if (families.isNotEmpty) {
          out = out.copyWith(
            fontFamily: families.first,
            fontFamilyFallback: families.skip(1).toList(),
          );
        }
      case 'text-decoration' || 'text-decoration-line':
        if (value.contains('underline')) {
          out = _decorate(out, TextDecoration.underline);
        }
        if (value.contains('line-through')) {
          out = _decorate(out, TextDecoration.lineThrough);
        }
    }
  });
  return out;
}

TextStyle _decorate(TextStyle style, TextDecoration line) => style.copyWith(
      decoration: TextDecoration.combine(
        <TextDecoration>[?style.decoration, line],
      ),
    );

double? _fontSize(String value, double parent) {
  const Map<String, double> named = <String, double>{
    'xx-small': 9, 'x-small': 10, 'small': 13, 'medium': 16, //
    'large': 18, 'x-large': 24, 'xx-large': 32,
  };
  if (named[value] case final double size) return size;
  final RegExpMatch? m =
      RegExp(r'^(\d*\.?\d+)(px|pt|em|rem|%)$').firstMatch(value);
  if (m == null) return null;
  final double n = double.parse(m.group(1)!);
  final double size = switch (m.group(2)) {
    'px' => n,
    'pt' => n * 4 / 3,
    'em' => n * parent,
    'rem' => n * 16,
    _ => n * parent / 100,
  };
  return size > 0 ? size : null;
}

const List<double> _legacySizes = <double>[10, 13, 16, 18, 24, 32, 48];

class _Renderer {
  _Renderer(this.context, this.decode, {required this.showHidden});

  final BuildContext context;
  final Uint8List? Function(String source) decode;
  final bool showHidden;

  ColorScheme get _colors => Theme.of(context).colorScheme;

  Widget column(Iterable<dom.Node> nodes, _Look look) {
    final List<Widget> children = <Widget>[];
    final List<dom.Node> run = <dom.Node>[];
    void flush() {
      if (run.isEmpty) return;
      final Widget? paragraph = _paragraph(run, look);
      if (paragraph != null) children.add(paragraph);
      run.clear();
    }

    for (final dom.Node node in nodes) {
      if (zIsBlock(node)) {
        flush();
        final Widget? block = _block(node as dom.Element, look);
        if (block != null) children.add(block);
      } else {
        run.add(node);
      }
    }
    flush();
    if (children.length == 1) return children.single;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: look.align == TextAlign.center
          ? CrossAxisAlignment.center
          : CrossAxisAlignment.start,
      children: children,
    );
  }

  Widget? _hidden() => showHidden
      ? _Notice(
          icon: Icons.code_off,
          text: zHtmlLabel(context, 'z.html.hidden'),
        )
      : null;

  Widget? _block(dom.Element e, _Look outer) {
    final String tag = zTagOf(e);
    if (kZHtmlInvisibleTags.contains(tag)) return _hidden();
    final Map<String, String> css = zParseStyle(e.attributes['style']);
    _Look look = outer.copyWith(
      text: zApplyCss(outer.text, <String, String>{...css}
        ..remove('background-color')
        ..remove('background')),
      align: switch ((css['text-align'] ?? e.attributes['align'] ?? '')
          .toLowerCase()) {
        'center' => TextAlign.center,
        // L'alignement écrit en `left`/`right` est absolu dans le HTML : il se
        // traduit selon le sens de lecture ambiant.
        'left' => _isRtl(e) ? TextAlign.end : TextAlign.start,
        'right' => _isRtl(e) ? TextAlign.start : TextAlign.end,
        'justify' => TextAlign.justify,
        _ => tag == 'center' ? TextAlign.center : null,
      },
    );
    const EdgeInsetsDirectional gap = EdgeInsetsDirectional.only(bottom: 8);
    Widget child;
    switch (tag) {
      case 'h1' || 'h2' || 'h3' || 'h4' || 'h5' || 'h6':
        final TextTheme theme = Theme.of(context).textTheme;
        final TextStyle? role = switch (tag) {
          'h1' => theme.headlineLarge,
          'h2' => theme.headlineMedium,
          'h3' => theme.headlineSmall,
          'h4' => theme.titleLarge,
          'h5' => theme.titleMedium,
          _ => theme.titleSmall,
        };
        look = look.copyWith(
          text: zApplyCss(outer.text.merge(role), css)
              .copyWith(color: look.text.color),
        );
        child = Semantics(
          header: true,
          child: Padding(padding: gap, child: column(e.nodes, look)),
        );
      case 'hr':
        child = Divider(color: _colors.outlineVariant);
      case 'ul' || 'ol' || 'menu' || 'dir':
        child = _list(e, tag, look);
      case 'li':
        child = _row('•', e, look);
      case 'table':
        child = Padding(padding: gap, child: _table(e, look));
      case 'blockquote':
        child = Container(
          margin: gap,
          padding: const EdgeInsetsDirectional.only(start: 12),
          decoration: BoxDecoration(
            border: BorderDirectional(
              start: BorderSide(color: _colors.outlineVariant, width: 4),
            ),
          ),
          child: column(e.nodes, look),
        );
      case 'pre':
        child = Container(
          margin: gap,
          padding: const EdgeInsetsDirectional.all(8),
          color: _colors.surfaceContainerHighest,
          child: column(
            e.nodes,
            look.copyWith(
              text: look.text.copyWith(fontFamily: 'monospace'),
              keepSpaces: true,
            ),
          ),
        );
      case 'dl':
        child = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            for (final dom.Element c in e.children)
              Padding(
                padding: EdgeInsetsDirectional.only(
                    start: zTagOf(c) == 'dd' ? 24 : 0),
                child: column(
                  c.nodes,
                  zTagOf(c) == 'dt'
                      ? look.copyWith(
                          text: look.text
                              .copyWith(fontWeight: FontWeight.bold),
                        )
                      : look,
                ),
              ),
          ],
        );
      case 'p' || 'figure' || 'details' || 'fieldset':
        child = Padding(padding: gap, child: column(e.nodes, look));
      default:
        child = column(e.nodes, look);
    }
    final int? background =
        zCssColorToArgb(css['background-color'] ?? css['background']);
    if (background != null) {
      child = ColoredBox(color: Color(background), child: child);
    }
    final double? margin = zCssPixels(css['margin-left']);
    if (margin != null && margin > 0) {
      child = Padding(
        padding: EdgeInsetsDirectional.only(start: margin.clamp(0, 200)),
        child: child,
      );
    }
    final String direction = (e.attributes['dir'] ?? '').toLowerCase();
    if (direction == 'rtl' || direction == 'ltr') {
      child = Directionality(
        textDirection:
            direction == 'rtl' ? TextDirection.rtl : TextDirection.ltr,
        child: child,
      );
    }
    // Sans cela, un paragraphe court ne pourrait pas s'aligner.
    return look.align == null || tag == 'table'
        ? child
        : SizedBox(width: double.infinity, child: child);
  }

  bool _isRtl(dom.Element e) {
    dom.Element? current = e;
    while (current != null) {
      final String dir = (current.attributes['dir'] ?? '').toLowerCase();
      if (dir == 'rtl') return true;
      if (dir == 'ltr') return false;
      current = current.parent;
    }
    return Directionality.maybeOf(context) == TextDirection.rtl;
  }

  Widget _list(dom.Element e, String tag, _Look look) {
    int number = int.tryParse(e.attributes['start'] ?? '') ?? 1;
    final List<Widget> rows = <Widget>[];
    for (final dom.Node node in e.nodes) {
      if (node is! dom.Element) continue;
      final String child = zTagOf(node);
      if (child == 'li') {
        number = int.tryParse(node.attributes['value'] ?? '') ?? number;
        rows.add(_row(
          tag == 'ol' ? _marker(number, e.attributes['type']) : '•',
          node,
          look,
        ));
        number++;
      } else {
        final Widget? block = _block(node, look);
        if (block != null) {
          rows.add(Padding(
            padding: const EdgeInsetsDirectional.only(start: 24),
            child: block,
          ));
        }
      }
    }
    return Padding(
      padding: const EdgeInsetsDirectional.only(bottom: 8),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: rows,
      ),
    );
  }

  static String _marker(int number, String? type) {
    if ((type == 'a' || type == 'A') && number >= 1 && number <= 26) {
      return '${String.fromCharCode(type!.codeUnitAt(0) + number - 1)}.';
    }
    return '$number.';
  }

  Widget _row(String marker, dom.Element item, _Look look) => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Container(
            constraints: const BoxConstraints(minWidth: 24),
            padding: const EdgeInsetsDirectional.only(end: 8),
            child: Text(marker, textAlign: TextAlign.end, style: look.text),
          ),
          Expanded(child: column(item.nodes, look)),
        ],
      );

  // ── Tableaux ──────────────────────────────────────────────────────────────

  Widget _table(dom.Element table, _Look look) {
    final List<dom.Element> rows = zTableRows(table);
    final Widget? caption = switch (table.children
        .where((dom.Element c) => zTagOf(c) == 'caption')
        .firstOrNull) {
      null => null,
      final dom.Element c => column(c.nodes, look),
    };
    if (rows.isEmpty) return caption ?? const SizedBox.shrink();
    final List<List<(dom.Element?, int)>> grid = _grid(rows);
    final int columns = grid.fold(
      1,
      (int most, List<(dom.Element?, int)> row) {
        final int width =
            row.fold(0, (int sum, (dom.Element?, int) c) => sum + c.$2);
        return width > most ? width : most;
      },
    );
    final BorderSide side = BorderSide(color: _colors.outlineVariant);
    final bool merged = rows.any((dom.Element r) => r.children.any(
        (dom.Element c) => _span(c, 'colspan') > 1 || _span(c, 'rowspan') > 1));
    Widget body;
    if (!merged) {
      body = Table(
        border: TableBorder.all(color: _colors.outlineVariant),
        children: <TableRow>[
          for (final List<(dom.Element?, int)> row in grid)
            TableRow(
              children: <Widget>[
                for (int c = 0; c < columns; c++)
                  c < row.length
                      ? _cell(row[c].$1, look)
                      : const SizedBox.shrink(),
              ],
            ),
        ],
      );
    } else {
      // Une cellule fusionnée en hauteur s'affiche sur sa première ligne ; sa
      // place reste vide sur les suivantes.
      body = DecoratedBox(
        decoration: BoxDecoration(border: Border.fromBorderSide(side)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            for (int r = 0; r < grid.length; r++)
              DecoratedBox(
                decoration: BoxDecoration(
                  border: r == 0 ? null : Border(top: side),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    for (final (dom.Element? cell, int span) in grid[r])
                      Expanded(flex: span, child: _cell(cell, look)),
                  ],
                ),
              ),
          ],
        ),
      );
    }
    // Au-delà de quelques colonnes, une largeur partagée rendrait chaque
    // cellule illisible : le tableau défile.
    if (columns > 5) {
      body = SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(width: columns * 120, child: body),
      );
    }
    return caption == null
        ? body
        : Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[caption, body],
          );
  }

  static int _span(dom.Element cell, String name) =>
      (int.tryParse(cell.attributes[name] ?? '') ?? 1).clamp(1, 50);

  /// Place chaque cellule : une cellule `null` est couverte par une fusion.
  static List<List<(dom.Element?, int)>> _grid(List<dom.Element> rows) {
    final Map<int, int> covered = <int, int>{};
    final List<List<(dom.Element?, int)>> grid = <List<(dom.Element?, int)>>[];
    for (final dom.Element row in rows) {
      final List<(dom.Element?, int)> line = <(dom.Element?, int)>[];
      int column = 0;
      void skipCovered() {
        while ((covered[column] ?? 0) > 0) {
          covered[column] = covered[column]! - 1;
          line.add((null, 1));
          column++;
        }
      }

      for (final dom.Element cell in zRowCells(row)) {
        skipCovered();
        final int across = _span(cell, 'colspan');
        final int down = _span(cell, 'rowspan');
        for (int c = column; down > 1 && c < column + across; c++) {
          covered[c] = down - 1;
        }
        line.add((cell, across));
        column += across;
      }
      skipCovered();
      grid.add(line);
    }
    return grid;
  }

  Widget _cell(dom.Element? cell, _Look look) {
    if (cell == null) return const SizedBox.shrink();
    final Map<String, String> css = zParseStyle(cell.attributes['style']);
    final bool heading = zTagOf(cell) == 'th';
    final Map<String, String> text = <String, String>{...css};
    final int? background = zCssColorToArgb(text.remove('background-color') ??
        text.remove('background') ??
        cell.attributes['bgcolor']);
    final TextAlign? align =
        switch ((css['text-align'] ?? cell.attributes['align'] ?? '')
            .toLowerCase()) {
      'center' => TextAlign.center,
      'right' => _isRtl(cell) ? TextAlign.start : TextAlign.end,
      'left' => _isRtl(cell) ? TextAlign.end : TextAlign.start,
      _ => heading ? TextAlign.center : null,
    };
    Widget child = Padding(
      padding: const EdgeInsetsDirectional.all(8),
      child: column(
        cell.nodes,
        look.copyWith(
          text: zApplyCss(
            heading
                ? look.text.copyWith(fontWeight: FontWeight.bold)
                : look.text,
            text,
          ),
          align: align,
        ),
      ),
    );
    if (background != null) {
      child = ColoredBox(color: Color(background), child: child);
    }
    return align == null
        ? child
        : SizedBox(width: double.infinity, child: child);
  }

  // ── Texte ─────────────────────────────────────────────────────────────────

  Widget? _paragraph(List<dom.Node> nodes, _Look look) {
    final List<ZHtmlRun<Object>> runs = <ZHtmlRun<Object>>[];
    for (final dom.Node node in nodes) {
      _inline(node, look, runs);
    }
    final List<ZHtmlRun<Object>> collapsed = zCollapseSpaces(runs);
    if (collapsed.isEmpty) return null;
    if (collapsed.length > 1 && collapsed.last.isBreak) collapsed.removeLast();
    return Text.rich(
      TextSpan(
        style: look.text,
        children: <InlineSpan>[
          for (final ZHtmlRun<Object> run in collapsed)
            if (run.text == null)
              run.data as InlineSpan
            else
              TextSpan(text: run.text, style: run.data as TextStyle),
        ],
      ),
      textAlign: look.align,
    );
  }

  void _inline(dom.Node node, _Look look, List<ZHtmlRun<Object>> runs) {
    void object(Widget widget) => runs.add(ZHtmlRun<Object>(
          null,
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: widget,
          ),
        ));

    if (node is dom.Text) {
      runs.add(ZHtmlRun<Object>(node.data, look.text,
          keepSpaces: look.keepSpaces));
      return;
    }
    if (node is! dom.Element) {
      final Widget? hidden = _hidden();
      if (hidden != null) object(hidden);
      return;
    }
    final String tag = zTagOf(node);
    switch (tag) {
      case 'br':
        runs.add(ZHtmlRun<Object>.lineBreak(look.text));
        return;
      case 'img':
        object(_image(node));
        return;
      case 'input':
        final String type = (node.attributes['type'] ?? '').toLowerCase();
        if (type == 'checkbox' || type == 'radio') {
          final bool on = node.attributes.containsKey('checked');
          object(Semantics(
            checked: on,
            child: Icon(
              on ? Icons.check_box_outlined : Icons.check_box_outline_blank,
              size: 18,
              color: look.text.color,
            ),
          ));
        } else if (type != 'hidden') {
          runs.add(
              ZHtmlRun<Object>(node.attributes['value'] ?? '', look.text));
        }
        return;
      case 'svg' || 'iframe' || 'video' || 'audio' || 'object' || 'embed' ||
            'canvas' || 'applet' || 'map' || 'meter' || 'progress':
        object(_Notice(
          icon: tag == 'audio'
              ? Icons.audiotrack_outlined
              : Icons.smart_display_outlined,
          text: zHtmlLabel(context, 'z.html.media'),
          detail: node.attributes['src'] ?? node.attributes['data'],
        ));
        return;
      case 'datalist' || 'param' || 'source' || 'track' || 'area':
        return;
    }
    TextStyle text = look.text;
    switch (tag) {
      case 'b' || 'strong':
        text = text.copyWith(fontWeight: FontWeight.bold);
      case 'i' || 'em' || 'cite' || 'var' || 'dfn' || 'address':
        text = text.copyWith(fontStyle: FontStyle.italic);
      case 'u' || 'ins':
        text = _decorate(text, TextDecoration.underline);
      case 's' || 'strike' || 'del':
        text = _decorate(text, TextDecoration.lineThrough);
      case 'code' || 'kbd' || 'samp' || 'tt':
        text = text.copyWith(
          fontFamily: 'monospace',
          backgroundColor: _colors.surfaceContainerHighest,
        );
      case 'mark':
        text = text.copyWith(
          backgroundColor: _colors.tertiaryContainer,
          color: _colors.onTertiaryContainer,
        );
      case 'small':
        text = text.copyWith(fontSize: (text.fontSize ?? 14) * 0.83);
      case 'big':
        text = text.copyWith(fontSize: (text.fontSize ?? 14) * 1.2);
      case 'a' when node.attributes.containsKey('href'):
        text = _decorate(
          text.copyWith(color: _colors.primary),
          TextDecoration.underline,
        );
      case 'font':
        text = zApplyCss(text, <String, String>{
          'color': ?node.attributes['color'],
          'font-family': ?node.attributes['face'],
        });
        final int? size = int.tryParse(node.attributes['size'] ?? '');
        if (size != null) {
          text = text.copyWith(fontSize: _legacySizes[size.clamp(1, 7) - 1]);
        }
    }
    final Map<String, String> css = zParseStyle(node.attributes['style']);
    text = zApplyCss(text, css);
    final String space = css['white-space'] ?? '';
    final _Look inner = look.copyWith(
      text: text,
      keepSpaces: space.isEmpty ? null : space.startsWith('pre'),
    );
    if (tag == 'sub' || tag == 'sup') {
      final double size = text.fontSize ?? 14;
      final Widget? content = _paragraph(
        node.nodes,
        _Look(text.copyWith(fontSize: size * 0.7)),
      );
      if (content != null) {
        runs.add(ZHtmlRun<Object>(
          null,
          WidgetSpan(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: Transform.translate(
              offset: Offset(0, tag == 'sup' ? -size * 0.35 : size * 0.15),
              child: content,
            ),
          ),
        ));
      }
      return;
    }
    for (final dom.Node child in node.nodes) {
      _inline(child, inner, runs);
    }
  }

  Widget _image(dom.Element e) {
    final String source = (e.attributes['src'] ?? '').trim();
    final String alt = e.attributes['alt'] ?? '';
    final Map<String, String> css = zParseStyle(e.attributes['style']);
    double? size(String name) =>
        zCssPixels(css[name]) ?? double.tryParse(e.attributes[name] ?? '');
    Widget missing(BuildContext _, Object _, StackTrace? _) => _Notice(
          icon: Icons.broken_image_outlined,
          text: alt.isEmpty ? zHtmlLabel(context, 'z.html.image') : alt,
        );
    final Uri? uri = Uri.tryParse(source);
    Widget image;
    if (source.startsWith('data:image/')) {
      final Uint8List? bytes = decode(source);
      image = bytes == null
          ? missing(context, '', null)
          : Image.memory(
              bytes,
              width: size('width'),
              height: size('height'),
              fit: BoxFit.contain,
              gaplessPlayback: true,
              excludeFromSemantics: true,
              errorBuilder: missing,
            );
    } else if (uri != null && (uri.isScheme('http') || uri.isScheme('https'))) {
      image = Image.network(
        source,
        width: size('width'),
        height: size('height'),
        fit: BoxFit.contain,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: missing,
      );
    } else {
      image = missing(context, '', null);
    }
    final RegExpMatch? percent =
        RegExp(r'^(\d+(?:\.\d+)?)%$').firstMatch((css['width'] ?? '').trim());
    if (percent != null) {
      image = FractionallySizedBox(
        widthFactor: (double.parse(percent.group(1)!) / 100).clamp(0.01, 1),
        child: image,
      );
    }
    return Semantics(
      image: true,
      label: alt.isEmpty ? zHtmlLabel(context, 'z.html.image') : alt,
      child: image,
    );
  }
}

/// Mention tenant lieu d'un contenu qui ne s'affiche pas.
class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.detail});

  final IconData icon;
  final String text;
  final String? detail;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    final String? detail = this.detail;
    return Container(
      padding: const EdgeInsetsDirectional.symmetric(
          horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.all(ZcrudTheme.of(context).radiusS),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 18, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              detail == null || detail.isEmpty ? text : '$text\n$detail',
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}
