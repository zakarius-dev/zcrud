## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.

### Modifié

- `ZFlashcardEditionValidator.validateAndReveal` écrit les saisies affichées avant de juger la carte, et refuse celle qu'un champ ne sait pas écrire.
