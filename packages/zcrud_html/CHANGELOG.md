# Changelog

Toutes les modifications notables de `zcrud_html` sont documentées dans ce
fichier. Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

## 4.0.1 — 2026-12-25

### Corrigé

- Dialogue de lien : il présente tout le texte du lien et n'en remplace que la partie retouchée. Il ne montrait que le premier morceau et remplaçait tout le lien : le texte mis en forme et les images liées étaient effacés.
- Une adresse collée sur une sélection reste entière au lieu d'être tronquée.
- Une espace ou une ponctuation tapée après un lien n'en change plus l'adresse.
- Un tableau ou une image mis dans un bloc de code sont enregistrés : ils disparaissaient.
- Insertion d'un filet ou d'un bloc, collage de plusieurs lignes : la ligne coupée garde son titre, sa puce ou son conteneur, et une liste ou un conteneur ne se coupe plus en deux.
- Coller plusieurs lignes ou une liste sur une ligne vide ou en fin de document n'ajoute plus de ligne vide derrière.

### Modifié

- Au milieu ou à la fin d'une ligne non vide, la ligne garde son format : le premier paragraphe collé s'y joint. Coller un titre au milieu d'un paragraphe ne le transforme plus en titre. En début de ligne ou sur une ligne vide, le texte collé garde le sien.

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

## 3.62.0 — 2026-12-22

### Corrigé

- Le paquet ne compilait plus pour un hôte qui résolvait `html` 0.15.7 : `flutter_html` 3.0.0 l'accepte mais appelle une fonction que cette version a retirée. `html` est désormais borné à `>=0.15.5 <0.15.7`.

## [0.86.0] — Chantier documentation

### Ajouté

- `README.md` du paquet réécrit en français, au gabarit de la charte
  documentaire : aperçu, installation, démarrage rapide, concepts clés, API
  principale, cas limites et invariants.
- Fiche `docs/site/paquets/zcrud_html.md` (rôle, quand l'utiliser, types
  clés).
- `public_member_api_docs` activé dans `analysis_options.yaml` : l'exhaustivité
  de la documentation de l'API publique devient un invariant vérifié par
  l'analyse statique.

### Modifié

- Normalisation de la dartdoc de l'ensemble de l'API publique exportée par le
  barrel : première phrase autonome, invariants d'architecture cités par leur
  nom stable (`docs/site/concepts/invariants.md`). Purge des emoji de journal
  et des noms d'applications legacy utilisés comme justification —
  conservation des invariants, cas limites et avertissements de contrat.
  Aucun changement de code — la revue ne porte que sur des commentaires.

Historique antérieur : voir `git log` sur `packages/zcrud_html/`.
