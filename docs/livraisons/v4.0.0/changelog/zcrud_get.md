## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `get_it` passe à `^9.3.0`.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `get` vient de la copie corrigée du dépôt (`third_party/`) : l'application pose son override (`docs/private-git-consumption.md`), sinon `pub get` échoue.

### Ajouté

- `ZStudyWatchController.error` : dernière erreur signalée par le flux du dépôt, ou `null`. Elle laisse `items` inchangé et s'efface à l'émission suivante.

### Modifié

- `ZGetFormPresenter` rend le voile du thème, sinon celui de `material_ui` (32 %), comme `ZAdaptivePresenter`. Il gardait celui de GetX (54 %).

### Corrigé

- Une erreur du flux n'est plus une exception asynchrone non interceptée.
