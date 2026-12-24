## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `firebase_core` passe à `^5.3.0` et `cloud_firestore` à `^7.3.0` : la génération 5 de Firebase est obligatoire (Android minSdk 24, iOS 15, macOS 11 par paquets Swift).
- `ZDeferredScopedLocalStore.watchAll()` rend une erreur quand le contenu est inconnu (ouverture en échec, ou absence de scope avec `unsignedReadsAreEmpty: false`), la même que `getAll()`. Il se taisait. Un abonné doit fournir `onError`.

### Corrigé

- Deux changements de scope rapprochés n'ouvrent plus deux écoutes de la même box.
- L'échec d'ouverture d'un scope quitté ne fait plus échouer les lectures sans scope.
