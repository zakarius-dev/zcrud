# D1 — montée des dépendances externes (2026-12-24)

Worktree `/home/zakarius/DEV/zcrud-worktrees/tableau`, branche `lot/tableau-grille`, Flutter 3.47.8 / Dart 3.13.7. Aucun commit.

Politique appliquée : celle du message reçu en cours de lot (« monte TOUTES les dépendances possibles à leur dernière version »), qui remplace « la fenêtre la plus large » de `consigne.md`. Deux limites : jamais une version qui casse, jamais une version que nos suites n'ont pas éprouvée.

## 1. Le fait qui commande tout : `material_ui`

Flutter sort Material de son SDK : `package:material_ui` est un second Material, aux types distincts. Un widget qui l'utilise ne voit ni le `Theme`, ni le `Material`, ni les `MaterialLocalizations` d'une application bâtie sur `package:flutter/material.dart`, ce que sont nos paquets (210 fichiers de `lib`, 731 de test).

| Paquet passé à `material_ui` | Depuis | Ce qu'il lui faut | Décision |
|---|---|---|---|
| Syncfusion core, datagrid, chat, charts… | 35.1.46 | le thème | retenu en 35.1.43 |
| pinput | 7.0.0 | un ancêtre `Material` et ses localisations (asserts) | retenu en 6.0.2 |
| printing | 6.0.0 | des couleurs, passables en paramètre | **monté**, code adapté |
| flutter_riverpod | 3.5.0 | rien (un import, `Scaffold` cité en doc seulement) | **monté** |

pinput 7.0.0 et printing 6.0.0 n'apportent rien d'autre que cette migration (CHANGELOG).
Le vrai déblocage de Syncfusion 36 et pinput 7 est la migration de zcrud ET des hôtes vers `material_ui`. C'est un chantier à part ; pinput cite Flutter (#184093, #172942) : la copie du SDK est gelée et vouée à disparaître.

## 2. Montées

« Avant » et « après » sont les versions résolues ; la contrainte est celle désormais déclarée.

| Dépendance | Avant | Après | Contrainte | Rupture pour un hôte |
|---|---|---|---|---|
| firebase_core | 4.15.0 | 5.3.0 | `^5.3.0` | OUI : génération 5 obligatoire ; Android minSdk 24, macOS 11 |
| cloud_firestore | 6.10.0 | 7.3.0 | `^7.3.0` | OUI, idem |
| flutter_riverpod | 3.4.3 | 3.5.0 | `^3.5.0` | OUI : Flutter >= 3.47 / Dart >= 3.13 (par `material_ui`) |
| printing | 5.15.1 | 6.0.0 | `^6.0.0` | OUI : Flutter >= 3.47 ; un `PdfPreview` posé directement par l'hôte perd son thème |
| image_cropper | 12.2.1 | 14.1.0 | `^14.1.0` | OUI : Flutter >= 3.47 |
| google_maps_flutter | 2.18.2 | 2.20.1 | `^2.20.1` | OUI : Flutter >= 3.47 ; iOS 15 par défaut (`_ios_sdk9`), minSdk 24 |
| web | 1.1.1 | 1.1.2 | `^1.1.2` | Dart >= 3.13 |
| intl_phone_number_input | 0.7.5 | 0.7.6 | `^0.7.6` | OUI : exporte `Country`, collision mesurée chez DLCFTI |
| phone_numbers_parser | 9.0.27 | 9.2.6 | `^9.2.6` | l'hôte qui appelle `formatNsn` voit le préfixe national apparaître (9.1.0) ; nous ne l'appelons pas |
| markdown | 7.3.1 | 7.4.0 | `^7.4.0` | rendu plus strict (CommonMark) sur des cas limites |
| flutter_map | 8.3.2 | 8.4.0 | `^8.4.0` | non |
| flutter_quill | 11.6.0 | 11.6.0 | `^11.6.0` (plancher) | non |
| url_launcher | 6.3.2 | 6.3.3 | `^6.3.3` | non |
| image_picker | 1.2.3 | 1.2.4 | `^1.2.4` | non |
| file_picker | 10.3.10 | 10.3.10 | `^10.3.10` (plancher) | non ; bloqué, § 4 |
| provider | 6.1.5+1 | 6.1.6 | `^6.1.6` | non |
| intl | 0.20.3 | 0.20.3 | `^0.20.3` (plancher) | un hôte épinglé plus bas doit monter |
| Syncfusion datagrid, chat, pdf, xlsio | 35.1.37 | 35.1.43 | `>=35.1.43 <35.1.46` | OUI : un hôte en 35.1.46 ou plus doit redescendre toute la famille |
| syncfusion_flutter_core | 35.1.37 | 35.1.43 | `>=35.1.43 <35.1.46`, NOUVELLE ligne dans `zcrud_list` et `zcrud_chat_syncfusion` | idem |
| html (zcrud_html) | 0.15.6 | 0.15.6 | `>=0.15.6 <0.15.7` | bloqué, § 4 |
| analyzer | 13.3.0 | 13.3.0 | `>=13.3.0 <15.0.0` | plancher relevé de 13.0 à 13.3 |
| build | 4.0.11 | 4.0.11 | `>=4.0.11 <6.0.0` | plancher relevé |
| source_gen | 4.2.4 | 4.2.4 | `^4.2.4` | plancher relevé |

Planchers relevés à la version résolue : get 4.7.3, get_it 9.3.0, form_builder_validators 11.3.0, video_thumbnail 0.5.6, dotted_border 3.1.0, meta 1.19.0.
Développement : test 1.31.1, build_runner 2.16.1, build_test 3.5.20, fake_cloud_firestore 4.5.0, archive 4.8.0, melos 8.11.1, lints 6.1.0, yaml 3.1.4.
`tool/compat_check` : analyzer 14.8, build 5, source_gen 4.3.1, build_runner 2.17.2, json_serializable 6.15.2 (ce graphe n'a pas `flutter_test`).

**Seule plage large gardée : le générateur.** La resserrer à `^13.3` interdirait analyzer 14, que DLCFTI obtient déjà dans une résolution neuve ; à `^14`, le workspace ne résout plus. Les deux bouts sont éprouvés (§ 6).

## 3. Verdict Syncfusion 36

La 36.1.30 (publiée hier) corrige la collision `LoadingIndicator` (`hide LoadingIndicator`) : grille, graphique et PDF compilent. **Le thème reste cassé.**

| Sonde sous `MaterialApp` du SDK, thème sombre | Couleur du texte |
|---|---|
| `SfDataGrid` seul, tout en 35.1.43 | claire (`E6E0E9`) : sain |
| `SfDataGrid` seul, tout en 36.1.30 | sombre sur sombre |
| datagrid 35.1.43 et core 35.2.17 | sombre sur sombre |
| NOTRE grille (`ZSfDataGridRenderer`), 36.1.30 | sombre sur sombre, **contraste 1,08** |

- La dernière version saine est donc 35.1.43. Borner `datagrid` seul ne suffit pas : il accepte `core ^35.1.43`, le solveur prend 35.2.17 et le défaut revient. D'où la ligne `syncfusion_flutter_core`.
- Les 190 tests de `zcrud_list` passaient en 36 : aucun ne voyait le défaut. J'ai ajouté `z_sf_data_grid_app_theme_test.dart`, rouge en 36 (« Expected >= 4.5, Actual 1.0757 »), vert en 35.1.43.
- Sites appuyés sur le code interne de Syncfusion (en-têtes, focus, pager, tri) : couverts par la suite, verte en 35.1.43 comme en 36.1.30.
- Mesure faite sur les couleurs résolues des textes, pas sur des pixels ni un appareil.

## 4. Versions bloquées : qui bloque, comment lever

| Bloqué | Dernière | Bloqueur (preuve au solveur, `essai-*.log`) | Levée |
|---|---|---|---|
| analyzer 14, build 5, source_gen 4.3, build_runner 2.17, build_test 3.5.24, test 1.34 | — | `flutter_test` de Flutter 3.47.8 épingle `test_api` 0.7.12, donc `test` 1.31.1, qui refuse analyzer 14 | **Flutter 3.50** (3.50.4 stable, 21/12) épingle 0.7.14, ce qui ouvre `test` 1.32 et analyzer 14. Lecture des contraintes, non résolu : SDK partagé, non touché |
| file_picker 11 | 11.0.3 | `html_editor_enhanced` 2.7.1 exige `^10.2.0` | remplacer ou forker l'éditeur |
| file_picker 13 | 13.6.3 | le même, ET `super_drag_and_drop` 0.9.1 (retient `win32` 5) | les deux |
| geolocator 14.0.3 et plus | 14.2.0 | `win32` 5, retenu par `file_picker` 10 et `super_drag_and_drop` | idem. `^14.0.2` laisse passer 14.2.0 chez un hôte sans ces paquets : éprouvé, 22 verts |
| html 0.15.7 et plus | 0.15.8 | `flutter_html` 3.0.0 appelle `matches`, retirée : erreur de compilation reproduite. 0.15.7 corrige une faille XSS de `htmlToCodeMarkup` | remplacer ou forker `flutter_html` |

**Coût du remplacement de `html_editor_enhanced`** (non fait) : un seul fichier l'utilise chez nous (`z_html_editor_field.dart`, 157 lignes).
- Fork, comme pour `awesome_select` : monter `file_picker`, 12 lignes le citent dans le paquet. Voie la moins chère.
- `html_editor_plus` 0.0.8, fork vivant : exige `equatable` 3, que `intl_phone_number_input` refuse, et une bêta de `flutter_inappwebview`.
- Pour file_picker 13 et geolocator 14.2, il faut EN PLUS `super_drag_and_drop` 0.10.0-dev.2 (prérelease). Éditeur retiré et cette prérelease mise, le solveur accepte tout.
- Ensuite, `ZPluginFilePickSeam` (une méthode) est à réécrire : `FilePicker.platform` et `FilePickerResult` ont disparu.

`dependency_overrides` écarté : il ferait éprouver chez nous un graphe que les hôtes n'obtiendraient pas.
**Coût d'un pont pour pinput 7** (non fait) : dépendance directe à `material_ui`, plus un `Material`, un `Theme` et des localisations autour de `Pinput`.

## 5. Code et tests touchés

- `zcrud_export_ui/lib/src/presentation/z_pdf_preview.dart` : passe à `printing` 6 les couleurs du thème (`actionBarTheme`) et l'indicateur du cœur (`loadingWidget: ZLoadingIndicator`). Sans cela la barre est violette (`6750A4`) chez tous les hôtes.
- `zcrud_export_ui/test/z_pdf_preview_theme_test.dart` (nouveau, 4 tests).
- `zcrud_export_ui/test/z_export_ui_confinement_test.dart` : la garde qui fige la contrainte de `printing` passe de `^5.15.0` à `^6.0.0`. Elle avait rougi, c'est son rôle.
- `zcrud_list/test/z_sf_data_grid_app_theme_test.dart` (nouveau, 2 tests).
- `zcrud_intl/.../z_intl_phone_input_bridge.dart` : dartdoc seule (elle décrivait un mécanisme de 0.7.5 disparu).
- Aucune API publique ajoutée ni retirée.

Preuve des tests (mutations restaurées par copie, sha256 `0ef8ace5…` identique, `grep -rn MUTATION-R3 packages` : 0 ligne) :

| Site muté | Rouge obtenu |
|---|---|
| `backgroundColor: null` | attendu `101410`, obtenu `6750A4` |
| `iconColor: null` | attendu ambre, obtenu blanc |
| `loadingWidget: null` | « Found 0 widgets with type ZLoadingIndicator » |
| Syncfusion 36.1.30 (copie du dépôt) | contraste 1,0757 pour 4,5 exigé |

La mutation `iconColor` avait d'abord survécu : le thème de test avait des icônes blanches, comme le défaut de `material_ui`. Le test a été corrigé avant d'être retenu.

## 6. Vérification réelle

État final, `flutter test --no-pub` depuis chaque dossier, tous les paquets et `example` : **43 suites, RC=0, 15789 tests verts**, hors générateur (ci-dessous).
example 145 · zcrud_annotations 12 · zcrud_chat 1251 · zcrud_chat_firestore 20 · zcrud_chat_kernel 729 · zcrud_chat_markdown 67 · zcrud_chat_material 113 · zcrud_chat_study 101 · zcrud_chat_syncfusion 71 · zcrud_core 2931 · zcrud_dnd 33 · zcrud_document 335 · zcrud_exam 79 · zcrud_export 51 · zcrud_export_pdf 98 · zcrud_export_ui 34 · zcrud_field_extras 26 · zcrud_firestore 859 · zcrud_flashcard 685 · zcrud_geo 370 · zcrud_geo_location 22 · zcrud_get 153 · zcrud_html 25 · zcrud_intl 312 · zcrud_list 192 · zcrud_markdown 704 · zcrud_media 33 · zcrud_menu 80 · zcrud_mindmap 235 · zcrud_navigation 197 · zcrud_note 197 · zcrud_provider 10 · zcrud_reorder 34 · zcrud_responsive 128 · zcrud_riverpod 28 · zcrud_screen 463 · zcrud_select 184 · zcrud_session 841 · zcrud_study 2435 · zcrud_study_kernel 698 · zcrud_themes 138 · zcrud_ui_kit 422 · reserved_keys_gate 248.

Le premier balayage final avait un rouge, de ma main : la garde de `zcrud_core` qui interdit un `CircularProgressIndicator` en dur dans tout paquet. L'aperçu PDF passe maintenant par `ZLoadingIndicator` ; `zcrud_core` (2931) et `zcrud_export_ui` (34) ont été rejoués en entier ensuite, avec media, html, geo_location et field_extras.

- `dart run melos run analyze` : RC=0, joué avant la dernière retouche de l'aperçu PDF ; `zcrud_export_ui` et `zcrud_list` réanalysés après, « No issues found ».
- `dart run melos run generate` : RC=0, **aucun `.g.dart` modifié**.
- `gate_compat_resolution.dart` : vert. `graph_proof.py` : acyclique, CORE OUT=0.
- **Générateur** : ses échecs `Isolate.packageConfig` viennent de `flutter test`, pas de `build_test`. Sous **`dart test`**, après `generate` (fixtures gitignorées), **214 verts** en analyzer 13.3 (10 min) ; 214 verts aussi en analyzer 14.8 / build 5 / source_gen 4.3.1, et les 30 `.g.dart` de `zcrud_study_kernel` régénérés y sont identiques à l'octet. À reporter dans la boucle de balayage de `CLAUDE.md`.
- Recadrage réel sous image_cropper 14.1 (canal simulé) : arguments et retour corrects.

## 7. DLCFTI

Sonde : copie de l'hôte, verrou d'origine gardé, paquets de ce worktree en `path:`.

**Palier A, pilote actuel** : RC=0 avec
1. les 10 lignes `syncfusion_*` à `">=35.1.43 <35.1.46"` ;
2. `html: ">=0.15.6 <0.15.7"` à ajouter (l'hôte utilise `flutter_html` directement ; une résolution neuve prend 0.15.8 et ne compile plus) ;
3. `hide Country` sur l'import de `intl_phone_number_input` dans `lib/modules/data_crud/models.dart` et `edition_screen.dart`.

Résultat : 288 constats (0 erreur, 41 avertissements, 247 infos), les mêmes comptes que la référence du 22/12. Tests : 15 verts, 1 sauté, **2 rouges** :
- `ZCrudAction.move` : connu de la sonde précédente ;
- « Date de sortie » introuvable parmi les colonnes affichées : **nouveau, mais pas dû à la montée**, rouge aussi sous Syncfusion 35.1.37. Cause probable, non établie : les corrections de grille faites depuis v3.63.0. À regarder avant l'alignement.

Garder le `pubspec.lock` : une résolution neuve casse aussi `receive_sharing_intent` (sans rapport avec zcrud).

**Palier B, avec firestore, media, export, export_pdf, export_ui, field_extras, select et html** : RC=0 au solveur (`dlcfti-B.pubspec.yaml`), ni compilé ni testé. À monter en plus :
- firebase_core `^5.3.0`, cloud_firestore `^7.3.0`, firebase_auth `^7`, firebase_storage `^14` (dépendance et override), cloud_functions `^7`, firebase_app_check `^0.5`, firebase_ui_auth `^4`, firebase_ui_oauth_* et firebase_ui_localizations `^3` ;
- share_plus `^12.0.2`, image_cropper `^14.1.0`, image_picker `^1.2.4`, file_picker `^10.3.10` (dépendance et override), dotted_border `^3.1.0`, open_file `^4.0.0`, pinput `^6.0.2`, printing `^6.0.0`, intl `^0.20.3` (dépendance et override), awesome_select `zakarius-dev@v6.1.0`.

La sonde du 22/12 chiffrait la génération 5 de Firebase à 12 erreurs réelles après `hide Type` sur 14 imports, dont la réécriture de `google_sign_in` 7.

## 8. Paquets anciens

| Paquet | État | Risque | Piste |
|---|---|---|---|
| hive 2.2.3, hive_flutter 1.1.0 | 2022, 2021 ; contrainte `<3.0.0` | plus de correctifs | `hive_ce` 2.26 (actif) ; `hive_ce_flutter` dépend de `material_ui` depuis 2.4 |
| dartz 0.10.1 | 2021 | figé mais stable ; dans l'API publique (`Either`) | `fpdart` 1.2 : rupture pour tous les hôtes |
| html_editor_enhanced 2.7.1 | juillet 2025 | bloque file_picker et geolocator | fork, § 4 |
| flutter_html 3.0.0 | mars 2025 | bloque `html`, donc un correctif XSS | fork (un appel à remplacer) ; `flutter_widget_from_html` est passé à `material_ui` |
| super_drag_and_drop 0.9.1 | juin 2025 | retient `win32` 5 | attendre la 0.10 stable, ou `desktop_drop` 0.9.2 |
| reflectable 5.2.3 | mai 2026, dernière version | aucun immédiat ; seul `zcrud_get` l'utilise | disparaît avec `zcrud_riverpod` |
| awesome_select 6.1.0 | notre fork | à notre charge | — |

## 9. Non fait, et à savoir

- Flutter 3.50 : non installé. C'est la décision qui débloque la chaîne de génération.
- Les copies jetables (dépôt, DLCFTI) sont supprimées ; restent les journaux, `sonde-sf36/`, `dlcfti-A2.pubspec.yaml` et `dlcfti-B.pubspec.yaml`. DLCFTI intact (`git status` : même md5 que le 22/12).
- Aucun build Android, iOS ou web, aucun appareil.
- `melos run verify` non joué (interdit par les règles communes).
- `tool/compat_check/README.md` cite encore analyzer 8 et build 3 : hors chemins autorisés.
- Le script melos `generate` passe `--delete-conflicting-outputs`, que `build_runner` ignore désormais : hors périmètre.
- Les paquets déclarent `sdk: ^3.12.2`, mais plusieurs exigent en fait Dart 3.13 / Flutter 3.47 par leurs dépendances. Champ `environment` non modifié : à trancher à la publication.
- `pubspec.lock` (racine) et `example/pubspec.lock` ont bougé : à ne pas committer.

## 10. `git status --short`

```
 M example/pubspec.yaml
 M packages/zcrud_annotations/pubspec.yaml
 M packages/zcrud_chat_firestore/pubspec.yaml
 M packages/zcrud_chat_kernel/pubspec.yaml
 M packages/zcrud_chat_syncfusion/pubspec.yaml
 M packages/zcrud_core/pubspec.yaml
 M packages/zcrud_document/pubspec.yaml
 M packages/zcrud_exam/pubspec.yaml
 M packages/zcrud_export/pubspec.yaml
 M packages/zcrud_export_pdf/pubspec.yaml
 M packages/zcrud_export_ui/lib/src/presentation/z_pdf_preview.dart
 M packages/zcrud_export_ui/pubspec.yaml
 M packages/zcrud_export_ui/test/z_export_ui_confinement_test.dart
 M packages/zcrud_field_extras/pubspec.yaml
 M packages/zcrud_firestore/pubspec.yaml
 M packages/zcrud_flashcard/pubspec.yaml
 M packages/zcrud_generator/pubspec.yaml
 M packages/zcrud_geo/pubspec.yaml
 M packages/zcrud_geo_location/pubspec.yaml
 M packages/zcrud_get/pubspec.yaml
 M packages/zcrud_html/pubspec.yaml
 M packages/zcrud_intl/lib/src/presentation/z_intl_phone_input_bridge.dart
 M packages/zcrud_intl/pubspec.yaml
 M packages/zcrud_list/pubspec.yaml
 M packages/zcrud_markdown/pubspec.yaml
 M packages/zcrud_media/pubspec.yaml
 M packages/zcrud_note/pubspec.yaml
 M packages/zcrud_provider/pubspec.yaml
 M packages/zcrud_riverpod/pubspec.yaml
 M packages/zcrud_study_kernel/pubspec.yaml
 M pubspec.lock
 M pubspec.yaml
 M tool/compat_check/pubspec.yaml
?? example/pubspec.lock
?? packages/zcrud_export_ui/test/z_pdf_preview_theme_test.dart
?? packages/zcrud_list/test/z_sf_data_grid_app_theme_test.dart
```
