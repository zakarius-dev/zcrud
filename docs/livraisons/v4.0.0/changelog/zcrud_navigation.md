## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.

### Ajouté

- `ZGuardedSheetDrag` : un présentateur annonce que le glissement de sa feuille passe par `Navigator.maybePop`.
- `ZAdaptivePresenterDefaults.barrierOpacity` : l'opacité du voile du framework, pour un présentateur qui ouvre ses propres routes.

### Modifié

- `presentEdition` en feuille : si l'application fournit `onConfirmDiscard`, glisser une feuille modifiée pose la question. Le geste était coupé ; sans confirmation, il le reste.
- `presentEdition` écrit les saisies en attente de son `formController` avant d'appeler `onSubmit`. S'il en reste une impossible à écrire (nombre illisible, coordonnée incomplète), son message s'affiche et `onSubmit` n'est pas appelé.
