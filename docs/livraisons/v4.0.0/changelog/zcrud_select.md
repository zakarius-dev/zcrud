## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `awesome_select` vient de la copie corrigée du dépôt (`third_party/`) : l'application pose son override (`docs/private-git-consumption.md`), sinon `pub get` échoue. L'ancienne source, le dépôt `zakarius-dev/awesome_select`, est à retirer : pub refuse deux sources pour un même paquet.
