# Consommation privée des packages zcrud via dépendances git

Les packages zcrud sont distribués **en privé** depuis ce monorepo GitHub
(`zakarius-dev/zcrud`) — **pas** sur pub.dev. Les apps consommatrices (DODLP,
lex_douane, …) les référencent via des **dépendances git** épinglées sur un tag.

> Artifact Registry ne propose pas de format Dart/pub natif ; les dépendances git
> sont l'option privée sans infrastructure ni coût.

## Prérequis

L'environnement qui fait `dart pub get` (poste dev **et** CI) doit avoir accès au
repo privé `zakarius-dev/zcrud` :

- **SSH** (recommandé) : clé SSH ajoutée à GitHub → utiliser l'URL
  `git@github.com:zakarius-dev/zcrud.git`.
- **HTTPS + token** : un Personal Access Token avec accès `repo` →
  `https://<TOKEN>@github.com/zakarius-dev/zcrud.git` (ne jamais committer le token).

### Planchers

| Outil | Minimum | Imposé par |
|---|---|---|
| Flutter | 3.47 | `material_ui` et `cupertino_ui` |
| Dart | 3.13 | paquets `zcrud_*`, `material_ui` |

Le dépôt se développe et se vérifie sous Flutter 3.50 (Dart 3.14).

L'application hôte utilise `package:material_ui` pour **tous** ses écrans :
`MaterialApp`, thème, localisations. Sous l'ancien `MaterialApp` de
`package:flutter/material.dart`, les champs zcrud ne trouvent ni thème, ni
`Material`, ni `MaterialLocalizations`, et lèvent.

**Android** : `zcrud_dnd` et `zcrud_media` se construisent sous Gradle 9 grâce aux
copies ci-dessous. Montage vérifié : application d'essai portant
les deux (et `zcrud_geo_location`), APK `arm64` en debug et en release, Gradle 9.3.1,
Android Gradle Plugin 9.1.1, Kotlin 2.4.20, JDK 21. Jamais lancée sur un appareil.

## Épinglage

Utiliser un **tag de release** (ex. `v3.63.0`) comme `ref`, jamais `main` (stabilité
et reproductibilité). Le versionnage se fait **par tag git**, pas par contrainte
`^0.4.5`.

## Ajouter les packages

> 🔴 **CORRECTION 2026-07-20 (CR-1, remontée par la session lex_douane).** La recette
> décrite ici auparavant — « déclarer chaque `zcrud_*` transitif en dépendance `git`
> dans `dependencies:` » — **NE RÉSOUT PAS**. Elle a été reproduite et corrigée ;
> `dependency_overrides` est **obligatoire**. Détail ci-dessous.

⚠️ **Règle importante** : les dépendances **inter-`zcrud_*`** du monorepo sont des
contraintes **hosted** (`zcrud_core: ^0.14.0`). Or **pub exige que la SOURCE d'une
dépendance soit identique dans tout le graphe** : déclarer `zcrud_core` en `git` côté
app ne satisfait pas une arête interne qui l'attend en `hosted`. La résolution échoue :

```
Because every version of zcrud_exam from git depends on zcrud_core from hosted
and probe depends on zcrud_core from git, zcrud_exam from git is forbidden.
So, because probe depends on zcrud_exam from git, version solving failed.
```

**Seul `dependency_overrides` peut changer la source d'une dépendance transitive.**
Il faut donc déclarer chaque package `zcrud_*` requis **DEUX FOIS** : dans
`dependencies:` (pour l'utiliser) **et** dans `dependency_overrides:` (pour imposer la
source git à tout le graphe).

Exemple vérifié (`pubspec.yaml` de l'app) — `zcrud_flashcard` tire core + markdown +
export + annotations :

```yaml
dependencies:
  zcrud_flashcard:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_flashcard }
  # … les autres packages RÉELLEMENT importés par ton code

# OBLIGATOIRE : impose la source git à TOUTE la fermeture transitive `zcrud_*`.
# Doit lister les packages transitifs même si tu ne les importes jamais toi-même.
dependency_overrides:
  zcrud_core:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_core }
  zcrud_annotations:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_annotations }
  zcrud_themes:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_themes }
  zcrud_study_kernel:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_study_kernel }
  zcrud_markdown:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_markdown }
  zcrud_export:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_export }
```

---

## 🔴 Deux pièges MESURÉS, découverts par les hôtes — pas par nous

### Piège 1 — un paquet interne NEUF casse la résolution, même à API inchangée

En `v0.16.0`, `zcrud_export` a été scindé : le PDF est passé dans un paquet léger
`zcrud_export_pdf`, que `zcrud_export` ré-exporte **intégralement**. Le handoff affirmait
« la surface publique est inchangée : **aucun hôte ne casse** ». C'était **faux au SOLVEUR**,
et lex l'a mesuré :

```
could not find package `zcrud_export_pdf` at pub.dev
```

L'arête interne est `hosted` ⇒ **tout paquet `zcrud_*` du graphe doit figurer dans le
`dependency_overrides` racine**, y compris ceux qui viennent d'apparaître et que l'hôte
n'importe jamais lui-même. Le raisonnement d'origine portait sur la surface d'**API** —
exacte — et l'extrapolait à la **résolution**, qui n'avait pas été exécutée.

⚙️ **Fermé par un gate** : `scripts/ci/gate_consumption_recipe.dart` échoue au merge si un
paquet `zcrud_*` du dépôt n'est pas listé ici. À sa première exécution il en a trouvé
**dix**, pas un — le piège était bien plus large que le cas rencontré.

🔁 **Récidive à surveiller (CHAT-4b)** : `zcrud_study` dépend désormais de **`zcrud_menu`**
(`ZItemActionsMenu` délègue à `ZActionMenu`). C'est la MÊME situation qu'en `v0.16.0` : la
surface publique de `ZItemActionsMenu` est inchangée, mais un hôte qui consomme
`zcrud_study` en dépendance git et dont le `dependency_overrides` a été recopié
partiellement **ne résoudra pas** tant qu'il n'aura pas ajouté l'entrée `zcrud_menu`. La
liste complète ci-dessous la contient déjà.

### Piège 2 — un `dependency_overrides` EST une arête directe : l'alléger exige DEUX gestes

Mesuré par lex en adoptant la scission :

| Geste | `dart pub get` | Graphe résolu |
|---|---|---|
| dépendance **directe** sur `zcrud_export_pdf` **seule** | RC=0 | 380 → 380 · **delta 0** |
| **+ retrait de l'entrée `zcrud_export:` du `dependency_overrides` racine** | RC=0 | 380 → **376** · **−4** |

Lu dans le lock : `zcrud_export: dependency: "direct overridden"`. Tant que l'entrée existe,
elle **tire le paquet et tout son volet tableur**, quelle que soit la dépendance déclarée.

⇒ Pour ne plus tirer `syncfusion_flutter_xlsio` + `syncfusion_officecore` + `jiffy` :
dépendre de `zcrud_export_pdf` **ET** retirer `zcrud_export` des overrides. Le premier geste
seul ne gagne **rien** — un hôte qui suit la consigne à la lettre croira le correctif
inefficace.

⚠️ `pubspec.lock` étant souvent gitignoré, verrouillez l'allègement par un test de graphe :
sans lui, il se défera au premier override rajouté par réflexe.

---

## Fermeture COMPLÈTE des paquets (à jour, vérifiée par gate)

Les **42** paquets du dépôt. Listez dans `dependency_overrides` **tous** ceux que votre
graphe atteint — pas seulement ceux que vous importez.

```yaml
dependency_overrides:
  zcrud_annotations:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_annotations }
  zcrud_chat:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_chat }
  zcrud_chat_kernel:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_chat_kernel }
  zcrud_chat_syncfusion:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_chat_syncfusion }
  zcrud_chat_study:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_chat_study }
  zcrud_chat_markdown:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_chat_markdown }
  zcrud_chat_firestore:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_chat_firestore }
  zcrud_chat_material:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_chat_material }
  zcrud_core:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_core }
  zcrud_dnd:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_dnd }
  zcrud_document:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_document }
  zcrud_exam:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_exam }
  zcrud_export:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_export }
  zcrud_export_pdf:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_export_pdf }
  zcrud_export_ui:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_export_ui }
  zcrud_field_extras:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_field_extras }
  zcrud_firestore:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_firestore }
  zcrud_flashcard:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_flashcard }
  zcrud_generator:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_generator }
  zcrud_geo:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_geo }
  zcrud_geo_location:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_geo_location }
  zcrud_get:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_get }
  zcrud_html:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_html }
  zcrud_intl:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_intl }
  zcrud_list:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_list }
  zcrud_markdown:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_markdown }
  zcrud_media:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_media }
  zcrud_menu:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_menu }
  zcrud_mindmap:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_mindmap }
  zcrud_navigation:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_navigation }
  zcrud_note:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_note }
  zcrud_provider:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_provider }
  zcrud_reorder:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_reorder }
  zcrud_responsive:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_responsive }
  zcrud_riverpod:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_riverpod }
  zcrud_screen:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_screen }
  zcrud_select:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_select }
  zcrud_session:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_session }
  zcrud_study:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_study }
  zcrud_themes:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_themes }
  zcrud_study_kernel:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_study_kernel }
  zcrud_ui_kit:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: packages/zcrud_ui_kit }
```

### Où placer le bloc — deux cas, à ne pas confondre (CR-LEX-5)

> 🔴 **CORRECTION 2026-07-21.** Ce document prescrivait « répéter le bloc dans chaque
> `pubspec.yaml` d'application ». C'est correct pour un consommateur **mono-package**, et
> **faux et bloquant** pour un consommateur en **pub workspace**.

**Cas 1 — consommateur MONO-PACKAGE (une app, un `pubspec.yaml`)**
Un seul bloc, dans le `pubspec.yaml` de l'app. `dependency_overrides` n'est honoré que dans
le package **racine** : un bloc placé dans un package intermédiaire est ignoré en silence.

**Cas 2 — consommateur en PUB WORKSPACE (monorepo : lex_douane, IFFD…)**
**Un bloc UNIQUE dans le `pubspec.yaml` RACINE du workspace**, qui lie tous les membres via
le lock partagé. **Ne le répétez pas dans les apps** : pub refuse un même override déclaré
par deux membres, *même si les deux blocs sont strictement identiques* —

```
The package `collection` is overridden in both:
package `app_a` at `./apps/a` and 'app_b' at `./apps/b`.
Consider removing one of the overrides.
```

Ce n'est pas un conflit de valeurs mais une règle d'unicité de l'override dans un workspace.
Mesuré côté lex_douane (racine + 4 packages + 2 apps) : le bloc racine est honoré et lie
bien tous les membres.

La sortie de fond (supprimer la duplication entre apps mono-package) serait de publier les
packages sur un registre privé ; non retenu à ce jour (cf. en-tête de ce document).

### Graphe de dépendances (à déclarer selon ce qu'on utilise)

Tout dépend de `zcrud_core` (puits du graphe). Arêtes utiles :

| Package | Dépend de (`zcrud_*`) |
|---|---|
| `zcrud_core` | — |
| `zcrud_annotations` | zcrud_core |
| `zcrud_generator` (dev) | zcrud_core, zcrud_annotations |
| `zcrud_markdown`, `zcrud_list`, `zcrud_firestore`, `zcrud_geo`, `zcrud_intl`, `zcrud_export`, `zcrud_riverpod`, `zcrud_get`, `zcrud_provider` | zcrud_core |
| `zcrud_mindmap` | zcrud_core, zcrud_markdown |
| `zcrud_flashcard` | zcrud_core, zcrud_markdown, zcrud_export, zcrud_annotations |

### ⚠️ Les packages d'ENTITÉ ne sont tirés par AUCUN binding (CR-IFFD-9)

Les entités study concrètes — **`zcrud_document`** (`ZStudyDocument`), **`zcrud_note`**
(`ZSmartNote`), **`zcrud_exam`** (`ZExam`) — ne sont dépendues par **aucun** package du
graphe : ni par les bindings (`zcrud_riverpod`/`zcrud_get`/`zcrud_provider`), ni par
`zcrud_flashcard`, ni par `zcrud_study_kernel`.

**C'est un invariant d'architecture délibéré (AD-24), pas un oubli.** Le binding générique
reste **thin** : il expose les seams et fabriques (`zStudyRepositoryProvider<T>`,
`zStudyWatchAllProvider<T>`) mais **ignore** les types concrets, que l'app injecte. Un
binding qui dépendrait de `zcrud_document` imposerait cette entité — et toutes les autres —
à tout consommateur, y compris ceux qui ne s'en servent pas.

**Conséquence pour l'app** : dès que ton code écrit `import 'package:zcrud_document/...'`
(pour mapper vers `ZStudyDocument.fromMap`, typer un `ZStudyRepository<ZStudyDocument>`,
etc.), tu **dois déclarer `zcrud_document` toi-même** — en `dependencies:` **et** en
`dependency_overrides:` (même règle de source git que tout `zcrud_*`, cf. § « Ajouter les
packages »). Idem pour `zcrud_note`, `zcrud_exam`.

⚠️ **Ne mappe pas vers le schéma `*.g.dart` figé pour éviter d'importer l'entité.** C'est
possible (le `toMap`/`fromMap` généré est stable dans un tag donné), mais le mapping
**diverge alors en silence** si l'entité change de schéma dans un tag ultérieur — rien ne
le détecte, le type concret n'étant pas importé. Importer réellement l'entité fait de tout
changement de schéma une **erreur de compilation**, pas une corruption de données
silencieuse. Préfère l'import dès que l'entité est au cœur du flux.

<a id="copies-tierces"></a>

## Copies corrigées de paquets tiers — overrides OBLIGATOIRES

Dix paquets tiers sont livrés dans ce dépôt, corrigés, sous `third_party/`. Sept
n'existent sur pub.dev que pour l'ancien Material de Flutter ; trois greffons
Android ne s'y construisent pas sous Gradle 9. Le `ZCRUD.md` de chaque dossier dit
l'origine, les modifications et la condition de retrait.

Posez dans le `dependency_overrides` racine ceux que votre graphe atteint :

| Copie | Tirée par |
|---|---|
| `awesome_select` | `zcrud_select` |
| `flutter_colorpicker` | `zcrud_markdown`, `zcrud_html` (par `flutter_quill`) |
| `flutter_math_fork` | `zcrud_markdown`, `zcrud_export_ui` |
| `flutter_quill` | `zcrud_markdown`, `zcrud_html` |
| `get` | `zcrud_get` |
| `intl_phone_number_input` | `zcrud_intl` |
| `irondash_engine_context` | `zcrud_dnd` (par `super_native_extensions`) |
| `reorderable_grid_view` | `zcrud_reorder` |
| `super_native_extensions` | `zcrud_dnd` (par `super_drag_and_drop`) |
| `video_thumbnail` | `zcrud_media` |

`zcrud_markdown` est lui-même tiré par `zcrud_flashcard`, `zcrud_mindmap`,
`zcrud_note`, `zcrud_session`, `zcrud_study`, `zcrud_get` et d'autres : `dart pub deps`
tranche.

```yaml
dependency_overrides:
  awesome_select:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/awesome_select }
  flutter_colorpicker:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/flutter_colorpicker }
  flutter_math_fork:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/flutter_math_fork }
  flutter_quill:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/flutter_quill }
  get:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/get }
  intl_phone_number_input:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/intl_phone_number_input }
  irondash_engine_context:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/irondash_engine_context }
  reorderable_grid_view:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/reorderable_grid_view }
  super_native_extensions:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/super_native_extensions }
  video_thumbnail:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v3.63.0, path: third_party/video_thumbnail }
```

**Un oubli échoue à `pub get`.** Les paquets exigent une version suffixée
`+zcrud.N`, absente de pub.dev :

```
Because every version of zcrud_markdown from git depends on flutter_quill
>=11.6.0+zcrud.1 <11.6.1 which doesn't match any versions, zcrud_markdown from git
is forbidden.
```

La même `ref:` vaut pour les paquets `zcrud_*` et pour les copies : ne mélangez pas
deux étiquettes.

⚠️ Un override s'applique à **toute** l'application. Si votre code emploie
directement `get`, `flutter_quill` ou `intl_phone_number_input`, il passe lui aussi à
la copie, donc au nouveau Material.

## Riverpod 3 — deux pièges au câblage des seams

Depuis `v0.3.0`, `zcrud_riverpod` est en **Riverpod 3.3.x**. Deux comportements
surprennent au premier branchement :

**1. Les exceptions de provider sont ENCAPSULÉES.** Un seam non surchargé
(`zStudyRepositoryProvider<T>`) lève bien un `ZScopeError`, mais Riverpod 3 le remonte
enveloppé dans un `ProviderException`. Il faut le déballer :

```dart
try {
  container.read(zStudyRepositoryProvider<ZStudyDocument>());
} on ProviderException catch (e) {
  if (e.exception is ZScopeError) { /* seam non fourni */ }
}
```

`ZScopeError` est **ré-exporté par le barrel du binding** (CR-4) : inutile d'importer
`zcrud_core` juste pour l'attraper.

**2. La surface publique de Riverpod 3 est resserrée.** `ProviderException`,
`ProviderListenable`, `Override` et `ProviderBase` ne sont **pas** exportés par
`package:flutter_riverpod/flutter_riverpod.dart` — ils vivent dans
`package:flutter_riverpod/misc.dart`. Ce n'est pas un accès à du privé, c'est un
entrypoint public distinct.

## Codegen

`zcrud_flashcard` utilise `@ZcrudModel` (`part '*.g.dart'`). Son **code généré est
versionné** dans le repo (exception `.gitignore` ciblée) : un consommateur git le
reçoit tel quel — **rien à régénérer** côté app pour les dépendances.

L'app consommatrice n'a besoin de `zcrud_generator`/`build_runner` que si **elle**
annote ses **propres** modèles avec `@ZcrudModel`.

## Mettre à jour une version

1. Bumper les `version:` concernées + `CHANGELOG.md`.
2. Committer, puis **taguer** (`git tag v0.1.1 && git push origin v0.1.1`).
3. Côté app : passer les `ref:` au nouveau tag, `dart pub get`.
