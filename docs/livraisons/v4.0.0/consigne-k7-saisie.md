# K7 — saisie non encore écrite, et constats de la relecture K6

Arbre : `/home/zakarius/DEV/zcrud-worktrees/material`, branche `lot/material-v4` (HEAD 6381dd381). Seul rédacteur. Lis `CLAUDE.md`, `_orch/k6-material/relecture.md`, et les règles de méthode de `_orch/k6-material/consigne.md` (commits locaux, sans attribution à un outil d'IA, mutations R3, dartdoc publiée, jamais de lock, push, tag, merge).

## H1 — perte de saisie en silence
`ZDiscardGuard` n'arrête la fermeture que sur `isDirty`, qui ne voit que les tranches déjà écrites. Un texte affiché mais non écrit part sans question, par glissement, voile ou retour système.
Conception retenue :
- `ZFormController` : signal ADDITIF, par champ, « saisie affichée non écrite » (poser, retirer), agrégé dans un `ValueListenable<bool>` distinct. `isDirty` garde son sens exact. Basculement seulement au changement du booléen agrégé : SM-1 et AD-2 intacts, coût constant par frappe, aucune sérialisation à la frappe. Remise à zéro cohérente avec reset, nouvelle baseline, dispose et retrait d'un champ.
- `ZDiscardGuard` : `canPop` est faux si `isDirty` OU ce signal. Aucune fermeture forcée ni jeu de focus. Vérifie que `presentEdition`, le garde de GetX et tout autre lecteur de `isDirty` pour décider d'une fermeture suivent.
- Champs : Markdown `deferWrites`, HTML (attente de 400 ms), géo incomplet ou invalide. Puis BALAIE tous les champs de tous les paquets (nombre, date, heure, téléphone, devise, couleur, tags, relation, sous-listes, chips, éditeurs plein écran…) : tout texte visible dont la tranche ne porte pas la trace. Dresse le tableau champ par champ : exposé ou non, preuve. Corrige les exposés.
- Le bouton Enregistrer : une valeur différée doit être écrite avant la soumission. Vérifie-le ; si elle se perd aussi là, corrige-le et signale-le fort.
- Un champ hors formulaire géré, ou un contrôleur absent, ne lève jamais.
- Un test par cas, avec saisie RÉELLE (`enterText`, pas `setValue`) et par chaque voie (glissement, voile, retour système), plus « effacer la saisie rend la fermeture libre ». Preuve par mutation.

## M1 — `handoff.md`
Retirer `device_info_plus` impose `file_picker` >= 13 en même temps, y compris dans `dependency_overrides` (dodlp-otr ^10.3.3 deux fois, dlcfti-otr ^8.1.7 deux fois, iffd ^10.3.8, plus `form_builder_file_picker: ^5.0.0` chez iffd : vérifie s'il existe une version compatible). Résume les ruptures d'API de `file_picker` à reprendre. Prouve la résolution sur un pubspec jetable, avant et après. Motif d'iffd distinct (pas de zcrud_dnd : c'est pdfviewer 36 qui exige device_info_plus 13).

## M2 — voile sous GetX
Le PO a choisi 32 %. `ZGetFormPresenter` doit rendre le même voile que `ZAdaptivePresenter`, en lisant le thème (`dialogTheme.barrierColor`, `bottomSheetTheme.modalBarrierColor`) puis le défaut de `material_ui`, sans couleur codée en dur nouvelle (réemploie la valeur du framework si elle est accessible, sinon dis-le). Teste-le. La copie de GetX reste inchangée ; note au handoff que les `Get.dialog`/`Get.bottomSheet` propres à l'hôte restent à 54 %.

## M3 — `handoff.md`, « Hôte passif »
Ajoute, après vérification : toutes les feuilles de `material_ui` consultent `PopScope` au glissement, celles de l'hôte et de `ZCrudScreen` comprises (piège : `canPop: false` sans autre sortie) ; relation en lecture seule, vide ou en chargement désormais grisée (vérifie la lisibilité en clair et sombre : contraste du texte, et rétablis l'aspect si une valeur en lecture seule devient peu lisible) ; indicateur d'onglets d'au moins 24 dp.

## M4 — iffd
`flutter_quill_extensions` : grep des imports dans iffd (lecture seule) ; si inutilisé, écris « dépendance à retirer » au lieu de « point dur ».

## Vérification et rapport
Suites complètes des paquets touchés et de leurs dépendants (navigation, core, get, screen, markdown, html, geo, intl, field_extras, list, select, media, study, flashcard, note), example, `dart analyze` sur packages example tool scripts, `melos run verify`. Suites indépendantes en parallèle, 4 au plus.
Rapport : `_orch/k7-saisie/rapport.md`, et sa synthèse en réponse : commits, tableau des champs, preuves, chiffres, non-fait.
