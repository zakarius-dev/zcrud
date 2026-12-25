/// Voie d'édition d'un HTML : le document ouvert et les contrôleurs de
/// l'éditeur, créés une fois et jamais recréés à la reconstruction.
library;

// flutter_quill marque « expérimentale » toute son API de presse-papier, seule
// voie pour coller du HTML ; un changement chez lui rougit à la compilation.
// ignore_for_file: experimental_member_use

import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_quill/flutter_quill.dart';
import 'package:flutter_quill/internal.dart'
    show ClipboardServiceProvider;
import 'package:flutter_quill/quill_delta.dart';
import 'package:html/dom.dart' as dom;

import '../data/z_html_document.dart';
import '../data/z_html_dom.dart';

/// Contrôleurs d'un éditeur HTML et conversion de son contenu.
class ZHtmlEditorSession {
  /// Ouvre [html] ; [onChanged] signale chaque modification faite dans
  /// l'éditeur, jamais une ouverture.
  ZHtmlEditorSession({required String html, required this.onChanged}) {
    quill = _HtmlQuillController(
      document: _open(html),
      selection: const TextSelection.collapsed(offset: 0),
      config: QuillControllerConfig(
        clipboardConfig: QuillClipboardConfig(onClipboardPaste: paste),
      ),
    );
    _listen();
  }

  /// Signalé à chaque modification de contenu.
  final VoidCallback onChanged;

  /// Contrôleur de l'éditeur.
  late final QuillController quill;

  /// Foyer de saisie.
  final FocusNode focus = FocusNode();

  /// Défilement de la zone d'édition.
  final ScrollController scroll = ScrollController();

  late ZHtmlDocument _document;
  StreamSubscription<DocChange>? _changes;
  int _pasted = 0;

  Document _open(String html) {
    _document = ZHtmlDocument.parse(html);
    return Document.fromDelta(Delta.fromJson(_document.ops));
  }

  void _listen() {
    unawaited(_changes?.cancel());
    _changes = quill.document.changes.listen((_) => onChanged());
  }

  /// Contenu courant, en HTML.
  String get html => _document.write(_neutral(quill.document.toDelta()));

  static ZHtmlOps _neutral(Delta delta) => <Map<String, dynamic>>[
        for (final Object? op
            in jsonDecode(jsonEncode(delta.toJson())) as List<Object?>)
          op! as Map<String, dynamic>,
      ];

  /// Remplace le contenu par [html], sans le signaler comme une modification.
  void load(String html) {
    quill.document = _open(html);
    _listen();
  }

  /// Remplace le fragment [current], attendu à [offset].
  ///
  /// Sans effet si le fragment a disparu pendant son édition.
  void replaceFragment(int offset, ZHtmlFragment current, String html) {
    int? found;
    Map<String, dynamic>? attributes;
    int index = 0;
    for (final Operation op in quill.document.toDelta().toList()) {
      final Object? data = op.data;
      if (data is Map && data[kZHtmlFragmentKey] == current.data) {
        // Deux fragments identiques : celui de la position attendue l'emporte.
        if (found == null || index == offset) {
          found = index;
          attributes = op.attributes;
        }
      }
      index += op.length ?? 0;
    }
    if (found == null) return;
    final Delta change = Delta()
      ..retain(found)
      ..delete(1);
    if (html.trim().isNotEmpty) {
      change.insert(
        <String, dynamic>{
          kZHtmlFragmentKey: ZHtmlFragment(html, block: current.block).data,
        },
        attributes,
      );
    }
    quill.compose(change, quill.selection, ChangeSource.local);
  }

  /// Insère un bloc HTML à l'endroit du curseur, sur sa propre ligne.
  void insertBlock(String html) => _insertOps(<Map<String, dynamic>>[
        <String, dynamic>{
          'insert': <String, dynamic>{
            kZHtmlFragmentKey: ZHtmlFragment(html, block: true).data,
          },
        },
        <String, dynamic>{'insert': '\n'},
      ]);

  /// Insère un élément HTML dans le texte, à l'endroit du curseur.
  void insertInline(String html) {
    final TextSelection selection = quill.selection;
    final int end = quill.document.length - 1;
    final int start = selection.isValid ? selection.start.clamp(0, end) : end;
    final int length =
        selection.isValid ? selection.end.clamp(start, end) - start : 0;
    quill
      ..compose(
        Delta()
          ..retain(start)
          ..delete(length)
          ..insert(<String, dynamic>{
            kZHtmlFragmentKey: ZHtmlFragment(html, block: false).data,
          }),
        selection,
        ChangeSource.local,
      )
      ..updateSelection(
        TextSelection.collapsed(offset: start + 1),
        ChangeSource.local,
      );
  }

  /// Retire la mise en forme du texte sélectionné, y compris celle que
  /// l'éditeur conserve sans la présenter.
  void clearFormat() {
    final TextSelection selection = quill.selection;
    if (!selection.isValid) return;
    final Set<Attribute<dynamic>> formats = <Attribute<dynamic>>{
      for (final Style style in quill.getAllSelectionStyles())
        for (final Attribute<dynamic> a in style.attributes.values)
          if (a.scope != AttributeScope.ignore) a,
    };
    for (final Attribute<dynamic> a in formats) {
      quill.formatSelection(Attribute.clone(a, null));
    }
    final Delta change = Delta();
    int index = 0;
    int kept = 0;
    for (final Operation op in quill.document.toDelta().toList()) {
      final int length = op.length ?? 0;
      final int from = index.clamp(selection.start, selection.end);
      final int to = (index + length).clamp(selection.start, selection.end);
      final Object? wraps = op.attributes?[kZHtmlWrapKey];
      if (to > from && wraps is String) {
        change
          ..retain(from - kept)
          ..retain(to - from, <String, dynamic>{
            kZHtmlWrapKey: _withoutStyling(wraps),
          });
        kept = to;
      }
      index += length;
    }
    if (change.isNotEmpty) {
      quill.compose(change, selection, ChangeSource.local);
    }
  }

  /// Garde les éléments porteurs de sens, retire ceux de pure présentation.
  static String? _withoutStyling(String wraps) {
    final List<Object?> kept = <Object?>[
      for (final Object? w in jsonDecode(wraps) as List<Object?>)
        if (w is List && w.first != 'span' && w.first != 'font') w,
    ];
    return kept.isEmpty ? null : jsonEncode(kept);
  }

  /// Colle le presse-papier : le HTML d'une autre application entre par le
  /// même convertisseur qu'un contenu ouvert, tableaux compris.
  ///
  /// Rend `false` pour laisser l'éditeur coller du texte simple.
  Future<bool> paste() async {
    final ClipboardData? plain = await Clipboard.getData(Clipboard.kTextPlain);
    // Copié depuis un éditeur du même type : la mise en forme est connue.
    if (plain?.text != null && plain!.text == quill.pastePlainText) {
      final ZHtmlOps ops = _neutral(quill.pasteDelta);
      if (ops.isEmpty) return false;
      _insertOps(ops);
      return true;
    }
    String? html;
    try {
      html = await ClipboardServiceProvider.instance.getHtmlText();
    } on Object catch (_) {
      return false;
    }
    if (html == null || html.trim().isEmpty) return false;
    final ZHtmlOps ops = ZHtmlDocument.parse(
      zCleanPastedHtml(html),
      idSeed: 'p${++_pasted}-${identityHashCode(this)}-',
    ).ops;
    // La dernière fin de ligne est celle de la ligne qui reçoit le contenu.
    if (ops.length > 1 &&
        ops.last['insert'] == '\n' &&
        ops.every((Map<String, dynamic> op) =>
            identical(op, ops.last) ||
            op['insert'] is! String ||
            !(op['insert'] as String).contains('\n'))) {
      ops.removeLast();
    }
    _insertOps(ops);
    return true;
  }

  /// Insère [ops] à la place de la sélection.
  ///
  /// La ligne coupée garde son format, et les lignes neuves entrent dans ses
  /// conteneurs.
  void _insertOps(ZHtmlOps ops) {
    final TextSelection selection = quill.selection;
    final int last = quill.document.length - 1;
    final int start = selection.isValid ? selection.start.clamp(0, last) : last;
    final int end = selection.isValid ? selection.end.clamp(start, last) : last;
    final List<(Object, Map<String, dynamic>)> pieces = _pieces(ops);
    final (:Map<String, dynamic> host, :Map<String, dynamic> tail,
        :bool lineStart, :bool lineEnd) = _around(start, end);
    final Delta change = Delta()
      ..retain(start)
      ..delete(end - start);
    int inserted = 0;
    void add(Object insert, Map<String, dynamic> attributes) {
      change.insert(insert, attributes.isEmpty ? null : attributes);
      inserted += insert is String ? insert.length : 1;
    }

    // Vrai tant que le texte à gauche du curseur n'a pas sa fin de ligne.
    bool open = !lineStart;
    if (open &&
        zIsBlockFragment(pieces.first.$1) &&
        pieces.any((piece) => piece.$1 == '\n')) {
      add('\n', host);
      open = false;
    }
    // Attributs à donner à la fin de ligne déjà en place, au bout d'une ligne.
    Map<String, dynamic>? closing;
    for (int i = 0; i < pieces.length; i++) {
      final (Object insert, Map<String, dynamic> attributes) = pieces[i];
      if (insert != '\n') {
        add(insert, attributes);
        continue;
      }
      final bool fragment = i > 0 && zIsBlockFragment(pieces[i - 1].$1);
      final Map<String, dynamic> line =
          open ? host : zHtmlNested(attributes, host, fragment: fragment);
      open = false;
      if (i == pieces.length - 1 && lineEnd) {
        if (!fragment) {
          closing = line;
          continue;
        }
        // Après un bloc, une ligne ordinaire où continuer à écrire.
        if (!lineStart) {
          closing = zHtmlNested(<String, dynamic>{
            'direction': ?host['direction'],
          }, host);
        }
      }
      add('\n', line);
    }
    if (closing != null) {
      final Map<String, dynamic> format = <String, dynamic>{
        for (final String key in tail.keys)
          if (!closing.containsKey(key)) key: null,
        for (final MapEntry<String, dynamic> e in closing.entries)
          if (tail[e.key] != e.value) e.key: e.value,
      };
      if (format.isNotEmpty) change.retain(1, format);
    }
    quill
      ..compose(change, selection, ChangeSource.local)
      ..updateSelection(
        TextSelection.collapsed(offset: start + inserted),
        ChangeSource.local,
      );
  }

  /// [ops] où chaque fin de ligne est isolée.
  static List<(Object, Map<String, dynamic>)> _pieces(ZHtmlOps ops) =>
      <(Object, Map<String, dynamic>)>[
        for (final Map<String, dynamic> op in ops)
          if (op['insert'] case final String text)
            for (final RegExpMatch m in RegExp(r'\n|[^\n]+').allMatches(text))
              (m.group(0)!, _attributesOf(op['attributes']))
          else
            (op['insert'] as Object, _attributesOf(op['attributes'])),
      ];

  static Map<String, dynamic> _attributesOf(Object? attributes) =>
      <String, dynamic>{
        if (attributes case final Map<String, dynamic> map) ...map,
      };

  /// Attributs de la ligne qui porte [start] (`host`) et de celle qui porte
  /// [end] (`tail`), et position des deux bornes dans ces lignes.
  ({
    Map<String, dynamic> host,
    Map<String, dynamic> tail,
    bool lineStart,
    bool lineEnd,
  }) _around(int start, int end) {
    Map<String, dynamic>? host;
    bool lineStart = start == 0;
    int offset = 0;
    for (final Operation op in quill.document.toDelta().toList()) {
      final Object? data = op.data;
      if (data is String) {
        for (int i = data.indexOf('\n'); i >= 0; i = data.indexOf('\n', i + 1)) {
          final int at = offset + i;
          if (at == start - 1) lineStart = true;
          if (at >= start) host ??= _attributesOf(op.attributes);
          if (at >= end) {
            return (
              host: host!,
              tail: _attributesOf(op.attributes),
              lineStart: lineStart,
              lineEnd: at == end,
            );
          }
        }
      }
      offset += op.length ?? 0;
    }
    return (
      host: host ?? <String, dynamic>{},
      tail: <String, dynamic>{},
      lineStart: lineStart,
      lineEnd: false,
    );
  }

  /// Libère les contrôleurs.
  void dispose() {
    unawaited(_changes?.cancel());
    quill.dispose();
    focus.dispose();
    scroll.dispose();
  }
}

/// Contrôleur dont la saisie hérite aussi des éléments conservés autour du
/// texte voisin.
///
/// L'éditeur ne propage à la frappe que les attributs qu'il connaît : sans
/// cela, taper au milieu d'un `<span class="…">` le couperait en deux.
class _HtmlQuillController extends QuillController {
  // Une règle d'insertion personnalisée ferait l'affaire, mais flutter_quill
  // range ces règles dans un singleton partagé par tous les éditeurs de
  // l'application.
  _HtmlQuillController({
    required super.document,
    required super.selection,
    super.config,
  });

  @override
  void replaceText(
    int index,
    int len,
    Object? data,
    TextSelection? textSelection, {
    bool ignoreFocus = false,
    bool shouldNotifyListeners = true,
  }) {
    final Map<String, dynamic> inherited =
        data is String && data.isNotEmpty && !data.contains('\n')
            ? _inherited(index, len)
            : const <String, dynamic>{};
    super.replaceText(
      index,
      len,
      data,
      textSelection,
      ignoreFocus: ignoreFocus,
      shouldNotifyListeners: shouldNotifyListeners && inherited.isEmpty,
    );
    if (inherited.isEmpty) return;
    document.compose(
      Delta()
        ..retain(index)
        ..retain((data! as String).length, inherited),
      ChangeSource.local,
    );
    if (shouldNotifyListeners) notifyListeners();
  }

  Map<String, dynamic> _inherited(int index, int len) {
    // Le caractère remplacé, sinon le précédent ; en début de ligne, le
    // suivant ; sur une ligne vide, la fin de la ligne d'avant.
    Operation? before;
    Operation? at;
    bool lineStart = index == 0;
    bool lineEmpty = true;
    Operation? previousLine;
    int offset = 0;
    for (final Operation op in document.toDelta().toList()) {
      final int length = op.length ?? 0;
      final Object? data = op.data;
      if (index - 1 >= offset && index - 1 < offset + length) {
        before = op;
        lineStart = data is String && data[index - 1 - offset] == '\n';
      }
      if (index - 2 >= offset && index - 2 < offset + length) {
        previousLine = op;
      }
      if (index >= offset && index < offset + length) {
        at = op;
        lineEmpty = data is String && data[index - offset] == '\n';
        break;
      }
      offset += length;
    }
    final Operation? model = len > 0
        ? at
        : !lineStart
            ? before
            : lineEmpty
                ? previousLine
                : at;
    final Map<String, dynamic>? attributes = model?.attributes;
    if (model?.data is! String || attributes == null) {
      return const <String, dynamic>{};
    }
    final Object? wraps = attributes[kZHtmlWrapKey];
    final Object? kept = wraps is! String
        ? null
        : len == 0 && lineStart && lineEmpty
            ? _onlyStyling(wraps)
            : wraps;
    // Les attributs d'un lien ne valent que si la saisie est dans le lien.
    final bool inLink = len > 0 ||
        (!lineStart && at?.attributes?['link'] == attributes['link']);
    return <String, dynamic>{
      kZHtmlWrapKey: ?kept,
      if (inLink) kZHtmlLinkKey: ?attributes[kZHtmlLinkKey],
    };
  }

  static String? _onlyStyling(String wraps) {
    final List<Object?> kept = <Object?>[
      for (final Object? w in jsonDecode(wraps) as List<Object?>)
        if (w is List && (w.first == 'span' || w.first == 'font')) w,
    ];
    return kept.isEmpty ? null : jsonEncode(kept);
  }
}

/// Retire d'un HTML collé ce qui n'est pas du contenu : scripts, feuilles de
/// style, commentaires, gestionnaires d'événements, adresses `javascript:`.
String zCleanPastedHtml(String html) {
  final List<dom.Node> nodes = zParseHtml(html);
  if (!zWithinDepth(nodes)) return '';
  final dom.Element root = dom.Element.tag('div');
  for (final dom.Node node in nodes) {
    root.append(node..remove());
  }
  void clean(dom.Node node) {
    for (final dom.Node child in node.nodes.toList()) {
      if (child is dom.Comment ||
          (child is dom.Element &&
              kZHtmlInvisibleTags.contains(zTagOf(child)))) {
        child.remove();
        continue;
      }
      if (child is dom.Element) {
        child.attributes.removeWhere((Object name, String value) {
          final String key = name.toString().toLowerCase();
          if (key.startsWith('on')) return true;
          return (key.endsWith('href') || key == 'src' || key == 'action') &&
              RegExp(r'^[\s\x00-\x1f]*(javascript|vbscript)\s*:',
                      caseSensitive: false)
                  .hasMatch(value);
        });
        if (zTagOf(child) == 'br') child.attributes.clear();
      }
      clean(child);
    }
  }

  clean(root);
  return zSerializeHtml(root.nodes);
}
