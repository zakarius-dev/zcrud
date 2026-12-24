## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- `super_native_extensions` et `irondash_engine_context` viennent des copies corrigées du dépôt (`third_party/`) : l'application pose leurs overrides (`docs/private-git-consumption.md`), sinon `pub get` échoue. Elles acceptent `device_info_plus` 13 : un override plus ancien est à retirer.

### Corrigé

- Le paquet se construit sur Android sous Gradle 9.
