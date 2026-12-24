# K6 — passage de zcrud à `material_ui` (2026-12-24)

**Résultat : migration faite, tout est vert.** 43 suites, 16 042 tests, 0 rouge. Analyse sans
erreur ni avertissement, `melos run verify` RC 0, web et APK construits. Rien n'a tourné sur un
appareil, et aucun hôte n'a été compilé avec cette version.

Arbre `/home/zakarius/DEV/zcrud-worktrees/material`, branche `lot/material-v4`, 12 commits sur
e4d923b86. Ni push, ni tag, ni merge, ni ligne d'attribution (grep : 0).

## À relire en priorité

1. **Feuilles d'édition : le glissement est rouvert**, avec un port public neuf
   (`ZGuardedSheetDrag`, § Décisions).
2. **Deux étalons ne diffèrent pas seulement par la transition** : K3 annonçait « 8 nœuds, rien
   d'autre ». C'est faux pour les feuilles (§ Arbres).
3. **iffd** : `flutter_quill_extensions` 11.0.0, qu'il déclare, reste sur l'ancien Material. Non
   copié, non mesuré.

## Commits

| Commit | Contenu |
|---|---|
| `47a958f4e` | chore(third_party): copies d'origine de dix paquets tiers, sans modification |
| `7a932bc96` | feat(third_party): copies corrigées pour material_ui et Gradle 9 |
| `45c7e9ef7` | build(deps): bornes et overrides des copies tierces, gates third-party et material |
| `bd46cd9aa` | build(deps): material_ui 1.14, Syncfusion 36 et pinput 7 |
| `cb51db736` | refactor!: imports passés à material_ui et cupertino_ui (dart fix) |
| `c6fbbf2c4` | style: imports remis en ordre alphabétique après la migration |
| `7692293ec` | refactor(example, export_ui): localisations de material_ui, pont de ZPdfPreview retiré |
| `462cd839e` | fix(quill): dialogues lien, couleur et recherche sans délégué chez l'hôte |
| `897ac95ba` | feat(navigation): glisser une feuille gardée demande confirmation |
| `4fc50d1cb` | test: gardes de dépendances et arbres figés passés à material_ui |
| `4b5c471c0` | test(example): surface haute à densité 1 |
| `6381dd381` | docs: recette de consommation, planchers et paquets touchés par material_ui |

Relecture : `47a958f4e` est le code amont tel quel ; `7a932bc96` montre seul nos modifications.
`cb51db736` est la sortie brute de `dart fix`. Entre `45c7e9ef7` et `4b5c471c0`, l'arbre n'est
pas vert.

`git status` : seulement `pubspec.lock` (racine, `tool/compat_check`) modifiés et
`example/pubspec.lock` non suivi, comme au départ. Non commités.

## Étape 1 — copies tierces

- Dix copies, 9,7 Mo sur disque. Toutes sont atteintes par notre graphe, aucune n'est inutile.
- Version `X.Y.Z+zcrud.1`, borne `>=X.Y.Z+zcrud.1 <X.Y.(Z+1)`.
- **Greffons transitifs** : `zcrud_dnd` déclare `super_native_extensions`, sans l'importer. Cette
  copie borne celle d'`irondash_engine_context`. Même montage pour `flutter_quill` et
  `flutter_colorpicker`. Aucune garde de confinement relâchée pour cela.
- **Un override de moins** : la copie de `super_native_extensions` accepte `device_info_plus` 13.
  L'override racine disparaît, et `zcrud_dnd` + `zcrud_media` + `zcrud_geo_location` se résolvent
  sans lui.
- `rust/` est identique à l'amont (`diff -r` vide) : les binaires précompilés restent valables.
- **Preuve de `pub get`** : 9 paquets × sans override = 9 échecs, avec = 9 succès. Sans la seule
  copie de `flutter_colorpicker`, ou d'`irondash_engine_context` : échec. En dépendance **git**,
  avec les blocs de la recette recopiés : échec sans, succès avec.
- **`gate:third-party`** : versions, bornes, overrides, LICENSE, ZCRUD.md, recette. 8 fixtures
  rouges, chacune sur son message.

## Étape 2 — migration

- `dart fix` : 992 fichiers d'imports. J'ai annulé trois ajouts `any` étrangers. Ordre des
  imports remis à part ; 10 fichiers exclus, car l'outil y perdait ou déplaçait des commentaires.
- Syncfusion 36.1.30, pinput 7.0.0. `syncfusion_flutter_core` retiré : jamais importé, il ne
  servait qu'à la borne. Aucune autre montée possible, sauf `test`, retenu par `flutter_test`.
- **Dialogues Quill** : corrigés dans la copie, en un point. Sans le délégué, ils prennent la
  langue ambiante, sinon l'anglais. Éprouvé en français et en arabe, direction comprise.
- **Example** : même hauteur logique, densité 1 au lieu de 3. Les champs construits sont les mêmes.
- **SM-1** : les 21 fichiers de tests repérés par leur nom n'ont que leurs imports (et délégués)
  de changés.
- `gate:material` : ancien Material et ancien Cupertino interdits partout, tests et copies compris.
  Il refuse aussi `material_ui` dans un `domain/` ou sans dépendance déclarée : les gardes des
  couches pures cherchaient `package:flutter/`, motif que le nouveau paquet ne porte pas.

### Décisions

| Sujet | Choix | Ce qu'on perd |
|---|---|---|
| `ZcrudTheme` | étend la nouvelle `ThemeExtension` seule | on ne peut plus la poser dans un `ThemeData` de l'ancien Material ; l'autre voie imposait l'import déprécié en production |
| Pont | aucun dans zcrud | un hôte à paquets restés sur l'ancien Material doit demander celui de K3 |
| Voile | 32 %, inchangé | — |
| Glissement d'une feuille gardée | rouvert | voir ci-dessous |

**Glissement.** `material_ui` ferme par `maybePop` : `PopScope` est consulté, notre coupure
devenait un doublon. Elle est retirée si trois conditions sont réunies : le présentateur l'annonce
(`ZGuardedSheetDrag`), l'hôte fournit `onConfirmDiscard`, et `isDismissible` est vrai. La deuxième
compte : `presentFormEdition` arme toujours le garde, même sans confirmation, et `ZDiscardGuard`
laisse alors fermer. Sans cette condition, la saisie se perdait en silence. GetX garde la coupure :
`Get.bottomSheet` appelle encore `Navigator.pop`.

## Arbres figés

38 tests rouges, 30 témoins : les 29 fichiers ci-dessous, plus un compte de nœuds dans
`zcrud_core` (220 → 228 ; 220 une fois les nœuds de transition exclus). Les arbres réels ont été
relevés dans des copies temporaires des tests. Les nœuds `_FadeForwardsSnapshot` et
`SnapshotWidget` retirés, le reste est identique à l'octet, sauf la colonne « Autre écart ».

| Paquet | Étalon | Lignes | Nœuds de transition | Autre écart |
|---|---|---|---|---|
| zcrud_screen | `p2_c_present_form_edition_dialog.txt` | 425 → 433 | 8 | aucun |
| zcrud_screen | `p2_c_present_form_edition_page.txt` | 481 → 497 | 16 | aucun |
| zcrud_screen | `p2_c_present_form_edition_sheet.txt` | 454 → 462 | 8 | `SafeArea` déplacée (correctif amont) |
| zcrud_session | `z_answer_input_tree_before_lota.txt` | 319 → 327 | 8 | aucun |
| zcrud_session | `z_answer_input_tree_before_lots1_qcm.txt` | 413 → 421 | 8 | aucun |
| zcrud_session | `z_answer_input_tree_before_lots1_written.txt` | 369 → 377 | 8 | aucun |
| zcrud_study | `z_answer_shape_tree_before_lots2_mcq.txt` | 519 → 527 | 8 | aucun |
| zcrud_study | `z_answer_shape_tree_before_lots2_page.txt` | 520 → 528 | 8 | aucun |
| zcrud_study | `z_answer_shape_tree_before_lots2_quality.txt` | 553 → 561 | 8 | aucun |
| zcrud_study | `z_answer_shape_tree_before_lots2_written.txt` | 506 → 514 | 8 | aucun |
| zcrud_navigation | `z_edition_no_chrome_tree_reference.txt` | 644 → 676 | 32 | `SafeArea` déplacée (correctif amont) |
| zcrud_study | `z_face_tree_before_lott2_open_single.txt` | 481 → 489 | 8 | aucun |
| zcrud_study | `z_page_tree_before_lotw2_hote.txt` | 343 → 351 | 8 | aucun |
| zcrud_study | `z_page_tree_before_lotw2_socle.txt` | 851 → 859 | 8 | aucun |
| zcrud_study | `z_preset_tree_before_lotp3_always.txt` | 555 → 563 | 8 | aucun |
| zcrud_study | `z_preset_tree_before_lotp3_auto.txt` | 508 → 516 | 8 | aucun |
| zcrud_study | `z_preset_tree_before_lotp3_header.txt` | 516 → 524 | 8 | aucun |
| zcrud_study | `z_progress_tree_before_p2c_dots.txt` | 549 → 557 | 8 | aucun |
| zcrud_study | `z_progress_tree_before_p2c_segmentedMarker.txt` | 535 → 543 | 8 | aucun |
| zcrud_flashcard | `z_review_card_tree_before_lotd1.txt` | 239 → 247 | 8 | aucun |
| zcrud_flashcard | `z_review_card_tree_before_lott1_mcq_a.txt` | 271 → 279 | 8 | aucun |
| zcrud_flashcard | `z_review_card_tree_before_lott1_mcq_q.txt` | 271 → 279 | 8 | aucun |
| zcrud_flashcard | `z_review_card_tree_before_lott1_open_a.txt` | 239 → 247 | 8 | aucun |
| zcrud_flashcard | `z_review_card_tree_before_lott1_open_q.txt` | 239 → 247 | 8 | aucun |
| zcrud_study | `z_session_card_tree_before_lotd4_always.txt` | 552 → 560 | 8 | aucun |
| zcrud_study | `z_session_card_tree_before_lotd4_auto.txt` | 505 → 513 | 8 | aucun |
| zcrud_study | `z_session_tree_before_lotw1_hote.txt` | 305 → 313 | 8 | aucun |
| zcrud_study | `z_session_tree_before_lotw1_socle.txt` | 813 → 821 | 8 | aucun |
| zcrud_session | `z_summary_tree_before_p1c.txt` | 380 → 388 | 8 | aucun |

**`SafeArea` des feuilles** : elle passe à l'intérieur de `DisplayFeatureSubScreen`. Mêmes widgets,
même géométrie hors écran pliant (lu dans le code ; les tests de géométrie du paquet restent verts).
C'est un correctif amont, cité au journal de `material_ui`.
Consigné dans `z_edition_no_chrome_tree_reference.MOTIF.md`.

## Preuves de mutation

`mutations.txt` : 17 mutations, 17 rouges par assertion, empreintes identiques après restauration,
0 résidu. La mutation « enveloppe sans relais » avait d'abord survécu : le test ne passait pas par
l'adaptateur. Test corrigé, mutation rejouée, rouge. Côté gates, `prove_gates.dart` : 60 sur 60.

## Vérification finale

| Contrôle | Résultat |
|---|---|
| 42 paquets (depuis leur dossier) et example | 16 042 verts, 0 rouge, 0 sauté |
| dont `zcrud_generator` par `dart test` | 214 verts, 617 s |
| `dart analyze packages example tool scripts` | 0 erreur, 0 avertissement, 214 infos |
| `melos run analyze`, `melos run verify` | RC 0, RC 0 |
| `melos run generate` | RC 0, aucun `.g.dart` changé |
| `melos list`, graphe | 42 paquets, acyclique, cœur sans arête sortante |
| Build web d'example | RC 0 |
| APK `arm64`, debug puis release | RC 0, RC 0 (release : 20,8 Mo) |

APK : `scratchpad/hote`, repointé vers cet arbre et élargi à 14 paquets zcrud. Gradle 9.3.1,
AGP 9.1.1, Kotlin 2.4.20, JDK 21, configuration Flutter isolée, aucun réglage global touché. Flutter
avertit que Gradle < 9.5 et AGP < 9.3.1 seront bientôt abandonnés. Pubspec et `main.dart` d'origine :
`scratchpad/k6/hote-avant/`.

## Écarts et non-fait

- Aucun essai sur appareil ; iOS, macOS, Windows et Linux non construits.
- Aucun hôte compilé ni lancé. Les comptes d'erreurs du handoff viennent de K3.
- `docs/site` : imports des exemples mis à jour ; ses étiquettes `v3.3.0`, déjà périmées, sont
  laissées. Les versions archivées de `website/` ne sont pas touchées.
- Recette et gate citent `v3.63.0` : à passer à `v4.0.0` avec le bump, **copies tierces comprises**.
  Le bloc de `handoff.md` porte déjà `v4.0.0`.
- Défaut antérieur laissé : `Localizations.override` rend l'éditeur gauche-droite sous une direction
  forcée (signalé par K3, non rejoué).
- Défaut antérieur laissé : taper sur la barrière d'une feuille modifiée **sans**
  `onConfirmDiscard` ferme et perd la saisie. C'est le contrat écrit de `ZDiscardGuard`.
