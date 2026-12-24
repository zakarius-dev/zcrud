# Préparation de la v4.0.0 : point de reprise

Notes de travail, à supprimer ou archiver à la publication. Branche : `chantier/v4`. Rien n'est étiqueté ni publié.

## Où en est la branche
Quatre correctifs du socle, corrections de leur revue, dépendances au maximum, Flutter 3.50, éditeur HTML natif, `file_picker` 13, `geolocator` 14.2, nouveau Material (`material_ui`), Syncfusion 36, `pinput` 7, dix copies tierces sous `third_party/`.
Les identifiants de commit cités dans ces notes sont ceux des branches locales d'avant le passage au cloud : retrouver un commit par son titre.

## Reste à faire, dans l'ordre
1. **Lot K7** (`consigne-k7-saisie.md`) : perte de saisie non encore écrite (HIGH), et quatre MEDIUM de la relecture (`annexes/k6-relecture.md`). Non commencé. `_orch/…` y désigne ce dossier ; le chemin de l'arbre local est à remplacer par le dépôt.
2. Vérification complète : chaque suite depuis le dossier de son paquet, `zcrud_generator` par `dart test`, `example`, `melos run analyze`, `melos run verify`. `balayage.sh` montre la méthode (chemins locaux à adapter).
3. Essai de DLCFTI sur une COPIE, sous Flutter 3.50 et le nouveau Material (dépôt privé `zakarius-dev/dlcfti-otr`, lecture seule).
4. Préparer la v4.0.0 : version des paquets et de `tool/*`, `ref:` de `docs/private-git-consumption.md` (copies tierces comprises), CHANGELOG depuis `changelog/`, `docs/handoff-v4.0.0.md` depuis `handoff-brouillon.md` et `handoff-material.md`, points périmés de `points-douteux.md`, `CLAUDE.md` (générateur par `dart test`, fin de Codex). Le brouillon précède K1 à K6 : il dit encore que `file_picker` reste en 10.x, c'est faux.
5. Fusion dans `main` (avance simple), étiquette et publication : **seulement sur accord explicite du product owner**.
6. Ensuite : refonte de performance (WebAssembly, chargement différé sur le web), mesures d'abord.

## Décisions du product owner
- Changements visibles d'office en v4.0.0 ; ne pas ménager les hôtes, qui s'aligneront après.
- Nouveau Material dans la v4.0.0 ; copies corrigées dans ce dépôt ; voile des dialogues à 32 %.
- Pas de Codex : les sous-agents de la session. Aucune ligne d'attribution à un outil d'IA dans les commits.

## Environnement
- Flutter 3.50.4 stable (révision fd84ba6db8), Dart fourni avec. `flutter pub get` à la racine.
- Générer les `.g.dart` de test de `zcrud_generator` (ignorés par git) avant `gate_codegen`.
- Jamais `melos run test` (il se fige). Ne pas committer les `pubspec.lock`.
- Android : SDK 36, JDK 21, Gradle 9.3.1, AGP 9.1.1, Kotlin 2.4.20.

## Règle de confidentialité
Ce dépôt est PUBLIC. Ne jamais y écrire de secret, ni la description d'une faiblesse de sécurité d'une application hôte. L'analyse détaillée de DLCFTI et l'étude d'intégration de pages web sont restées sur la machine du product owner.
