/// Empreinte de contenu d'un HTML : ce qu'un lecteur y voit et tout ce que
/// l'auteur y a attaché, indépendamment de la manière dont c'est écrit.
///
/// Deux écritures équivalentes (`<strong>` et `<b>`, `#f00` et `red`,
/// `text-align` et `align`) ont la même empreinte ; perdre une classe, un
/// style, une balise, un tableau ou un mot la change. Elle sert de garde au
/// convertisseur de l'éditeur, dont elle ne partage PAS la logique : une
/// omission du convertisseur ne peut donc pas s'y répéter.
library;

import 'package:html/dom.dart' as dom;

import 'z_html_dom.dart';

/// Empreinte de [nodes].
List<String> zHtmlSignature(Iterable<dom.Node> nodes) {
  final _Signature signature = _Signature();
  signature.container(nodes, const <String>[], root: true);
  return signature.out;
}

class _Style {
  const _Style(this.css, this.features, {this.keepSpaces = false});

  final Map<String, String> css;
  final List<String> features;
  final bool keepSpaces;

  String get key {
    final List<String> parts = <String>[
      for (final MapEntry<String, String> e in css.entries)
        '${e.key}=${e.value}',
    ]..sort();
    return '{${parts.join('|')}}${features.join('+')}'
        '${keepSpaces ? '!espaces' : ''}';
  }
}

class _Signature {
  final List<String> out = <String>[];
  int _blocks = 0;
  int _items = 0;
  int _runs = 0;
  int _spans = 0;

  void container(
    Iterable<dom.Node> nodes,
    List<String> path, {
    bool root = false,
    String? item,
  }) {
    final int before = out.length;
    final List<dom.Node> run = <dom.Node>[];
    void flush() {
      if (run.isEmpty) return;
      _run(run, <String>[...path, ?item], bare: item == null, empty: false);
      run.clear();
    }

    for (final dom.Node node in nodes) {
      if (!zIsBlock(node)) {
        run.add(node);
        continue;
      }
      flush();
      _block(node as dom.Element, path, item);
    }
    flush();
    if (!root && out.length == before) {
      out.add('${<String>[...path, ?item].join('/')} vide');
    }
  }

  void _block(dom.Element e, List<String> path, String? item) {
    final String tag = zTagOf(e);
    if (kZHtmlOpaqueBlockTags.contains(tag)) {
      out.add('${<String>[...path, ?item].join('/')} '
          '${zSerializeHtml(<dom.Node>[e])}');
      return;
    }
    if (tag == 'li') {
      // Une sous-liste se rattache à l'item ou directement à la liste : les
      // deux écritures se valent, seule compte la profondeur.
      container(e.nodes, path, item: 'li${_items++}${_attributes(e)}');
      return;
    }
    if (tag == 'ul' || tag == 'ol') {
      container(
          e.nodes, <String>[...path, '$tag${_blocks++}${_attributes(e)}']);
      return;
    }
    final List<String> inner = <String>[
      ...path,
      ?item,
      '$tag${_blocks++}${_attributes(e)}',
    ];
    if (tag == 'pre') {
      out.add('${inner.join('/')} ${zSerializeHtml(e.nodes)}');
      return;
    }
    if (e.nodes.any(zIsBlock)) {
      container(e.nodes, inner);
    } else {
      _run(e.nodes, inner, bare: false, empty: true);
    }
  }

  String _attributes(dom.Element e) {
    final Map<String, String> found = <String, String>{};
    zAttributesOf(e).forEach((String name, String value) {
      if (name == 'style') {
        zParseStyle(value).forEach((String p, String v) {
          found['css:$p'] = v.replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
        });
      } else if (name == 'align') {
        found.putIfAbsent('css:text-align', () => value.toLowerCase());
      } else {
        found['@$name'] = value;
      }
    });
    if (found.isEmpty) return '';
    final List<String> parts = <String>[
      for (final MapEntry<String, String> a in found.entries)
        '${a.key}=${a.value}',
    ]..sort();
    return '[${parts.join('|')}]';
  }

  void _run(
    Iterable<dom.Node> nodes,
    List<String> path, {
    required bool bare,
    required bool empty,
  }) {
    final List<ZHtmlRun<String>> runs = <ZHtmlRun<String>>[];
    for (final dom.Node node in nodes) {
      _inline(node, const _Style(<String, String>{}, <String>[]), runs);
    }
    final List<ZHtmlRun<String>> collapsed = zCollapseSpaces(runs);
    // Le dernier retour à la ligne d'un paragraphe n'a pas d'effet.
    if (!bare && collapsed.isNotEmpty && collapsed.last.isBreak) {
      collapsed.removeLast();
    }
    if (collapsed.isEmpty) {
      if (empty) out.add('${path.join('/')} vide');
      return;
    }
    final StringBuffer line =
        StringBuffer(path.join('/') + (bare ? '/~${_runs++}' : ''));
    String? last;
    for (final ZHtmlRun<String> run in collapsed) {
      if (run.isBreak) {
        // Le style d'un retour à la ligne n'est pas visible.
        line.write('\n');
        continue;
      }
      if (run.data != last || run.text == null) line.write(' ${run.data}:');
      last = run.text == null ? null : run.data;
      line.write(run.text ?? '');
    }
    out.add(line.toString());
  }

  void _inline(dom.Node node, _Style style, List<ZHtmlRun<String>> runs) {
    if (node is dom.Text) {
      runs.add(ZHtmlRun<String>(node.data, style.key,
          keepSpaces: style.keepSpaces));
      return;
    }
    if (zIsOpaqueInline(node)) {
      runs.add(ZHtmlRun<String>(
          null, '${style.key}${zSerializeHtml(<dom.Node>[node])}'));
      return;
    }
    if (node is! dom.Element) return;
    final String tag = zTagOf(node);
    if (tag == 'br') {
      if (node.attributes.isNotEmpty) {
        runs.add(ZHtmlRun<String>(null, zSerializeHtml(<dom.Node>[node])));
      }
      runs.add(ZHtmlRun<String>.lineBreak(style.key));
      return;
    }
    final _Style inner = _enter(node, tag, style);
    for (final dom.Node child in node.nodes) {
      _inline(child, inner, runs);
    }
  }

  _Style _enter(dom.Element e, String tag, _Style outer) {
    final Map<String, String> css = Map<String, String>.of(outer.css);
    final List<String> own = <String>[];
    void decorate(String line) {
      final Set<String> lines = <String>{
        ...(css['line'] ?? '').split(',').where((String s) => s.isNotEmpty),
        line,
      };
      css['line'] = (lines.toList()..sort()).join(',');
    }

    void set(String property, String raw) {
      final String value = raw.replaceAll(RegExp(r'\s+'), ' ').toLowerCase();
      switch (property) {
        case 'color' || 'background-color':
          final int? argb = zCssColorToArgb(value);
          css[property] = argb == null ? value : zArgbToCss(argb);
        case 'font-weight':
          final bool normal = value == 'normal' || value == '400';
          if (value == 'bold' || value == '700') {
            css[property] = 'bold';
          } else if (normal && css[property] == 'bold') {
            css.remove(property);
          } else {
            css[property] = value;
          }
        case 'font-style':
          if (value == 'normal' && css[property] == 'italic') {
            css.remove(property);
          } else {
            css[property] = value;
          }
        case 'font-size':
          final double? px = zCssPixels(value);
          css[property] =
              px != null ? zNumber(px) : '${css[property] ?? ''}>$value';
        case 'font-family':
          css[property] = raw.trim();
        case 'text-decoration' || 'text-decoration-line'
            when value == 'underline' || value == 'line-through':
          decorate(value);
        default:
          own.add('css:$property=$value');
      }
    }

    switch (tag) {
      case 'b' || 'strong':
        css['font-weight'] = 'bold';
      case 'i' || 'em':
        css['font-style'] = 'italic';
      case 'u' || 'ins':
        decorate('underline');
      case 's' || 'strike' || 'del':
        decorate('line-through');
      case 'sub' || 'sup':
        css['script'] = '${css['script'] ?? ''}$tag';
      case 'code':
        css['code'] = '1';
      case 'span' || 'font':
        break;
      default:
        own.add('<$tag>');
    }
    zAttributesOf(e).forEach((String name, String value) {
      if (name == 'style') {
        zParseStyle(value).forEach(set);
      } else if (tag == 'font' && name == 'color') {
        set('color', value);
      } else if (tag == 'font' && name == 'face') {
        set('font-family', value);
      } else {
        own.add('${tag == 'font' ? '<font>' : ''}@$name=$value');
      }
    });
    own.sort();
    final bool isLink = tag == 'a' && e.attributes.containsKey('href');
    final String? space = zParseStyle(e.attributes['style'])['white-space'];
    return _Style(
      css,
      own.isEmpty
          ? outer.features
          // Un lien coupé en deux morceaux contigus reste le même lien ; tout
          // autre élément porteur d'attributs garde son identité.
          : (<String>[
              ...outer.features,
              '${isLink ? 'a' : _spans++}(${own.join('|')})',
            ]..sort()),
      keepSpaces: space == null
          ? outer.keepSpaces
          : space.startsWith('pre') || space == 'break-spaces',
    );
  }
}
