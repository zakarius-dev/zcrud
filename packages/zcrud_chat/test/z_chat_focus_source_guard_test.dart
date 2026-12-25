// Garde de source — dans les paquets du chat, un geste de toucher passe par la
// cible clavier (`ZChatFocusTarget`). Sinon la commande est hors d'atteinte du
// clavier : ni Tab, ni Entrée, ni Espace.
//
// La règle est lexicale : le `GestureDetector` est écrit DANS l'appel
// `ZChatFocusTarget(...)`, une cible n'en porte qu'un (un second ne serait pas
// atteignable), et un appui long exige son équivalent `onSecondaryActivate`.
// Les autres widgets de toucher (`InkWell`, reconnaisseurs…) sont refusés.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'support/z_chat_sources.dart';

/// Une exception nominative : un geste de [file] dont le `onTap` s'écrit
/// [onTap], [count] fois.
class _Exception {
  const _Exception(this.file, this.onTap, this.count);

  final String file;
  final String onTap;
  final int count;
}

/// Les gestes laissés hors de la cible, et pourquoi.
const List<_Exception> _exceptions = <_Exception>[
  // Voiles « toucher à côté » d'un menu ouvert : ils couvrent l'écran et ne
  // sont pas une commande — au clavier, Échap ferme le même menu.
  _Exception('z_chat_artifact_bar.dart', '_close', 1),
  _Exception('z_chat_composer_model_selector.dart', '_close', 1),
  // Le menu d'ajout et le menu d'effort.
  _Exception('z_chat_composer_band.dart', '_close', 2),
  _Exception('z_chat_conversation_tile.dart', '_close', 1),
  // La ligne d'une conversation reste touchable sur toute sa surface, actions
  // comprises ; sa cible clavier est la zone de texte qu'elle contient.
  _Exception(
    'z_chat_conversation_tile.dart',
    'onTap==null?null:()=>onTap!(conversation)',
    1,
  ),
];

/// Racine du dépôt — le dossier qui porte `melos.yaml`.
Directory _repoRoot() {
  Directory dir = Directory(packageRoot().absolute.path);
  for (int i = 0; i < 8; i++) {
    if (File('${dir.path}/melos.yaml').existsSync()) return dir;
    dir = dir.parent;
  }
  fail('racine du dépôt (melos.yaml) introuvable');
}

/// Les sources des paquets du chat, dé-commentées.
Map<String, String> _chatSources() {
  final Directory packages = Directory('${_repoRoot().path}/packages');
  final Map<String, String> out = <String, String>{};
  for (final FileSystemEntity pkg in packages.listSync()) {
    final String name = pkg.uri.pathSegments.where((String s) => s.isNotEmpty)
        .last;
    if (pkg is! Directory || !name.startsWith('zcrud_chat')) continue;
    final Directory lib = Directory('${pkg.path}/lib');
    if (!lib.existsSync()) continue;
    for (final FileSystemEntity f in lib.listSync(recursive: true)) {
      if (f is! File || !f.path.endsWith('.dart')) continue;
      out[f.path] = _blankStrings(stripped(f).join('\n'));
    }
  }
  return out;
}

/// Vide le contenu des littéraux de chaîne : une parenthèse écrite dans un
/// texte ne compte pas.
String _blankStrings(String code) {
  final StringBuffer out = StringBuffer();
  String? quote;
  for (int i = 0; i < code.length; i++) {
    final String c = code[i];
    if (quote == null) {
      out.write(c);
      if (c == "'" || c == '"') quote = c;
    } else if (c == r'\') {
      i++;
    } else if (c == quote || c == '\n') {
      out.write(c);
      quote = null;
    }
  }
  return out.toString();
}

/// Un appel de constructeur : sa portée et ses arguments nommés de premier
/// niveau.
class _Call {
  _Call(this.start, this.end, this.args);

  final int start;
  final int end;
  final Map<String, String> args;

  bool holds(_Call other) => other.start > start && other.end < end;
}

List<_Call> _calls(String code, String name) {
  final List<_Call> out = <_Call>[];
  final RegExp head = RegExp('(?<![A-Za-z0-9_\$])$name\\(');
  for (final RegExpMatch m in head.allMatches(code)) {
    int depth = 1;
    int i = m.end;
    final List<int> cuts = <int>[m.end - 1];
    while (i < code.length && depth > 0) {
      final String c = code[i];
      if (c == '(' || c == '[' || c == '{') depth++;
      if (c == ')' || c == ']' || c == '}') depth--;
      if (c == ',' && depth == 1) cuts.add(i);
      i++;
    }
    cuts.add(i - 1);
    final Map<String, String> args = <String, String>{};
    for (int k = 0; k + 1 < cuts.length; k++) {
      final String arg = code.substring(cuts[k] + 1, cuts[k + 1]).trim();
      final RegExpMatch? named = RegExp(r'^(\w+)\s*:').firstMatch(arg);
      if (named == null) continue;
      args[named.group(1)!] = arg
          .substring(named.end)
          .replaceAll(RegExp(r'\s+'), '');
    }
    out.add(_Call(m.start, i, args));
  }
  return out;
}

/// Les familles de rappels qui font d'un geste une commande.
const List<String> _taps = <String>[
  'onTap',
  'onDoubleTap',
  'onLongPress',
  'onSecondaryTap',
];

bool _isTouch(String name) => _taps.any(name.startsWith);

const List<String> _refused = <String>[
  'InkWell',
  'InkResponse',
  'RawGestureDetector',
  'TapGestureRecognizer',
  'LongPressGestureRecognizer',
];

/// Les écarts d'un jeu de sources : gestes hors de la cible, exceptions
/// comprises.
List<String> _violations(
  Map<String, String> sources, {
  List<_Exception> exceptions = _exceptions,
}) {
  final List<String> out = <String>[];
  final Map<_Exception, int> used = <_Exception, int>{};
  for (final MapEntry<String, String> e in sources.entries) {
    final String path = e.key.replaceAll(r'\', '/');
    final String file = path.split('/').last;
    final String code = e.value;
    int line(int offset) => '\n'.allMatches(code.substring(0, offset)).length + 1;

    for (final String widget in _refused) {
      for (final _Call c in _calls(code, widget)) {
        out.add('$file:${line(c.start)} : `$widget` refusé');
      }
    }

    final List<_Call> targets = _calls(code, 'ZChatFocusTarget');
    final Map<_Call, int> held = <_Call, int>{};
    for (final _Call g in _calls(code, 'GestureDetector')) {
      if (!g.args.keys.any(_isTouch)) continue;
      final List<_Call> around = targets
          .where((_Call t) => t.holds(g))
          .toList();
      if (around.isEmpty) {
        final _Exception? allowed = exceptions
            .where((_Exception x) =>
                x.file == file && x.onTap == g.args['onTap'])
            .firstOrNull;
        if (allowed == null) {
          out.add('$file:${line(g.start)} : `GestureDetector` hors de '
              '`ZChatFocusTarget`');
          continue;
        }
        used[allowed] = (used[allowed] ?? 0) + 1;
        continue;
      }
      // La plus proche des cibles qui l'entourent.
      final _Call target = around.reduce(
        (_Call a, _Call b) => a.start > b.start ? a : b,
      );
      held[target] = (held[target] ?? 0) + 1;
      if (held[target]! > 1) {
        out.add('$file:${line(g.start)} : second geste sous la même cible');
      }
      if (g.args.keys.any((String k) => k.startsWith('onLongPress')) &&
          !target.args.containsKey('onSecondaryActivate')) {
        out.add('$file:${line(g.start)} : appui long sans équivalent clavier');
      }
    }
  }
  for (final _Exception x in exceptions) {
    final int found = used[x] ?? 0;
    if (found != x.count) {
      out.add('exception périmée : ${x.file} `${x.onTap}` attendu ${x.count} '
          'fois, trouvé $found');
    }
  }
  return out;
}

void main() {
  test('tout geste de toucher du chat passe par la cible clavier', () {
    final Map<String, String> sources = _chatSources();
    expect(
      sources.keys.where((String p) => p.contains('zcrud_chat_material')),
      isNotEmpty,
      reason: 'les paquets satellites du chat sont lus aussi',
    );
    int targeted = 0;
    for (final String code in sources.values) {
      final List<_Call> targets = _calls(code, 'ZChatFocusTarget');
      targeted += _calls(code, 'GestureDetector')
          .where((_Call g) => targets.any((_Call t) => t.holds(g)))
          .length;
    }
    expect(targeted, greaterThan(25), reason: 'garde non vacante');
    expect(_violations(sources), isEmpty);
  });

  group('la garde voit ce qu\'elle refuse', () {
    Map<String, String> one(String code) => <String, String>{
      '/x/lib/a.dart': _blankStrings(code),
    };

    test('geste nu, `InkWell`', () {
      expect(
        _violations(
          one('Widget b() => GestureDetector(onTap: run, child: c);\n'
              'Widget d() => InkWell(onTap: run);'),
          exceptions: const <_Exception>[],
        ),
        hasLength(2),
      );
    });

    test('second geste sous une cible, appui long sans équivalent', () {
      expect(
        _violations(
          one('''
Widget b() => ZChatFocusTarget(
  onActivate: run,
  child: Row(children: [
    GestureDetector(onTap: run, onLongPress: hold, child: const Text(')')),
    GestureDetector(onTap: other, child: c),
  ]),
);'''),
          exceptions: const <_Exception>[],
        ),
        hasLength(2),
      );
    });

    test('geste sous la cible ; voile listé ; exception périmée', () {
      const String barrier =
          'Widget v() => GestureDetector(onTap: _close, child: c);\n'
          'Widget b() => ZChatFocusTarget(\n'
          '  onActivate: run,\n'
          '  child: GestureDetector(onTap: run, child: c),\n'
          ');';
      expect(
        _violations(
          one(barrier),
          exceptions: const <_Exception>[_Exception('a.dart', '_close', 1)],
        ),
        isEmpty,
      );
      expect(
        _violations(
          one(barrier),
          exceptions: const <_Exception>[_Exception('a.dart', '_close', 2)],
        ),
        hasLength(1),
      );
    });
  });
}
