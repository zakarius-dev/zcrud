---
title: zcrud_geo
description: Champ géo riche — point/cercle/aire neutre, adaptateurs carte pluggables (OSM/Google), édition sur carte.
---

# zcrud_geo

## Rôle

`zcrud_geo` porte les types de champ `location` (point) et `geoArea`
(polygone) ; `ZGeoFieldConfig` y ajoute le cercle et la polyligne. La valeur est
un modèle **pur-Dart** (`ZGeoPoint`/`ZGeoCircle`/`ZGeoShape`) qui n'expose jamais
un type de SDK carte. Le rendu passe par le port `ZMapAdapter`, implémenté par
un adaptateur OpenStreetMap (`flutter_map`, sans clé API) et un adaptateur
Google Maps (clé dans la configuration plateforme de votre application) —
chacun confiné à sa propre entrée d'import dédiée, jamais exposée par le barrel
principal (invariant [AD-1](../concepts/invariants.md#ad-1)). Sans adaptateur, le
champ se réduit à la saisie des coordonnées. Le widget de champ
(`ZGeoFieldWidget`) suit le patron réactif granulaire du cœur
(invariant [AD-2](../concepts/invariants.md#ad-2)).

`google_maps_flutter` est tiré même si vous n'employez qu'OpenStreetMap : Android
demande donc `minSdk` 24.

## Quand l'utiliser

- Pour un champ de formulaire saisissant une **position**, un **cercle**, un
  **tracé** ou une **zone géographique** — avec édition sur carte, barre
  d'outils et plein écran d'office, et sur demande style de forme et chip de
  métriques (aire/périmètre).
- Pour afficher plusieurs valeurs géo sur une carte hors formulaire
  (`ZGeoMapView`), sans passer par un champ d'édition.
- Pour lire des valeurs géo persistées par un format JSON historique
  polymorphe, sans script de migration (voir la
  [correspondance champ à champ](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_geo/doc/migration-legacy-dodlp-geo.md)).

## Quand ne pas l'utiliser

- Pour une simple résolution « ma position » côté hôte sans champ de
  formulaire : passez par `zcrud_geo_location`, qui fournit un
  `ZGeoLocationResolver` clé en main.
- Pour un rendu de carte totalement indépendant du moteur de formulaire
  zcrud, si votre application a déjà une intégration carte dédiée.

## Enregistrer le champ et sa valeur {#enregistrer}

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_geo/adapters/osm.dart'; // ou adapters/google.dart
import 'package:zcrud_geo/zcrud_geo.dart';

ZMapAdapter carte() =>
    ZOsmMapAdapter(userAgentPackageName: 'org.exemple.mon_application');

ZWidgetRegistry champsGeo() => ZWidgetRegistry()
  ..register('location', ZGeoFieldWidget.builder(adapterFactory: carte))
  ..register('geoArea', ZGeoFieldWidget.builder(adapterFactory: carte));

/// Le champ écrit un `ZGeoPoint` dans le formulaire : `toMap()` le rend
/// enregistrable.
Map<String, dynamic>? positionAEnregistrer(ZFormController form) {
  final Object? position = ZGeoValue.fromMapSafe(form.valueOf('position'));
  return position is ZGeoPoint ? position.toMap() : null;
}
```

- **Convertissez avant d'écrire** : dans un modèle annoté, la position est un
  champ `Map<String, dynamic>?` marqué `type: EditionFieldType.location`. Sans
  `toMap()`, elle y arrive nulle. Dans un `ZCrudScreen`, faites-le dans
  [`beforeSubmit`](../guides/cookbook.md#before-submit). Dans l'autre sens, le
  champ lit la `Map` telle quelle.
- **`userAgentPackageName`** identifie votre application auprès du serveur de
  tuiles ; le défaut est un nom d'exemple.
- **La carte s'ouvre en vue satellite** (tuiles Esri avec OpenStreetMap).
  `ZGeoFieldConfig(tileUrlTemplates: …)` change les serveurs de tuiles.
- **La virgule décimale est acceptée** (« 6,13 »), sauf dans les langues où elle
  groupe les milliers.
- **Une saisie incomplète arrête l'enregistrement** : une latitude sans longitude,
  un cercle sans rayon, un sommet tapé et pas ajouté. Le champ garde ce qui est
  tapé et l'explique dessous ; les textes se règlent par les clés de libellé
  `geo.incomplete` et `geo.pendingVertex`.

## Types clés

| Type | Rôle |
|---|---|
| `ZGeoPoint` / `ZGeoCircle` / `ZGeoShape` | Modèle de valeur neutre : point, cercle, aire ou tracé — sérialisation défensive (invariant [AD-10](../concepts/invariants.md#ad-10)). |
| `ZGeoValue` / `ZGeoJson` | Lecture d'une valeur enregistrée vers le bon type ; import et export GeoJSON. |
| `ZGeoFieldConfig` / `ZGeoGeometry` / `ZGeoPresentation` | Config additive du champ (invariant [AD-4](../concepts/invariants.md#ad-4)) : géométrie, défauts de carte, présentation (éditeur en place ou [aperçu et plein écran](../guides/cookbook.md#champ-geo-apercu)), capacités opt-in. |
| `ZGeoFieldWidget` | Champ d'édition géo complet, servi via `ZWidgetRegistry`. |
| `ZMapAdapter` / `ZOsmMapAdapter` / `ZGoogleMapAdapter` | Port de rendu carte en types neutres, et ses deux adaptateurs concrets (`adapters/osm.dart`, `adapters/google.dart`). |
| `ZGeoMapView` | Vue de lecture multi-formes hors formulaire. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_geo/README.md) — installation, démarrage rapide, API complète.
- [`zcrud_geo_location`](./zcrud_geo_location.md) — resolver « ma position » clé en main pour ce paquet.
- [Réactivité granulaire](../concepts/reactivite-granulaire.md) — AD-2 en pratique.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
