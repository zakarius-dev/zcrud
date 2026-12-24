# `tool/compat_check` — Manifeste de compat de résolution (FR-25 / E1-4)

Package **isolé, hors workspace** dont l'unique rôle est de **prouver, avant tout
code d'intégration (E7 DODLP / E8 lex_douane), que les dépendances lourdes
d'intégration co-résolvent** aux versions cibles alignées sur le workspace
lex_douane (le plus récent) / la table Stack, sous **Dart `^3.13.0`** / Flutter cible.

Le gate **`scripts/ci/gate_compat_resolution.dart`** exécute
`flutter pub get --dry-run` dans ce dossier : succès ⇒ le triplet co-résout
(merge autorisé) ; conflit de version ⇒ échec (merge bloqué).

## Pourquoi hors workspace (isolation Flutter / pur-Dart)

Les 14 membres du workspace zcrud sont **pur-Dart** (aucun `flutter: sdk: flutter`) ;
`dart pub get` / `dart analyze` / `dart test` doivent le rester (AD-15, E1-1..E1-3).
Or **flutter_quill et awesome_select tirent le SDK Flutter**. Les déclarer dans un
membre casserait la résolution pur-Dart et le graphe AD-1. Ce package vit donc
**hors des 14 membres**, sous `tool/compat_check/` :

- **absent** du bloc `workspace:` du root `pubspec.yaml` (lockfile racine propre) ;
- **hors** du glob `packages: [packages/**]` de `melos.yaml` (non ciblé par `melos run`) ;
- **hors** du scope de `scripts/dev/graph_proof.py` (qui n'itère que `packages/*`) ;
- **pas** de `resolution: workspace` (sinon il rejoindrait la résolution racine et
  tirerait Flutter dans le lock partagé — interdit).

## Versions retenues

| Dépendance | Contrainte pinnée | Version résolue | Source | Justification |
| --- | --- | --- | --- | --- |
| `flutter_quill` | `>=11.6.0+zcrud.1 <11.6.1` | `11.6.0+zcrud.1` | `third_party/flutter_quill` | Rich-text (éditeur Delta / `ZCodec`). Copie passée à `material_ui`. |
| `awesome_select` | `>=6.1.0+zcrud.1 <6.1.1` | `6.1.0+zcrud.1` | `third_party/awesome_select` | La 6.0.0 de pub.dev est figée en Dart 2 ; copie passée à `material_ui`. |
| `analyzer` | `^14.8.0` | `14.8.0` | Workspace (racine) | Haut de la fenêtre de `zcrud_generator` (`>=13.3.0 <15.0.0`). |
| `source_gen` | `^4.3.1` (dev) | `4.3.1` | Chaîne de génération | Haut de la fenêtre de `zcrud_generator` (`^4.2.4`). |
| `build` | `^5.0.0` (dev) | `5.0.0` | Chaîne de génération | Haut de la fenêtre de `zcrud_generator` (`>=4.0.11 <6.0.0`). |
| `build_runner` | `^2.17.2` (dev) | `2.17.2` | Chaîne de génération | Même contrainte que `zcrud_generator`. |
| `json_serializable` | `^6.15.2` (dev) | `6.15.2` | Chaîne de génération | Générateur tiers le plus répandu chez les hôtes : prouve qu'il co-résout avec le nôtre. |

**Cibles SDK/Flutter** (alignées lex_douane, autorité = architecture/PRD) :
- **Dart** : `^3.13.0` (`environment.sdk`).
- **Flutter** : `>=3.47.0` (exigé par `material_ui` ; le dépôt se développe sous
  Flutter 3.50, Dart 3.14).

> Note de divergence SDK (documentée, non bloquante) : l'artefact `lex_douane_core`
> présent localement est un **CLI pur-Dart** (`sdk: ^3.10.4`, sans Flutter ni les 3
> dépendances). Ce n'est **pas** le « workspace lex_douane » (app Flutter) dont la
> Stack tire ses versions. **Autorité : la contrainte SDK des paquets, Dart `^3.13.0`.**

## Deux voies du gate

1. **Voie manifeste (défaut, autorité de merge, BLOQUANTE)** — dry-run de CE package.
   Déterministe, hermétique, rejouable en CI (Flutter y est disponible), indépendante
   de la présence d'un workspace lex_douane. Un conflit de résolution ⇒ échec.
2. **Voie workspace réel (opportuniste, INFORMATIONNELLE, non bloquante)** — activée
   seulement si la variable d'env `LEX_WORKSPACE` pointe un workspace lex_douane
   résoluble. En son absence (cas CI par défaut) : **SKIP** propre, gate vert. Une
   indisponibilité (workspace absent/illisible) **ne fait jamais échouer** le gate ;
   seul un vrai conflit détecté par la voie manifeste est bloquant.

## Lancer le gate localement

```bash
dart run melos run gate:compat          # via melos
dart run scripts/ci/gate_compat_resolution.dart   # direct
LEX_WORKSPACE=/chemin/vers/lex_douane dart run scripts/ci/gate_compat_resolution.dart  # + voie opportuniste
```

Le gate dépend de la **toolchain Flutter** (`flutter` sur le `PATH`). Si elle est
absente localement, le gate le signale **explicitement** (message clair, exit≠0) —
jamais un faux vert silencieux. La CI la fournit toujours (subosito).
