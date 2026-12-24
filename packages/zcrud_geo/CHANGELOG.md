# Changelog

All notable changes to `zcrud_geo` are documented in this file.

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `google_maps_flutter` passe à `^2.20.1` (Android minSdk 24, iOS 15 par défaut) et `flutter_map` à `^8.4.0`.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.

### Corrigé

- Coordonnées et rayon acceptent la virgule décimale (« 6,13 »), sauf dans les langues où elle groupe les milliers.
- Une coordonnée incomplète (latitude sans longitude, cercle sans rayon, sommet tapé et pas ajouté) retient la fermeture et arrête l'enregistrement, avec un message sous le champ (`geo.incomplete`, `geo.pendingVertex`). Elle partait vide, sans rien dire. Elle n'est jamais écrite d'office.
- Reconstruire le champ, par un changement de thème ou un message d'erreur, n'efface plus ce qui y est tapé.
- Une valeur chargée pendant la saisie est relue à la sortie du champ ; `reset()` remplace aussitôt une coordonnée incomplète.
- Plein écran : enregistrer avec un point tapé et pas encore ajouté le dit, au lieu de l'oublier. Libellé `geo.pendingVertex`.

## 0.1.0

Initial public release.

- Geo fields for zcrud: a neutral `ZGeoPoint`/`ZGeoShape` value model and a `ZGeoFieldWidget` served through `ZWidgetRegistry`.
- Part of the [zcrud](https://github.com/zakarius-dev/zcrud) monorepo (14 packages, one declarative CRUD engine).
- Published under the MIT license.
