## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.

### Corrigé

- Éditeur de plusieurs cartes : une étiquette tapée et pas encore ajoutée retient la fermeture, et part avec l'enregistrement ou le changement de carte.
- Éditeur de plusieurs cartes : tourner l'écran garde ce qui est tapé, et une valeur commune s'affiche dans la carte ouverte, qui la remplaçait par l'ancienne à la frappe suivante.
- `ZExamEditor` : un seuil de rappel tapé et pas encore ajouté part avec l'examen ; il se perdait. Le champ n'accepte que des chiffres.
