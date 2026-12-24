# K2 — remplacement de `html_editor_enhanced` (2026-12-24)

Worktree `/home/zakarius/DEV/zcrud-worktrees/html`, branche `lot/editeur-html`, Flutter 3.50.4 / Dart 3.14. Aucun commit, aucune commande git d'écriture.

## 1. Voie retenue
Éditeur natif sur `flutter_quill`, avec un convertisseur propre à `zcrud_html` (comparaison : `choix.md`). Pas de WebView, bureau compris, aucun script exécuté, montable en test. `ZHtmlCodec` n'est pas utilisé : il perd du contenu, et l'arête vers `zcrud_markdown` est interdite.

Une perte est impossible en silence par construction : à l'ouverture, chaque bloc est régénéré et comparé à l'original par une empreinte écrite à part du convertisseur ; s'il diffère, il est conservé intact en « fragment ».

## 2. Contenu perdu ou conservé, mesuré
Corpus de 51 HTML (Summernote, Word, Google Docs, contenteditable, gabarits, cas tordus) : `packages/zcrud_html/test/support/z_html_corpus.dart`. Je l'ai écrit d'après les barres d'outils et le code des hôtes : ce ne sont PAS des données de production.

| | Fidèles |
|---|---|
| Quill avec `ZHtmlCodec` (existant) | 7 / 51, dont 7 cas où du TEXTE disparaît (`mesure-zhtmlcodec.log`) |
| nouvel éditeur, ouvert puis enregistré | 51 / 51, à l'octet près |
| nouvel éditeur, toutes les lignes retouchées | 51 / 51, même empreinte |

« Fidèle » est strict : une classe ou un style perdu compte comme perte.

Sur les 51, 10 ont au moins un bloc conservé en fragment : tableaux (2), filet, figure, `details`/`dl`, `pre` coloré, liste à items multi-paragraphes ou avec `<br>`, taille relative dans une taille absolue, document complet, cellule orpheline. Le reste se modifie comme du texte ; images, `iframe`, SVG, cases et commentaires y sont des fragments dans la ligne.
- Un tableau se modifie cellule par cellule (éditeur riche), avec ajout et retrait de lignes et colonnes hors cellules fusionnées ; les autres fragments par leur code HTML.
- Un bloc retouché est réécrit en balises simples : `<strong>` y devient `<b>`. C'est le dialecte que l'export PDF de DLCFTI remplace littéralement.

## 3. API et ruptures
API publique inchangée : `registerZHtmlFields(ZWidgetRegistry)`, `ZHtmlView({html, label})`, mêmes `kind`, valeur `String` HTML.

À signaler dans le handoff :
- barre d'outils native : plus d'insertion d'image depuis un fichier, ni d'audio ou vidéo (image par adresse ; le reste par le code HTML) ;
- lecture : les tableaux ont désormais une grille ; vidéo, `iframe` et SVG sont une mention ; marges et bordures CSS ne sont pas rendues, une cellule fusionnée en hauteur s'affiche sur sa première ligne ;
- un champ vidé rend `''` ;
- hôte qui utilise `flutter_html` 3.0.0 directement (DLCFTI, DODLP, IFFD) : il doit désormais borner lui-même `html` sous 0.15.7, `zcrud_html` ne le fait plus ;
- hôte qui utilise `html_editor_enhanced` directement (les trois mêmes) : `file_picker` 11 lui est interdit tant qu'il ne l'a pas retiré ; il ne peut donc pas prendre `zcrud_media` avant.

## 4. Versions
| Dépendance | Avant | Après |
|---|---|---|
| html_editor_enhanced, flutter_html, flutter_inappwebview | présents | 0 ligne dans `pubspec.lock` et `example/pubspec.lock` |
| file_picker (zcrud_media) | 10.3.10 | **11.0.3** (`^11.0.3`) |
| html | 0.15.6 | 0.15.8 (`>=0.15.6 <0.16.0`) |
| flutter_quill, url_launcher (zcrud_html) | — | `^11.6.0`, `^6.3.3` (déjà au graphe) |

**file_picker 13 reste bloqué**, non plus par l'éditeur mais par `super_drag_and_drop` 0.9.1 (`zcrud_dnd`), qui retient `win32` 5 (`essai-file_picker-13.6.3.log`, `-12.0.0.log`). Seule sa prérelease 0.10.0-dev.2 le lèverait ; paquet hors de mes chemins. `geolocator` 14.0.3+ : même blocage. Le commentaire de `zcrud_geo_location/pubspec.yaml` cite encore `file_picker` 10.

## 5. Faille XSS (`html` < 0.15.7)
Elle est dans l'ÉCRITURE du HTML : le texte d'un `<style>` ou `<script>` placé dans `<svg>`/`<math>` ressort sans échappement et redevient du balisage.
- Lecture : jamais exposée (rien n'est sérialisé, aucun moteur web).
- Édition : le nouvel éditeur écrit du HTML, il aurait été exposé. Il a son propre sérialiseur, qui échappe quelle que soit la version de `html` ; une garde interdit `outerHtml`/`innerHtml` dans `lib`. Suites vertes avec 0.15.6 (219 tests à ce moment) puis 0.15.8.
- Collage nettoyé (scripts, `on*`, `javascript:`) ; liens ouverts limités à http, https, mailto, tel.
- **Reste à l'hôte** : un script déjà présent dans la valeur est CONSERVÉ, pas exécuté. Un hôte qui publie ce HTML sur le web doit l'assainir.

## 6. Preuves par mutation
`mutations.log` puis `mutations2.log` (script `mut.py`, restauration par copie, sha256 vérifié). 34 mutants, tous rouges au final ; `grep -rn "MUTATION-R3" packages` : 0 ligne.
- 5 avaient d'abord survécu (garde par bloc, attributs inconnus, ligne neuve dans un conteneur, profondeur, taille des boutons). Tests ajoutés pour les quatre premiers. Le cinquième (`toolbarSize` réduit) reste sans effet parce que Material garde 48 dp : remplacé par un mutant sur la cible du fragment, rouge.
- 2 ne compilaient pas : réécrits, rouges par assertion.
- 1 rougit par exception et non par `Expected` : l'échec du greffon de fichiers, qui traverse au lieu de rendre une liste vide. C'est la propriété testée.
- Incident : un délai a coupé le script pendant le mutant 11, laissant une ligne mutée ; restaurée par copie (sha identique), suites rejouées ensuite.

Tests existants modifiés : garde de confinement (listes de dépendances ; `html_editor_enhanced` y devient l'intrus témoin), garde du barrel, vitrine de l'exemple (un champ HTML modifiable ajouté).

## 7. Vérification réelle
`flutter test --no-pub -j 4` depuis chaque dossier, état final, sous Flutter 3.50.4 (`balayage.log`, `suite-*.log`) :
```
zcrud_html RC=0 00:11 +223: All tests passed!
zcrud_media RC=0 00:04 +36: All tests passed!
zcrud_markdown RC=0 01:12 +704: All tests passed!
zcrud_chat_markdown RC=0 00:16 +67: All tests passed!
zcrud_flashcard RC=0 00:32 +685: All tests passed!
zcrud_get RC=0 00:20 +154: All tests passed!
zcrud_mindmap RC=0 00:15 +235: All tests passed!
zcrud_note RC=0 00:23 +197: All tests passed!
zcrud_core RC=0 03:18 +2960: All tests passed!
zcrud_dnd RC=0 00:10 +33: All tests passed!
zcrud_geo_location RC=0 00:09 +22: All tests passed!
zcrud_study RC=0 02:10 +2435: All tests passed!
example analyze RC=0
example RC=0 00:30 +148: All tests passed!
gate_compat_resolution RC=0
gate_melos_divergence RC=0
gate_secret_scan RC=0
gate_reflectable RC=0
gate_analyze_coverage RC=0
graph RC=0
```
`dart analyze` : `zcrud_html` et `zcrud_media` sans erreur ni avertissement (infos seulement) ; exemple RC=0. Dépendants directs de `zcrud_html` et `zcrud_media` : l'exemple seul. Les dépendants de `zcrud_markdown` sont joués à cause de `html` 0.15.8. Autres paquets : non joués.

## 8. Non fait, et défauts voisins
- Aucun essai sur appareil ni navigateur ; une capture de rendu en test a été relue à l'œil. Saisie IME réelle, collage HTML réel et lecteur d'écran à essayer.
- `melos run verify`, `generate` : non joués (interdit ; aucune annotation touchée). CHANGELOG et versions : à l'orchestrateur.
- `docs/site/paquets/zcrud_html.md`, `docs/site/paquets/index.md` décrivent encore la WebView ; deux dartdocs de `zcrud_markdown` citent `html_editor_enhanced`.
- Formules `$$…$$` : conservées, affichées comme du texte.
- Collage : passe par une API que `flutter_quill` marque expérimentale.
- Défaut antérieur laissé en l'état : `ZPluginFilePickSeam` écarte tout fichier sans chemin, donc TOUS les fichiers choisis sur le web.
- `package:flutter/material.dart` est signalé obsolète par le SDK 3.50 dans tout le dépôt (infos) : chantier 1.

## 9. `git status --short`
```
 M example/lib/demos/showcase/dodlp_forms.dart
 M example/lib/demos/showcase/showcase_coverage.dart
 M example/lib/demos/showcase/showcase_data.dart
 M example/pubspec.yaml
 M example/test/dodlp_forms_harness_test.dart
 M example/test/showcase_exhaustive_test.dart
 M example/test/showcase_sm1_wysiwyg_test.dart
 M packages/zcrud_html/README.md
 M packages/zcrud_html/lib/src/data/data.dart
 M packages/zcrud_html/lib/src/domain/z_html_commit_debouncer.dart
 M packages/zcrud_html/lib/src/presentation/z_html_editor_field.dart
 M packages/zcrud_html/lib/src/presentation/z_html_view.dart
 M packages/zcrud_html/lib/src/presentation/z_html_wysiwyg_registration.dart
 M packages/zcrud_html/lib/zcrud_html.dart
 M packages/zcrud_html/pubspec.yaml
 M packages/zcrud_html/test/z_html_confinement_test.dart
 M packages/zcrud_html/test/z_html_registration_test.dart
 M packages/zcrud_html/test/z_html_view_test.dart
 M packages/zcrud_media/lib/src/data/z_media_plugin_seams.dart
 M packages/zcrud_media/pubspec.yaml
 M pubspec.lock
?? example/pubspec.lock
?? packages/zcrud_html/lib/src/data/z_html_document.dart
?? packages/zcrud_html/lib/src/data/z_html_dom.dart
?? packages/zcrud_html/lib/src/data/z_html_signature.dart
?? packages/zcrud_html/lib/src/presentation/z_html_content.dart
?? packages/zcrud_html/lib/src/presentation/z_html_dialogs.dart
?? packages/zcrud_html/lib/src/presentation/z_html_labels.dart
?? packages/zcrud_html/lib/src/presentation/z_html_session.dart
?? packages/zcrud_html/lib/src/presentation/z_html_surface.dart
?? packages/zcrud_html/test/support/z_html_corpus.dart
?? packages/zcrud_html/test/z_html_document_test.dart
?? packages/zcrud_html/test/z_html_editor_field_test.dart
?? packages/zcrud_html/test/z_html_security_test.dart
?? packages/zcrud_media/test/z_plugin_file_pick_seam_test.dart
```
