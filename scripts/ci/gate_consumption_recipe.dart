// Gate : la recette de consommation en dépendance git DOIT lister TOUS les
// paquets `zcrud_*` du dépôt.
//
// 🔴 Le défaut qu'il ferme (CR-LEX-40, constaté par lex après coup).
// En scindant `zcrud_export` (paquet léger `zcrud_export_pdf`), le handoff
// affirmait « la surface publique est inchangée : aucun hôte ne casse ». C'était
// **faux au SOLVEUR** : les arêtes internes `zcrud_*` sont `hosted`, donc tout
// nouveau paquet interne doit apparaître dans le `dependency_overrides` RACINE
// du consommateur. Sans cela, `pub` va le chercher sur pub.dev, où rien n'est
// publié :
//
//     could not find package `zcrud_export_pdf` at pub.dev
//
// Le raisonnement portait sur la surface d'API — exacte — et l'extrapolait à la
// RÉSOLUTION, qui n'avait pas été exécutée. Un gate ferme cette classe d'erreur
// une fois pour toutes : ajouter un paquet sans l'inscrire à la recette
// **échoue au merge**, au lieu d'être découvert par l'hôte.
//
// Il garde aussi le tableau « ce que chaque paquet entraîne » et les exemples
// complets, calculés sur les `pubspec.yaml` : de la v3.61.0 à la v3.63.0 au
// moins, l'exemple dit « vérifié » a tiré `zcrud_export` sans
// `zcrud_export_pdf`, et échouait à `pub get`. Exemples et épingles sont
// contrôlés aussi dans le site et les README, qu'un hôte recopie autant.
//
// Usage : dart run scripts/ci/gate_consumption_recipe.dart [--root <dir>]
//         … --table : écrit le tableau attendu, à recopier dans la recette.
import 'dart:io';

import 'package:yaml/yaml.dart';

/// Ce que chaque paquet du dépôt tire, directement ou non, parmi les paquets du
/// dépôt et les copies de `third_party/`.
Map<String, Set<String>> _fermetures(String root) {
  final directes = <String, Set<String>>{};
  for (final dossier in ['packages', 'third_party']) {
    final d = Directory('$root/$dossier');
    if (!d.existsSync()) continue;
    for (final e in d.listSync().whereType<Directory>()) {
      final pubspec = File('${e.path}/pubspec.yaml');
      if (!pubspec.existsSync()) continue;
      final yaml = loadYaml(pubspec.readAsStringSync()) as YamlMap;
      directes[yaml['name'] as String] = {
        for (final cle in (yaml['dependencies'] as YamlMap? ?? YamlMap()).keys)
          cle as String,
      };
    }
  }
  Set<String> fermer(String nom, Set<String> vus) {
    for (final dep in directes[nom] ?? const <String>{}) {
      if (directes.containsKey(dep) && vus.add(dep)) fermer(dep, vus);
    }
    return vus;
  }

  return {for (final nom in directes.keys) nom: fermer(nom, <String>{})};
}

String _cellule(Iterable<String> noms) {
  final tries = noms.toList()..sort();
  return tries.isEmpty ? '—' : tries.join(', ');
}

/// La ligne du tableau pour chaque paquet `zcrud_*`, préfixe retiré.
Map<String, String> _lignes(Map<String, Set<String>> fermetures) => {
      for (final nom in fermetures.keys.where(_estZcrud).toList()..sort())
        nom: '| `$nom` | '
            '${_cellule(fermetures[nom]!.where(_estZcrud).map((n) => n.substring(6)))}'
            ' | ${_cellule(fermetures[nom]!.where((n) => !_estZcrud(n)))} |',
    };

bool _estZcrud(String nom) => nom.startsWith('zcrud_');

/// Écarts entre le tableau de la recette et les `pubspec.yaml`.
List<String> _ecartsTableau(String texte, Map<String, Set<String>> fermetures) {
  final ecarts = <String>[];
  final attendues = _lignes(fermetures);
  final lues = <String, String>{
    for (final m
        in RegExp(r'^\| `(zcrud_\w+)` \|[^|\n]*\|[^|\n]*\|$', multiLine: true)
            .allMatches(texte))
      m.group(1)!: m.group(0)!,
  };
  attendues.forEach((nom, ligne) {
    if (lues[nom] != ligne) ecarts.add('tableau, ligne attendue : $ligne');
  });
  for (final nom in lues.keys.where((n) => !attendues.containsKey(n))) {
    ecarts.add('tableau, paquet inconnu : $nom');
  }
  return ecarts;
}

/// Écarts des exemples de [texte] qui portent `dependencies:` et
/// `dependency_overrides:`, ou `null` s'il n'en porte aucun.
List<String>? _ecartsExemples(
    String texte, Map<String, Set<String>> fermetures) {
  List<String>? ecarts;
  for (final m
      in RegExp(r'^```yaml\n([\s\S]*?)^```', multiLine: true).allMatches(texte)) {
    final yaml = loadYaml(m.group(1)!);
    if (yaml is! YamlMap) continue;
    final deps = yaml['dependencies'], overrides = yaml['dependency_overrides'];
    if (deps is! YamlMap || overrides is! YamlMap) continue;
    ecarts ??= <String>[];
    final voulus = <String>{
      for (final nom in deps.keys.cast<String>())
        if (fermetures.containsKey(nom)) ...{nom, ...fermetures[nom]!},
    };
    final poses = overrides.keys.cast<String>().toSet();
    final manque = voulus.difference(poses), trop = poses.difference(voulus);
    if (manque.isNotEmpty) ecarts.add('exemple, override(s) manquant(s) : ${_cellule(manque)}');
    if (trop.isNotEmpty) ecarts.add('exemple, override(s) en trop : ${_cellule(trop)}');
  }
  return ecarts;
}

void main(List<String> args) {
  final i = args.indexOf('--root');
  final root = i >= 0 ? args[i + 1] : '.';
  final fermetures = _fermetures(root);
  if (args.contains('--table')) {
    _lignes(fermetures).values.forEach(stdout.writeln);
    return;
  }

  final recette = File('$root/docs/private-git-consumption.md');
  if (!recette.existsSync()) {
    stderr.writeln('❌ docs/private-git-consumption.md introuvable.');
    exit(1);
  }
  final texte = recette.readAsStringSync();

  final paquets = Directory('$root/packages')
      .listSync()
      .whereType<Directory>()
      .map((d) => d.uri.pathSegments[d.uri.pathSegments.length - 2])
      .where((n) => n.startsWith('zcrud_'))
      .toList()
    ..sort();

  if (paquets.isEmpty) {
    stderr.writeln('❌ aucun paquet trouvé — contrôle positif en échec, le '
        'gate se serait déclaré vert sans rien vérifier.');
    exit(1);
  }

  // ⚠️ On cherche une DÉCLARATION, pas une mention. Une première version de ce
  // gate testait `texte.contains(nom)` : elle passait au vert alors que le
  // paquet n'était cité que dans un paragraphe d'avertissement. Un gate qui
  // accepte de la prose ne garde rien. Le motif ci-dessous ne peut apparaître
  // que dans une entrée `dependency_overrides` réelle, et il discrimine
  // `zcrud_export` de `zcrud_export_pdf` (accolade fermante incluse).
  final absents = paquets
      .where((p) => !texte.contains('path: packages/$p }'))
      .toList();
  if (absents.isNotEmpty) {
    stderr.writeln(
      '❌ ${absents.length} paquet(s) absent(s) de la recette de consommation :\n'
      '   ${absents.join(', ')}\n\n'
      '   Un paquet `zcrud_*` non listé est un piège pour le consommateur : son\n'
      '   arête interne est `hosted`, donc il DOIT figurer dans le\n'
      '   `dependency_overrides` racine, sinon `pub` le cherche sur pub.dev.\n'
      '   Ajoutez-le à docs/private-git-consumption.md.',
    );
    exit(1);
  }

  // Tout document qui donne un bloc à recopier, par chemin relatif.
  final site = Directory('$root/docs/site');
  final documents = <String, String>{
    for (final f in [
      recette,
      File('$root/README.md'),
      for (final p in paquets) File('$root/packages/$p/README.md'),
      if (site.existsSync())
        ...site.listSync(recursive: true).whereType<File>().where(
            (f) => f.path.endsWith('.md')),
    ])
      if (f.existsSync())
        f.path.substring(root.length + 1): f.readAsStringSync(),
  };

  final ecarts = _ecartsTableau(texte, fermetures);
  if (_ecartsExemples(texte, fermetures) == null) {
    ecarts.add('aucun exemple complet à contrôler.');
  }
  documents.forEach((nom, contenu) {
    for (final e in _ecartsExemples(contenu, fermetures) ?? const <String>[]) {
      ecarts.add('$nom : $e');
    }
  });
  if (ecarts.isNotEmpty) {
    stderr.writeln(
      '❌ la documentation de consommation ne correspond plus aux '
      '`pubspec.yaml` :\n'
      '   ${ecarts.join('\n   ')}\n\n'
      '   `dart run scripts/ci/gate_consumption_recipe.dart --table` écrit le\n'
      '   tableau attendu.',
    );
    exit(1);
  }

  // La LISTE des paquets était gardée ; la VALEUR du `ref:` ne l'était par
  // rien. Le document a donc dérivé de trois majeures pendant qu'il était relu
  // et corrigé deux fois sur son mécanisme — un primo-intégrant a recopié le
  // bloc et obtenu un socle antérieur de plusieurs mois, sans qu'aucun signal
  // ne l'avertisse : `pub get` réussit, le code compile, les écrans s'affichent.
  // La référence est la version de `zcrud_core`, et non le dernier tag git :
  // pendant une publication, le bump précède le tag, et un gate qui exigerait
  // le tag refuserait la version qu'on est précisément en train de publier.
  final pubspec = File('$root/packages/zcrud_core/pubspec.yaml');
  if (!pubspec.existsSync()) {
    stderr.writeln('❌ packages/zcrud_core/pubspec.yaml introuvable — contrôle '
        'positif en échec.');
    exit(1);
  }
  final versionLigne = RegExp(r'^version:\s*(\S+)', multiLine: true)
      .firstMatch(pubspec.readAsStringSync());
  if (versionLigne == null) {
    stderr.writeln('❌ aucune ligne `version:` dans zcrud_core/pubspec.yaml.');
    exit(1);
  }
  final attendu = 'v${versionLigne.group(1)}';

  final motif = RegExp(r'ref:\s*(v[0-9]+\.[0-9]+\.[0-9]+)');
  if (!motif.hasMatch(texte)) {
    stderr.writeln('❌ aucun `ref: vX.Y.Z` dans la recette — contrôle positif '
        'en échec : le motif de lecture ne correspond plus au document.');
    exit(1);
  }
  final perimes = <String>{
    for (final MapEntry(key: nom, value: contenu) in documents.entries)
      for (final m in motif.allMatches(contenu))
        if (m.group(1) != attendu) '${m.group(1)} dans $nom',
  }.toList()
    ..sort();
  if (perimes.isNotEmpty) {
    stderr.writeln(
      '❌ la documentation de consommation épingle ${perimes.length} tag(s) qui '
      'ne sont pas la version courante :\n'
      '   trouvé(s) : ${perimes.join(', ')}\n'
      '   attendu   : $attendu (version de zcrud_core)\n\n'
      '   Un hôte qui recopie ce bloc obtient CE socle-là, et rien ne l\'en\n'
      '   avertit : la résolution réussit et le code compile. Mettez à jour\n'
      '   TOUS les `ref:` de ces documents — y compris ceux des exemples\n'
      '   pédagogiques, qu\'un lecteur recopie aussi.',
    );
    exit(1);
  }

  stdout.writeln(
      'consumption-recipe OK — les ${paquets.length} paquets `zcrud_*` sont '
      'listés dans la recette de consommation, tous épinglés à $attendu ; '
      'tableau et exemples conformes aux `pubspec.yaml`.');
}
