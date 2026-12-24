## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `printing` passe à `^6.0.0`. Un `PdfPreview` posé directement par l'application ne suit plus son thème : lui passer `actionBarTheme` et `loadingWidget`.

### Modifié

- `ZPdfPreview` transmet à `printing` les couleurs du thème de l'application, et affiche l'indicateur de chargement déclaré par `ZcrudScope.loadingIndicatorBuilder`.
