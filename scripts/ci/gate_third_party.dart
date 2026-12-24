// Gate : accord des copies corrigées de paquets tiers (`third_party/`).
//
// Une contrainte ordinaire (`flutter_quill: ^11.6.0`) se résout sans erreur sur
// pub.dev, vers l'ORIGINAL non corrigé, chez un hôte qui a oublié l'override.
// La parade tient à trois valeurs qui doivent rester accordées :
//   - la copie porte une version `X.Y.Z+zcrud.N`, absente de pub.dev ;
//   - chaque manifeste qui l'emploie exige `>=X.Y.Z+zcrud.N <X.Y.(Z+1)` ;
//   - les manifestes racines (dépôt, example, compat_check) la surchargent.
// Il vérifie aussi la licence, le `ZCRUD.md` et la recette de consommation.
//
// Usage : dart run scripts/ci/gate_third_party.dart [--root <dir>]
import 'dart:io';

import 'package:yaml/yaml.dart';

final _version = RegExp(r'^(\d+)\.(\d+)\.(\d+)\+zcrud\.\d+$');

/// Dossiers et fichiers qui n'ont rien à faire dans une copie.
const _superflus = [
  '.git',
  '.dart_tool',
  'build',
  'doc',
  'example',
  'test',
  'pubspec.lock',
];

YamlMap _lire(File f) => loadYaml(f.readAsStringSync()) as YamlMap;

Map<String, Object?> _section(YamlMap pubspec, String cle) {
  final valeur = pubspec[cle];
  return valeur is YamlMap ? valeur.cast<String, Object?>() : const {};
}

Iterable<Directory> _enfants(Directory d) => d.existsSync()
    ? (d.listSync().whereType<Directory>().toList()
      ..sort((a, b) => a.path.compareTo(b.path)))
    : const [];

String _nom(Directory d) =>
    d.uri.pathSegments.where((s) => s.isNotEmpty).last;

void main(List<String> args) {
  final i = args.indexOf('--root');
  final root = i >= 0 ? args[i + 1] : '.';
  final erreurs = <String>[];

  // Bornes attendues, par nom de copie.
  final bornes = <String, String>{};
  final copies = _enfants(Directory('$root/third_party')).toList();
  for (final dir in copies) {
    final nom = _nom(dir);
    final fichier = File('${dir.path}/pubspec.yaml');
    if (!fichier.existsSync()) {
      erreurs.add('third_party/$nom : pubspec.yaml absent.');
      continue;
    }
    final pubspec = _lire(fichier);
    if (pubspec['name'] != nom) {
      erreurs.add('third_party/$nom : `name: ${pubspec['name']}` diffère du '
          'nom du dossier.');
    }
    if (pubspec['publish_to'] != 'none') {
      erreurs.add('third_party/$nom : `publish_to: none` manque.');
    }
    final version = '${pubspec['version']}';
    final m = _version.firstMatch(version);
    if (m == null) {
      erreurs.add('third_party/$nom : version `$version`, attendu '
          '`X.Y.Z+zcrud.N` (sans ce suffixe, pub.dev la satisfait).');
      continue;
    }
    bornes[nom] = '>=$version '
        '<${m[1]}.${m[2]}.${int.parse(m[3]!) + 1}';

    final licence = File('${dir.path}/LICENSE');
    if (!licence.existsSync() || licence.lengthSync() == 0) {
      erreurs.add('third_party/$nom : LICENSE absente ou vide.');
    }
    final notice = File('${dir.path}/ZCRUD.md');
    if (!notice.existsSync()) {
      erreurs.add('third_party/$nom : ZCRUD.md absent.');
    } else if (!notice.readAsStringSync().contains('`$version`')) {
      erreurs.add('third_party/$nom : ZCRUD.md ne cite pas `$version`.');
    }
    for (final s in _superflus) {
      if (FileSystemEntity.typeSync('${dir.path}/$s') !=
              FileSystemEntityType.notFound &&
          !_ignore(root, 'third_party/$nom/$s')) {
        erreurs.add('third_party/$nom/$s : à retirer de la copie.');
      }
    }
  }
  if (copies.isEmpty) {
    erreurs.add('aucune copie sous third_party/ : contrôle positif en échec.');
  }

  // Manifestes qui peuvent employer une copie.
  final racines = ['', 'example/', 'tool/compat_check/']
      .where((p) => File('$root/${p}pubspec.yaml').existsSync())
      .toList();
  final manifestes = <String>[
    ...racines,
    for (final parent in ['packages', 'third_party', 'tool'])
      for (final d in _enfants(Directory('$root/$parent')))
        if (File('${d.path}/pubspec.yaml').existsSync()) '$parent/${_nom(d)}/',
  ];
  final exigees = <String>{};
  for (final chemin in manifestes.toSet()) {
    final pubspec = _lire(File('$root/${chemin}pubspec.yaml'));
    for (final cle in ['dependencies', 'dev_dependencies']) {
      _section(pubspec, cle).forEach((nom, contrainte) {
        final attendu = bornes[nom];
        if (attendu == null) return;
        if (contrainte != attendu) {
          erreurs.add('${chemin}pubspec.yaml : `$nom: $contrainte`, attendu '
              '`"$attendu"` (version de third_party/$nom).');
        } else if (cle == 'dependencies' && !chemin.startsWith('tool/')) {
          exigees.add(nom);
        }
      });
    }
  }
  // Une copie que personne n'exige n'est pas défendue : un hôte sans override
  // recevrait l'original sans le savoir.
  for (final nom in bornes.keys.where((n) => !exigees.contains(n))) {
    erreurs.add('third_party/$nom : aucun paquet ne l\'exige par sa borne.');
  }

  // Overrides : tous à la racine ; ailleurs, ceux qui sont posés doivent viser
  // la copie.
  for (final chemin in racines) {
    final poses = _section(
        _lire(File('$root/${chemin}pubspec.yaml')), 'dependency_overrides');
    final remontee = '../' * '/'.allMatches(chemin).length;
    for (final nom in bornes.keys) {
      final pose = poses[nom];
      if (pose == null && chemin.isNotEmpty) continue;
      if (pose is! YamlMap || pose['path'] != '${remontee}third_party/$nom') {
        erreurs.add('${chemin}pubspec.yaml : override de `$nom` absent ou ne '
            'visant pas third_party/$nom.');
      }
    }
  }

  // Recette de consommation : une DÉCLARATION, pas une mention.
  final recette = File('$root/docs/private-git-consumption.md');
  final texte = recette.existsSync() ? recette.readAsStringSync() : '';
  for (final nom in bornes.keys) {
    if (!texte.contains('path: third_party/$nom }')) {
      erreurs.add('docs/private-git-consumption.md : override de `$nom` '
          'absent.');
    }
  }

  if (erreurs.isNotEmpty) {
    stderr.writeln('gate:third-party VIOLATION');
    for (final e in erreurs) {
      stderr.writeln('  - $e');
    }
    exit(1);
  }
  stdout.writeln('gate:third-party OK — ${bornes.length} copies accordées : '
      '${bornes.entries.map((e) => '${e.key} ${e.value.split(' ').first.substring(2)}').join(', ')}.');
}

/// `true` si git ignore [chemin] : résidu local, jamais livré.
bool _ignore(String root, String chemin) =>
    Process.runSync('git', ['check-ignore', '-q', chemin],
            workingDirectory: root)
        .exitCode ==
    0;
