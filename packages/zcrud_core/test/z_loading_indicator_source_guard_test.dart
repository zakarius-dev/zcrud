// Garde de source : aucun `CircularProgressIndicator` n'est instancié dans le
// `lib/` d'un paquet hors du fichier qui porte l'indicateur par défaut. Un
// cercle posé en dur échapperait à l'indicateur déclaré par l'application.
@TestOn('vm')
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Racine du dépôt : remontée jusqu'au dossier portant `melos.yaml`.
Directory _repoRoot() {
  Directory dir = Directory.current.absolute;
  for (int i = 0; i < 8; i++) {
    if (File('${dir.path}/melos.yaml').existsSync()) return dir;
    final Directory parent = dir.parent;
    if (parent.path == dir.path) break;
    dir = parent;
  }
  fail('Racine du dépôt (melos.yaml) introuvable depuis ${Directory.current}');
}

const String _owner =
    'packages/zcrud_core/lib/src/presentation/z_loading_indicator.dart';

/// Une instanciation, pas une mention en commentaire ni une référence de type.
final RegExp _instantiation = RegExp(r'\bCircularProgressIndicator\s*\(');

void main() {
  test('aucun cercle de chargement en dur hors de `ZLoadingIndicator`', () {
    final Directory root = _repoRoot();
    final Directory packages = Directory('${root.path}/packages');
    expect(packages.existsSync(), isTrue, reason: 'packages/ introuvable');

    final List<String> offenders = <String>[];
    int scanned = 0;
    bool ownerSeen = false;
    for (final Directory pkg in packages.listSync().whereType<Directory>()) {
      final Directory lib = Directory('${pkg.path}/lib');
      if (!lib.existsSync()) continue;
      for (final File file in lib
          .listSync(recursive: true, followLinks: false)
          .whereType<File>()
          .where((File f) => f.path.endsWith('.dart'))) {
        scanned++;
        final String rel = file.path.substring(root.path.length + 1);
        final List<String> lines = file.readAsLinesSync();
        for (int i = 0; i < lines.length; i++) {
          final String code = lines[i].split('//').first;
          if (!_instantiation.hasMatch(code)) continue;
          if (rel == _owner) {
            ownerSeen = true;
            continue;
          }
          offenders.add('$rel:${i + 1}');
        }
      }
    }

    // Contrôles positifs : le balayage a bien lu des sources, et le motif
    // reconnaît le cercle là où il est légitime.
    expect(scanned, greaterThan(500), reason: 'balayage anormalement court');
    expect(ownerSeen, isTrue, reason: 'le défaut de $_owner n\'est plus vu');
    expect(
      offenders,
      isEmpty,
      reason: 'Passer par `ZLoadingIndicator` : un cercle en dur ignore '
          'l\'indicateur déclaré par `ZcrudScope.loadingIndicatorBuilder`.',
    );
  });
}
