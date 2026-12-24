# Préparation de la v4.0.0 : notes de travail

Archive. Le document à lire est `docs/handoff-v4.0.0.md` ; ces notes disent comment on y est arrivé.

## Contenu
- `annexes/` : rapports des lots (dépendances, Flutter 3.50, éditeur HTML, Material, glisser-déposer, saisie) et relecture K6.
- `consigne-k7-saisie.md` et `annexes/k7.md` : le dernier lot, la saisie affichée et pas encore écrite.
- `changelog/` : un fragment par paquet, repris dans chaque `CHANGELOG.md`.
- `journal.md`, `points-douteux.md` : au fil de l'eau. `handoff-brouillon.md` précède les lots K1 à K6 et dit encore que `file_picker` reste en 10.x : c'est faux.

## Déroulé
1. Lot K7, relu par deux relecteurs neufs, puis corrigé.
2. Essais sur des copies des applications hôtes : DLCFTI, DODLP et lex_douane migrés et analysés ; suites de DODLP et de lex_douane jouées. IFFD : dépendances résolues seulement.
3. Vérification complète : chiffres dans le handoff.
4. Versions, recette, CHANGELOG, documentation périmée.
5. Refus de la saisie impossible à écrire, relu à son tour ; site relu contre le code ; vérification rejouée.

Reste après la publication : la refonte de performance (WebAssembly, chargement différé sur le web), mesures d'abord.

## Décisions du product owner
- Changements visibles d'office en v4.0.0 ; ne pas ménager les hôtes, qui s'aligneront après.
- Nouveau Material dans la v4.0.0 ; copies corrigées dans ce dépôt ; voile des dialogues à 32 %.
- Saisie impossible à écrire : refusée, avant la publication. Le site se met à jour et se publie avec la v4.0.0.
- Pas de Codex : les sous-agents de la session. Aucune ligne d'attribution à un outil d'IA dans les commits.

## Environnement
- Flutter 3.50.4 stable (révision fd84ba6db8), Dart fourni avec. `flutter pub get` à la racine.
- Générer les `.g.dart` de test de `zcrud_generator` (ignorés par git) avant `gate_codegen`.
- Jamais `melos run test` (il se fige). Ne pas committer les `pubspec.lock`.
- Android : SDK 36, JDK 21, Gradle 9.3.1, AGP 9.1.1, Kotlin 2.4.20.

## Règle de confidentialité
Ce dépôt est PUBLIC. Ne jamais y écrire de secret, ni la description d'une faiblesse de sécurité d'une application hôte. L'analyse détaillée de DLCFTI et l'étude d'intégration de pages web sont restées sur la machine du product owner.
