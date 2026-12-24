## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `get` passe à `^4.7.3` et `get_it` à `^9.3.0`.

### Ajouté

- `ZStudyWatchController.error` : dernière erreur signalée par le flux du dépôt, ou `null`. Elle laisse `items` inchangé et s'efface à l'émission suivante.

### Corrigé

- Une erreur du flux n'est plus une exception asynchrone non interceptée.
