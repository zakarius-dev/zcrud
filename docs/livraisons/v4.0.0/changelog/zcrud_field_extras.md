## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `pinput` passe à `^7.0.0`.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.

### Corrigé

- Code PIN : relire une valeur du formulaire ne lève plus et ne la réécrit plus. Après `reset()`, le formulaire ne reste plus « modifié ».
