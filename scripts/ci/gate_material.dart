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
// Deux règles gardent aussi les couches pures. Leurs tests interdisent
// `package:flutter/`, motif que `material_ui` ne porte pas :
//   - `packages/*/lib/src/domain/` n'importe ni `material_ui` ni `cupertino_ui` ;
//   - un paquet dont le `lib/` les importe les déclare dans `dependencies:`. Le
//     workspace partage sa résolution : l'import non déclaré compilerait ici.
//
// Usage : dart run scripts/ci/gate_material.dart [--root <dir>]
import 'dart:io';

import 'package:yaml/yaml.dart';

final _ancien = RegExp(
  r'''^\s*(?:import|export)\s+['"]package:flutter/(?:material|cupertino)\.dart['"]''',
  multiLine: true,
);
final _nouveau = RegExp(
  r'''^\s*import\s+['"]package:material_ui/material_ui\.dart['"]''',
  multiLine: true,
);

final _import = RegExp(
  r'''^\s*(?:import|export)\s+['"]package:(material_ui|cupertino_ui)/''',
  multiLine: true,
);
final _lib = RegExp(r'(?:^|/)packages/([^/]+)/lib/(src/domain/)?');

const _racines = ['packages', 'example', 'tool', 'third_party'];
const _exclus = {'.dart_tool', 'build', '.git'};

void main(List<String> args) {
  final i = args.indexOf('--root');
  final root = i >= 0 ? args[i + 1] : '.';
  final violations = <String>[];
  var lus = 0;
  var migres = 0;

  final declarees = <String, Set<String>>{};
  Set<String> dependances(String paquet) => declarees[paquet] ??= () {
        final f = File('$root/packages/$paquet/pubspec.yaml');
        if (!f.existsSync()) return <String>{};
        final deps = (loadYaml(f.readAsStringSync()) as YamlMap)['dependencies'];
        return deps is YamlMap ? deps.keys.cast<String>().toSet() : <String>{};
      }();

  void verifierPurete(String chemin, String texte) {
    final m = _lib.firstMatch(chemin.replaceAll(r'\', '/'));
    if (m == null) return;
    for (final i in _import.allMatches(texte)) {
      if (m[2] != null) {
        violations.add('$chemin  ${i[1]} dans la couche domaine');
      } else if (!dependances(m[1]!).contains(i[1])) {
        violations.add('$chemin  ${i[1]} absent des `dependencies:` de ${m[1]}');
      }
    }
  }

  void visiter(Directory d) {
    for (final e in d.listSync(followLinks: false)) {
      if (e is Directory) {
        final nom = e.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (!_exclus.contains(nom)) visiter(e);
      } else if (e is File && e.path.endsWith('.dart')) {
        lus++;
        final texte = e.readAsStringSync();
        if (_nouveau.hasMatch(texte)) migres++;
        verifierPurete(e.path, texte);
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
    stderr.writeln('gate:material VIOLATION (${violations.length}) :');
    for (final v in violations..sort()) {
      stderr.writeln('  - $v');
    }
    stderr.writeln('Présentation seule, par `package:material_ui/material_ui.dart` '
        'ou `package:cupertino_ui/cupertino_ui.dart`.');
    exit(1);
  }
  stdout.writeln('gate:material OK — $lus fichiers lus, $migres sur '
      '`material_ui`, aucun sur l\'ancien Material.');
}
