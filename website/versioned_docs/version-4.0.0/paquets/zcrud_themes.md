---
title: zcrud_themes
description: Thèmes visuels nommés pour les widgets zcrud — des palettes et des fabriques de ZcrudTheme prêtes à poser, sans aucun widget.
---

# zcrud_themes

## Rôle

`zcrud_themes` fournit des **thèmes visuels nommés** pour les widgets zcrud :
des valeurs de design (couleurs, dégradés, rayons) et des fabriques qui en font
un `ZcrudTheme`. Il ne contient aucun widget. Là où il faut un libellé, il rend
une clé de traduction, jamais un texte.

Un thème est livré : **Classic** (`ZClassicTheme`). Il est conçu pour les écrans
de révision : crans de notation, carte de flashcard, zone de réponse avec choix
en tuiles et bouton de validation pleine largeur. Rien ne change tant que votre
application ne l'a pas posé.

## Quand l'utiliser

- Pour donner une identité visuelle complète à vos **écrans d'étude**, sans
  choisir chaque valeur.
- Pour laisser l'utilisateur **choisir un thème** : `ZThemeCatalog` tient la
  liste, et vous y ajoutez les vôtres avec `register`.
- Comme **point de départ** : `ZClassicTheme.of(context).copyWith(…)` garde le
  thème et ne change que les jetons que vous nommez.

## Quand ne pas l'utiliser

- Si les couleurs de votre `ColorScheme` vous suffisent : les widgets zcrud les
  suivent sans ce paquet.
- Pour régler un ou deux détails : un `ZcrudTheme` de
  [`zcrud_core`](./zcrud_core.md) suffit.
- Dans une application sans flashcards : le paquet dépend de
  [`zcrud_flashcard`](./zcrud_flashcard.md) et de
  [`zcrud_session`](./zcrud_session.md), et amène avec eux l'éditeur de texte
  riche de [`zcrud_markdown`](./zcrud_markdown.md).

## Poser le thème {#poser-le-theme}

Posez-le une fois, dans `MaterialApp.builder`. Il suit alors le mode clair ou
sombre de l'application :

```dart
MaterialApp(
  theme: ThemeData(
    scaffoldBackgroundColor:
        ZClassicSurfaceReference.backgroundFor(Brightness.light),
  ),
  darkTheme: ThemeData(
    brightness: Brightness.dark,
    scaffoldBackgroundColor:
        ZClassicSurfaceReference.backgroundFor(Brightness.dark),
  ),
  builder: (context, child) => ZcrudScope.derive(
    context,
    theme: ZClassicTheme.of(context),
    colorKeyResolver: ZClassicTheme.colorKeys,
    gradientResolver: ZClassicTheme.gradients,
    child: child!,
  ),
  home: const Accueil(),
)
```

`ZcrudScope.derive` reprend les autres réglages du `ZcrudScope` placé au-dessus
de `MaterialApp` : ACL, libellés, registres. Si le vôtre est déjà dans ce
`builder`, ajoutez-lui simplement ces trois paramètres. Le thème donne leur fond
aux cartes, pas à la page : c'est le rôle des deux `scaffoldBackgroundColor`.

Les crans de notation se règlent à part, sur l'écran de session. Ici avec celui
de [`zcrud_study`](./zcrud_study.md) :

```dart
ZStudySessionScaffold(
  title: 'Révision',
  mode: ZReviewMode.spaced,
  queue: cartes,
  reviewer: depot.reviewCard,
  config: const ZSrsConfig(minQuality: 1),
  qualityColorKeyFor: ZClassicTheme.qualityColorKeyFor,
  qualityLabelKeyFor: ZClassicTheme.qualityLabelKeyFor,
  cardAccentHeight: ZClassicSurfaceReference.cardAccentHeight,
)
```

`cardAccentHeight` ajoute en tête de carte le liseré aux couleurs du type.

## Cas limites {#cas-limites}

- **Ne posez pas le thème au-dessus de `MaterialApp`.** `ZClassicTheme.of` n'y
  trouve aucun thème Material : il rend la version claire, même en mode sombre.
- **Classic atteint toute l'application.** Il arrondit autrement les cartes, les
  pastilles et certains champs. Il colore aussi les en-têtes de section, les
  cartes de dossier sans couleur et le bouton `ZGradientFab`. Pour le limiter,
  posez `ZcrudScope.derive` autour des seuls écrans d'étude.
- **Classic nomme cinq crans, de 1 à 5.** L'échelle par défaut de `ZSrsConfig`
  commence à 0 : sans `minQuality: 1`, les crans 0 et 1 portent le même nom et la
  même couleur.
- **Traduisez ces crans** dans `ZcrudScope(labels: …)`, sous les clés
  `zcrud.srs.quality.classic.` suivies de `fail`, `hard`, `good`, `easy` et
  `perfect`. Sans traduction, chaque bouton affiche son numéro.
- **Réservez `ZClassicTheme.qualityEmphasis` au mode clair.** Il rend le fond des
  crans presque transparent. Leur texte est noir : il ne se lit plus sur une carte
  sombre.
- **Vous avez déjà un résolveur de couleurs ou de dégradés ?** Appelez d'abord
  celui de Classic, puis le vôtre s'il rend `null` : il ne répond qu'aux clés qu'il
  connaît.
- **La médaille, les confettis et les icônes de cran ne s'affichent pas seuls** :
  aucun widget zcrud ne les lit. Employez-les dans vos propres widgets, par exemple
  dans `celebrationBuilder`.
- **`ZThemeCatalog` ne pose aucun thème** : il liste des identités à présenter.
  Enregistrez l'`id` choisi, puis associez-le vous-même à sa fabrique. `byId` rend
  `null` pour un identifiant inconnu : prévoyez un thème par défaut.

## Types clés

| Type | Rôle |
|---|---|
| `ZClassicTheme` | Fabriques du thème (`of`, `forTheme`) et fonctions à brancher : `colorKeys`, `gradients`, `qualityColorKeyFor`, `qualityLabelKeyFor`. |
| `ZThemeCatalog` / `ZThemeSpec` | Liste ouverte des thèmes : un identifiant stable à enregistrer, une clé de libellé à traduire. |
| `ZClassicSurfaceReference` | Fonds de page et de carte par luminosité, rayons, liseré et dégradé de tête. |
| `ZClassicSrsPaletteReference` / `ZClassicSrsStep` | Les cinq crans de notation : nom, couleur, couleur du texte et icône. |
| `ZClassicCardGradientsReference` | Dégradés de quatre types de carte : choix multiple, vrai ou faux, question ouverte, exercice. |
| `ZClassicCelebrationReference` | Médaille et couleurs de confettis pour une fin de session. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_themes/README.md) — installation, démarrage rapide, API complète.
- [`zcrud_core`](./zcrud_core.md) — `ZcrudTheme`, les jetons que ce paquet remplit, et `ZcrudScope`, où le thème se pose.
- [`zcrud_study`](./zcrud_study.md) — les écrans d'étude que Classic habille.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
