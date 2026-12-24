## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `markdown` passe à `^7.4.0` et `url_launcher` à `^6.3.3`.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `flutter_quill`, `flutter_colorpicker` et `flutter_math_fork` viennent des copies corrigées du dépôt (`third_party/`) : l'application pose leurs overrides (`docs/private-git-consumption.md`), sinon `pub get` échoue.

### Modifié

- Éditeur plein écran : fermer un texte modifié, par le voile ou le retour système, demande confirmation. Libellés `z.markdown.discard`, `z.markdown.discardConfirm` et `z.markdown.keepEditing`, en français et en anglais.

### Corrigé

- Les dialogues lien, couleur et recherche ne lèvent plus quand l'application ne déclare pas `FlutterQuillLocalizations.delegate` : ils prennent la langue ambiante, sinon l'anglais.
- Écriture différée : le texte tapé retient la fermeture dès la première frappe, part avec l'enregistrement, et s'écrit quand le champ est démonté. Une insertion par la barre d'outils, sans focus, est couverte aussi.
- Une valeur chargée pendant la saisie est relue à la sortie du champ, au lieu d'être recouverte ; `reset()` remplace aussitôt un texte pas encore écrit.
- Ouvrir un texte stocké en Markdown, ou un Delta en chaîne JSON, ne rend plus le formulaire modifié.
- Un Delta sans saut de ligne final est lu en entier, par le champ comme par le lecteur. Il s'ouvrait vide, et sa valeur était écrasée.
- Une valeur illisible reste dans le formulaire tant que rien n'est tapé.
