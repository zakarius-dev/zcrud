## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- L'éditeur n'est plus une WebView (`html_editor_enhanced`) mais un éditeur natif sur `flutter_quill`. L'API ne change pas : `registerZHtmlFields`, `ZHtmlView`, et une valeur `String` HTML.
- `flutter_quill` et `flutter_colorpicker` viennent des copies corrigées du dépôt (`third_party/`) : l'application pose leurs overrides (`docs/private-git-consumption.md`), sinon `pub get` échoue.
- La barre d'outils n'insère plus de fichier image, audio ou vidéo : une image s'insère par son adresse, le reste par le code HTML.
- Une application qui emploie `flutter_html` 3.0.0 borne elle-même `html` sous 0.15.7 : ce paquet ne le fait plus.

### Ajouté

- L'éditeur marche aussi sur ordinateur.
- Un bloc que l'éditeur ne sait pas représenter (tableau, figure, filet, liste à plusieurs paragraphes) est conservé tel quel. Un tableau se modifie cellule par cellule, les autres par leur code HTML.

### Modifié

- Un bloc retouché est réécrit en balises simples : `<strong>` devient `<b>`. Un bloc non touché garde son code à l'octet près.
- Lecture : un tableau a une grille ; une vidéo, un `iframe` ou un SVG est une mention ; les marges et bordures CSS ne sont pas rendues.
- Un champ vidé rend `''`.
- Un contenu collé perd ses scripts et ses gestionnaires d'événements. Un script déjà présent dans la valeur est conservé, jamais exécuté : une application qui publie ce HTML l'assainit elle-même.
- Le champ s'écrit 400 ms après la dernière frappe. Enregistrer avant ce délai envoie quand même le texte affiché, et fermer demande confirmation. `reset()` remplace aussitôt un texte pas encore écrit.
