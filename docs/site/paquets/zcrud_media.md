---
title: zcrud_media
description: Acquisition et affichage de fichiers média pour zcrud — picker neutre et widgets riches.
---

# zcrud_media

## Rôle

`zcrud_media` implémente le contrat cœur `ZFilePicker` (`ZMediaFilePicker`)
et fournit trois champs riches (`mediaImage`, `mediaFile`, `mediaVideo`)
enregistrés dans le `ZWidgetRegistry`. Les dépendances de plugin
(`image_picker`, `file_picker`, `image_cropper`, `video_thumbnail`,
`open_file`) restent confinées à l'implémentation.

Déclarez dans `dependency_overrides` la copie corrigée de `video_thumbnail`
([copies tierces](https://github.com/zakarius-dev/zcrud/blob/main/docs/private-git-consumption.md#copies-tierces)) :
sans elle, `pub get` échoue.

## Quand l'utiliser

- Pour acquérir des images et des documents avec galerie/caméra/sélecteur
  de documents, sans réécrire la logique de picker.
- Pour un champ média riche avec zone d'ajout, bouton d'ouverture et vignette
  vidéo, servi via le registre de widgets.

## Quand ne pas l'utiliser

- Si l'application n'acquiert aucun média : le contrat `ZFilePicker` a un
  défaut zéro-dépendance dans `zcrud_core`.
- Pour recevoir un glisser-déposer : la zone d'ajout s'ouvre au tap. C'est le
  rôle de [`zcrud_dnd`](./zcrud_dnd.md).

## Brancher le picker et les champs {#brancher}

```dart
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_media/zcrud_media.dart';

/// À construire une fois, au démarrage.
final ZMediaFilePicker picker = ZMediaFilePicker();
final ZWidgetRegistry registre = ZWidgetRegistry();

void enregistrerChampsMedia() =>
    registerZMediaFieldWidgets(registre, picker: picker);

Widget racine(Widget application) => ZcrudScope(
      filePicker: picker,
      widgetRegistry: registre,
      child: application,
    );
```

Le même picker sert deux familles de champs : `image`, `file` et `document`, que
le cœur affiche lui-même, et `mediaImage`, `mediaFile` et `mediaVideo`, que ce
paquet affiche. Sans enregistrement, les trois derniers montrent un champ non
pris en charge.

- **Le champ vidéo n'acquiert pas de vidéo.** Il montre la vignette d'une vidéo
  déjà présente ; sa zone d'ajout ouvre la galerie d'images. Pour choisir une
  vidéo, prenez `mediaFile`.
- **Le bouton d'ouverture ne vaut que pour un fichier local** : il est sans effet
  sur un `AppFile` sans `localPath`.
- **Sur le web, `AppFile.localPath` porte une adresse `blob:`**, valable tant que
  la page reste ouverte. Envoyez le fichier avant d'enregistrer la valeur.
- **Les autorisations plateforme sont à votre charge** (caméra, photos), ainsi que
  l'activité Android d'`image_cropper` si vous activez le recadrage.
- **Un `pick(source: ZFileSource.scan)` rend une liste vide** tant que vous
  n'injectez pas de `ZDocumentScanSeam`.
- `file_picker` doit rester en version 13 : n'en forcez pas une plus ancienne.

## Types clés

| Type | Rôle |
|---|---|
| `ZMediaFilePicker` | Implémentation neutre de `ZFilePicker`. |
| `registerZMediaFieldWidgets` | Enrôle les widgets média riches dans un `ZWidgetRegistry`. |
| `ZMediaFieldWidget` | Widget riche : zone d'ajout, ouverture, vignette vidéo. |
| `ZMediaCropOptions` | Options neutres de recadrage post-pick, désactivées par défaut. |
| `ZImagePickSeam` / `ZFilePickSeam` / `ZDocumentScanSeam` / `ZImageCropSeam` / `ZVideoThumbnailSeam` / `ZFileOpenSeam` | Les six seams **injectables** : les quatre premiers dans `ZMediaFilePicker`, les deux derniers dans `registerZMediaFieldWidgets`. Aucune signature ne porte de type plateforme (`XFile`, `PlatformFile`, `File`…), seulement des `AppFile`, chemins et `Uint8List`. Un test injecte un fake déterministe au lieu du plugin réel. Chacun garantit un **résultat défini** — liste vide, `null` ou `false` — sur annulation, permission refusée ou plugin défaillant, jamais une exception traversante ([AD-10](../concepts/invariants.md#ad-10)). |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_media/README.md) — installation, démarrage rapide, API complète.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
