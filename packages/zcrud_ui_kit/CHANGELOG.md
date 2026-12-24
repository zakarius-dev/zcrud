# Changelog

Format « Keep a Changelog » (sections Ajouté / Modifié / Corrigé, versions
antéchronologiques). Toutes les modifications notables de `zcrud_ui_kit`
sont documentées ici.

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.

### Modifié

- `ZDiscardChangesGuard` : passer `controller.hasUnsavedChanges` plutôt que `isDirty` retient aussi une saisie affichée et pas encore écrite. La documentation le dit.

## 3.62.0 — 2026-12-22

### Modifié

- `ZLoadingState` rend l'indicateur de chargement déclaré par `ZcrudScope.loadingIndicatorBuilder`. Sans constructeur déclaré, le cercle Material est inchangé ; le message et l'annonce de chargement le sont dans les deux cas.

## 3.61.0 — 2026-10-25

### Ajouté

- `ZCollapsibleSliverSection` : section repliable dans un `CustomScrollView`. L'en-tête peut rester épinglé. Repliée, aucun élément n'est construit. L'état partagé passe par `expandController`.
- `ZAppBarSearchConfig.persistent` laisse le champ affiché. `onSubmitted` est émis par la touche recherche, pas par la frappe. `trailing` pose une action en bout de champ.
- `ZSearchHeader` et `ZSearchHeader.sliver` : bande de recherche épinglée, hors de l'app-bar.
- `ZEmptyState` peut se rendre en carte (`card`), avec un ton (`ZEmptyStateTone`), une action secondaire, un alignement au début, un titre annoncé comme en-tête, une région live, un pied et une annexe. Sans ces paramètres, le rendu centré reste celui d'avant.

## 3.54.0 — 2026-09-09

### Ajouté

- **`ZCollapsibleSection` — la section repliable à en-tête daté devient une
  brique.** Deux applications réécrivaient la même anatomie (~150 lignes
  chacune) : `Material` élevé, contour arrondi sur `dividerColor` atténué,
  disque de tête teinté portant un glyphe, titre `titleMedium` en demi-gras,
  pastille de compte sur `secondaryContainer`, chevron tourné d'un demi-tour,
  corps à filet supérieur et coins bas plus serrés. La brique rend ce chrome
  par défaut et corrige au passage cinq défauts que la recopie reproduisait :
  - le corps replié est **démonté**, pas masqué — un groupe replié ne
    construit plus rien (les deux implémentations le gardaient monté ou le
    reconstruisaient à chaque `build` du parent, `UniqueKey()` à l'appui) ;
  - l'état d'expansion vit dans le `State` de la section : basculer ne
    reconstruit ni la page ni les sections voisines (invariant AD-2) ;
  - le chevron **ne tourne pas** sous `MediaQuery.disableAnimations` ;
  - l'en-tête annonce `button` **et** son état déplié/replié ;
  - une action posée en `trailing` **garde son nœud sémantique** et son geste
    (les deux implémentations mettaient toute la ligne en `ExcludeSemantics`,
    ce qui rendait leur bouton « Ajouter » invisible aux lecteurs d'écran).

  Slots : `title` (libellé) **ou** `titleWidget`, `leading`/`leadingIcon`
  (+ `leadingColorKey` résolu par `zResolveColorKeyOrSlot`), `count` **ou**
  `countBadge`, `countSemanticsLabel`, `trailing`, `initiallyExpanded`,
  `expandController` (`ZToggleController` de l'hôte, sans état dupliqué),
  `onExpansionChanged`, `semanticsLabel`, `margin`, `backgroundColor`,
  `headerColor`, `child`. **Aucun libellé, aucun glyphe et aucune couleur par
  défaut** : la section ne préjuge pas de ce qu'elle groupe.

- **`ZCollapsibleSectionSpec`** — les dix métriques de la section réglables
  **par instance** (élévations, rayons, opacités de filet, disque de tête,
  durée du chevron), avec `copyWith`, `merge` et égalité structurelle. Niveau 1
  de la chaîne `paramètre > jeton > référence`, dont le niveau 2 est la famille
  `ZcrudTheme.collapsibleSection*` (`zcrud_core`).

- **`ZCollapsibleSectionReference`** — le niveau 3 : les vingt-deux scalaires
  audités de l'anatomie, **sans aucune couleur** (garde de source), insets
  **directionnels**.

## 3.50.0 — 2026-09-09

### Ajouté

- **Le chrome de page devient remplaçable par thème.** Les trois surfaces
  d'identité du paquet lisent désormais les jetons de `ZcrudTheme` avant leur
  référence auditée, par ordre **paramètre > jeton > référence** :
  - app-bar (`ZSearchableAppBar` / `ZPageScaffold`) — rampe du lavis
    (`appBarWashAlphas`) et élévation sous lavis (`appBarWashElevation`) ;
  - `ZGradientFab` — `fabShape`, `fabElevation`, `fabIconSize`,
    `fabLabelStyle`. `fabShape` habille le bouton **et** son fond dégradé,
    pour qu'un bouton carré ne garde pas un halo rond ;
  - `ZChoiceChipStyle` / `zChipThemeFor` — `choiceChipShape` et
    `choiceChipShowCheckmark`, tous deux déjà surchargeables par paramètre,
    qui garde la priorité.

  Une valeur hors contrat (rampe de moins de deux arrêts ou hors `[0, 1]`,
  élévation négative, taille de glyphe non positive) est **ignorée** au profit
  de la référence, jamais levée (AD-10). Aucun de ces jetons ne touche le
  bouton **sans dégradé** ni l'app-bar **sans lavis** : ces deux-là restent
  ceux du SDK et du thème de l'hôte.

- Garde de source `z_page_chrome_tokens_source_guard_test` : chaque jeton de
  chrome doit être lu **sur le thème** (motif `ZcrudTheme.of(context).<jeton>`)
  à son site de rendu. Quatre de ces jetons portent le même nom que le membre
  de référence qu'ils remplacent ; la garde d'inertie de `zcrud_core`, qui
  cherche le motif textuel `.<nom>`, est donc satisfaite par la seule lecture
  de la référence — mesuré. Cette garde-ci ferme ce trou avec un motif que
  seule une lecture du thème satisfait.

### Note aux hôtes

- Sans jeton posé, **aucun changement** : l'arbre et les valeurs peintes sont
  ceux d'avant. Un hôte qui **compensait** l'impossibilité de régler ces
  métriques (widget réimplémenté, `ChipThemeData` dupliqué, fond repeint
  par-dessus l'app-bar) peut retirer sa compensation.

## 3.49.0 — 2026-09-08

### Corrigé

- `ZChoiceChipStyle.resolve` / `zChipThemeFor` : la teinte de sélection d'une
  puce portant une `signatureKey` **ne consultait pas** le résolveur
  `ZcrudScope.gradientResolver`. Elle indexait la palette à la main
  (`zSignatureGradientFor`), donc n'atteignait que le jeton
  `ZcrudTheme.signaturePalette` puis la référence auditée : une application
  qui pose un résolveur de dégradés le voyait ignoré **ici seul**, alors qu'il
  s'applique partout ailleurs. Le site passe désormais par la couture
  `zResolveGradient` du socle, comme le fait déjà `ZGradientFab`, et respecte
  donc la chaîne complète **paramètre > résolveur > jeton > référence** ainsi
  que la stratégie d'index déclarée par le thème
  (`ZcrudTheme.signaturePaletteIndexStrategy`).

  ⚠️ **Changement de comportement pour un hôte qui posait déjà** un
  `gradientResolver` **ou** un `signaturePaletteIndexStrategy` : ses puces de
  choix à `signatureKey` changent de teinte — elles obéissent enfin à ce qu'il
  avait déclaré. Un hôte qui compensait ce défaut (couleur passée en
  `selectedColor` sur le site d'appel, ou `ChipTheme` posé à la main
  par-dessus) doit **retirer sa compensation** : le paramètre explicite
  continue de primer et masquerait le résolveur. Un hôte **passif** — aucun
  résolveur, aucune stratégie déclarée — n'a rien à faire : la couleur peinte
  est strictement identique, sous `legacy` comme sous `neutral`, avec ou sans
  identité, jeton posé ou non.

  Sans identité (`signatureKey` nul ou vide) il n'existe aucune clé à soumettre
  au résolveur : la puce prend toujours la teinte de **tête** de la palette —
  jeton d'abord, référence ensuite et seulement sous `legacy`.

### Ajouté

- Garde de source `z_chip_gradient_chain_guard_test.dart` : aucun appel direct
  à `zSignatureGradientFor` dans `lib/`, et toute lecture de
  `ZSignaturePaletteReference` consulte le jeton **et** reste arbitrée par le
  profil.

## 3.34.0 — 2026-08-29

### Modifié

- 🔴 **Le défaut du socle devient `ZReferenceProfile.neutral`** (décidé dans
  `zcrud_core`). Sans profil déclaré, ce paquet rend désormais ce qu'il rendait
  avant la vague d'apparence :
  - `ZPageScaffold` / `ZSearchableAppBar` : **aucun lavis d'identité**,
    élévation et couleurs laissées au SDK (modes fixe **et** sliver) ;
  - `ZGradientFab` : bouton Material **nu** — aucun conteneur dégradé, aucune
    ombre, aucune taille de glyphe imposée ;
  - `ZChoiceChipStyle` / `zChipThemeFor` : teinte de sélection au rôle
    `ColorScheme.primary`. Les **scalaires** (rayon 12, coche absente) ne sont
    pas concernés par le profil et restent inchangés.
- L'habillage de référence reste complet et s'obtient par
  `ZcrudScope(theme: ZcrudTheme(referenceProfile: ZReferenceProfile.legacy))`.

### Corrigé

- `ZChoiceChipStyle.resolve` effaçait sous profil neutre une palette
  `ZcrudTheme.signaturePalette` **posée par l'hôte** : le jeton et la référence
  auditée passaient par le même arbitrage de profil. Seule la référence est
  désormais arbitrée ; un jeton posé s'applique dans les deux profils, comme
  l'exige la chaîne **paramètre > jeton > référence**. Le défaut `legacy`
  masquait le défaut.

### Tests

- Nouveau groupe « le DÉFAUT du socle est le rendu d'avant le lot » : les
  étalons figés du chrome de page sont désormais mesurés sur les **deux formes
  muettes** (aucun `ZcrudScope`, `ZcrudScope` sans jeton de profil) en plus de
  `neutral` explicite. Gardes équivalentes pour le FAB et la puce.
- Les gardes de l'habillage de référence (lavis, métriques du FAB, teintes de
  puce) déclarent le profil `legacy` explicitement ; leurs assertions sont
  conservées à l'identique.

## 3.29.0 — 2026-08-28

### Modifié

#### 🔴 L'app-bar de `ZPageShell` porte une teinte d'identité PAR DÉFAUT

Rupture volontaire. Jusqu'ici, une page sans `gradientKey` rendait une app-bar
sans teinte. Désormais, quand `gradientKey` n'est **pas** déclarée, le shell
dérive une identité — `signatureKey` s'il est fourni, sinon **le titre lorsque
c'est une chaîne** — et résout la clé `zcrud.signature.<identité>` de
`zcrud_core`. La teinte obtenue est posée en **lavis** sur l'app-bar
(quatre arrêts verticaux à 15 / 10 / 5 / 2 % de la teinte de base), et
l'élévation de la barre passe à 0.

Pourquoi un lavis et non le dégradé plein : sur les 67 app-bars du code de
référence, **une seule** porte un dégradé, et elle le pose exactement sous cette
forme — une teinte de base déclinée sur cette rampe d'opacité, titre laissé à
la couleur héritée. Peindre le dégradé à saturation pleine aurait été un choix
esthétique, pas une reprise du vécu. Le chemin `gradientKey` **explicite**, lui,
garde la saturation pleine et son `onGradient` : il est strictement inchangé.

Le premier plan de la barre n'est **pas** remplacé tant que celui en vigueur
tient 4.5:1 contre la bande la plus dense du lavis — ce qui est le cas courant.
Il n'est mesuré et posé que si ce plancher tombe.

**Trois échappatoires**, de la plus large à la plus locale :

1. `ZcrudScope(theme: ZcrudTheme(referenceProfile: ZReferenceProfile.neutral))`
   à la racine : rendu **strictement** identique à celui d'avant, partout —
   arbre, rectangles et décorations compris ;
2. `gradientKey: ''` sur une page : aucune teinte sur cette page ;
3. un titre `Widget` (et non `String`) sans `signatureKey` ne dérive aucune
   identité : la page reste sans teinte.

⚠️ Un hôte qui **posait déjà** un dégradé d'app-bar à la main au-dessus de
`ZPageScaffold` / `ZPageShellBody` / `ZSearchableAppBar` verra les deux se
superposer : sa compensation est à retirer, ou le profil neutre à poser.

### Ajouté

#### `signatureKey` sur les trois façades de page

`ZSearchableAppBar`, `ZPageScaffold` et `ZPageShellBody` acceptent une identité
explicite pour la teinte d'app-bar, indépendante du titre affiché. Priorité :
`gradientKey` > `signatureKey` > titre-chaîne.

#### `ZPageShellReference` — les métriques auditées du chrome

Fichier de référence **sans aucune couleur** (garde de source à l'appui) :
rampe d'opacité du lavis, élévation sous lavis, rayon et ombre du bouton
d'action flottant, taille de glyphe, graisse et interlettrage du libellé, rayon
et coche des puces. Les teintes, elles, viennent toutes de la palette signature
de `zcrud_core` ou des rôles du `ColorScheme` de l'hôte.

#### `ZGradientFab` — bouton d'action flottant d'identité

Fond dégradé à coins arrondis (rayon 20) et ombre reprenant la teinte de base
(opacité 0.4, flou 20, décalage (0, 8)), bouton lui-même transparent et sans
élévation, glyphe à 22, libellé en `w600` / interlettrage 0.3. Le premier plan
est `ZGradientSpec.onGradient` — **mesuré**, là où le code de référence décrète
un blanc qui tombe sous le plancher de contraste sur quatre des cinq teintes de
la palette.

Sans dégradé résolu — profil neutre, `gradientKey: ''`, ou palette vide — le
widget rend un `FloatingActionButton` Material **nu** : aucun conteneur, aucune
ombre, aucune couleur posée.

#### `ZChoiceChipStyle` / `zChipThemeFor` — style transversal des puces

Forme à rayon 12, coche masquée, teinte de sélection issue de la palette
signature sous `legacy` et de `ColorScheme.primary` sous `neutral`, couleur du
libellé sélectionné **mesurée** contre cette teinte. Le `ChipThemeData` produit
ne renseigne que ces quatre créneaux : il fusionne sur le thème de l'hôte au
lieu de l'écraser.

Aucun widget de ce paquet ne rend de puce : ce style est un utilitaire offert
aux hôtes, à poser dans un `ChipTheme`.

#### `ZEmptyState` consomme les jetons `emptyState*`

Taille et couleur du glyphe, styles du titre et du message, rythme vertical :
tout vient désormais de `ZEmptyStateStyle.resolve(context)`, donc des jetons
`emptyState*` de `ZcrudTheme`. Ces styles existaient depuis la 3.28.0 mais
**aucun widget ne les lisait** : la boucle « jeton → pixel » n'était pas fermée,
et un hôte qui posait `emptyStateIconSize` ne voyait rien changer.

Les replis du style de `zcrud_core` coïncident exactement avec les valeurs qui
étaient codées ici (48 dp, `onSurfaceVariant`, `titleMedium`, `bodyMedium`,
`gapL` = 16) : **aucun jeton posé ⇒ rendu strictement identique**, arbre, rects
et couleur d'icône figés avant modification et vérifiés après.

Trois créneaux nouveaux :

* `illustration: Widget?` — **remplace** le glyphe quand il est fourni (image de
  marque, `SvgPicture`, animation). L'arbitrage a lieu à un seul endroit ;
* `iconSize: double?` — priorité stricte **paramètre > jeton > défaut** ;
* `compact: bool` — variante dense : retrait 24 → 12 dp, rythme divisé par deux.
  La taille du glyphe n'est délibérément pas touchée, pour qu'une densité ne
  réécrive pas une décision de thème.

Les jetons `emptyState*` ne pilotent **que** l'état vide : `ZErrorState` garde
ses mesures, et une garde le vérifie.

#### `ZEmptyStateSpec` + `ZEmptyState.fromSpec` — l'état vide en données

Un état vide décrit par clés (`titleKey`, `messageKey`, `actionLabelKey?`,
`iconData?`, `illustrationBuilder?`), résolu au rendu contre un `ZcrudLabels`.
Une clé absente rend la clé elle-même — un libellé manquant dégrade l'écran, il
ne le fait jamais échouer.

**La table par nature de contenu appartient à l'appelant.** Ce paquet est
transverse : il ne nomme aucune nature (dossiers, cartes, notes…), sous peine
d'y cacher une dépendance métier.

#### `showZConfirmDialog` consomme les jetons `confirmDialog*` et gagne trois créneaux

Forme, styles du titre et du message, retrait des actions et couleur de l'action
destructive viennent de `ZConfirmDialogStyle.resolve(context)`. Le régime de
nullité du dialogue est **différent** de celui de l'état vide : les jetons sont
transportés `null` jusqu'à `AlertDialog`, qui suit alors le `DialogTheme` puis
son défaut Material. Sans jeton, le dialogue est au pixel près celui d'avant.

Créneaux : `icon: Widget?` (au-dessus du titre), `content: Widget?` (remplace le
rendu du message — qui reste requis et reste le libellé sémantique du dialogue
sans titre), `barrierDismissible: bool`.

La tonalité destructive reste portée par `ZConfirmTone.destructive`, pas par un
`bool isDestructive` : le paquet a fait le choix de l'enum contre le booléen, et
deux sources de vérité pour la même décision auraient dû être réconciliées à
chaque appel.

#### `ZSkeleton` / `ZSkeletonList` — l'attente en forme du contenu à venir

Trois formes (`line`, `box`, `tile`) et une liste virtualisée. Les deux teintes
du battement sont des **rôles Material 3** (`surfaceContainerHighest`,
`surfaceContainerHigh`) : aucun littéral de couleur, aucune opacité magique,
aucune dépendance tierce (`skeletonizer`/`shimmer`), et une garde de source le
vérifie fichier en main.

L'animation passe par `ZColorCycle` : un seul contrôleur, créé uniquement quand
le squelette est actif, libéré au démontage. Sous « Réduire les animations »
aucun contrôleur n'est créé et la forme **reste peinte**. L'ensemble est muet
pour les lecteurs d'écran — sans quoi une liste de squelettes annoncerait une
zone défilable vide.

### Corrigé

#### Un dialogue n'héritait pas des jetons posés par `ZcrudScope`

Une route de dialogue est poussée sur le `Navigator` : elle hérite du `Theme`
(capturé par `showDialog`) mais **pas** d'un `InheritedWidget` ordinaire. Des
jetons `confirmDialog*` posés par `ZcrudScope(theme:)` étaient donc invisibles
depuis le dialogue — seuls ceux passés par `ThemeData.extensions` arrivaient.

`showZConfirmDialog` résout désormais le style **au point d'appel**, dans le
contexte de l'écran, et le transporte par le nouveau paramètre
`ZConfirmDialog.style`. Utilisé directement dans un arbre, `ZConfirmDialog`
continue de résoudre depuis son propre contexte.

## 2.4.0 — 2026-08-17

### Modifié

#### Le titre d'une confirmation devient optionnel

`showZConfirmDialog` et `ZConfirmDialog` imposaient un `title`. La confirmation
du moteur legacy n'en affichait **aucun** — son titre était explicitement
**commenté** dans le source. Un hôte portant ses gestes destructifs devait donc
**inventer** des libellés que rien ne permet de vérifier contre une référence, le
message portant déjà la question en entier.

Le coût réel n'était pas le bruit visuel mais la **localisation** : dans un module
traduit en dix langues sans clé de titre générique, les seules issues étaient une
chaîne en dur, dix fichiers à modifier pour un mot jamais affiché, ou le
détournement d'une clé voisine.

`title: null` ⇒ **aucun `AlertDialog.title` dans l'arbre** — pas un titre vide,
pas un `SizedBox`, et **surtout aucun défaut inventé par le socle** : un socle qui
invente un titre recrée le même problème un étage plus bas, et l'hôte ne saurait
pas le retirer. Sans titre, le dialogue reste correctement annoncé (route nommée
et cadrée).

**Rétrocompatibilité totale** : tout appelant passant un titre garde exactement le
rendu actuel.

## 0.93.0 — 2026-08-13

### Ajouté

- **`ZCountBadge`** — pastille de comptage réutilisable : seule, ou posée sur un
  contenu (icône de barre, avatar). Le nombre est **annoncé**
  (`semanticsLabel` nomme ce qui est compté), la cible tactile passe à **48 dp**
  dès que la pastille est cliquable, le placement est **directionnel**
  (bascule en RTL) et toutes les couleurs sont dérivées du `ColorScheme` —
  aucune valeur littérale. Zéro n'affiche rien (`showZero` pour l'imposer), et
  les grands nombres sont écrêtés à l'affichage (`99+`) sans altérer l'annonce.

### Modifié

- Chantier documentation : README réécrit au gabarit du monorepo, dartdoc de
  l'API publique normalisée (orientée consommateur), fiche `docs/site/paquets/`
  ajoutée, `public_member_api_docs` activé.

Historique antérieur : voir `git log` sur `packages/zcrud_ui_kit/`.
