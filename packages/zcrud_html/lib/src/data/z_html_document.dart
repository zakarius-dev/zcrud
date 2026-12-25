/// Conversion entre le HTML persisté et le contenu édité, sans perte.
///
/// Le contenu édité est une suite d'opérations neutres (`insert` et
/// `attributes`, format Delta). Trois mécanismes garantissent que rien ne se
/// perd :
/// - ce que l'éditeur sait présenter devient du texte mis en forme, et tout
///   attribut, style ou balise supplémentaire **voyage avec lui** ;
/// - ce qu'il ne sait pas présenter (tableau, image, vidéo…) devient un
///   **fragment** qui porte son HTML d'origine ;
/// - chaque bloc est régénéré puis comparé à l'original dès la lecture : s'il
///   diffère, il devient lui aussi un fragment.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'package:html/dom.dart' as dom;

import 'z_html_dom.dart';
import 'z_html_signature.dart';

/// Clé d'opération d'un fragment HTML conservé tel quel.
const String kZHtmlFragmentKey = 'zHtmlFragment';

/// Attribut de ligne : balise, attributs et conteneurs d'origine.
const String kZHtmlBlockKey = 'zHtmlBlock';

/// Attribut de texte : éléments d'origine que l'éditeur ne présente pas.
const String kZHtmlWrapKey = 'zHtmlWrap';

/// Attribut de texte : attributs d'un lien autres que son adresse.
const String kZHtmlLinkKey = 'zHtmlLink';

/// Retour à la ligne à l'intérieur d'un paragraphe.
const String kZHtmlSoftBreak = '\u2028';

/// Opérations neutres d'un contenu.
typedef ZHtmlOps = List<Map<String, dynamic>>;

/// Donnée d'un fragment : son HTML, et s'il se dispose en bloc.
class ZHtmlFragment {
  /// Construit un fragment.
  const ZHtmlFragment(this.html, {required this.block});

  /// Relit la donnée d'une opération ; `null` si elle n'en est pas une.
  static ZHtmlFragment? tryParse(Object? data) {
    if (data is! String) return null;
    try {
      final Object? decoded = jsonDecode(data);
      if (decoded is! Map || decoded['h'] is! String) return null;
      return ZHtmlFragment(decoded['h'] as String, block: decoded['b'] == true);
    } on FormatException {
      return null;
    }
  }

  /// HTML porté, réémis à l'identique.
  final String html;

  /// `true` si le fragment occupe sa propre ligne.
  final bool block;

  /// Donnée d'opération.
  String get data => jsonEncode(<String, Object>{'h': html, 'b': block});
}

/// Un HTML ouvert en édition : ses opérations initiales, et de quoi réécrire
/// un contenu modifié en ne touchant qu'à ce qui a changé.
class ZHtmlDocument {
  ZHtmlDocument._(this.source, this.ops, this._units);

  /// Ouvre [source]. [idSeed] distingue les identifiants internes de deux
  /// ouvertures dont les contenus seraient ensuite mêlés.
  factory ZHtmlDocument.parse(String source, {String idSeed = ''}) {
    if (source.trim().isEmpty) {
      return ZHtmlDocument._(source, _plainOps(), const <_Unit>[]);
    }
    try {
      final List<dom.Node> nodes = zParseHtml(source);
      if (zParsesFaithfully(source, nodes)) {
        final _Decoder decoder = _Decoder(idSeed)..top(nodes);
        if (decoder.lines.isEmpty) {
          return ZHtmlDocument._(source, _plainOps(), const <_Unit>[]);
        }
        return ZHtmlDocument._(source, _toOps(decoder.lines), decoder.units);
      }
    } on Object catch (_) {
      // Le contenu reste intact, en un seul fragment.
    }
    final List<_Line> whole = <_Line>[_fragmentLine(source, const <_Wrap>[])];
    return ZHtmlDocument._(
        source, _toOps(whole), <_Unit>[_Unit(whole, source)]);
  }

  /// HTML d'origine.
  final String source;

  /// Contenu à éditer.
  final ZHtmlOps ops;

  final List<_Unit> _units;

  /// Écrit [edited] en HTML.
  ///
  /// Un contenu inchangé rend [source] à l'identique ; un bloc inchangé rend
  /// son HTML d'origine. Un contenu vide rend une chaîne vide.
  String write(ZHtmlOps edited) {
    final List<_Line> lines = _toLines(edited);
    final List<String> keys = <String>[
      for (final _Line line in lines) line.key,
    ];
    final List<String> initial = <String>[
      for (final _Unit unit in _units) ...unit.keys,
    ];
    if (_units.isNotEmpty && _sameKeys(keys, initial)) return source;
    // Une seule ligne sans contenu : il ne reste rien, quel que soit le style
    // de la ligne.
    if (lines.length == 1 && lines.single.segments.isEmpty) return '';

    final _Encoder encoder = _Encoder(lines);
    int next = 0;
    int index = 0;
    while (index < lines.length) {
      _Unit? match;
      for (int u = next; u < _units.length; u++) {
        final _Unit unit = _units[u];
        if (unit.keys.first != keys[index]) continue;
        final int end = index + unit.keys.length;
        if (end > keys.length ||
            !_sameKeys(keys.sublist(index, end), unit.keys) ||
            _continues(lines, index, end)) {
          continue;
        }
        match = unit;
        next = u + 1;
        break;
      }
      if (match == null) {
        encoder.line(index++);
      } else {
        encoder.verbatim(match.html, bare: match.bare);
        index += match.keys.length;
      }
    }
    return encoder.finish();
  }

  /// Une ligne ajoutée au contact d'une liste ou d'un conteneur d'origine le
  /// prolonge : le réémettre tel quel le couperait en deux.
  static bool _continues(List<_Line> lines, int start, int end) {
    bool joins(int inside, int outside) {
      if (outside < 0 || outside >= lines.length) return false;
      final List<_Wrap> around = lines[inside].block.wraps;
      final List<_Wrap> beside = lines[outside].block.wraps;
      if (around.isNotEmpty &&
          beside.isNotEmpty &&
          around.first.id == beside.first.id) {
        return true;
      }
      if (!lines[inside].isList || !lines[outside].isList) return false;
      final List<_Wrap> a = lines[inside].block.lists;
      final List<_Wrap> b = lines[outside].block.lists;
      return a.isEmpty || b.isEmpty || a.first.id == b.first.id;
    }

    return joins(start, start - 1) || joins(end - 1, end);
  }

  static ZHtmlOps _plainOps() => <Map<String, dynamic>>[
        <String, dynamic>{'insert': '\n'},
      ];
}

bool _sameKeys(List<String> a, List<String> b) {
  if (a.length != b.length) return false;
  for (int i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

/// Bloc de premier niveau d'origine.
class _Unit {
  _Unit(List<_Line> lines, this.html, {this.bare = false})
      : keys = <String>[
          // Relues depuis les opérations : la clé ne dépend pas du découpage
          // du texte en morceaux.
          for (final _Line line in _toLines(_toOps(lines))) line.key,
        ];

  final List<String> keys;
  final String html;
  final bool bare;
}

class _Unrepresentable implements Exception {
  const _Unrepresentable();
}

/// Élément d'origine à rouvrir autour d'un contenu.
class _Wrap {
  const _Wrap(this.tag, this.attributes, this.id);

  static List<_Wrap> list(Object? json) => <_Wrap>[
        if (json is List)
          for (final Object? item in json)
            if (item is List && item.length == 3)
              _Wrap(
                '${item[0]}',
                _strings(item[1]),
                '${item[2]}',
              ),
      ];

  final String tag;
  final Map<String, String> attributes;
  final String id;

  List<Object> toJson() => <Object>[tag, attributes, id];
}

Map<String, String> _strings(Object? json) => <String, String>{
      if (json is Map)
        for (final MapEntry<Object?, Object?> e in json.entries)
          '${e.key}': '${e.value}',
    };

/// Origine d'une ligne.
class _Block {
  const _Block({
    this.tag,
    this.attributes = const <String, String>{},
    this.wraps = const <_Wrap>[],
    this.lists = const <_Wrap>[],
    this.paragraph,
    this.id = '',
  });

  factory _Block.parse(Object? data) {
    if (data is! String) return const _Block();
    try {
      final Object? json = jsonDecode(data);
      if (json is! Map) return const _Block();
      return _Block(
        tag: json['t'] as String?,
        attributes: _strings(json['a']),
        wraps: _Wrap.list(json['w']),
        lists: _Wrap.list(json['l']),
        paragraph: json['p'] == null ? null : _strings(json['p']),
        id: '${json['i'] ?? ''}',
      );
    } on Object catch (_) {
      return const _Block();
    }
  }

  /// Balise d'origine ; vide pour un texte sans paragraphe.
  final String? tag;
  final Map<String, String> attributes;
  final List<_Wrap> wraps;
  final List<_Wrap> lists;

  /// Attributs du paragraphe qu'un item de liste contenait.
  final Map<String, String>? paragraph;
  final String id;

  /// Donnée d'attribut ; `null` pour un paragraphe ordinaire.
  String? get data {
    final Map<String, Object> json = <String, Object>{
      if (tag != 'p') 't': ?tag,
      if (attributes.isNotEmpty) 'a': attributes,
      if (wraps.isNotEmpty) 'w': wraps,
      if (lists.isNotEmpty) 'l': lists,
      'p': ?paragraph,
      if (id.isNotEmpty) 'i': id,
    };
    return json.isEmpty
        ? null
        : jsonEncode(json, toEncodable: (Object? o) => (o! as _Wrap).toJson());
  }
}

class _Segment {
  const _Segment(this.insert, this.attributes);

  final Object insert;
  final Map<String, dynamic> attributes;
}

class _Line {
  _Line(this.segments, this.attributes);

  final List<_Segment> segments;
  final Map<String, dynamic> attributes;

  late final _Block block = _Block.parse(attributes[kZHtmlBlockKey]);

  bool get isList => attributes['list'] is String;

  late final String key = jsonEncode(<Object>[
    for (final _Segment s in segments)
      <Object>[s.insert, _sorted(s.attributes)],
    _sorted(attributes),
  ]);

  static List<Object?> _sorted(Map<String, dynamic> map) => <Object?>[
        for (final String k in map.keys.toList()..sort()) <Object?>[k, map[k]],
      ];
}

bool _sameAttributes(Map<String, dynamic> a, Map<String, dynamic> b) =>
    a.length == b.length &&
    a.entries.every((MapEntry<String, dynamic> e) => b[e.key] == e.value);

ZHtmlOps _toOps(List<_Line> lines) {
  final ZHtmlOps out = <Map<String, dynamic>>[];
  void add(Object insert, Map<String, dynamic> attributes) {
    out.add(<String, dynamic>{
      'insert': insert,
      if (attributes.isNotEmpty) 'attributes': attributes,
    });
  }

  for (final _Line line in lines) {
    for (final _Segment s in line.segments) {
      add(s.insert, s.attributes);
    }
    add('\n', line.attributes);
  }
  return out;
}

List<_Line> _toLines(ZHtmlOps ops) {
  final List<_Line> lines = <_Line>[];
  List<_Segment> current = <_Segment>[];
  void push(Object insert, Map<String, dynamic> attributes) {
    final _Segment? last = current.isEmpty ? null : current.last;
    if (insert is String &&
        last != null &&
        last.insert is String &&
        _sameAttributes(last.attributes, attributes)) {
      current.last = _Segment('${last.insert}$insert', attributes);
    } else {
      current.add(_Segment(insert, attributes));
    }
  }

  for (final Map<String, dynamic> op in ops) {
    final Object? insert = op['insert'];
    final Map<String, dynamic> attributes = <String, dynamic>{
      if (op['attributes'] case final Map<Object?, Object?> a)
        for (final MapEntry<Object?, Object?> e in a.entries)
          if (e.value != null) '${e.key}': e.value,
    };
    if (insert is String) {
      final List<String> parts = insert.split('\n');
      for (int i = 0; i < parts.length; i++) {
        if (parts[i].isNotEmpty) push(parts[i], attributes);
        if (i < parts.length - 1) {
          lines.add(_Line(current, attributes));
          current = <_Segment>[];
        }
      }
    } else if (insert != null) {
      push(insert, attributes);
    }
  }
  if (current.isNotEmpty) lines.add(_Line(current, <String, dynamic>{}));
  return lines;
}

_Line _fragmentLine(String html, List<_Wrap> wraps) {
  final String? block = _Block(wraps: wraps).data;
  return _Line(
    <_Segment>[
      _Segment(
        <String, dynamic>{
          kZHtmlFragmentKey: ZHtmlFragment(html, block: true).data,
        },
        const <String, dynamic>{},
      ),
    ],
    <String, dynamic>{kZHtmlBlockKey: ?block},
  );
}

/// Attributs d'une ligne [own] insérée dans les conteneurs de la ligne [host].
///
/// [fragment] : la ligne ne porte qu'un fragment de bloc.
Map<String, dynamic> zHtmlNested(
  Map<String, dynamic> own,
  Map<String, dynamic> host, {
  bool fragment = false,
}) {
  final List<_Wrap> around = _Block.parse(host[kZHtmlBlockKey]).wraps;
  if (around.isEmpty) return own;
  final _Block block = _Block.parse(own[kZHtmlBlockKey]);
  // Copiée de ce même conteneur : elle le porte déjà.
  if (block.wraps.isNotEmpty && block.wraps.first.id == around.first.id) {
    return own;
  }
  return <String, dynamic>{
    ...own,
    if (!fragment &&
        own['header'] == null &&
        own['list'] == null &&
        own['code-block'] == null &&
        around.any((_Wrap w) => w.tag == 'blockquote'))
      'blockquote': true,
    kZHtmlBlockKey: _Block(
      tag: block.tag,
      attributes: block.attributes,
      wraps: <_Wrap>[...around, ...block.wraps],
      lists: block.lists,
      paragraph: block.paragraph,
      id: block.id,
    ).data,
  };
}

/// `true` si l'insertion [data] est un fragment qui occupe sa propre ligne.
bool zIsBlockFragment(Object? data) =>
    data is Map &&
    (ZHtmlFragment.tryParse(data[kZHtmlFragmentKey])?.block ?? false);

// ───────────────────────────── HTML → contenu ─────────────────────────────

class _Inline {
  const _Inline({
    this.quill = const <String, dynamic>{},
    this.wraps = const <_Wrap>[],
    this.link,
    this.keepSpaces = false,
  });

  final Map<String, dynamic> quill;
  final List<_Wrap> wraps;
  final Map<String, String>? link;
  final bool keepSpaces;

  Map<String, dynamic> get attributes => <String, dynamic>{
        ...quill,
        if (wraps.isNotEmpty)
          kZHtmlWrapKey: jsonEncode(
            <Object>[for (final _Wrap w in wraps) w.toJson()],
          ),
        if (link != null && link!.isNotEmpty) kZHtmlLinkKey: jsonEncode(link),
      };
}

const Set<String> _headings = <String>{'h1', 'h2', 'h3', 'h4', 'h5', 'h6'};
const Set<String> _alignments = <String>{'left', 'center', 'right', 'justify'};
const int _indentStep = 25;

class _Decoder {
  _Decoder(this._seed);

  final String _seed;
  final List<_Unit> units = <_Unit>[];
  List<_Line> lines = <_Line>[];
  int _ids = 0;

  String _id() => '$_seed${_ids++}';

  void top(List<dom.Node> nodes) {
    _each(nodes, (List<dom.Node> part, {required bool bare}) {
      final List<_Line> outer = lines;
      lines = <_Line>[];
      if (bare) {
        _bareRun(part, const <_Wrap>[]);
      } else {
        _block(part.single as dom.Element, const <_Wrap>[]);
      }
      String html = zSerializeHtml(part);
      bool isBare = bare;
      // Garde d'ensemble : les conteneurs ne sont vérifiés qu'ici.
      if (lines.isNotEmpty && !_faithful(lines, part)) {
        html = zSerializeHtml(part);
        lines = <_Line>[_fragmentLine(html, const <_Wrap>[])];
        isBare = false;
      }
      if (lines.isNotEmpty) units.add(_Unit(lines, html, bare: isBare));
      lines = <_Line>[...outer, ...lines];
    });
  }

  /// Regroupe les nœuds en ligne contigus, et rend les blocs un à un.
  void _each(
    Iterable<dom.Node> nodes,
    void Function(List<dom.Node> part, {required bool bare}) visit,
  ) {
    final List<dom.Node> run = <dom.Node>[];
    void flush() {
      final bool blank =
          run.every((dom.Node n) => n is dom.Text && n.data.trim().isEmpty &&
              !n.data.contains('\u00A0'));
      if (!blank) visit(List<dom.Node>.of(run), bare: true);
      run.clear();
    }

    for (final dom.Node node in nodes) {
      if (zIsBlock(node)) {
        flush();
        visit(<dom.Node>[node], bare: false);
      } else {
        run.add(node);
      }
    }
    flush();
  }

  bool _faithful(List<_Line> candidate, Iterable<dom.Node> original) {
    final String written = (_Encoder(candidate)..all()).finish();
    return _sameKeys(
      zHtmlSignature(zParseHtml(written)),
      zHtmlSignature(original),
    );
  }

  /// Ajoute les lignes de [build] si elles restituent [e] ; sinon conserve [e]
  /// en fragment.
  void _checked(
    dom.Element e,
    List<_Wrap> wraps,
    List<_Line> Function(List<_Wrap> wraps) build,
  ) {
    try {
      final int ids = _ids;
      final List<_Line> alone = build(const <_Wrap>[]);
      if (_faithful(alone, <dom.Node>[e])) {
        if (wraps.isEmpty) {
          lines.addAll(alone);
        } else {
          _ids = ids;
          lines.addAll(build(wraps));
        }
        return;
      }
    } on _Unrepresentable {
      // Conservé ci-dessous.
    }
    lines.add(_fragmentLine(zSerializeHtml(<dom.Node>[e]), wraps));
  }

  void _block(dom.Element e, List<_Wrap> wraps) {
    final String tag = zTagOf(e);
    if (kZHtmlOpaqueBlockTags.contains(tag)) {
      lines.add(_fragmentLine(zSerializeHtml(<dom.Node>[e]), wraps));
    } else if (tag == 'ul' || tag == 'ol') {
      _checked(e, wraps, (List<_Wrap> w) => _list(e, w, const <_Wrap>[]));
    } else if (tag == 'pre') {
      _checked(e, wraps, (List<_Wrap> w) => _code(e, w));
    } else if (e.nodes.any(zIsBlock)) {
      final List<_Wrap> inner = <_Wrap>[
        ...wraps,
        _Wrap(tag, zAttributesOf(e), _id()),
      ];
      _each(e.nodes, (List<dom.Node> part, {required bool bare}) {
        if (bare) {
          _bareRun(part, inner);
        } else {
          _block(part.single as dom.Element, inner);
        }
      });
    } else {
      _checked(e, wraps, (List<_Wrap> w) => <_Line>[_leaf(e, tag, w)]);
    }
  }

  void _bareRun(List<dom.Node> nodes, List<_Wrap> wraps) {
    final List<ZHtmlRun<Object>> runs = _runs(nodes);
    if (runs.isEmpty) return;
    final Map<String, dynamic> attributes = <String, dynamic>{
      kZHtmlBlockKey: _Block(tag: '', wraps: wraps).data,
    };
    List<_Segment> current = <_Segment>[];
    for (final ZHtmlRun<Object> run in runs) {
      if (run.isBreak) {
        lines.add(_Line(current, attributes));
        current = <_Segment>[];
      } else {
        current.add(_segment(run));
      }
    }
    lines.add(_Line(current, attributes));
  }

  _Line _leaf(dom.Element e, String tag, List<_Wrap> wraps) {
    final Map<String, String> residue = zAttributesOf(e);
    final Map<String, dynamic> attributes = _blockFormat(residue);
    if (_headings.contains(tag)) {
      attributes['header'] = int.parse(tag.substring(1));
    } else if (tag == 'blockquote' ||
        wraps.any((_Wrap w) => w.tag == 'blockquote')) {
      attributes['blockquote'] = true;
    }
    final String? block =
        _Block(tag: tag, attributes: residue, wraps: wraps).data;
    return _Line(
      _segments(e.nodes),
      <String, dynamic>{...attributes, kZHtmlBlockKey: ?block},
    );
  }

  /// Retire de [residue] ce que l'éditeur présente, et le rend.
  Map<String, dynamic> _blockFormat(
    Map<String, String> residue, {
    bool indent = true,
  }) {
    final Map<String, dynamic> out = <String, dynamic>{};
    final Map<String, String> style = zParseStyle(residue['style']);
    final String align = (style['text-align'] ?? '').toLowerCase();
    if (_alignments.contains(align)) {
      out['align'] = align;
      style.remove('text-align');
    } else if (style['text-align'] == null) {
      final String legacy = (residue['align'] ?? '').toLowerCase();
      if (_alignments.contains(legacy)) {
        out['align'] = legacy;
        residue.remove('align');
      }
    }
    final double? margin = zCssPixels(style['margin-left']);
    if (indent &&
        margin != null &&
        margin > 0 &&
        margin % _indentStep == 0 &&
        margin <= _indentStep * 8) {
      out['indent'] = margin ~/ _indentStep;
      style.remove('margin-left');
    }
    if (residue['dir'] == 'rtl') {
      out['direction'] = 'rtl';
      residue.remove('dir');
    }
    if (style.isEmpty) {
      residue.remove('style');
    } else {
      residue['style'] = zWriteStyle(style);
    }
    return out;
  }

  List<_Line> _code(dom.Element e, List<_Wrap> wraps) {
    if (e.nodes.any((dom.Node n) => n is! dom.Text)) {
      throw const _Unrepresentable();
    }
    final String text = e.nodes.map((dom.Node n) => (n as dom.Text).data).join();
    final Map<String, dynamic> attributes = <String, dynamic>{
      'code-block': true,
      kZHtmlBlockKey: _Block(
        tag: 'pre',
        attributes: zAttributesOf(e),
        wraps: wraps,
        id: _id(),
      ).data,
    };
    return <_Line>[
      for (final String line in text.split('\n'))
        _Line(
          <_Segment>[
            if (line.isNotEmpty) _Segment(line, const <String, dynamic>{}),
          ],
          attributes,
        ),
    ];
  }

  List<_Line> _list(dom.Element list, List<_Wrap> wraps, List<_Wrap> outer) {
    final String tag = zTagOf(list);
    if (outer.length > 7) throw const _Unrepresentable();
    final List<_Wrap> chain = <_Wrap>[
      ...outer,
      _Wrap(tag, zAttributesOf(list), _id()),
    ];
    final List<_Line> out = <_Line>[];
    for (final dom.Node node in list.nodes) {
      if (node is dom.Text && node.data.trim().isEmpty) continue;
      if (node is! dom.Element) throw const _Unrepresentable();
      final String child = zTagOf(node);
      if ((child == 'ul' || child == 'ol') && out.isNotEmpty) {
        out.addAll(_list(node, wraps, chain));
      } else if (child == 'li') {
        out.addAll(_item(node, tag, wraps, chain));
      } else {
        throw const _Unrepresentable();
      }
    }
    if (out.isEmpty) throw const _Unrepresentable();
    return out;
  }

  List<_Line> _item(
    dom.Element item,
    String listTag,
    List<_Wrap> wraps,
    List<_Wrap> chain,
  ) {
    List<dom.Node>? content;
    Map<String, String>? paragraph;
    final List<dom.Element> nested = <dom.Element>[];
    _each(item.nodes, (List<dom.Node> part, {required bool bare}) {
      if (bare) {
        if (content != null || nested.isNotEmpty) {
          throw const _Unrepresentable();
        }
        content = part;
        return;
      }
      final dom.Element e = part.single as dom.Element;
      final String tag = zTagOf(e);
      if (tag == 'ul' || tag == 'ol') {
        nested.add(e);
      } else if (tag == 'p' &&
          content == null &&
          nested.isEmpty &&
          !e.nodes.any(zIsBlock)) {
        content = e.nodes;
        paragraph = zAttributesOf(e);
      } else {
        throw const _Unrepresentable();
      }
    });
    if (content == null && nested.isNotEmpty) throw const _Unrepresentable();
    final Map<String, String> residue = zAttributesOf(item);
    final Map<String, dynamic> format = _blockFormat(residue, indent: false);
    return <_Line>[
      _Line(
        _segments(content ?? const <dom.Node>[]),
        <String, dynamic>{
          ...format,
          'list': listTag == 'ol' ? 'ordered' : 'bullet',
          if (chain.length > 1) 'indent': chain.length - 1,
          kZHtmlBlockKey: _Block(
            tag: 'li',
            attributes: residue,
            wraps: wraps,
            lists: chain,
            paragraph: paragraph,
          ).data,
        },
      ),
      for (final dom.Element list in nested) ..._list(list, wraps, chain),
    ];
  }

  List<_Segment> _segments(Iterable<dom.Node> nodes) {
    final List<ZHtmlRun<Object>> runs = _runs(nodes);
    if (runs.isNotEmpty && runs.last.isBreak) runs.removeLast();
    return <_Segment>[
      for (final ZHtmlRun<Object> run in runs)
        if (run.isBreak)
          _Segment(kZHtmlSoftBreak, (run.data as _Inline).attributes)
        else
          _segment(run),
    ];
  }

  _Segment _segment(ZHtmlRun<Object> run) {
    final Object data = run.data;
    if (data is _Segment) return data;
    if (run.text!.contains('\n')) throw const _Unrepresentable();
    return _Segment(run.text!, (data as _Inline).attributes);
  }

  List<ZHtmlRun<Object>> _runs(Iterable<dom.Node> nodes) {
    final List<ZHtmlRun<Object>> runs = <ZHtmlRun<Object>>[];
    for (final dom.Node node in nodes) {
      _inline(node, const _Inline(), runs);
    }
    return zCollapseSpaces(runs);
  }

  void _inline(dom.Node node, _Inline style, List<ZHtmlRun<Object>> runs) {
    if (node is dom.Text) {
      runs.add(ZHtmlRun<Object>(node.data, style,
          keepSpaces: style.keepSpaces));
      return;
    }
    if (zIsOpaqueInline(node)) {
      runs.add(ZHtmlRun<Object>(
        null,
        _Segment(
          <String, dynamic>{
            kZHtmlFragmentKey:
                ZHtmlFragment(zSerializeHtml(<dom.Node>[node]), block: false)
                    .data,
          },
          style.attributes,
        ),
      ));
      return;
    }
    if (node is! dom.Element) return;
    if (zTagOf(node) == 'br') {
      runs.add(ZHtmlRun<Object>.lineBreak(style));
      return;
    }
    final _Inline inner = _enter(node, style);
    for (final dom.Node child in node.nodes) {
      _inline(child, inner, runs);
    }
  }

  _Inline _enter(dom.Element e, _Inline outer) {
    final String tag = zTagOf(e);
    final Map<String, dynamic> quill = Map<String, dynamic>.of(outer.quill);
    final Map<String, String> residue = zAttributesOf(e);
    final Map<String, String> style = zParseStyle(residue.remove('style'));
    final Map<String, String> kept = <String, String>{};
    // La balise à rouvrir si quelque chose reste à porter ; `null` si elle est
    // elle-même à conserver quoi qu'il arrive.
    String wrapTag = 'span';
    bool always = false;
    switch (tag) {
      case 'b' || 'strong':
        quill['bold'] = true;
      case 'i' || 'em':
        quill['italic'] = true;
      case 'u' || 'ins':
        quill['underline'] = true;
      case 's' || 'strike' || 'del':
        quill['strike'] = true;
      case 'sub' || 'sup' when !quill.containsKey('script'):
        quill['script'] = tag == 'sub' ? 'sub' : 'super';
      case 'code':
        quill['code'] = true;
      case 'span':
        break;
      case 'font':
        wrapTag = 'font';
        final int? color = zCssColorToArgb(residue['color']);
        if (color != null) {
          quill['color'] = _quillColor(color);
          residue.remove('color');
        }
        final String? face = residue.remove('face');
        if (face != null) quill['font'] = face.trim();
      case 'a' when residue.containsKey('href'):
        quill['link'] = residue.remove('href');
        wrapTag = 'a';
      default:
        wrapTag = tag;
        always = true;
    }
    style.forEach((String property, String value) {
      final String v = value.toLowerCase();
      switch (property) {
        case 'color' || 'background-color' when zCssColorToArgb(v) != null:
          quill[property == 'color' ? 'color' : 'background'] =
              _quillColor(zCssColorToArgb(v)!);
        case 'font-size' when zCssPixels(v) != null:
          quill['size'] = zNumber(zCssPixels(v)!);
        case 'font-family':
          quill['font'] = value;
        case 'font-weight' when v == 'bold' || v == '700':
          quill['bold'] = true;
        case 'font-weight'
            when (v == 'normal' || v == '400') && quill['bold'] == true:
          quill.remove('bold');
        case 'font-style' when v == 'italic':
          quill['italic'] = true;
        case 'font-style' when v == 'normal' && quill['italic'] == true:
          quill.remove('italic');
        case 'text-decoration' || 'text-decoration-line' when v == 'underline':
          quill['underline'] = true;
        case 'text-decoration' || 'text-decoration-line'
            when v == 'line-through':
          quill['strike'] = true;
        default:
          kept[property] = value;
      }
    });
    if (kept.isNotEmpty) residue['style'] = zWriteStyle(kept);
    final String? space = style['white-space'];
    final bool wrap = wrapTag != 'a' || tag != 'a' || always;
    return _Inline(
      quill: quill,
      wraps: wrap && (always || residue.isNotEmpty)
          ? <_Wrap>[...outer.wraps, _Wrap(wrapTag, residue, _id())]
          : outer.wraps,
      link: wrap ? outer.link : residue,
      keepSpaces: space == null
          ? outer.keepSpaces
          : space.startsWith('pre') || space == 'break-spaces',
    );
  }
}

String _quillColor(int argb) => (argb >> 24) & 0xFF == 0xFF
    ? '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}'
    : '#${argb.toRadixString(16).padLeft(8, '0')}';

/// Couleur CSS d'une couleur de l'éditeur (`#RRGGBB` ou `#AARRGGBB`).
String _cssColor(String value) {
  final RegExpMatch? m =
      RegExp(r'^#([0-9a-fA-F]{8})$').firstMatch(value.trim());
  if (m != null) return zArgbToCss(int.parse(m.group(1)!, radix: 16));
  final int? argb = zCssColorToArgb(value);
  return argb == null ? value : zArgbToCss(argb);
}

// ───────────────────────────── contenu → HTML ─────────────────────────────

class _Encoder {
  _Encoder(this._lines);

  final List<_Line> _lines;
  final StringBuffer _out = StringBuffer();
  final List<_Wrap> _open = <_Wrap>[];
  final List<_Wrap> _lists = <_Wrap>[];
  bool _afterBare = false;
  _Line? _code;

  void all() {
    for (int i = 0; i < _lines.length; i++) {
      line(i);
    }
  }

  String finish() {
    _closeCode();
    _closeLists(0);
    _closeWraps(0);
    return _out.toString();
  }

  /// Réémet un bloc d'origine de premier niveau.
  void verbatim(String html, {required bool bare}) {
    _closeCode();
    _closeLists(0);
    _closeWraps(0);
    if (bare && _afterBare) _out.write('<br>');
    _out.write(html);
    _afterBare = bare;
  }

  void line(int index) {
    final _Line line = _lines[index];
    final Map<String, dynamic> a = line.attributes;
    final List<_Wrap> wraps = _wrapsOf(index);
    if (a['code-block'] != true ||
        (_code != null && _code!.block.id != line.block.id &&
            line.block.id.isNotEmpty)) {
      _closeCode();
    }
    if (!line.isList) _closeLists(0);
    int common = 0;
    while (common < _open.length &&
        common < wraps.length &&
        _open[common].id == wraps[common].id) {
      common++;
    }
    if (common < _open.length || common < wraps.length) {
      _closeCode();
      _closeLists(0);
      _closeWraps(common);
      for (final _Wrap w in wraps.skip(common)) {
        _out.write(zOpenTag(w.tag, w.attributes));
        _open.add(w);
      }
      _afterBare = false;
    }

    if (line.isList) {
      _item(line);
      return;
    }
    if (a['code-block'] == true) {
      _codeLine(line);
      return;
    }
    _paragraph(line);
  }

  /// Écrit une ligne de code. Un `<pre>` ne peut pas contenir un fragment de
  /// bloc : il se ferme avant lui et se rouvre après, s'il reste du texte.
  void _codeLine(_Line line) {
    _afterBare = false;
    String pending = '';
    bool wrote = false;
    void flush({required bool last}) {
      if (pending.isEmpty && (wrote || !last)) return;
      if (_code == null) {
        _out.write(zOpenTag('pre', line.block.attributes));
        // L'analyseur avale le premier saut de ligne d'un `<pre>`.
        if (pending.isEmpty) _out.write('\n');
      } else {
        _out.write('\n');
      }
      _out.write(pending);
      _code = line;
      pending = '';
      wrote = true;
    }

    for (final _Segment s in line.segments) {
      final ZHtmlFragment? fragment = _fragmentOf(s);
      if (fragment != null && fragment.block) {
        flush(last: false);
        _closeCode();
        _out.write(fragment.html);
        wrote = true;
      } else {
        pending += fragment != null
            ? _inline(<_Segment>[s])
            : (s.insert is String ? zEscapeText(s.insert as String) : '');
      }
    }
    flush(last: true);
  }

  List<_Wrap> _wrapsOf(int index) {
    final _Line line = _lines[index];
    List<_Wrap> wraps = line.block.wraps;
    if (line.attributes[kZHtmlBlockKey] == null &&
        index > 0 &&
        index < _lines.length - 1) {
      // Une ligne nouvelle entre deux lignes d'un même conteneur y entre.
      final List<_Wrap> before = _lines[index - 1].block.wraps;
      final List<_Wrap> after = _lines[index + 1].block.wraps;
      int common = 0;
      while (common < math.min(before.length, after.length) &&
          before[common].id == after[common].id) {
        common++;
      }
      wraps = before.sublist(0, common);
    }
    final bool quoted = line.attributes['blockquote'] == true;
    final bool single = line.segments.length == 1 &&
        _fragmentOf(line.segments.single)?.block == true;
    return quoted || single || line.isList || line.block.tag == ''
        ? wraps
        : wraps.where((_Wrap w) => w.tag != 'blockquote').toList();
  }

  void _paragraph(_Line line) {
    final Map<String, dynamic> a = line.attributes;
    final _Block block = line.block;
    final Map<String, String> attributes =
        _blockAttributes(block.attributes, a, indent: true);
    final Object? header = a['header'];
    final String? original = block.tag;
    final bool wrapped =
        _open.any((_Wrap w) => w.tag == 'blockquote');
    String tag;
    if (header is int && header >= 1 && header <= 6) {
      tag = 'h$header';
    } else if (a['blockquote'] == true && !wrapped) {
      tag = 'blockquote';
    } else if (original == null ||
        _headings.contains(original) ||
        original == 'blockquote' ||
        original == 'pre' ||
        original == 'li') {
      tag = 'p';
    } else {
      tag = original;
    }
    if (tag.isEmpty && attributes.isNotEmpty) tag = 'p';

    // Un fragment de bloc ne peut pas vivre dans un paragraphe : le texte
    // écrit à côté de lui devient un paragraphe voisin.
    List<_Segment> pending = <_Segment>[];
    bool wrote = false;
    void flush({required bool last}) {
      if (pending.isEmpty && (wrote || !last)) return;
      if (tag.isEmpty) {
        if (_afterBare) _out.write('<br>');
        _out.write(_inline(pending));
      } else {
        _out.write(zOpenTag(tag, attributes));
        _out.write(_filled(pending));
        _out.write('</$tag>');
      }
      _afterBare = tag.isEmpty;
      pending = <_Segment>[];
      wrote = true;
    }

    for (final _Segment s in line.segments) {
      final ZHtmlFragment? fragment = _fragmentOf(s);
      if (fragment != null && fragment.block) {
        flush(last: false);
        _out.write(fragment.html);
        _afterBare = false;
        wrote = true;
      } else {
        pending.add(s);
      }
    }
    flush(last: true);
  }

  Map<String, String> _blockAttributes(
    Map<String, String> origin,
    Map<String, dynamic> a, {
    required bool indent,
  }) {
    final Map<String, String> out = Map<String, String>.of(origin);
    final Map<String, String> style = zParseStyle(out['style']);
    if (a['align'] case final String align) style['text-align'] = align;
    if (a['indent'] case final int level when indent && level > 0) {
      style['margin-left'] = '${level * _indentStep}px';
    }
    if (style.isNotEmpty) out['style'] = zWriteStyle(style);
    if (a['direction'] == 'rtl') out['dir'] = 'rtl';
    return out;
  }

  void _item(_Line line) {
    final Map<String, dynamic> a = line.attributes;
    final _Block block = line.block;
    final int level = a['indent'] is int ? math.max(0, a['indent'] as int) : 0;
    final String tag = a['list'] == 'ordered' ? 'ol' : 'ul';
    final bool known =
        block.lists.length == level + 1 && block.lists.last.tag == tag;
    _Wrap wanted(int i) {
      if (known) return block.lists[i];
      if (i < level && i < _lists.length) return _lists[i];
      return _Wrap(tag, const <String, String>{}, '');
    }

    bool compatible(_Wrap open, _Wrap want) =>
        open.tag == want.tag &&
        (open.id == want.id || open.id.isEmpty || want.id.isEmpty);

    int common = 0;
    while (common <= level &&
        common < _lists.length &&
        compatible(_lists[common], wanted(common))) {
      common++;
    }
    _closeLists(common);
    if (common == level + 1) _out.write('</li>');
    for (int i = common; i <= level; i++) {
      final _Wrap w = wanted(i);
      _out.write(zOpenTag(w.tag, w.attributes));
      _lists.add(w);
      if (i < level) _out.write('<li>');
    }
    _out.write(zOpenTag(
        'li', _blockAttributes(block.attributes, a, indent: false)));
    final Map<String, String>? paragraph = block.paragraph;
    if (paragraph != null) _out.write(zOpenTag('p', paragraph));
    _out.write(_filled(line.segments));
    if (paragraph != null) _out.write('</p>');
    _afterBare = false;
  }

  void _closeLists(int keep) {
    while (_lists.length > keep) {
      _out.write('</li></${_lists.removeLast().tag}>');
    }
  }

  void _closeWraps(int keep) {
    while (_open.length > keep) {
      _out.write('</${_open.removeLast().tag}>');
      _afterBare = false;
    }
  }

  void _closeCode() {
    if (_code != null) _out.write('</pre>');
    _code = null;
  }

  /// Contenu d'un bloc : jamais vide, et terminé de sorte que son dernier
  /// retour à la ligne reste visible.
  String _filled(List<_Segment> segments) {
    final String html = _inline(segments);
    if (segments.isEmpty) return '<br>';
    final Object last = segments.last.insert;
    return last is String && last.endsWith(kZHtmlSoftBreak)
        ? '$html<br>'
        : html;
  }

  String _inline(List<_Segment> segments) {
    final StringBuffer out = StringBuffer();
    final List<_Wrap> open = <_Wrap>[];
    void close(int keep) {
      while (open.length > keep) {
        out.write('</${open.removeLast().tag}>');
      }
    }

    // Une espace est repliée par un navigateur au début, à la fin et après une
    // autre espace : seule une espace insécable s'y voit.
    bool afterSpace = true;
    for (int i = 0; i < segments.length; i++) {
      final _Segment s = segments[i];
      final List<_Wrap> wraps = _wrapsIn(s.attributes[kZHtmlWrapKey]);
      int common = 0;
      while (common < open.length &&
          common < wraps.length &&
          open[common].id == wraps[common].id) {
        common++;
      }
      close(common);
      for (final _Wrap w in wraps.skip(common)) {
        out.write(zOpenTag(w.tag, w.attributes));
        open.add(w);
      }
      final Object insert = s.insert;
      String body;
      if (insert is String) {
        final bool pre = wraps.any((_Wrap w) => (zParseStyle(
                    w.attributes['style'])['white-space'] ??
                '')
            .startsWith(RegExp('pre|break-spaces')));
        String text = insert;
        if (!pre) {
          final StringBuffer spaced = StringBuffer();
          for (int c = 0; c < text.length; c++) {
            final String char = text[c];
            if (char == ' ') {
              final bool atEnd =
                  (c == text.length - 1 && i == segments.length - 1) ||
                      (c < text.length - 1 && text[c + 1] == kZHtmlSoftBreak);
              spaced.write(afterSpace || atEnd ? '\u00A0' : ' ');
              afterSpace = !(afterSpace || atEnd);
            } else {
              spaced.write(char);
              afterSpace = char == kZHtmlSoftBreak;
            }
          }
          text = spaced.toString();
        } else {
          afterSpace = false;
        }
        body = zEscapeText(text).replaceAll(kZHtmlSoftBreak, '<br>');
      } else {
        body = _fragmentOf(s)?.html ?? '';
        afterSpace = false;
      }
      out.write(_formatted(body, s.attributes));
    }
    close(0);
    return out.toString();
  }

  static List<_Wrap> _wrapsIn(Object? data) {
    if (data is! String) return const <_Wrap>[];
    try {
      return _Wrap.list(jsonDecode(data));
    } on FormatException {
      return const <_Wrap>[];
    }
  }

  static String _formatted(String body, Map<String, dynamic> a) {
    String html = body;
    void wrap(String tag, [Map<String, String> attributes = const {}]) {
      html = '${zOpenTag(tag, attributes)}$html</$tag>';
    }

    if (a['code'] == true) wrap('code');
    if (a['script'] == 'sub') wrap('sub');
    if (a['script'] == 'super') wrap('sup');
    if (a['strike'] == true) wrap('s');
    if (a['underline'] == true) wrap('u');
    if (a['italic'] == true) wrap('i');
    if (a['bold'] == true) wrap('b');
    final Map<String, String> style = <String, String>{
      if (a['color'] case final String c) 'color': _cssColor(c),
      if (a['background'] case final String c) 'background-color': _cssColor(c),
      if (a['size'] case final Object s
          when double.tryParse('$s') != null)
        'font-size': '${zNumber(double.parse('$s'))}px',
      if (a['font'] case final String f) 'font-family': f,
    };
    if (style.isNotEmpty) {
      wrap('span', <String, String>{'style': zWriteStyle(style)});
    }
    if (a['link'] case final String href) {
      Map<String, String> others = const <String, String>{};
      if (a[kZHtmlLinkKey] case final String data) {
        try {
          others = _strings(jsonDecode(data));
        } on FormatException {
          others = const <String, String>{};
        }
      }
      wrap('a', <String, String>{'href': href, ...others});
    }
    return html;
  }

  static ZHtmlFragment? _fragmentOf(_Segment s) {
    final Object insert = s.insert;
    return insert is Map
        ? ZHtmlFragment.tryParse(insert[kZHtmlFragmentKey])
        : null;
  }
}

/// Déclarations CSS portées par une donnée [kZHtmlWrapKey], la plus proche du
/// texte l'emportant.
Map<String, String> zWrapStyles(String data) => <String, String>{
      for (final _Wrap w in _Encoder._wrapsIn(data))
        ...zParseStyle(w.attributes['style']),
    };
