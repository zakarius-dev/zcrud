## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `web` passe à `^1.1.2`.
- `syncfusion_flutter_pdf` passe à `^36.1.30`. Une application aligne toutes ses lignes `syncfusion_*` sur la 36.

### Modifié

- Sous une police standard, un caractère courant hors latin-1 prend un équivalent lisible (`€` devient `EUR`, `’` devient `'`, `œ` devient `oe`, l'espace fine insécable une espace insécable) et tout autre devient `?`. La règle vaut pour le tableau, le Markdown et les flashcards.

### Corrigé

- L'export du tableau n'échoue plus sur un caractère absent de la police, comme l'espace des milliers en français.
- Le tableau honore `ZPdfExportOptions.fontBytes`, et `ZPdfListExporter` ne perd plus `fontBytes` ni `rightToLeft`.
- Le PDF Markdown imprime le texte en gras et en italique ; il imprimait `$1` à sa place. Il n'efface plus les caractères hors police.
