/// Lecture, écriture et classement du HTML manipulé par `zcrud_html`.
///
/// La sérialisation est propre au paquet : elle échappe TOUT texte, y compris
/// celui de `<style>` ou `<script>` placés dans un contenu étranger (`<svg>`,
/// `<math>`), et les chevrons des valeurs d'attribut. Un texte inerte à la
/// lecture le reste donc après écriture.
library;

import 'package:html/dom.dart' as dom;
import 'package:html/parser.dart' as html_parser;

/// Espace de noms des éléments HTML ordinaires.
const String kZHtmlNamespace = 'http://www.w3.org/1999/xhtml';

/// Profondeur au-delà de laquelle un document n'est plus parcouru.
const int kZHtmlMaxDepth = 120;

const Set<String> _voidTags = <String>{
  'area', 'base', 'br', 'col', 'embed', 'hr', 'img', 'input', 'link', //
  'meta', 'param', 'source', 'track', 'wbr',
};

/// Éléments HTML dont le contenu est du texte brut, jamais décodé.
const Set<String> _rawTextTags = <String>{
  'script', 'style', 'xmp', 'iframe', 'noembed', 'noframes', 'plaintext', //
};

/// Éléments qui se disposent en bloc.
const Set<String> kZHtmlBlockTags = <String>{
  'address', 'article', 'aside', 'blockquote', 'center', 'div', 'dl', //
  'fieldset', 'figure', 'footer', 'form', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6',
  'header', 'hr', 'li', 'main', 'nav', 'ol', 'p', 'pre', 'section', 'table',
  'ul', 'details', 'dir', 'menu', 'hgroup', 'script', 'style', 'link', 'meta',
  'title', 'base', 'template', 'noscript', 'frameset', 'search',
};

/// Blocs conservés tels quels : ils portent une structure que le texte riche
/// n'exprime pas.
const Set<String> kZHtmlOpaqueBlockTags = <String>{
  'table', 'dl', 'fieldset', 'figure', 'form', 'hr', 'details', 'dir', //
  'menu', 'script', 'style', 'link', 'meta', 'title', 'base', 'template',
  'noscript', 'frameset',
};

const Set<String> _opaqueInlineTags = <String>{
  'img', 'picture', 'iframe', 'video', 'audio', 'object', 'embed', 'svg', //
  'math', 'canvas', 'input', 'button', 'select', 'textarea', 'map', 'meter',
  'progress', 'output', 'datalist', 'ruby', 'applet', 'param', 'source',
  'track', 'area', 'wbr', 'xmp', 'noembed', 'noframes', 'plaintext',
  'marquee', 'keygen', 'label',
};

/// Éléments sans rendu visuel.
const Set<String> kZHtmlInvisibleTags = <String>{
  'script', 'style', 'link', 'meta', 'title', 'base', 'template', 'head', //
};

/// Nom de balise en minuscules ; vide pour un nœud sans nom.
String zTagOf(dom.Element e) => (e.localName ?? '').toLowerCase();

bool _isForeign(dom.Element e) =>
    e.namespaceUri != null && e.namespaceUri != kZHtmlNamespace;

/// Lit [source] en une liste de nœuds de premier niveau.
List<dom.Node> zParseHtml(String source) =>
    html_parser.parseFragment(source).nodes.toList(growable: false);

/// `true` si [source] se lit sans rien perdre : l'analyseur ignore certaines
/// balises (document complet, cellule hors tableau), et leur disparition ne
/// doit pas passer inaperçue.
bool zParsesFaithfully(String source, List<dom.Node> nodes) {
  final Map<String, int> inSource = <String, int>{};
  final String bare =
      source.replaceAll(RegExp(r'<!--.*?-->', dotAll: true), '');
  if (RegExp(r'<!doctype', caseSensitive: false).hasMatch(bare)) return false;
  for (final RegExpMatch m
      in RegExp(r'<([a-zA-Z][a-zA-Z0-9:-]*)').allMatches(bare)) {
    final String tag = m.group(1)!.toLowerCase();
    inSource[tag] = (inSource[tag] ?? 0) + 1;
  }
  final Map<String, int> inTree = <String, int>{};
  final List<(dom.Node, int)> stack = <(dom.Node, int)>[
    for (final dom.Node n in nodes) (n, 1),
  ];
  while (stack.isNotEmpty) {
    final (dom.Node node, int depth) = stack.removeLast();
    if (depth > kZHtmlMaxDepth) return false;
    if (node is dom.Element) {
      final String tag = zTagOf(node);
      inTree[tag] = (inTree[tag] ?? 0) + 1;
    }
    for (final dom.Node child in node.nodes) {
      stack.add((child, depth + 1));
    }
  }
  return inSource.entries.every(
    (MapEntry<String, int> e) => (inTree[e.key] ?? 0) >= e.value,
  );
}

/// Échappe un texte.
String zEscapeText(String text) => text
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('\u00A0', '&nbsp;');

/// Échappe une valeur d'attribut entre guillemets doubles.
String zEscapeAttribute(String value) =>
    zEscapeText(value).replaceAll('"', '&quot;');

/// Écrit une balise ouvrante.
String zOpenTag(String tag, Map<String, String> attributes) {
  final StringBuffer out = StringBuffer('<$tag');
  attributes.forEach((String name, String value) {
    out.write(' $name="${zEscapeAttribute(value)}"');
  });
  out.write('>');
  return out.toString();
}

/// Attributs d'un élément, sous leur nom écrit.
Map<String, String> zAttributesOf(dom.Element e) => <String, String>{
      for (final MapEntry<Object, String> a in e.attributes.entries)
        a.key.toString(): a.value,
    };

/// Écrit [nodes] en HTML.
String zSerializeHtml(Iterable<dom.Node> nodes) {
  final StringBuffer out = StringBuffer();
  for (final dom.Node node in nodes) {
    _write(node, out);
  }
  return out.toString();
}

void _write(dom.Node node, StringBuffer out) {
  if (node is dom.Text) {
    final dom.Node? parent = node.parentNode;
    // Le texte brut n'existe que pour un élément HTML : dans un contenu
    // étranger, le même texte serait relu comme du balisage.
    final bool raw = parent is dom.Element &&
        !_isForeign(parent) &&
        _rawTextTags.contains(zTagOf(parent));
    out.write(raw ? node.data : zEscapeText(node.data));
    return;
  }
  if (node is dom.Comment) {
    out.write('<!--${node.data}-->');
    return;
  }
  if (node is! dom.Element) {
    for (final dom.Node child in node.nodes) {
      _write(child, out);
    }
    return;
  }
  final String tag = node.localName ?? 'span';
  out.write(zOpenTag(tag, zAttributesOf(node)));
  if (!_isForeign(node) && _voidTags.contains(tag)) return;
  // L'analyseur avale le premier saut de ligne de ces éléments.
  if ((tag == 'pre' || tag == 'textarea') &&
      node.nodes.isNotEmpty &&
      node.nodes.first is dom.Text &&
      (node.nodes.first as dom.Text).data.startsWith('\n')) {
    out.write('\n');
  }
  for (final dom.Node child in node.nodes) {
    _write(child, out);
  }
  out.write('</$tag>');
}

/// `true` si [nodes] reste sous la profondeur que le paquet parcourt.
bool zWithinDepth(Iterable<dom.Node> nodes) {
  final List<(dom.Node, int)> stack = <(dom.Node, int)>[
    for (final dom.Node n in nodes) (n, 1),
  ];
  while (stack.isNotEmpty) {
    final (dom.Node node, int depth) = stack.removeLast();
    if (depth > kZHtmlMaxDepth) return false;
    for (final dom.Node child in node.nodes) {
      stack.add((child, depth + 1));
    }
  }
  return true;
}

/// Lignes propres à [table], sans celles d'un tableau imbriqué.
List<dom.Element> zTableRows(dom.Element table) => <dom.Element>[
      for (final dom.Element part in table.children)
        if (zTagOf(part) == 'tr')
          part
        else if (const <String>{'thead', 'tbody', 'tfoot'}
            .contains(zTagOf(part)))
          for (final dom.Element row in part.children)
            if (zTagOf(row) == 'tr') row,
    ];

/// Cellules d'une ligne de tableau.
List<dom.Element> zRowCells(dom.Element row) => <dom.Element>[
      for (final dom.Element cell in row.children)
        if (zTagOf(cell) == 'td' || zTagOf(cell) == 'th') cell,
    ];

/// `true` si [node] contient, à une profondeur quelconque, un bloc.
bool zHasBlockDescendant(dom.Node node) => node.nodes.any(
      (dom.Node n) =>
          n is dom.Element &&
          !zIsOpaqueInline(n) &&
          (kZHtmlBlockTags.contains(zTagOf(n)) || zHasBlockDescendant(n)),
    );

/// `true` si [node] se dispose en bloc, lui-même ou par ce qu'il contient.
bool zIsBlock(dom.Node node) =>
    node is dom.Element &&
    !zIsOpaqueInline(node) &&
    (kZHtmlBlockTags.contains(zTagOf(node)) || zHasBlockDescendant(node));

/// `true` si [node] est un élément en ligne à conserver tel quel : média,
/// contrôle, contenu étranger, commentaire, ou élément vide porteur
/// d'attributs (ancre, icône de police).
bool zIsOpaqueInline(dom.Node node) {
  if (node is dom.Comment) return true;
  if (node is! dom.Element) return false;
  final String tag = zTagOf(node);
  if (_isForeign(node) || _opaqueInlineTags.contains(tag)) return true;
  if (tag == 'br' || kZHtmlBlockTags.contains(tag)) return false;
  return node.attributes.isNotEmpty && !_hasContent(node);
}

bool _hasContent(dom.Node node) => node.nodes.any((dom.Node n) {
      if (n is dom.Text) return n.data.isNotEmpty;
      if (n is! dom.Element) return true;
      return zTagOf(n) == 'br' ||
          kZHtmlBlockTags.contains(zTagOf(n)) ||
          zIsOpaqueInline(n) ||
          _hasContent(n);
    });

/// Lit les déclarations d'un attribut `style`, dans l'ordre.
Map<String, String> zParseStyle(String? style) {
  final Map<String, String> out = <String, String>{};
  if (style == null) return out;
  final StringBuffer current = StringBuffer();
  int depth = 0;
  String? quote;
  void flush() {
    final String declaration = current.toString();
    current.clear();
    final int colon = declaration.indexOf(':');
    if (colon <= 0) return;
    final String name = declaration.substring(0, colon).trim();
    final String value = declaration.substring(colon + 1).trim();
    if (name.isEmpty || value.isEmpty) return;
    final String key = name.startsWith('--') ? name : name.toLowerCase();
    // Une redéclaration l'emporte aussi par sa position.
    out.remove(key);
    out[key] = value;
  }

  for (int i = 0; i < style.length; i++) {
    final String c = style[i];
    if (quote != null) {
      if (c == quote) quote = null;
    } else if (c == '"' || c == "'") {
      quote = c;
    } else if (c == '(') {
      depth++;
    } else if (c == ')') {
      if (depth > 0) depth--;
    } else if (c == ';' && depth == 0) {
      flush();
      continue;
    }
    current.write(c);
  }
  flush();
  return out;
}

/// Écrit des déclarations en valeur d'attribut `style`.
String zWriteStyle(Map<String, String> declarations) => declarations.entries
    .map((MapEntry<String, String> e) => '${e.key}: ${e.value};')
    .join(' ');

const Map<String, int> _namedColors = <String, int>{
  'black': 0x000000, 'silver': 0xC0C0C0, 'gray': 0x808080, //
  'grey': 0x808080, 'white': 0xFFFFFF, 'maroon': 0x800000,
  'red': 0xFF0000, 'purple': 0x800080, 'fuchsia': 0xFF00FF,
  'magenta': 0xFF00FF, 'green': 0x008000, 'lime': 0x00FF00,
  'olive': 0x808000, 'yellow': 0xFFFF00, 'navy': 0x000080,
  'blue': 0x0000FF, 'teal': 0x008080, 'aqua': 0x00FFFF,
  'cyan': 0x00FFFF, 'orange': 0xFFA500, 'pink': 0xFFC0CB,
  'brown': 0xA52A2A, 'gold': 0xFFD700, 'indigo': 0x4B0082,
  'violet': 0xEE82EE, 'darkblue': 0x00008B, 'darkgreen': 0x006400,
  'darkred': 0x8B0000, 'darkorange': 0xFF8C00, 'lightgray': 0xD3D3D3,
  'lightgrey': 0xD3D3D3, 'lightblue': 0xADD8E6, 'lightgreen': 0x90EE90,
  'lightyellow': 0xFFFFE0, 'darkgray': 0xA9A9A9, 'darkgrey': 0xA9A9A9,
};

/// Valeur ARGB d'une couleur CSS ; `null` si elle dépend du contexte ou n'est
/// pas reconnue.
int? zCssColorToArgb(String? value) {
  if (value == null) return null;
  final String v = value.trim().toLowerCase();
  final int? named = _namedColors[v];
  if (named != null) return 0xFF000000 | named;
  if (v.startsWith('#')) {
    String hex = v.substring(1);
    if (!RegExp(r'^[0-9a-f]+$').hasMatch(hex)) return null;
    if (hex.length == 3 || hex.length == 4) {
      hex = hex.split('').map((String c) => '$c$c').join();
    }
    if (hex.length == 6) return 0xFF000000 | int.parse(hex, radix: 16);
    if (hex.length != 8) return null;
    final int rgba = int.parse(hex, radix: 16);
    return ((rgba & 0xFF) << 24) | (rgba >> 8);
  }
  final RegExpMatch? m =
      RegExp(r'^rgba?\(\s*(\d{1,3})\s*[, ]\s*(\d{1,3})\s*[, ]\s*(\d{1,3})\s*'
              r'(?:[,/]\s*(\d*\.?\d+)\s*)?\)$')
          .firstMatch(v);
  if (m == null) return null;
  final List<int> rgb = <int>[
    for (int i = 1; i <= 3; i++) int.parse(m.group(i)!).clamp(0, 255),
  ];
  final double alpha = double.tryParse(m.group(4) ?? '1') ?? 1;
  return ((alpha.clamp(0, 1) * 255).round() << 24) |
      (rgb[0] << 16) |
      (rgb[1] << 8) |
      rgb[2];
}

/// Écrit une valeur ARGB en couleur CSS.
String zArgbToCss(int argb) {
  final int alpha = (argb >> 24) & 0xFF;
  if (alpha == 0xFF) {
    return '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';
  }
  final String a =
      (alpha / 255).toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');
  return 'rgba(${(argb >> 16) & 0xFF}, ${(argb >> 8) & 0xFF}, '
      '${argb & 0xFF}, $a)';
}

/// Taille en pixels d'une valeur `font-size` ; `null` pour toute autre unité.
double? zCssPixels(String? value) {
  final RegExpMatch? m =
      RegExp(r'^(\d+(?:\.\d+)?)px$').firstMatch((value ?? '').trim());
  return m == null ? null : double.parse(m.group(1)!);
}

/// Écrit un nombre sans décimale superflue.
String zNumber(double value) => value == value.roundToDouble()
    ? value.toInt().toString()
    : value.toString();

/// Morceau de texte d'un paragraphe : [text] est `null` pour un objet, `'\n'`
/// pour un retour à la ligne forcé.
class ZHtmlRun<T> {
  /// Construit un morceau portant [data].
  ZHtmlRun(this.text, this.data, {this.keepSpaces = false})
      : isBreak = false;

  /// Construit un retour à la ligne forcé.
  ZHtmlRun.lineBreak(this.data)
      : text = '\n',
        keepSpaces = false,
        isBreak = true;

  /// Texte, ou `null` pour un objet.
  String? text;

  /// Donnée associée au morceau.
  final T data;

  /// `true` si les espaces sont significatifs.
  final bool keepSpaces;

  /// `true` pour un retour à la ligne forcé.
  final bool isBreak;
}

/// Replie les espaces de [runs] comme le fait un navigateur, et retire les
/// morceaux devenus vides.
List<ZHtmlRun<T>> zCollapseSpaces<T>(List<ZHtmlRun<T>> runs) {
  bool afterSpace = true;
  ZHtmlRun<T>? trailing;
  void trimTrailing() {
    final ZHtmlRun<T>? last = trailing;
    if (last != null && last.text!.endsWith(' ')) {
      last.text = last.text!.substring(0, last.text!.length - 1);
    }
    trailing = null;
  }

  for (final ZHtmlRun<T> run in runs) {
    final String? text = run.text;
    if (text == null) {
      afterSpace = false;
      trailing = null;
    } else if (run.isBreak) {
      trimTrailing();
      afterSpace = true;
    } else if (run.keepSpaces) {
      if (text.isNotEmpty) {
        afterSpace = false;
        trailing = null;
      }
    } else {
      String folded = text.replaceAll(RegExp(r'[ \t\r\n\f]+'), ' ');
      if (afterSpace && folded.startsWith(' ')) folded = folded.substring(1);
      run.text = folded;
      if (folded.isNotEmpty) {
        afterSpace = folded.endsWith(' ');
        trailing = run;
      }
    }
  }
  trimTrailing();
  return runs
      .where((ZHtmlRun<T> r) => r.text == null || r.text!.isNotEmpty)
      .toList();
}
