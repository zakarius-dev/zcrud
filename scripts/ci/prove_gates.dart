// Preuve reproductible « échoue sur violation, passe sinon » des gates (AC 10).
// 5 gates d'architecture (reflectable/secrets/codegen/melos/graph) + gate:compat
// FR-25 (E1-4, dry-run de résolution du triplet flutter_quill+awesome_select+analyzer)
// + gate:reserved-keys (ES-1.4, AD-19.1 : volet B syntaxique + couverture).
//
// Conforme à la contrainte : AUCUNE fixture n'est laissée committée à l'état de
// violation. Ce harnais crée des fixtures ÉPHÉMÈRES (répertoires temp), exécute
// chaque gate (a) sur l'arbre RÉEL => attendu exit=0, (b) sur la fixture de
// VIOLATION => attendu exit!=0, puis NETTOIE. Il sort 0 seulement si TOUS les
// gates se comportent correctement.
//
// Usage : dart run scripts/ci/prove_gates.dart
import 'dart:io';

int _passed = 0;
int _failed = 0;

void _check(String name, bool ok, String detail) {
  if (ok) {
    _passed++;
    stdout.writeln('  [OK]   $name — $detail');
  } else {
    _failed++;
    stdout.writeln('  [FAIL] $name — $detail');
  }
}

ProcessResult _dart(List<String> a) => Process.runSync('dart', ['run', ...a]);
ProcessResult _py(List<String> a) => Process.runSync('python3', a);

/// Exécute `verify_serialization.dart` avec l'interrupteur
/// `ZCRUD_REQUIRE_SERIALIZATION_COMPAT` GARANTI ABSENT (ES-4.0).
///
/// Isolation (R2) du plancher : SANS interrupteur, le mécanisme ORDINAIRE
/// (tag-declarer skippé faute de corpus vert) est NON-FATAL ⇒ tout RC=1 hors
/// interrupteur est imputable au PLANCHER SEUL. On copie l'environnement complet
/// (PATH…) puis on RETIRE la seule variable-interrupteur, avec
/// `includeParentEnvironment: false` pour que le retrait soit effectif même si
/// la CI la pose globalement.
ProcessResult _verifyNoSwitch(List<String> a) {
  final env = Map<String, String>.from(Platform.environment)
    ..remove('ZCRUD_REQUIRE_SERIALIZATION_COMPAT');
  return Process.runSync(
    'dart',
    <String>['run', 'scripts/ci/verify_serialization.dart', ...a],
    environment: env,
    includeParentEnvironment: false,
  );
}

// ---------------------------------------------------------------------------
// gate:reserved-keys — fixtures de la règle (3) `E_disk \ E_covered` (H1/M1)
// ---------------------------------------------------------------------------
//
// **Pourquoi ces fixtures existent (M1).** Jusqu'à la revue d'ES-1.4, la règle
// (3) — celle dont la mission EST d'attraper « une entité `ZExtensible` que
// personne ne sonde » — n'avait AUCUNE fixture propre : sa preuve était CONFONDUE
// avec celle du volet (B) (la classe `ZBad` déclenchait les deux, et l'assertion
// ne regardait que `exitCode != 0`). Elle serait donc restée verte même si la
// règle (3) n'existait pas. C'est exactement ce qui a laissé passer **H1** : un
// détecteur ligne-à-ligne aveugle à 3 formes de déclaration LÉGALES.
//
// Les fixtures ci-dessous **isolent** la règle (3) : chacune contient BIEN
// `...ZSyncMeta.reservedKeys` (⇒ volet (B) VERT, et on l'ASSERTE : le message du
// volet (B) doit être ABSENT) et n'apporte ni `*.g.dart` ni harnais (⇒ règles (1),
// (2), (4) muettes). Le gate ne peut donc rougir QUE par la règle (3).
//
// Elles couvrent les 4 formes de déclaration du finding + l'alias de classe.

/// Garde `_reservedKeys` RÉEL (jetons, pas commentaire) ⇒ volet (B) satisfait.
const String _rkGuard =
    '  static const Set<String> _reservedKeys = '
    '<String>{...ZSyncMeta.reservedKeys};\n';

/// Message du volet (B) — doit être ABSENT des fixtures de la règle (3).
const String _rkVoletBMsg = 'ajoutez `...ZSyncMeta.reservedKeys`';

/// Crée une fixture multi-fichiers sous `packages/zcrud_fake/lib/src/`.
///
/// Nécessaire à la preuve de la résolution **TRANSITIVE** (M4) : la classe de
/// base et la classe dérivée vivent dans des **fichiers différents** — c'est le
/// cas réel (`z_base_study_entity.dart` / `z_smart_note.dart`), et c'est ce que
/// l'index de types du gate doit savoir recoller.
String _rkFixtureFiles(Directory tmp, String name, Map<String, String> files) {
  final dir = Directory('${tmp.path}/$name');
  final src = Directory('${dir.path}/packages/zcrud_fake/lib/src')
    ..createSync(recursive: true);
  files.forEach((String file, String source) {
    File('${src.path}/$file').writeAsStringSync(source);
  });
  return dir.path;
}

// ---------------------------------------------------------------------------
// gate:reserved-keys — fixtures de la règle (g) : CANAUX HORS-CODEGEN (H1/ES-2.1)
// ---------------------------------------------------------------------------
//
// **Pourquoi ces fixtures existent (R2 : une règle naît AVEC sa fixture d'échec
// ISOLÉE).** La règle (g) est le filet qui manquait : un canal hors-codegen
// (`ZFlashcard.source`, `ZDocumentReadingState.learning`) était TRANSPORTÉ par la
// sonde sans qu'AUCUNE machine ne l'OBSERVE — retirer `kLearningKey` de
// `_reservedKeys` laissait le **gate VERT** (mesuré, ES-2.1). Seuls des tests
// **artisanaux, par canal, dans deux packages différents** mordaient.
//
//   - **(g1)** canal déclaré mais **NON RÉSERVÉ** ⇒ il fuit dans `extra`, est
//     réémis EN DOUBLE, l'`==` casse ⇒ **ROUGE** ;
//   - **(g2)** canal déclaré mais **JAMAIS SONDÉ** ⇒ l'assertion comportementale
//     (f) du volet (A) ne l'observerait jamais ⇒ **ROUGE**. (g2) est ce qui donne
//     ses **DENTS** à (f) : sans elle, on désactiverait (f) en **vidant la sonde**.
//
// **Isolation (R2)** : chaque fixture porte `...ZSyncMeta.reservedKeys` (volet (B)
// MUET — asserté), un `*.g.dart` avec son registrar ET un harnais câblant ce
// registrar + son corps de sonde (règles (1), (2), (3), (4) MUETTES — assertées).
// **Seule la sous-règle visée peut rougir**, et l'on asserte que l'AUTRE est
// SILENCIEUSE.

/// Message des règles (g1)/(g2) — sert à prouver l'isolation croisée.
const String _rkG1Msg = '(g1) CANAL HORS-CODEGEN NON RÉSERVÉ';
const String _rkG2Msg = '(g2) CANAL DÉCLARÉ, JAMAIS SONDÉ';

/// Fixture (g) : entité `@ZcrudModel` `ZExtensible` portant un canal hors-codegen.
///
/// [reservedChannel] : la clé du canal est-elle dans `_reservedKeys` ? (g1)
/// [probedChannel]   : la clé du canal est-elle dans le corps de sonde ?   (g2)
void _checkRuleG(
  Directory tmp,
  String name, {
  required bool reservedChannel,
  required bool probedChannel,
  required String expectedMsg,
  required String forbiddenMsg,
}) {
  final dir = Directory('${tmp.path}/$name');
  final src = Directory('${dir.path}/packages/zcrud_fake/lib/src')
    ..createSync(recursive: true);
  final harness = Directory('${dir.path}/tool/reserved_keys_gate/lib/src')
    ..createSync(recursive: true);

  // L'entité : `learning` n'est NI `@ZcrudField` NI `extra`/`extension`
  // ⇒ canal hors-codegen, par CONSTRUCTION (aucune heuristique).
  final reserved = reservedChannel
      ? "  static const Set<String> _reservedKeys = "
          "<String>{'learning', ...ZSyncMeta.reservedKeys};\n"
      : '  static const Set<String> _reservedKeys = '
          '<String>{...ZSyncMeta.reservedKeys};\n';
  File('${src.path}/z_fake.dart').writeAsStringSync(
    "@ZcrudModel(kind: 'fake')\n"
    'class ZFake with ZExtensible {\n'
    '  ZFake(this.learning, this.extra);\n'
    '  final ZFakeLearning learning;\n' // ⇐ LE CANAL
    '  @override\n'
    '  final Map<String, dynamic> extra;\n'
    '$reserved'
    '}\n',
  );
  // Le registrar généré (règles (1)/(2)/(4) satisfaites).
  File('${src.path}/z_fake.g.dart').writeAsStringSync(
    'void registerZFake(ZcrudRegistry registry) =>\n'
    "    registry.register<ZFake>('fake');\n",
  );
  // Le harnais : registrar CÂBLÉ + corps de sonde (avec ou SANS le canal).
  final body = probedChannel
      ? "<String, dynamic>{'id': 'p', 'learning': <String, dynamic>{'q': 1}}"
      : "<String, dynamic>{'id': 'p'}";
  File('${harness.path}/registrars.dart').writeAsStringSync(
    'const List<ZRegistrar> kRegistrars = <ZRegistrar>[registerZFake];\n'
    'const Map<String, Map<String, dynamic>> kProbeBodies =\n'
    '    <String, Map<String, dynamic>>{\n'
    "  'fake': $body,\n"
    '};\n',
  );

  final r = _dart(['scripts/ci/gate_reserved_keys.dart', '--root', dir.path]);
  final out = '${r.stdout}${r.stderr}';
  final byRule = out.contains(expectedMsg);
  // ISOLATION (R2) : l'autre sous-règle de (g), le volet (B) et la règle (3)
  // doivent être SILENCIEUX — sinon la fixture ne prouverait pas SA règle.
  final isolated = !out.contains(forbiddenMsg) &&
      !out.contains(_rkVoletBMsg) &&
      !out.contains('est `ZExtensible`') &&
      !out.contains('n\'est pas câblé dans') &&
      !out.contains('câblage MORT');
  _check(
    'reserved-keys/$name',
    r.exitCode != 0 && byRule && isolated,
    'exit=${r.exitCode} (attendu !=0) · règle visée présente: $byRule · '
    'ISOLÉE (autres règles muettes): $isolated',
  );
}

/// Prouve que le gate rougit par la **règle (3) SEULE** sur [classes].
void _checkRule3(Directory tmp, String name, List<String> classes, String source) =>
    _checkRule3Files(tmp, name, classes, <String, String>{'e.dart': source});

/// Idem, sur une fixture **multi-fichiers**.
void _checkRule3Files(
  Directory tmp,
  String name,
  List<String> classes,
  Map<String, String> files,
) {
  final root = _rkFixtureFiles(tmp, name, files);
  final r = _dart(['scripts/ci/gate_reserved_keys.dart', '--root', root]);
  final out = '${r.stdout}${r.stderr}';
  final byRule3 =
      classes.every((String c) => out.contains('`$c` est `ZExtensible`'));
  final voletBSilent = !out.contains(_rkVoletBMsg);
  _check(
    'reserved-keys/$name',
    r.exitCode != 0 && byRule3 && voletBSilent,
    'exit=${r.exitCode} (attendu !=0) · règle (3) nomme ${classes.join("+")}: '
    '$byRule3 · volet (B) MUET (preuve isolée): $voletBSilent',
  );
}

void main() {
  final tmp = Directory.systemTemp.createTempSync('zcrud_gate_proof_');
  // M-3 : fixture ÉPHÉMÈRE dans l'arbre RÉEL (packages/zcrud_core/bin) — le
  // filtre de répertoire du gate ne s'active qu'avec le root réel `packages`.
  // Nettoyée dans le finally quoi qu'il arrive (jamais committée).
  final binFixture = File('packages/zcrud_core/bin/__gate_proof_reflectable_probe.dart');
  // ES-1.4 (AC6) : même preuve dans un package STUDY — l'AC de l'epic exige que
  // le gate anti-reflectable couvre les packages study, pas seulement le cœur.
  // Fixture ÉPHÉMÈRE, nettoyée dans le finally (jamais committée).
  final studyFixture =
      File('packages/zcrud_study_kernel/bin/__gate_proof_reflectable_probe.dart');
  // ES-1/D1 : la fixture du gate `codegen-distribution` doit vivre DANS l'arbre
  // git (l'autorité du verdict est `git check-ignore`, inopérant hors dépôt) —
  // répertoire temp ÉPHÉMÈRE créé à la racine, supprimé dans le `finally`.
  Directory? distTmp;
  // Fail-closed : si une exception traverse le `try`, on sort ROUGE (après
  // nettoyage), jamais VERT.
  var rc = 1;
  try {
    _prouverThirdParty(tmp);
    _prouverRecette(tmp);
    _prouverMaterial(tmp);

    // ---- Gate reflectable (AD-3) ----
    stdout.writeln('== gate:reflectable ==');
    final rClean = _dart(['scripts/ci/gate_reflectable.dart']);
    _check('reflectable/clean', rClean.exitCode == 0, 'exit=${rClean.exitCode} (attendu 0)');

    final refBad = Directory('${tmp.path}/refbad')..createSync();
    File('${refBad.path}/bad.dart').writeAsStringSync(
        "import 'package:reflectable/reflectable.dart';\nclass X {}\n");
    final rBad = _dart(['scripts/ci/gate_reflectable.dart', '--root', refBad.path]);
    _check('reflectable/fixture', rBad.exitCode != 0, 'exit=${rBad.exitCode} (attendu !=0)');

    // Allowlist (M-1) : ReflectableCodec toléré UNIQUEMENT au chemin conventionnel
    // scopé du binding DODLP (zcrud_get/lib/src/data/codecs/reflectable_codec.dart).
    final refAllow = Directory('${tmp.path}/refallow')..createSync();
    final allowPath = Directory(
        '${refAllow.path}/packages/zcrud_get/lib/src/data/codecs')
      ..createSync(recursive: true);
    File('${allowPath.path}/reflectable_codec.dart').writeAsStringSync(
        "import 'package:reflectable/reflectable.dart';\nclass ReflectableCodec {}\n");
    final rAllow = _dart(['scripts/ci/gate_reflectable.dart', '--root', refAllow.path]);
    _check('reflectable/allowlist-scoped', rAllow.exitCode == 0,
        'exit=${rAllow.exitCode} (attendu 0 — chemin scopé DODLP)');

    // M-1 : le MÊME basename reflectable_codec.dart dans le CŒUR est REJETÉ
    // (le cœur n'est jamais exempté, quel que soit le nom de fichier).
    final refCore = Directory('${tmp.path}/refcore')..createSync();
    final corePath = Directory('${refCore.path}/packages/zcrud_core/lib/src')
      ..createSync(recursive: true);
    File('${corePath.path}/reflectable_codec.dart').writeAsStringSync(
        "import 'package:reflectable/reflectable.dart';\nclass ReflectableCodec {}\n");
    final rCore = _dart(['scripts/ci/gate_reflectable.dart', '--root', refCore.path]);
    _check('reflectable/core-rejected', rCore.exitCode != 0,
        'exit=${rCore.exitCode} (attendu !=0 — cœur jamais allowlisté, M-1)');

    // M-3 : reflectable dans packages/zcrud_core/bin/ (hors lib/) est détecté sur
    // l'arbre RÉEL (root=packages). Fixture éphémère, nettoyée dans le finally.
    binFixture.parent.createSync(recursive: true);
    binFixture.writeAsStringSync(
        "import 'package:reflectable/reflectable.dart';\nvoid main() {}\n");
    final rBin = _dart(['scripts/ci/gate_reflectable.dart']);
    _check('reflectable/bin-scanned', rBin.exitCode != 0,
        'exit=${rBin.exitCode} (attendu !=0 — bin/ d\'un package moteur, M-3)');
    binFixture.deleteSync();

    // ES-1.4 (AC6) : reflectable dans un package STUDY (zcrud_study_kernel/bin)
    // est détecté sur l'arbre RÉEL — le gate n'a AUCUNE liste en dur de packages.
    studyFixture.parent.createSync(recursive: true);
    studyFixture.writeAsStringSync(
        "import 'package:reflectable/reflectable.dart';\nvoid main() {}\n");
    final rStudy = _dart(['scripts/ci/gate_reflectable.dart']);
    _check('reflectable/study-package-scanned', rStudy.exitCode != 0,
        'exit=${rStudy.exitCode} (attendu !=0 — package study couvert, ES-1.4 AC6)');
    studyFixture.deleteSync();

    // ---- Gate secrets (AD-12) ----
    stdout.writeln('== gate:secrets ==');
    final sClean = _dart(['scripts/ci/gate_secret_scan.dart']);
    _check('secrets/clean', sClean.exitCode == 0, 'exit=${sClean.exitCode} (attendu 0)');

    // Cle AIza factice construite par concatenation (pas de litteral secret ici).
    final fakeKey = 'AIza' + ''.padRight(35, 'C');
    final secBad = Directory('${tmp.path}/secbad')..createSync();
    File('${secBad.path}/leaked.dart').writeAsStringSync("const k = '$fakeKey';\n");
    final sBad = _dart(['scripts/ci/gate_secret_scan.dart', '--root', secBad.path]);
    _check('secrets/fixture-AIza', sBad.exitCode != 0, 'exit=${sBad.exitCode} (attendu !=0)');

    // H-1 : forme d'AFFECTATION RÉELLE du badCertificateCallback (la seule valide
    // en Dart). Chaine construite en morceaux pour ne pas s'auto-declencher.
    final secBad2 = Directory('${tmp.path}/secbad2')..createSync();
    final badCertAssign =
        'badCertificateCallback ' '= (X509Certificate c, String h, int p) ' '=> true';
    File('${secBad2.path}/net.dart').writeAsStringSync(
        'void s(dynamic client) { client.$badCertAssign; }\n');
    final sBad2 = _dart(['scripts/ci/gate_secret_scan.dart', '--root', secBad2.path]);
    _check('secrets/fixture-badCert-assign', sBad2.exitCode != 0,
        'exit=${sBad2.exitCode} (attendu !=0 — forme d\'affectation réelle, H-1)');

    // H-1 (variante) : affectation avec corps `{ return true; }`.
    final secBad2b = Directory('${tmp.path}/secbad2b')..createSync();
    final badCertBlock = 'badCertificateCallback ' '= (c, h, p) ' '{ return true; }';
    File('${secBad2b.path}/net2.dart').writeAsStringSync(
        'void s(dynamic client) { client.$badCertBlock }\n');
    final sBad2b = _dart(['scripts/ci/gate_secret_scan.dart', '--root', secBad2b.path]);
    _check('secrets/fixture-badCert-block', sBad2b.exitCode != 0,
        'exit=${sBad2b.exitCode} (attendu !=0 — corps { return true }, H-1)');

    // M-2 : secret dans un `.txt` (extension hors ancien jeu figé) — REJETÉ.
    final secBad3 = Directory('${tmp.path}/secbad3')..createSync();
    File('${secBad3.path}/secrets.txt').writeAsStringSync('google_key=$fakeKey\n');
    final sBad3 = _dart(['scripts/ci/gate_secret_scan.dart', '--root', secBad3.path]);
    _check('secrets/fixture-txt', sBad3.exitCode != 0,
        'exit=${sBad3.exitCode} (attendu !=0 — .txt hors ancien jeu d\'extensions, M-2)');

    // M-2 : secret dans un fichier SANS extension (ex. credentials) — REJETÉ.
    final secBad4 = Directory('${tmp.path}/secbad4')..createSync();
    File('${secBad4.path}/credentials').writeAsStringSync('$fakeKey\n');
    final sBad4 = _dart(['scripts/ci/gate_secret_scan.dart', '--root', secBad4.path]);
    _check('secrets/fixture-noext', sBad4.exitCode != 0,
        'exit=${sBad4.exitCode} (attendu !=0 — fichier sans extension, M-2)');

    // Le motif badCertificateCallback est du CODE Dart : cité en prose dans un
    // TOML (critère `verify` d'un ticket BMAD v7), il n'est pas une violation.
    final secProse = Directory('${tmp.path}/secprose')..createSync();
    final badCertProse = 'badCertificateCallback' '=>true';
    File('${secProse.path}/tickets.toml')
        .writeAsStringSync('verify = "jamais `$badCertProse` (AD-12)"\n');
    final sProse = _dart(['scripts/ci/gate_secret_scan.dart', '--root', secProse.path]);
    _check('secrets/prose-badCert-toml-ok', sProse.exitCode == 0,
        'exit=${sProse.exitCode} (attendu 0 — contre-exemple cité hors .dart)');

    // … mais un VRAI secret dans ce même TOML reste rejeté.
    final secToml = Directory('${tmp.path}/sectoml')..createSync();
    File('${secToml.path}/tickets.toml').writeAsStringSync('cle = "$fakeKey"\n');
    final sToml = _dart(['scripts/ci/gate_secret_scan.dart', '--root', secToml.path]);
    _check('secrets/fixture-toml-AIza', sToml.exitCode != 0,
        'exit=${sToml.exitCode} (attendu !=0 — secret dans un TOML)');

    // ---- Gate codegen (AD-3) ----
    stdout.writeln('== gate:codegen ==');
    final cClean = _dart(['scripts/ci/gate_codegen.dart']);
    _check('codegen/clean', cClean.exitCode == 0, 'exit=${cClean.exitCode} (attendu 0)');

    final cgBad = Directory('${tmp.path}/cgbad')..createSync();
    File('${cgBad.path}/orphan.dart').writeAsStringSync(
        "part 'orphan.g.dart';\n@ZcrudModel()\nclass Orphan {}\n"); // pas de .g.dart
    final cBad = _dart(['scripts/ci/gate_codegen.dart', '--root', cgBad.path]);
    _check('codegen/fixture', cBad.exitCode != 0, 'exit=${cBad.exitCode} (attendu !=0)');

    // L-1 : annotation ALIASÉE par préfixe d'import (@z.ZcrudModel) sans .g.dart — REJETÉ.
    final cgBad2 = Directory('${tmp.path}/cgbad2')..createSync();
    File('${cgBad2.path}/orphan_aliased.dart').writeAsStringSync(
        "import 'package:zcrud_annotations/zcrud_annotations.dart' as z;\n"
        "part 'orphan_aliased.g.dart';\n@z.ZcrudModel()\nclass OrphanAliased {}\n");
    final cBad2 = _dart(['scripts/ci/gate_codegen.dart', '--root', cgBad2.path]);
    _check('codegen/fixture-aliased', cBad2.exitCode != 0,
        'exit=${cBad2.exitCode} (attendu !=0 — @z.ZcrudModel aliasé, L-1)');

    // ---- Gate codegen-distribution (ES-1/D1) ----
    //
    // ⚠️ FIXTURE DÉDIÉE ET ISOLÉE (règle R2 de la rétro ES-1 : une fixture qui
    // déclenche deux règles n'en prouve aucune). Ce gate n'a qu'UNE règle — « un
    // `part` d'un `lib/` distribué ne doit pas désigner un fichier gitignoré » —
    // et on la prouve dans les DEUX sens :
    //   (a) fixture VIOLANTE : `part 'e.g.dart'` dont la cible est gitignorée
    //       (la négation `!packages/*/lib/**/*.g.dart` de la racine est ANCRÉE sur
    //       `packages/` : elle ne s'applique pas au chemin de la fixture, hors
    //       `packages/`) ⇒ ROUGE, et le message DOIT nommer le fichier + la
    //       négation corrective ;
    //   (b) CONTRE-ÉPREUVE : la MÊME fixture avec un `part` NON gitignoré ⇒ VERT.
    //       Sans (b), un gate qui rougirait sur la simple PRÉSENCE d'un `part`
    //       passerait la preuve (a) sans rien prouver du tout.
    //
    // La fixture vit DANS le dépôt (répertoire temp à la racine) : l'autorité du
    // verdict est `git check-ignore`, qui n'a de sens que dans un arbre git.
    stdout.writeln('== gate:codegen-distribution ==');
    final dClean = _dart(['scripts/ci/gate_codegen_distribution.dart']);
    _check('codegen-dist/clean', dClean.exitCode == 0, 'exit=${dClean.exitCode} (attendu 0)');

    distTmp = Directory('.').createTempSync('.zcrud_gate_dist_');
    final fakeLib = Directory('${distTmp.path}/packages/zcrud_fake_dist/lib/src')
      ..createSync(recursive: true);
    File('${fakeLib.path}/e.dart').writeAsStringSync(
        "// Fixture éphémère (prove_gates) — codegen gitignoré dans un lib/.\n"
        "part 'e.g.dart';\n\nclass ZFakeDist {}\n");
    File('${fakeLib.path}/e.g.dart').writeAsStringSync('part of \'e.dart\';\n');
    final dBad = _dart([
      'scripts/ci/gate_codegen_distribution.dart',
      '--root', '${distTmp.path}/packages',
    ]);
    final dOut = '${dBad.stdout}${dBad.stderr}';
    // Le gate imprime des chemins relatifs au cwd, sans le `./` que
    // `Directory('.').createTempSync` place en tête : on normalise avant de comparer.
    final fakeGen = '${fakeLib.path}/e.g.dart'
        .replaceAll('\\', '/')
        .replaceFirst(RegExp(r'^\./'), '');
    final namesFile = dOut.contains(fakeGen);
    final namesFix = dOut.contains('!packages/zcrud_fake_dist/lib/**/*.g.dart');
    _check(
      'codegen-dist/fixture-part-gitignore',
      dBad.exitCode != 0 && namesFile && namesFix,
      'exit=${dBad.exitCode} (attendu !=0) · nomme le .g.dart gitignoré: $namesFile · '
      'donne la négation corrective: $namesFix',
    );

    // (b) Contre-épreuve : `part` vers un fichier NON gitignoré ⇒ VERT.
    File('${fakeLib.path}/e.dart').writeAsStringSync(
        "part 'e_impl.dart';\n\nclass ZFakeDist {}\n");
    File('${fakeLib.path}/e_impl.dart').writeAsStringSync("part of 'e.dart';\n");
    File('${fakeLib.path}/e.g.dart').deleteSync();
    final dOk = _dart([
      'scripts/ci/gate_codegen_distribution.dart',
      '--root', '${distTmp.path}/packages',
    ]);
    _check(
      'codegen-dist/contre-epreuve-part-versionne',
      dOk.exitCode == 0,
      'exit=${dOk.exitCode} (attendu 0 — un `part` NON gitignoré ne doit PAS rougir : '
      'prouve que la rougeur de la fixture vient bien de l\'IGNORABILITÉ)',
    );

    // ---- Gate melos M-1 ----
    stdout.writeln('== gate:melos ==');
    final mClean = _dart(['scripts/ci/gate_melos_divergence.dart']);
    _check('melos/clean', mClean.exitCode == 0, 'exit=${mClean.exitCode} (attendu 0)');

    // Fixture : copie des deux fichiers avec une divergence injectee.
    final pub = File('pubspec.yaml').readAsStringSync();
    final mel = File('melos.yaml').readAsStringSync();
    final pubCopy = File('${tmp.path}/pubspec.yaml')..writeAsStringSync(pub);
    // Diverger : renommer le exec du script analyze dans la copie melos.yaml.
    final melDiverged = mel.replaceFirst('exec: dart analyze .', 'exec: dart analyze --fatal-infos .');
    final melCopy = File('${tmp.path}/melos.yaml')..writeAsStringSync(melDiverged);
    final mBad = _dart([
      'scripts/ci/gate_melos_divergence.dart',
      '--pubspec', pubCopy.path,
      '--melos', melCopy.path,
    ]);
    _check('melos/fixture', mBad.exitCode != 0, 'exit=${mBad.exitCode} (attendu !=0)');

    // ---- Gate acyclicite AD-1 (L-3 : dev_dependencies + dependency_overrides) ----
    stdout.writeln('== gate:graph (AD-1, L-3) ==');
    final gClean = _py(['scripts/dev/graph_proof.py']);
    _check('graph/clean', gClean.exitCode == 0, 'exit=${gClean.exitCode} (attendu 0)');

    // Fixture 1 : cycle via dev_dependencies (prouve que le bloc est desormais lu).
    final gRoot = Directory('${tmp.path}/gpk')..createSync();
    Directory('${gRoot.path}/zcrud_fa').createSync();
    Directory('${gRoot.path}/zcrud_fb').createSync();
    File('${gRoot.path}/zcrud_fa/pubspec.yaml').writeAsStringSync(
        'name: zcrud_fa\ndependencies:\n  zcrud_fb: ^0.0.1\n');
    File('${gRoot.path}/zcrud_fb/pubspec.yaml').writeAsStringSync(
        'name: zcrud_fb\ndev_dependencies:\n  zcrud_fa: ^0.0.1\n'); // back-edge en dev_deps => cycle
    final gDev = _py(['scripts/dev/graph_proof.py', gRoot.path]);
    _check('graph/fixture-dev_dependencies', gDev.exitCode != 0,
        'exit=${gDev.exitCode} (attendu !=0, cycle via dev_dependencies)');

    // Fixture 2 : cycle via dependency_overrides.
    final gRoot2 = Directory('${tmp.path}/gpk2')..createSync();
    Directory('${gRoot2.path}/zcrud_ga').createSync();
    Directory('${gRoot2.path}/zcrud_gb').createSync();
    File('${gRoot2.path}/zcrud_ga/pubspec.yaml').writeAsStringSync(
        'name: zcrud_ga\ndependencies:\n  zcrud_gb: ^0.0.1\n');
    File('${gRoot2.path}/zcrud_gb/pubspec.yaml').writeAsStringSync(
        'name: zcrud_gb\ndependency_overrides:\n  zcrud_ga: ^0.0.1\n');
    final gOvr = _py(['scripts/dev/graph_proof.py', gRoot2.path]);
    _check('graph/fixture-dependency_overrides', gOvr.exitCode != 0,
        'exit=${gOvr.exitCode} (attendu !=0, cycle via dependency_overrides)');

    // ---- Gate compat FR-25 (E1-4) — dry-run de résolution du triplet ----
    // Dépend de la toolchain Flutter (fournie en CI par subosito). La voie
    // manifeste (bloquante) résout tool/compat_check ; la fixture épingle une
    // borne d'analyzer impossible à co-résoudre => échec prouvé.
    stdout.writeln('== gate:compat (FR-25, E1-4) ==');
    final coClean = _dart(['scripts/ci/gate_compat_resolution.dart']);
    _check('compat/clean', coClean.exitCode == 0,
        'exit=${coClean.exitCode} (attendu 0 — triplet co-résout)');

    // Fixture ÉPHÉMÈRE : package de compat avec analyzer borné hors intersection.
    final coBad = Directory('${tmp.path}/compatbad')..createSync();
    File('${coBad.path}/pubspec.yaml').writeAsStringSync(
        'name: zcrud_compat_fixture_bad\n'
        'publish_to: none\n'
        'environment:\n'
        '  sdk: ^3.12.2\n'
        '  flutter: ">=3.24.0"\n'
        'dependencies:\n'
        '  flutter:\n'
        '    sdk: flutter\n'
        '  flutter_quill: ^11.5.0\n'
        '  analyzer: ">=99.0.0 <100.0.0"\n'); // borne impossible => conflit
    final coBadRun =
        _dart(['scripts/ci/gate_compat_resolution.dart', '--package', coBad.path]);
    _check('compat/fixture', coBadRun.exitCode != 0,
        'exit=${coBadRun.exitCode} (attendu !=0 — analyzer hors intersection)');

    // Voie opportuniste : LEX_WORKSPACE absent => SKIP propre, gate reste vert.
    final coSkip = Process.runSync(
        'dart', ['run', 'scripts/ci/gate_compat_resolution.dart'],
        environment: {'LEX_WORKSPACE': '/does/not/exist/lex'});
    _check('compat/opportuniste-skip', coSkip.exitCode == 0,
        'exit=${coSkip.exitCode} (attendu 0 — workspace absent = informationnel)');

    // ---- Gate reserved-keys (AD-19.1, ES-1.4) ----
    // Volet (A) comportemental : prouvé EN PERMANENCE par le contre-exemple
    // mensonger `_LyingEntity` du harnais (tool/reserved_keys_gate) — le gate ne
    // peut pas devenir tautologiquement vert. On prouve ici les deux voies
    // STATIQUES (volet B syntaxique + contrôle de couverture), sur fixtures.
    stdout.writeln('== gate:reserved-keys (AD-19.1, ES-1.4) ==');
    final rkClean = _dart(['scripts/ci/gate_reserved_keys.dart']);
    _check('reserved-keys/clean', rkClean.exitCode == 0,
        'exit=${rkClean.exitCode} (attendu 0 — arbre réel, volets A+B+couverture)');

    // Fixture volet (B) : classe `with ZExtensible` SANS `ZSyncMeta.reservedKeys`.
    final rkB = Directory('${tmp.path}/rkb')..createSync();
    Directory('${rkB.path}/packages/zcrud_fake/lib/src')
        .createSync(recursive: true);
    File('${rkB.path}/packages/zcrud_fake/lib/src/z_bad.dart').writeAsStringSync(
        'class ZBad extends ZEntity with ZExtensible {\n'
        '  ZBad(this.extra);\n'
        '  final Map<String, dynamic> extra;\n'
        '}\n');
    final rkBadB =
        _dart(['scripts/ci/gate_reserved_keys.dart', '--root', rkB.path]);
    final rkBadBOut = '${rkBadB.stdout}${rkBadB.stderr}';
    _check(
        'reserved-keys/fixture-syntaxique',
        rkBadB.exitCode != 0 && rkBadBOut.contains(_rkVoletBMsg),
        'exit=${rkBadB.exitCode} (attendu !=0 — ZExtensible sans '
        'ZSyncMeta.reservedKeys) · message du volet (B) présent: '
        '${rkBadBOut.contains(_rkVoletBMsg)}');

    // Fixture COUVERTURE (1) : un registrar généré existe sur disque mais n'est
    // câblé nulle part dans le harnais (faux vert par omission).
    final rkC = Directory('${tmp.path}/rkc')..createSync();
    Directory('${rkC.path}/packages/zcrud_fake/lib/src')
        .createSync(recursive: true);
    File('${rkC.path}/packages/zcrud_fake/lib/src/z_ghost.g.dart')
        .writeAsStringSync(
            'void registerZGhost(ZcrudRegistry registry) =>\n'
            "    registry.register<ZGhost>('ghost');\n");
    final rkBadC =
        _dart(['scripts/ci/gate_reserved_keys.dart', '--root', rkC.path]);
    final rkBadCOut = '${rkBadC.stdout}${rkBadC.stderr}';
    _check(
        'reserved-keys/fixture-registrar-non-cable',
        rkBadC.exitCode != 0 && rkBadCOut.contains('n\'est pas câblé dans'),
        'exit=${rkBadC.exitCode} (attendu !=0 — registrar non câblé = faux vert '
        'par omission)');

    // Fixture COUVERTURE (2) — CÂBLAGE MORT : le harnais câble `registerZGhost`
    // (élément RÉEL du littéral `kRegistrars`) alors qu'aucun `*.g.dart` du
    // disque ne le déclare. Règle (2) jamais prouvée avant (M1).
    final rkD = Directory('${tmp.path}/rkd')..createSync();
    Directory('${rkD.path}/packages/zcrud_fake/lib').createSync(recursive: true);
    Directory('${rkD.path}/tool/reserved_keys_gate/lib/src')
        .createSync(recursive: true);
    File('${rkD.path}/tool/reserved_keys_gate/lib/src/registrars.dart')
        .writeAsStringSync(
            'const List<ZRegistrar> kRegistrars = <ZRegistrar>[registerZGhost];\n'
            'const Map<String, Map<String, dynamic>> kProbeBodies =\n'
            '    <String, Map<String, dynamic>>{};\n');
    final rkBadD =
        _dart(['scripts/ci/gate_reserved_keys.dart', '--root', rkD.path]);
    final rkBadDOut = '${rkBadD.stdout}${rkBadD.stderr}';
    _check(
        'reserved-keys/fixture-cablage-mort',
        rkBadD.exitCode != 0 && rkBadDOut.contains('câblage MORT'),
        'exit=${rkBadD.exitCode} (attendu !=0 — registrar câblé, absent du disque)');

    // ---- Règle (3) `E_disk \ E_covered` : PREUVE ISOLÉE, 4 FORMES (H1/M1) ----
    // Chaque fixture est VERTE au volet (B) et ne peut rougir que par (3).
    // ⚠️ Non-régression de H1 : ces 4 formes traversaient le gate en VERT.
    _checkRule3(
      tmp,
      'couverture-forme-1-une-ligne',
      <String>['ZOneLine'],
      'class ZOneLine extends ZEntity with ZExtensible implements ZSyncable {\n'
      '  ZOneLine(this.extra);\n'
      '  final Map<String, dynamic> extra;\n'
      '$_rkGuard'
      '}\n',
    );

    // Forme 2 : en-tête ENROULÉE — c'est `dart format` LUI-MÊME qui la produit
    // dès que la déclaration dépasse 80 colonnes (+ `extra` exposé par GETTER,
    // invisible au volet (B) de la v1).
    _checkRule3(
      tmp,
      'couverture-forme-2-entete-enroulee',
      <String>['ZSmartNoteRevisionSnapshot'],
      'class ZSmartNoteRevisionSnapshot extends ZEntity\n'
      '    with ZExtensible\n'
      '    implements ZSyncable, ZComparableEntity {\n'
      '  ZSmartNoteRevisionSnapshot(this._extra);\n'
      '  final Map<String, dynamic> _extra;\n'
      '  Map<String, dynamic> get extra => _extra;\n'
      '$_rkGuard'
      '}\n',
    );

    _checkRule3(
      tmp,
      'couverture-forme-3-final-class',
      <String>['ZExam'],
      'final class ZExam with ZExtensible {\n'
      '  ZExam(this.extra);\n'
      '  final Map<String, dynamic> extra;\n'
      '$_rkGuard'
      '}\n',
    );

    // Formes 4 : les 3 autres modificateurs de classe Dart 3.
    _checkRule3(
      tmp,
      'couverture-forme-4-base-sealed-interface',
      <String>['ZBaseNote', 'ZSealedNote', 'ZInterfaceNote'],
      'base class ZBaseNote with ZExtensible {\n'
      '  ZBaseNote(this.extra);\n'
      '  final Map<String, dynamic> extra;\n'
      '$_rkGuard'
      '}\n'
      '\n'
      'sealed class ZSealedNote with ZExtensible {\n'
      '  ZSealedNote(this.extra);\n'
      '  final Map<String, dynamic> extra;\n'
      '}\n'
      '\n'
      'interface class ZInterfaceNote with ZExtensible {\n'
      '  ZInterfaceNote(this.extra);\n'
      '  final Map<String, dynamic> extra;\n'
      '}\n',
    );

    // Forme 5 (bonus AST) : alias de classe `class X = Y with ZExtensible;`.
    _checkRule3(
      tmp,
      'couverture-forme-5-alias-de-classe',
      <String>['ZAliasNote'],
      'class ZAliasNote = ZEntity with ZExtensible;\n'
      '\n'
      'class ZHolder {\n'
      '$_rkGuard'
      '}\n',
    );

    // ---- Règle (3) — `ZExtensible` **TRANSITIF** (M4, code-review ES-2.0) ----
    //
    // LE trou que ces fixtures ferment : une entité écrite à la main héritant
    // `ZExtensible` par un super-type INTERMÉDIAIRE échappait INTÉGRALEMENT au
    // gate (ni `E_disk` — super-type direct non `ZExtensible` et `extra` hérité,
    // donc non « concret » — ni `R_disk` — aucun registrar). Elle n'était NI
    // sondée, NI signalée. Pré-existant, mais ES-2.0 l'a rendu PORTEUR : tout le
    // filet DW-ES14-1 repose désormais sur ce contrôle de couverture, et ES-2
    // crée ~8 entités dont plusieurs à la main.
    //
    // ⚠️ Isolation (R2) : chaque fichier porte `...ZSyncMeta.reservedKeys` ⇒
    // volet (B) MUET (asserté) ; aucun `*.g.dart`, aucun harnais ⇒ règles (1),
    // (2), (4) muettes. Seule (3) peut rougir.
    //
    // Le nom `ZSmartNote` n'est pas décoratif : c'est l'entité ES-2 réelle qui
    // aurait traversé le gate en VERT.
    _checkRule3Files(
      tmp,
      'couverture-transitif-super-type-indirect',
      // La BASE **et** la dérivée doivent être nommées. Avant M4, seule la base
      // l'était : `ZSmartNote` passait au travers, invisible.
      <String>['ZBaseStudyEntity', 'ZSmartNote'],
      <String, String>{
        'z_base_study_entity.dart':
            'abstract class ZBaseStudyEntity with ZExtensible {\n'
            '  ZBaseStudyEntity(this.extra);\n'
            '  final Map<String, dynamic> extra;\n'
            '$_rkGuard'
            '}\n',
        // ⛔ Ne cite PAS `ZExtensible`, ne déclare PAS `extra` : invisible pour
        //    la v1 du gate. C'est le fichier qui prouve la résolution
        //    TRANSITIVE — et CROSS-FICHIER (l'index recolle les deux).
        'z_smart_note.dart': 'class ZSmartNote extends ZBaseStudyEntity {\n'
            '  ZSmartNote(super.extra, this.title);\n'
            '  final String title;\n'
            '$_rkGuard'
            '}\n',
      },
    );

    // Chaîne à 2 niveaux + `mixin M on ZExtensible` : les deux autres arêtes que
    // l'index doit savoir traverser (`on` était totalement ignorée par la v1).
    _checkRule3Files(
      tmp,
      'couverture-transitif-chaine-et-mixin-on',
      <String>['ZDeepNote', 'ZOnMixinNote'],
      <String, String>{
        'z_chain.dart': 'abstract class ZL1 with ZExtensible {\n'
            '  ZL1(this.extra);\n'
            '  final Map<String, dynamic> extra;\n'
            '$_rkGuard'
            '}\n'
            '\n'
            'abstract class ZL2 extends ZL1 {\n'
            '  ZL2(super.extra);\n'
            '}\n'
            '\n'
            // Profondeur 3 : `ZDeepNote -> ZL2 -> ZL1 -> ZExtensible`.
            'class ZDeepNote extends ZL2 {\n'
            '  ZDeepNote(super.extra);\n'
            '}\n',
        'z_on_mixin.dart': 'mixin ZAudioSlot on ZExtensible {\n'
            '  String get audioUrl;\n'
            '}\n'
            '\n'
            // `ZOnMixinNote` mixe `ZAudioSlot`, dont la CONTRAINTE (`on`) est
            // `ZExtensible` ⇒ elle EST `ZExtensible`.
            'class ZOnMixinNote with ZAudioSlot {\n'
            '  ZOnMixinNote(this.extra, this.audioUrl);\n'
            '  final Map<String, dynamic> extra;\n'
            '  @override\n'
            '  final String audioUrl;\n'
            '$_rkGuard'
            '}\n',
      },
    );

    // ---- Règle (g) — CANAUX HORS-CODEGEN : PREUVE ISOLÉE (H1, ES-2.1) --------
    //
    // LE trou que ces fixtures ferment : le harnais TRANSPORTAIT `source` et
    // `learning` dans ses sondes sans que RIEN ne les OBSERVE. Retirer
    // `kLearningKey` de `_reservedKeys` laissait le **gate VERT** — le filet
    // était un test ARTISANAL, par canal, dans le package. Rien n'obligeait le
    // PROCHAIN canal (ES-2.2 `ZSmartNote.content`, ES-2.5…) à naître avec son
    // observateur : **R1 violé**.
    _checkRuleG(
      tmp,
      'canal-hors-codegen-1-non-reserve',
      reservedChannel: false, // ⇐ LA FAUTE : le canal fuit dans `extra`
      probedChannel: true,
      expectedMsg: _rkG1Msg,
      forbiddenMsg: _rkG2Msg,
    );

    // (g2) donne ses DENTS à (f) : sans elle, on désactive l'assertion
    // comportementale en VIDANT la sonde.
    _checkRuleG(
      tmp,
      'canal-hors-codegen-2-non-sonde',
      reservedChannel: true,
      probedChannel: false, // ⇐ LA FAUTE : (f) n'observerait jamais ce canal
      expectedMsg: _rkG2Msg,
      forbiddenMsg: _rkG1Msg,
    );

    // ---- Règle (h) — POLITIQUE `hide` DES EXTENSIONS GÉNÉRÉES (M2 généralisé) --
    //
    // LE trou que cette fixture ferme (trouvé PAR CETTE RÈGLE, sur l'arbre réel) :
    // `ZFlashcardZcrud` — l'entité PHARE, `ZExtensible`, porteuse du canal
    // `source` — était **EXPORTÉE PUBLIQUEMENT** sous 1000+ tests verts. Son
    // `copyWith` GÉNÉRÉ remet `extra`/`extension`/`source` aux DÉFAUTS. Les 3
    // autres `ZExtensible` du repo étaient bien `hide` : la politique vivait en
    // COMMENTAIRE de barrel, aucune machine ne la tenait. **La faute de H1, encore.**
    //
    // Isolation (R2) : la fixture n'a NI `*.g.dart`, NI harnais, et porte
    // `...ZSyncMeta.reservedKeys` ⇒ volet (B) et règles (1)/(2)/(4)/(g) MUETS ;
    // l'entité EST couverte par une sonde manuelle ⇒ règle (3) MUETTE.
    // **Seule (h) peut rougir.**
    final rkH = Directory('${tmp.path}/rkh')..createSync();
    final rkHSrc = Directory('${rkH.path}/packages/zcrud_fake/lib/src/domain')
      ..createSync(recursive: true);
    File('${rkHSrc.path}/z_leaky.dart').writeAsStringSync(
      "@ZcrudModel(kind: 'leaky')\n"
      'class ZLeaky with ZExtensible {\n'
      '  ZLeaky(this.extra);\n'
      '  @override\n'
      '  final Map<String, dynamic> extra;\n'
      '$_rkGuard'
      '}\n',
    );
    // Le BARREL public : exporte l'entité SANS masquer son extension générée.
    File('${rkH.path}/packages/zcrud_fake/lib/zcrud_fake.dart')
        .writeAsStringSync("export 'src/domain/z_leaky.dart';\n");
    // Sonde manuelle ⇒ l'entité est COUVERTE (règle (3) muette).
    final rkHHarness = Directory('${rkH.path}/tool/reserved_keys_gate/lib/src')
      ..createSync(recursive: true);
    File('${rkHHarness.path}/registrars.dart').writeAsStringSync(
      'const List<ZRegistrar> kRegistrars = <ZRegistrar>[];\n'
      'const Map<String, Map<String, dynamic>> kProbeBodies =\n'
      '    <String, Map<String, dynamic>>{};\n',
    );
    File('${rkHHarness.path}/manual_probes.dart').writeAsStringSync(
      'final List<ZManualProbe> kManualProbes = <ZManualProbe>[\n'
      "  ZManualProbe(className: 'ZLeaky'),\n"
      '];\n',
    );
    final rkBadH =
        _dart(['scripts/ci/gate_reserved_keys.dart', '--root', rkH.path]);
    final rkBadHOut = '${rkBadH.stdout}${rkBadH.stderr}';
    final hByRule = rkBadHOut.contains('(h) EXTENSION GÉNÉRÉE EXPORTÉE') &&
        rkBadHOut.contains('ZLeakyZcrud');
    // ⚠️ Le marqueur de la règle (3) NE PEUT PAS être « est `ZExtensible` » : ce
    // fragment apparaît AUSSI dans le message de (h) lui-même (collision de
    // sous-chaîne — première rédaction, prise en défaut par la fixture). On vise
    // un fragment PROPRE à (3).
    final hIsolated = !rkBadHOut.contains(_rkVoletBMsg) &&
        !rkBadHOut.contains('ni sondée') && // règle (3)
        !rkBadHOut.contains(_rkG1Msg) &&
        !rkBadHOut.contains(_rkG2Msg);
    _check(
      'reserved-keys/hide-extension-generee-exportee',
      rkBadH.exitCode != 0 && hByRule && hIsolated,
      'exit=${rkBadH.exitCode} (attendu !=0) · règle (h) nomme ZLeakyZcrud: '
      '$hByRule · ISOLÉE (volet B, (3), (g) muets): $hIsolated',
    );

    // Contre-épreuve : le MÊME arbre, avec le `hide` ⇒ le gate se TAIT.
    // (Sans elle, (h) pourrait rougir pour n'importe quelle raison.)
    File('${rkH.path}/packages/zcrud_fake/lib/zcrud_fake.dart')
        .writeAsStringSync("export 'src/domain/z_leaky.dart' hide ZLeakyZcrud;\n");
    final rkOkH =
        _dart(['scripts/ci/gate_reserved_keys.dart', '--root', rkH.path]);
    _check(
      'reserved-keys/hide-extension-generee-masquee',
      rkOkH.exitCode == 0,
      'exit=${rkOkH.exitCode} (attendu 0 — le `hide` SUFFIT à éteindre (h) : '
      'la règle vise bien l\'EXPORT, et rien d\'autre)',
    );

    // ---- Gate serialization-floor (ES-4.0, R16, DW-ES35-1) ------------------
    //
    // LE trou que cette preuve ferme : la population redevable du gate
    // `verify:serialization` est SELF-DÉCLARÉE par opt-in (tag `serialization-compat`
    // du `dart_test.yaml`, ES-3.5/D7). Retirer le tag d'un socle, supprimer son
    // dossier `test/`, ou déplacer le package le fait SORTIR de la population
    // SILENCIEUSEMENT — le gate reste VERT (faux-vert RÉSIDUEL DW-ES35-1, R6/R10).
    // Le PLANCHER constant `{zcrud_firestore, zcrud_generator, zcrud_study_kernel}`
    // rend cette sortie RC=1 INCONDITIONNEL.
    //
    // Isolation (R2) : la fixture est un dossier packages VIDE ⇒ les 3 socles sont
    // ABSENTS de la population ⇒ le plancher DOIT mordre. Exécutée SANS
    // l'interrupteur (`_verifyNoSwitch`), donc le skip ordinaire est non-fatal :
    // tout RC=1 est imputable au plancher SEUL, jamais à une suite parasite
    // (population vide ⇒ AUCUNE exécution de test). La fixture VIDE prouve AUSSI
    // l'anti-PIÈGE-A : le contrôle plancher précède l'early-return `withTests.isEmpty`
    // (un plancher placé APRÈS donnerait le NO-OP RC=0 — code mort). INJ-4 (retrait
    // du bloc plancher du code) fait rougir (a) : c'est sa raison d'être (R12).
    stdout.writeln('== gate:serialization-floor (ES-4.0, R16) ==');

    // (a) VIOLATION — dossier packages éphémère VIDE (les 3 socles absents),
    // SANS interrupteur ⇒ RC=1 + bannière FLOOR nommant les 3 socles constants.
    final floorEmpty = Directory('${tmp.path}/floor_empty_population')
      ..createSync();
    final fBad = _verifyNoSwitch(['--packages', floorEmpty.path]);
    final fBadOut = '${fBad.stdout}${fBad.stderr}';
    final fNamesBanner = fBadOut.contains('FLOOR VIOLATION');
    final fNamesAll = fBadOut.contains('zcrud_firestore') &&
        fBadOut.contains('zcrud_generator') &&
        fBadOut.contains('zcrud_study_kernel');
    _check(
      'serialization-floor/fixture-exit-population',
      fBad.exitCode != 0 && fNamesBanner && fNamesAll,
      'exit=${fBad.exitCode} (attendu !=0, SANS interrupteur ⇒ imputable au '
      'plancher SEUL) · bannière FLOOR: $fNamesBanner · nomme les 3 socles '
      'constants: $fNamesAll · anti-PIÈGE-A (population vide ⇒ RC=1, pas le NO-OP)',
    );

    // (b) CONTRE-ÉPREUVE — l'arbre RÉEL (les 3 socles présents & taggés) ⇒ RC=0
    // (plancher MUET, pas de faux-positif). Sans (b), un plancher qui rougirait
    // sur n'importe quel arbre passerait (a) sans rien prouver.
    final fOk = _verifyNoSwitch(<String>['--packages', 'packages']);
    _check(
      'serialization-floor/contre-epreuve-arbre-reel',
      fOk.exitCode == 0,
      'exit=${fOk.exitCode} (attendu 0 — les 3 socles présents & taggés ⇒ '
      'plancher muet ; prouve que la rougeur de (a) vient bien de la SORTIE de '
      'population, pas de la présence du contrôle)',
    );

    stdout.writeln('');
    stdout.writeln('RESULTAT: $_passed OK, $_failed FAIL.');
    rc = _failed == 0 ? 0 : 1;
  } finally {
    // Nettoyage inconditionnel des fixtures éphémères de l'arbre réel (M-3) :
    // jamais laissées committées à l'état de violation.
    _cleanupFixture(binFixture);
    _cleanupFixture(studyFixture);
    try {
      tmp.deleteSync(recursive: true);
    } catch (_) {}
    // Fixture ES-1/D1 : créée à la RACINE du dépôt (contrainte `git check-ignore`)
    // => son nettoyage est NON NÉGOCIABLE (sinon elle apparaîtrait dans
    // `git status` et pourrait être committée à l'état de violation).
    try {
      distTmp?.deleteSync(recursive: true);
    } catch (_) {}
  }
  // ⚠️ `exit()` DOIT rester HORS du `try` : en Dart, `exit()` termine le
  // processus IMMÉDIATEMENT — les blocs `finally` en cours ne sont PAS exécutés.
  // Tant que l'`exit` vivait DANS le `try`, le « nettoyage inconditionnel en
  // finally » ne tournait QUE sur exception : sur le chemin NOMINAL il était du
  // CODE MORT (les `packages/*/bin/` vides et les répertoires temp fuyaient à
  // chaque exécution). Le patron anti-résidu de la story était lui-même un faux
  // vert (constaté en remédiation ES-1.4).
  exit(rc);
}

/// Arbre réel vert, puis une fixture par règle. Chaque fixture part des
/// manifestes RÉELS et n'en change qu'un point : un rouge ne peut venir que de
/// la règle visée, dont le message est asserté.
void Function(String, String, String? Function(String), String) _bancManifestes(
    Directory tmp, String nomGate, String gate) {
  stdout.writeln('== gate:$nomGate ==');
  final reel = _dart([gate]);
  _check('$nomGate/clean', reel.exitCode == 0,
      'exit=${reel.exitCode} (attendu 0) ${reel.stderr}');

  final copies = Directory('third_party')
      .listSync()
      .whereType<Directory>()
      .map((d) => d.path)
      .toList();
  final fichiers = <String>[
    'pubspec.yaml',
    'example/pubspec.yaml',
    'tool/compat_check/pubspec.yaml',
    'docs/private-git-consumption.md',
    'docs/site/demarrage-rapide.md',
    for (final d in Directory('packages').listSync().whereType<Directory>())
      '${d.path}/pubspec.yaml',
    for (final c in copies)
      for (final f in ['pubspec.yaml', 'LICENSE', 'ZCRUD.md']) '$c/$f',
  ];
  var n = 0;
  return (nom, cible, muter, message) {
    final root = Directory('${tmp.path}/$nomGate${n++}')..createSync();
    for (final f in fichiers) {
      final source = File(f);
      if (!source.existsSync()) continue;
      var texte = source.readAsStringSync();
      if (f == cible) {
        final mute = muter(texte);
        if (mute == null) continue; // fichier absent de la fixture
        if (mute == texte) {
          _check('$nomGate/$nom', false, 'mutation sans effet sur $f');
          return;
        }
        texte = mute;
      }
      File('${root.path}/$f')
        ..createSync(recursive: true)
        ..writeAsStringSync(texte);
    }
    final r = _dart([gate, '--root', root.path]);
    _check(
        '$nomGate/$nom',
        r.exitCode == 1 && '${r.stderr}'.contains(message),
        'exit=${r.exitCode} (attendu 1, « $message »)');
  };
}

void _prouverThirdParty(Directory tmp) {
  final cas = _bancManifestes(
      tmp, 'third-party', 'scripts/ci/gate_third_party.dart');
  const quill = 'third_party/flutter_quill';
  cas('version-montée', '$quill/pubspec.yaml',
      (t) => t.replaceFirst('+zcrud.1', '+zcrud.2'), 'attendu `">=11.6.0+zcrud.2');
  cas('version-sans-suffixe', '$quill/pubspec.yaml',
      (t) => t.replaceFirst('+zcrud.1', ''), 'attendu `X.Y.Z+zcrud.N`');
  cas('borne-relâchée', 'packages/zcrud_markdown/pubspec.yaml',
      (t) => t.replaceFirst('">=11.6.0+zcrud.1 <11.6.1"', '^11.6.0'),
      'packages/zcrud_markdown/pubspec.yaml : `flutter_quill');
  cas('borne-transitive-retirée', 'packages/zcrud_dnd/pubspec.yaml',
      (t) => t.replaceFirst(RegExp(r'  super_native_extensions: .*\n'), ''),
      'super_native_extensions : aucun paquet ne l\'exige');
  cas('licence-absente', '$quill/LICENSE', (_) => null, 'LICENSE absente');
  cas('notice-absente', '$quill/ZCRUD.md', (_) => null, 'ZCRUD.md absent');
  cas('override-racine-absent', 'pubspec.yaml',
      (t) => t.replaceFirst('    path: third_party/get\n', '    path: ailleurs\n'),
      'override de `get`');
  cas('recette-incomplète', 'docs/private-git-consumption.md',
      (t) => t.replaceFirst('path: third_party/get }', 'path: get }'),
      'private-git-consumption.md : override de `get`');
}

void _prouverRecette(Directory tmp) {
  final cas = _bancManifestes(
      tmp, 'consumption-recipe', 'scripts/ci/gate_consumption_recipe.dart');
  const recette = 'docs/private-git-consumption.md';
  cas('paquet-non-listé', recette,
      (t) => t.replaceAll('path: packages/zcrud_dnd }', 'path: zcrud_dnd }'),
      'absent(s) de la recette de consommation :\n   zcrud_dnd');
  cas('étiquette-périmée', recette,
      (t) => t.replaceFirst(RegExp(r'ref: v[0-9.]+'), 'ref: v0.14.0'),
      'v0.14.0');
  const guide = 'docs/site/demarrage-rapide.md';
  cas('étiquette-périmée-du-site', guide,
      (t) => t.replaceFirst(RegExp(r'ref: v[0-9.]+'), 'ref: v3.3.0'),
      'v3.3.0 dans $guide');
  cas('exemple-incomplet-du-site', guide,
      (t) => t.replaceFirst(
          RegExp(r'(?<=dependency_overrides:\n)  zcrud_core:\n.*\n'), ''),
      '$guide : exemple, override(s) manquant(s) : zcrud_core');
  cas('ligne-de-tableau-retirée', recette,
      (t) => t.replaceFirst(RegExp(r'\| `zcrud_list` \|.*\n'), ''),
      '| `zcrud_list` | core, ui_kit | — |');
  cas('dépendance-ajoutée', 'packages/zcrud_menu/pubspec.yaml',
      (t) => t.replaceFirst('\n  zcrud_core:', '\n  zcrud_html: any\n  zcrud_core:'),
      '| `zcrud_menu` | core, html | flutter_colorpicker, flutter_quill |');
  cas('exemple-incomplet', recette,
      (t) => t.replaceFirst(
          RegExp(r'  flutter_quill:\n.*path: third_party/flutter_quill \}\n'), ''),
      'exemple, override(s) manquant(s) : flutter_quill');
  cas('exemple-trop-large', recette, (t) {
    const entree = '  zcrud_study_kernel:\n';
    return t.replaceFirst(entree, '  zcrud_export: any\n$entree');
  }, 'exemple, override(s) en trop : zcrud_export');
}

/// `gate:material` : arbre réel vert, puis l'ancien import, sous ses deux formes,
/// à côté d'un fichier migré (sans lequel le contrôle positif rougirait seul).
void _prouverMaterial(Directory tmp) {
  const gate = 'scripts/ci/gate_material.dart';
  stdout.writeln('== gate:material ==');
  final reel = _dart([gate]);
  _check('material/clean', reel.exitCode == 0,
      'exit=${reel.exitCode} (attendu 0)');
  const interdits = {
    'import-material': "import 'package:flutter/material.dart' show Colors;\n",
    'export-cupertino': 'export "package:flutter/cupertino.dart";\n',
  };
  const pubspec = 'name: p\ndependencies:\n  material_ui: any\n';
  // Un paquet conforme, puis un écart aux règles de pureté.
  final purete = <String, (String, String, bool)>{
    'conforme': (pubspec, 'lib/src/presentation', true),
    'domaine-pur': (pubspec, 'lib/src/domain', false),
    'non-déclaré': ('name: p\ndependencies:\n  flutter: any\n', 'lib/src', false),
  };
  purete.forEach((nom, cas) {
    final (manifeste, dossier, vert) = cas;
    final p = Directory('${tmp.path}/mat-$nom/packages/p');
    File('${p.path}/$dossier/a.dart')
      ..createSync(recursive: true)
      ..writeAsStringSync("import 'package:material_ui/material_ui.dart';\n");
    File('${p.path}/pubspec.yaml').writeAsStringSync(manifeste);
    final r = _dart([gate, '--root', '${tmp.path}/mat-$nom']);
    _check('material/$nom', (r.exitCode == 0) == vert,
        'exit=${r.exitCode} (attendu ${vert ? 0 : 1})');
  });
  interdits.forEach((nom, ligne) {
    final lib = Directory('${tmp.path}/mat-$nom/packages/p/lib')
      ..createSync(recursive: true);
    File('${lib.parent.path}/pubspec.yaml').writeAsStringSync(pubspec);
    File('${lib.path}/ok.dart')
        .writeAsStringSync("import 'package:material_ui/material_ui.dart';\n");
    File('${lib.path}/ko.dart').writeAsStringSync('// en-tête\n$ligne');
    final r = _dart([gate, '--root', '${tmp.path}/mat-$nom']);
    _check('material/$nom',
        r.exitCode == 1 && '${r.stderr}'.contains('ko.dart:2'),
        'exit=${r.exitCode} (attendu 1, ko.dart:2)');
  });
}

/// Supprime [fixture] puis son répertoire parent **s'il est VIDE**.
///
/// ⚠️ L'ancien critère (« supprimer le parent seulement s'il ne PRÉEXISTAIT
/// pas ») ne suffisait PAS (code-review ES-1.4) : dès la **deuxième** exécution,
/// le `bin/` créé par la première « préexistait » et n'était donc **plus jamais**
/// supprimé — deux `packages/*/bin/` **vides** restaient sur disque (invisibles à
/// `git status`, qui ne suit pas les répertoires vides, mais bien réels). Le
/// critère « vide » est le bon : un `bin/` légitime porte du code, donc n'est
/// jamais vide et n'est jamais supprimé.
void _cleanupFixture(File fixture) {
  try {
    if (fixture.existsSync()) fixture.deleteSync();
    final parent = fixture.parent;
    if (parent.existsSync() && parent.listSync().isEmpty) parent.deleteSync();
  } catch (_) {}
}
