// Gate : une seule bibliothèque Material dans le dépôt.
//
// `package:flutter/material.dart` et `package:material_ui/material_ui.dart`
// déclarent deux `Theme`, deux `Material` et deux `MaterialLocalizations` sans
// rapport entre eux. Un widget écrit contre l'ancienne ne lit pas le thème d'une
// application passée à la nouvelle : couleurs par défaut, ou exception « No
// Material widget found ». Rien ne le signale à la compilation. Même chose pour
// Cupertino.
//
// Périmètre : le Dart des paquets, de l'exemple, des outils et des copies
// tierces, tests compris (un test sous l'ancien `MaterialApp` éprouverait un
// montage qu'aucun hôte n'a).
//
// Usage : dart run scripts/ci/gate_material.dart [--root <dir>]
import 'dart:io';

final _ancien = RegExp(
  r'''^\s*(?:import|export)\s+['"]package:flutter/(?:material|cupertino)\.dart['"]''',
  multiLine: true,
);
final _nouveau = RegExp(
  r'''^\s*import\s+['"]package:material_ui/material_ui\.dart['"]''',
  multiLine: true,
);

const _racines = ['packages', 'example', 'tool', 'third_party'];
const _exclus = {'.dart_tool', 'build', '.git'};

void main(List<String> args) {
  final i = args.indexOf('--root');
  final root = i >= 0 ? args[i + 1] : '.';
  final violations = <String>[];
  var lus = 0;
  var migres = 0;

  void visiter(Directory d) {
    for (final e in d.listSync(followLinks: false)) {
      if (e is Directory) {
        final nom = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (!_exclus.contains(nom)) visiter(e);
      } else if (e is File && e.path.endsWith('.dart')) {
        lus++;
        final texte = e.readAsStringSync();
        if (_nouveau.hasMatch(texte)) migres++;
        for (final m in _ancien.allMatches(texte)) {
          final ligne = '\n'.allMatches(texte.substring(0, m.end)).length + 1;
          violations.add('${e.path}:$ligne  ${m[0]!.trim()}');
        }
      }
    }
  }

  for (final r in _racines) {
    final d = Directory('$root/$r');
    if (d.existsSync()) visiter(d);
  }

  if (migres == 0) {
    stderr.writeln('gate:material ÉCHEC — aucun import de `material_ui` parmi '
        '$lus fichiers : contrôle positif en échec.');
    exit(1);
  }
  if (violations.isNotEmpty) {
    stderr.writeln('gate:material VIOLATION — ancien Material ou Cupertino de '
        'Flutter (${violations.length}) :');
    for (final v in violations..sort()) {
      stderr.writeln('  - $v');
    }
    stderr.writeln('Importez `package:material_ui/material_ui.dart` ou '
        '`package:cupertino_ui/cupertino_ui.dart`.');
    exit(1);
  }
  stdout.writeln('gate:material OK — $lus fichiers lus, $migres sur '
      '`material_ui`, aucun sur l\'ancien Material.');
}
