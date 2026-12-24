---
title: zcrud_export
description: Export tabulaire neutre (Excel/PDF) pour zcrud, backends Syncfusion confinés à l'implémentation.
---

# zcrud_export

## Rôle

`zcrud_export` transforme une requête de rendu de liste (`zcrud_core`) en
bytes Excel (`.xlsx`) via `ZExporter`, avec la même façade pour le PDF
(réexporté depuis `zcrud_export_pdf`), et ajoute le CSV. Les backends Syncfusion
sont confinés à l'implémentation : la signature publique ne manipule que des
types neutres (`ZListRenderRequest` en entrée, `Uint8List` en sortie).

## Quand l'utiliser

- Pour exporter un rendu de liste en `.xlsx`, en CSV ou en PDF depuis une seule
  dépendance, avec la même valeur de cellule que l'écran
  (`ZListColumn.formatRow`).
- Comme point d'entrée commun quand l'application a besoin des deux formats
  (Excel **et** PDF).

## Quand ne pas l'utiliser

- Si seul le PDF est requis : dépendre directement de `zcrud_export_pdf`
  évite la dépendance tableur (`syncfusion_flutter_xlsio`).
- Pour prévisualiser, imprimer ou partager un PDF : c'est le rôle de
  `zcrud_export_ui`.

## Exporter la liste d'un écran {#exporter-un-ecran}

Un [`ZCrudScreen`](zcrud_screen.md) reçoit cette déclaration dans son paramètre
`export` et ajoute une entrée de menu par format :

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_export/zcrud_export.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

ZExportPolicy exportVers(String dossier) => ZExportPolicy(
  exporters: const <ZListExporter>[
    ZCsvListExporter(delimiter: ';'),
    ZXlsxListExporter(),
    ZPdfListExporter(),
  ],
  onExported: (context, fichier) async {
    await const ZFileSaver().save(
      fichier.bytes,
      fileName: fichier.fileName,
      mimeType: fichier.mimeType,
      directoryPath: dossier,
    );
  },
);
```

- **Le fichier reprend l'écran** : les lignes affichées, ou la sélection en
  cours, avec leurs valeurs formatées. Numéros d'ordre, cases à cocher et boutons
  n'y figurent pas.
- **Les cellules Excel sont du texte** : pour faire une somme, l'utilisateur
  convertit d'abord la colonne.
- **Le CSV sépare par une virgule** ; un tableur réglé en français attend `;`.
- **`directoryPath`** est un chemin absolu. Sans lui, sur mobile et bureau, le
  fichier part dans le dossier temporaire du système. Sur le web, il est
  téléchargé.
- **La licence Syncfusion** s'enregistre dans votre application
  (`SyncfusionLicense.registerLicense`), jamais dans un paquet zcrud. Gardez la
  même version pour toutes vos dépendances `syncfusion_*`.

## Types clés

| Type | Rôle |
|---|---|
| `ZExporter` | Façade d'export neutre et immuable — `toExcelBytes` / `toPdfBytes`. |
| `ZCsvListExporter` / `ZXlsxListExporter` | Implémentations du port `ZListExporter` du cœur : elles se déclarent sur `ZExportPolicy.exporters` d'un [`ZCrudScreen`](zcrud_screen.md) pour offrir l'export du listing. `ZPdfListExporter` vient de `zcrud_export_pdf`, réexporté ici. |
| `ZExportApi` | Marqueur de version de l'API publique du paquet. |
| `ZPdfCreationService` / `ZFileSaver` / `ZPdfExportOptions` | Réexportés depuis `zcrud_export_pdf` — assemblage PDF, sauvegarde, mise en page. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_export/README.md) — installation, démarrage rapide, API complète.
- [zcrud_export_pdf](zcrud_export_pdf.md) — le contenu PDF neutre réexporté ici.
- [zcrud_export_ui](zcrud_export_ui.md) — aperçu, impression et partage d'un PDF.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
