---
title: zcrud_html
description: Champ HTML riche pour zcrud — édition et lecture natives, sans moteur web, format persisté en String HTML.
---

# zcrud_html

## Rôle

`zcrud_html` est la voie **HTML** du texte riche de zcrud, exclusive de celle
de `zcrud_markdown`. L'éditeur est natif (`flutter_quill`) : il fonctionne sur
toutes les plateformes, bureau compris, et aucun script ne s'exécute. Le format
persisté est directement une `String` HTML.

Sa règle : **ne jamais perdre de HTML existant**. Un contenu non modifié n'est
jamais réécrit ; dans un contenu modifié, seuls les blocs touchés le sont. Un
tableau se modifie cellule par cellule ; une image, une vidéo ou tout élément
que l'éditeur ne sait pas présenter se modifie par son code HTML.

Déclarez aussi dans `dependency_overrides` les copies corrigées de
`flutter_quill` et `flutter_colorpicker`
([copies tierces](https://github.com/zakarius-dev/zcrud/blob/main/docs/private-git-consumption.md#copies-tierces)) :
sans elles, `pub get` échoue.

## Quand l'utiliser

- Quand le format persisté doit rester du HTML `String` sans conversion, par
  exemple pour interopérer avec un système existant qui attend du HTML.
- Quand des contenus HTML existent déjà et doivent ressortir intacts là où
  l'usager n'a rien changé.

## Quand ne pas l'utiliser

- Si le format est libre : `zcrud_markdown` offre un `ZCodec` pluggable
  (Markdown, Delta, HTML).
- Pour des formules mathématiques : elles s'affichent ici comme du texte.
- Pour publier ce HTML sur le web sans précaution : un script déjà présent dans
  une valeur est conservé, jamais exécuté. L'application qui le publie l'assainit.

## Ce que l'éditeur et la lecture font du contenu {#comportements}

- **Écriture** : le texte s'écrit dans le formulaire 400 ms après la dernière
  frappe, et toujours avant un enregistrement. Un champ vidé vaut `''`.
- **Balises** : un bloc modifié est réécrit en balises simples (`<strong>` y
  devient `<b>`). Les autres blocs gardent leur code.
- **Images** : elles s'insèrent par leur adresse, `http(s)` ou `data:image/…`.
  L'éditeur n'envoie aucun fichier.
- **Tableaux** : ajouter ou retirer une ligne ou une colonne n'est pas possible
  s'il y a des cellules fusionnées.
- **Lecture** : les liens s'affichent sans s'ouvrir ; une vidéo, un `iframe` ou
  un SVG devient une mention.
- **Libellés** : ils sont fournis en français et en anglais ; vos traductions
  passent par les clés `z.html.*` du système de libellés.

## Types clés

| Type | Rôle |
|---|---|
| `ZHtmlView` | Rendu de lecture HTML natif, défensif sur un contenu malformé. |
| `registerZHtmlFields` | Enregistre les `kind` `html`/`inlineHtml` dans un `ZWidgetRegistry` injecté. |

Ce sont les **deux seuls** symboles du barrel. Le champ d'édition, à contrôleurs
stables (invariant [AD-2](../concepts/invariants.md#ad-2)), reste une
implémentation interne : on ne le construit pas soi-même, on l'atteint en enregistrant
les `kind` `html` (400 dp de haut) et `inlineHtml` (220 dp) par
`registerZHtmlFields`.

`zcrud_markdown` exporte lui aussi un `registerZHtmlFields`, qui passe par du
Delta : si un fichier importe les deux paquets, masquez-le
(`import 'package:zcrud_markdown/zcrud_markdown.dart' hide registerZHtmlFields;`).
Le `registerZMarkdownFields` du même paquet cohabite sans conflit.

Si votre application utilise aussi `flutter_html` 3.0.0, déclarez
`html: ">=0.15.6 <0.15.7"` : au-delà, `flutter_html` ne compile plus, et
`pub get` ne le signale pas.

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_html/README.md) — installation, démarrage rapide, API complète.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
- `zcrud_markdown` — voie d'édition Delta/Markdown alternative, exclusive de ce paquet.
