---
title: zcrud_core
description: Domaine pur et moteur d'édition/liste Flutter-natif — le pivot de l'écosystème zcrud.
---

# zcrud_core

## Rôle

`zcrud_core` est le **puits du graphe de dépendances** de l'écosystème zcrud
(invariant [AD-1](../concepts/invariants.md#ad-1)) : il porte le schéma
déclaratif `ZFieldSpec`, le moteur d'édition `DynamicEdition`, le moteur de
liste `DynamicList`, les ports de domaine (`ZRepository`, `ZLocalStore`,
`ZAcl`…) et la réactivité Flutter-native (`ZFormController`,
`ChangeNotifier`/`ValueListenable`). Il n'importe aucun autre paquet
`zcrud_*`, aucun gestionnaire d'état, aucun backend lourd — tous les autres
paquets du dépôt en dépendent.

Sa couche `domain/` est pur-Dart et exposée seule par
`package:zcrud_core/domain.dart`, pour les satellites dont seuls les modèles
ont besoin de rester transitivement pur-Dart. `package:zcrud_core/edition.dart`
n'en garde que la déclaration des champs (types, validateurs, conditions,
configurations) et `ZcrudRegistry` : c'est l'import d'un modèle annoté.

## Quand l'utiliser

- Pour tout **formulaire d'édition** ou **tableau de liste** de l'écosystème
  zcrud : `ZFieldSpec` pilote les deux depuis une seule déclaration.
- Pour un état de formulaire qui ne reconstruit **jamais** l'écran entier à la
  frappe (invariant [AD-2](../concepts/invariants.md#ad-2)).
- Pour un **contrat repository backend-agnostique** (`ZRepository<T>`) que
  n'importe quel adaptateur (`zcrud_firestore` ou un autre) peut implémenter.

## Quand ne pas l'utiliser

- Pour du rendu Markdown/LaTeX riche : c'est `zcrud_markdown`, qui dépend de
  `zcrud_core` et se branche via `ZWidgetRegistry`.
- Pour une grille de données `SfDataGrid` : c'est `zcrud_list`, qui implémente
  le port neutre `ZListRenderer` exposé ici.
- Pour un écran CRUD déjà assemblé (liste, formulaire, corbeille) : c'est
  [zcrud_screen](zcrud_screen.md), posé sur les briques décrites ici.
- Pour la persistance Firestore/Hive concrète : ce sont les adaptateurs de
  `zcrud_firestore`, qui implémentent les ports neutres `ZRepository`/
  `ZLocalStore`/`ZRemoteStore`.
- Pour brancher un gestionnaire d'état particulier (Riverpod/GetX/provider) :
  ce sont les paquets de binding (`zcrud_riverpod`/`zcrud_get`/`zcrud_provider`),
  qui injectent le cycle de vie sans que le cœur en dépende.

## Ce que `ZcrudScope` injecte {#zcrud-scope}

`ZcrudScope` se pose une fois, au-dessus de `MaterialApp`. Il porte ce que l'application
fournit au paquet : droits, libellés, thème, registres de champs et ports de rendu.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

// Hors de `build` : le scope compare ce qu'il porte par identité.
final ZcrudLabels mesLibelles =
    ZcrudLabels(<String, String>{'save': 'Publier'});

Widget monAttente(BuildContext context, ZLoadingIndicatorSize size) =>
    switch (size) {
      ZLoadingIndicatorSize.page => const LinearProgressIndicator(),
      ZLoadingIndicatorSize.inline =>
        const CircularProgressIndicator(strokeWidth: 2),
    };

Widget monApplication({required ZAcl acl, required Widget accueil}) =>
    ZcrudScope(
      acl: acl,
      labels: mesLibelles,
      loadingIndicatorBuilder: monAttente,
      child: MaterialApp(
        supportedLocales: const <Locale>[Locale('fr'), Locale('en')],
        localizationsDelegates: const <LocalizationsDelegate<dynamic>>[
          ZcrudLocalizationsDelegate(),
          ...GlobalMaterialLocalizations.delegates,
        ],
        home: accueil,
      ),
    );
```

| Point | Ce qu'il faut savoir |
|---|---|
| **Droits** | Sans `acl`, tout est refusé (`ZDenyAllAcl`) : aucun geste soumis à un droit n'apparaît. `const ZAllowAllAcl()` ouvre tout, pour un prototype. Un geste propre à l'application se nomme `ZActionKey('monGeste')` ; seule une ACL qui implémente `ZKeyedAcl` peut l'accorder. |
| **Surcharge par écran** | `ZcrudScope.derive(context, acl: …, child: …)` ne change que ce qu'il nomme. Un `ZcrudScope(…)` imbriqué ne reprend **rien** de celui du dessus, droits compris. |
| **Binding** | `ZcrudRiverpodScope`, `ZcrudGetScope` et `ZcrudProviderScope` reprennent le scope ambiant **sauf son ACL** : la leur le remplace, et elle refuse tout si vous ne la passez pas. |
| **Routes poussées** | `showDialog`, `showModalBottomSheet` et `showMenu` transmettent le scope de l'écran appelant. Un `Navigator.push` ne voit que celui posé au-dessus du `Navigator` : pour lui transmettre celui de l'écran, enveloppez la page poussée par `InheritedTheme.capture(from: context, to: navigator.context).wrap(…)`. |
| **Libellés** | `labels` d'abord, puis la langue de l'application, puis l'anglais. `ZcrudLocalizationsDelegate` livre l'anglais et le français ; sans lui, les textes du paquet sont en anglais. `label(context, 'save')` applique la même règle dans vos widgets. |
| **Material** | Le paquet se dessine avec `material_ui`, et toute l'application doit l'employer : sous le `MaterialApp` du SDK Flutter, ses widgets ne trouvent ni thème ni textes. Même règle pour `GlobalMaterialLocalizations` : avec celui de `flutter_localizations`, toute langue autre que l'anglais lève une erreur à l'affichage. |
| **Attente** | `loadingIndicatorBuilder` dessine les attentes du paquet : chargement d'une liste (`page`), envoi d'un formulaire ou d'un fichier (`inline`, dans une petite boîte carrée). Sans lui, un `CircularProgressIndicator`. |

## L'état du formulaire et l'enregistrement {#etat-du-formulaire}

Un champ peut **afficher** une saisie que le formulaire ne contient pas encore : une
étiquette tapée et pas ajoutée, une latitude sans longitude, un texte riche en cours de
frappe. `ZFormController` la compte à part, pour que ni la fermeture ni l'enregistrement
ne la perdent.

| Membre | Effet |
|---|---|
| `hasUnsavedChanges` | `true` quand une valeur écrite a changé **ou** qu'une saisie attend. C'est le canal à écouter avant de fermer. |
| `isDirty` | `true` quand une valeur écrite a changé. Il ne voit pas les saisies en attente. |
| `hasPendingInput`, `pendingInputNames`, `isInputPending(nom)` | Les saisies en attente, et les champs qui les portent. |
| `commitPendingInputs()` | Écrit celles qui peuvent l'être, et rend `false` s'il en reste une impossible à écrire. À appeler avant de lire `values` ou de valider. `ZStepperEdition`, au changement d'étape, et le repli d'une section le font déjà. |
| `pendingInputErrors` | Le message de chaque champ dont la saisie ne peut pas être écrite. |
| `revealErrors()` | Affiche les messages de tout le formulaire, ceux des champs jamais touchés compris. |
| `snapshot()` | Fige ce qui part : `values`, et `removedFiles`, les fichiers retirés d'un champ, à effacer du stockage. |
| `markPristine(saved: …)` | Tient l'instantané pour enregistré : ce que l'utilisateur a changé pendant l'envoi reste à enregistrer. Sans argument, tout l'état courant est tenu pour enregistré. |
| `reseed(valeurs)` | Charge des valeurs venues d'ailleurs et en fait la nouvelle référence. **Tout** le formulaire redevient non modifié, même si la map ne porte qu'un champ. |
| `reset()` | Revient à la référence et abandonne les saisies en attente. |
| `normalizeValue(nom, valeur)` | Remplace une valeur par la même, écrite autrement (un Markdown converti en Delta), sans compter de modification. |

```dart
import 'package:zcrud_core/zcrud_core.dart';

Future<void> enregistrer(
  ZFormController controller,
  Future<void> Function(Map<String, Object?> valeurs) envoyer,
) async {
  if (!controller.commitPendingInputs()) {
    controller.revealErrors();
    return;
  }
  final ZFormSnapshot envoi = controller.snapshot();
  await envoyer(envoi.values);
  controller.markPristine(saved: envoi);
}
```

**Ce qui ne peut pas s'écrire arrête l'enregistrement.** Un nombre illisible (« 1.2.3 ») ou
une coordonnée incomplète garde son texte à l'écran, avec un message sous le champ : dès la
sortie du champ pour un nombre, à la première tentative d'enregistrement pour les autres. Dans
un formulaire à étapes, « Suivant » et « Terminer » s'arrêtent de la même façon, et une section
ne se replie pas. Ce refus montre aussi les autres erreurs du formulaire ou de l'étape, même
dans un champ jamais touché.
Corriger ou effacer le texte libère le formulaire. « Précédent » reste libre et abandonne
cette saisie, comme une condition qui masque son champ. Un champ qui change seulement de
place (une section paraît au-dessus de lui, la colonne devient une grille) garde son texte.

`ZEditionSubmitController` et son bouton `ZSubmitButton` suivent cette séquence, avec la
validation en plus : un formulaire invalide révèle ses erreurs sans appeler `onSubmit`. Si
le serveur renvoie des valeurs, écrivez-les dans `onSubmit` par `reseed`, jamais par
`setValue` : une valeur posée par `setValue` pendant l'envoi compte comme une modification
de l'utilisateur.

**Avant de fermer.** `ZDiscardGuard(controller: …, onConfirmDiscard: …, child: …)` retient
la sortie tant que `hasUnsavedChanges` vaut `true` et appelle votre confirmation ; sans
`onConfirmDiscard`, il laisse sortir. [zcrud_ui_kit](zcrud_ui_kit.md) fournit la même
garde avec son dialogue, `ZDiscardChangesGuard(isDirty: controller.hasUnsavedChanges, …)` :
donnez-lui vos textes, ceux par défaut sont en anglais.

**Dans votre propre champ.** Un widget servi par `ZWidgetRegistry` qui appelle
`ctx.onChanged` à chaque frappe n'a rien à signaler. S'il attend avant d'écrire, il passe
un `ZPendingInput` à `ctx.setPendingInput`, et le retire **après** avoir écrit :

```dart
import 'package:flutter/foundation.dart';
import 'package:zcrud_core/zcrud_core.dart';

void surFrappe(
  ZFieldWidgetContext ctx, {
  required VoidCallback valider,
  required VoidCallback abandonner,
}) =>
    ctx.setPendingInput
        ?.call(ZPendingInput(commit: valider, discard: abandonner));

void ecrire(ZFieldWidgetContext ctx, Object? valeur) {
  ctx.onChanged(valeur); // la valeur d'abord…
  ctx.setPendingInput?.call(null); // …le signal ensuite
}
```

`discard` remontre la valeur du formulaire, lue par `ctx.liveValue`, même si le champ a le
focus : gardé, le texte ne serait pas celui qui part.

Une saisie que votre champ ne sait pas écrire se déclare par
`ZPendingInput.invalid('Heure incomplète')` : elle retient la fermeture et l'enregistrement,
et le formulaire affiche ce message sous le champ. Un champ retiré de l'écran perd son signal
d'office ; s'il doit écrire depuis `dispose`, il passe par `zRunOutsideBuild`.

## La liste {#liste}

`ZListController` interroge un `ZRepository` et publie un état ; `DynamicList` dessine cet
état.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

Widget listeDe<T extends ZEntity>(
  ZListController<T> controller,
  List<ZFieldSpec> fields,
) =>
    ValueListenableBuilder<ZListViewState>(
      valueListenable: controller.state,
      builder: (context, state, _) => DynamicList<T>(
        fields: fields,
        state: state,
        sorts: controller.sorts,
        onSortChanged: controller.setSort,
        queryKey: controller.displayedRequest,
      ),
    );
```

| Sujet | Comportement |
|---|---|
| **Mise en page** | `ZListDataGridLayout`, le défaut, demande un renderer : celui de [zcrud_list](zcrud_list.md), par `ZcrudScope(listRenderer: …)` ou `DynamicList(renderer: …)`. `ZListBuilderLayout`, `ZListGridLayout` et `ZListCustomLayout` sont dessinées par le cœur. |
| **Tri** | `DynamicList` ne trie pas : il montre les lignes dans l'ordre reçu et remonte la demande par `onSortChanged`, depuis les en-têtes de la grille. Le contrôleur la transmet à la source, ou trie lui-même s'il lit en mémoire. Une base documentaire écarte les éléments qui n'ont pas le champ trié ; le tri en mémoire les garde. |
| **Recherche** | `setSearch` compare la valeur **stockée** des champs `searchable`, sans tenir compte de la casse ni des accents : un choix se trouve par sa clé, pas par son libellé. Pour chercher ce que la liste affiche, déclarez `searchSubject: ZSearchSubject.displayedText` et `displayText: zListDisplayText(fields, formatting: zListFormatOf(context))`. |
| **Pages** | `pageSize` lit par pages. `loadMore()` ajoute la suivante, et ne fait rien s'il n'y en a plus. **Rien ne l'appelle à votre place** : c'est à l'écran de le faire, ou à la grille par `ZSfDataGridRenderer(onLoadMore: controller.loadMore)`. |
| **Relecture** | Les lignes affichées restent à l'écran pendant une relecture, que `refreshing` signale. `ZListLoading` ne revient qu'après une erreur. Un dépôt, un `toRow` ou un `itemFilter` qui lève donne `ZListError`. |
| **Lecture en mémoire** | `ZListPaginationMode.inMemory`, `itemFilter` et `baseFilterGroups` lisent le jeu **entier** avant de filtrer et de paginer. Une recherche aussi, quand elle porte sur le texte affiché ou que le dépôt la délègue (`ZDelegatesSearch`), ce que font ceux de `zcrud_firestore`. |
| **Écritures faites ailleurs** | `watchMutations: true` relit la liste quand le dépôt signale une écriture. Un listing servi par pages n'écoute alors que la première ; `mutationScope: ZListMutationScope.collection` écoute tout, au prix d'une lecture de la collection entière. Sans écoute, la liste ne se relit que sur une nouvelle demande ou sur `refresh()`. |

**Les colonnes** viennent du schéma. Dix-huit types en ont une d'office : textes, nombres,
booléen, dates, choix, étiquettes, pays, téléphone, note, curseur et couleur. Les autres —
dont `relation` — et l'identifiant sont omis **sans message**. `ZColumnPolicy`, passée par
`columnPolicy`, corrige ce choix : `forceInclude` ajoute, `forceExclude` retire, et
`overrides` règle une colonne (en-tête, largeur, clé de tri, devise lue dans la ligne par
`ZCurrencyFormat`, texte calculé sur la ligne entière par `formatWithRow`).

**Une cellule** montre le libellé d'un choix, « Oui » ou « Non » pour un booléen, et passe
les nombres et les dates par les ports du scope (`numberDisplayFormatter`,
`dateDisplayFormatter`) ; sans port, le nombre brut et la date ISO. Elle ne connaît que les
`choices` déclarés sur le champ : pour des options calculées ou servies par un registre,
fournissez le texte par `formatWithRow`, sinon la cellule affiche « Option indisponible ».

La recette [Afficher une liste avec recherche, tri et pagination](../guides/cookbook.md#liste-recherche-tri)
montre l'écran entier.

## Le contrat d'un dépôt {#contrat-de-depot}

Chaque méthode de `ZRepository<T>` rend un `Either<ZFailure, T>` ; `watchAll` et `watch`
rendent un flux nu ([AD-11](../concepts/invariants.md#ad-11)). Un code qui ne fait que lire
déclare `ZReadOnlyRepository<T>` : écrire n'y compile pas.

**La première émission de chaque abonnement est l'état courant**, liste vide comprise ;
chaque émission suivante signale une écriture. Si l'état courant est inconnu, le flux émet
une erreur : il ne se tait jamais. Un flux muet à l'abonnement laisse sur son chargement
l'écran qui le dessine, et `ZListController`, qui prend la première émission pour ce qu'il
vient de lire, peut manquer la première écriture.

```dart
import 'package:zcrud_core/domain.dart';

Stream<List<T>> observer<T extends ZEntity>(
  List<T> Function() etatCourant,
  Stream<void> ecritures,
) =>
    Stream<List<T>>.multi((abonne) {
      abonne.add(etatCourant()); // l'état courant, pour cet abonné
      final suite = ecritures.listen((_) => abonne.add(etatCourant()));
      abonne.onCancel = suite.cancel;
    });
```

Deux points surprennent :

- `watchAll` et `getById` ne voient jamais la corbeille. Elle se lit par `watch`, `getAll`
  ou `count`, avec `ZDataRequest(deletedScope: ZDeletedScope.deletedOnly)`.
- `save(item, collectionId: …)` **change l'emplacement d'écriture**. Ce n'est pas le
  `collectionId` de `ZAcl.can` : y passer une clé de droits écrit les données ailleurs,
  sans erreur.

## Le thème et la couleur {#theme-couleur}

`ZcrudTheme` porte les jetons visuels du paquet. `ZcrudTheme.of(context)` rend le premier
trouvé, **sans fusion** : celui du `ZcrudScope`, puis l'extension du `ThemeData` de
`material_ui`, puis un repli dérivé du `ColorScheme`. Un `ZcrudTheme(…)` posé pour un seul
jeton remplace donc tous ceux de l'application ; pour n'en changer que quelques-uns, partez
de `ZcrudTheme.of(context).copyWith(…)`. Par défaut, le cœur ne peint aucune couleur de
référence : `referenceProfile: ZReferenceProfile.legacy` les active.
[zcrud_themes](zcrud_themes.md) fournit des thèmes prêts.

Le cœur porte aussi les **primitives de couleur** partagées par tous les satellites. Elles
vivent ici parce qu'un calculateur de contraste est unique par construction : deux copies
finissent toujours par diverger, et le cœur est le seul paquet dont tous dépendent
([AD-1](../concepts/invariants.md#ad-1)). `zcrud_study` les ré-exporte **sous les mêmes
noms**.

### Une teinte lisible sur la surface courante

`zReadableTintOn(base, surface:, minContrast:)` rend une teinte dérivée de
`base`, garantie à au moins `minContrast` contre `surface` — pour une couleur
d'entrée **arbitraire** (choisie par un utilisateur, déclarée par un hôte), en
clair comme en sombre.

- Si `base` satisfait **déjà** le plancher, elle est rendue **inchangée** : le
  choix de l'utilisateur n'est jamais réécrit sans nécessité.
- Sinon, la teinte est déplacée du plus petit écart suffisant, en **luminance
  linéaire** et non en clarté HSL : la chromaticité est préservée à
  l'assombrissement, une couleur achromatique le reste, et un quasi-blanc
  s'assombrit en gris — trois résultats hors de portée d'un ajustement HSL.
- La chaîne est **totale** ([AD-10](../concepts/invariants.md#ad-10)) : elle ne
  lève jamais et ne rend jamais `null`. Si aucune luminance n'atteint le
  plancher, la meilleure des deux extrémités est rendue.
- L'alpha de `base` est préservé ; la mesure porte sur l'opaque.

Deux planchers sont fournis, et le choix n'est pas cosmétique :

| Constante | Valeur | S'applique à |
|---|---|---|
| `kZNonTextMinContrast` | **3,0:1** (WCAG 2.2 §1.4.11) | bande d'accent, liseré, pastille, glyphe — tout objet graphique. C'est le **défaut**. |
| `kZTextMinContrast` | **4,5:1** (WCAG 2.2 §1.4.3 AA) | tout ce qui porte du texte au corps courant. |

`zRelativeLuminance` et `zContrastRatio` sont exposés pour mesurer soi-même, et
`zCompositeOver(foreground, background)` compose un aplat semi-transparent en la
couleur opaque réellement peinte.

### Sur quelle surface la mesure porte-t-elle ?

**Un rapport de contraste n'existe pas dans l'absolu : il n'existe que
relativement à une surface.** `zReadableTintOn` ne devine aucune surface — elle
mesure **exclusivement** contre celle passée en `surface`, ramenée à son opaque.

Cette précision est la règle qu'un appelant doit connaître, parce que deux
chiffres différents circulent pour la **même** couleur, et que **tous deux sont
exacts** :

| Teinte | Surface de mesure | Contraste |
|---|---|---|
| `#FF9800` | blanc pur (`#FFFFFF`) | **2,155** |
| `#FF9800` | `surface` Material 3 clair (`#FEF7FF`) | **2,049** |

Les tables de référence de la bibliothèque sont exprimées sur **blanc pur**,
borne haute du cas clair. La surface réelle d'un thème clair n'étant jamais
blanche, le contraste obtenu à l'écran est légèrement **plus faible** que le
chiffre de référence — sans conséquence sur la garantie rendue, qui porte
toujours sur la surface **réellement passée**.

Corollaire : passez la surface **réellement peinte** — composée par
`zCompositeOver` si elle est semi-transparente — et jamais un blanc supposé.

### La teinte par type de champ {#teinte-de-champ}

Un formulaire peut colorer ses champs **par type** : bordure de focus, libellé flottant,
glyphes d'ornement et pastille de fond prennent la même teinte, celle du type du champ.
La chaîne est **strictement opt-in** — sans résolveur injecté, la décoration est celle
d'un formulaire non teinté, au pixel près.

Le canal est le résolveur de dégradé du scope (`ZcrudScope.gradientResolver`), interrogé
sous deux familles de clés :

| Clé | Construite par | Ce qu'elle colore |
|---|---|---|
| `zcrud.fieldType.<type>` | `zFieldTypeTintKey(EditionFieldType)` | la teinte du champ : bordure de focus, libellé flottant, ornements `leading`/`prefix`/`suffix` en icône, pastille |
| `zcrud.fieldAccent.<nom>` | `zFieldAccentKey(String)` | l'accent d'un champ **nommé** (voir ci-dessous) |

Un résolveur répond aux clés qu'il connaît et rend `null` pour les autres. `null` est une
valeur fonctionnelle — « aucune teinte ici » — et rien n'est peint.

**Aucune couleur servie n'est peinte telle quelle.** Elle passe par `zReadableTintOn`,
mesurée contre la surface du champ (`ZcrudTheme.fieldFillColor`, à défaut
`ColorScheme.surfaceContainerHighest`) au plancher non-texte `kZNonTextMinContrast`, en
clair comme en sombre. Une teinte trop pâle pour son fond est donc corrigée avant
d'atteindre l'écran, sans que l'appelant ait à s'en occuper.

Trois fonctions publiques exposent cette chaîne à qui compose un rendu lui-même :

| Fonction | Ce qu'elle rend |
|---|---|
| `zResolveFieldTint(context, field)` | la teinte du **type** de `field`, normalisée — `null` si rien n'est servi. |
| `zResolveFieldAccent(context, field)` | la couleur d'accent : la clé **par champ** d'abord, à défaut la teinte de type. |
| `zResolveTintedAdornment(context, adornment, field:, valueOf:)` | un `ZTintedAdornment` (`tint` + `child`) : la teinte normalisée et l'ornement prêt à poser, glyphe teinté et pastille comprise. |

`zResolveTintedAdornment` est le point d'entrée des **présentateurs riches** — une tuile
de sélection, une carte — qui composent leur propre en-tête au lieu de passer par la
décoration native. Il leur évite de dupliquer la résolution de clé d'icône, la
normalisation de contraste et la gouvernance des jetons. Ce qui leur reste : poser le
widget, choisir leurs surfaces, et ne **pas** re-teinter le `child` rendu — il porte déjà
sa couleur.

La **pastille** — l'aplat arrondi peint sous un glyphe d'ornement décoratif — se déclare
par trois jetons : `adornmentIconBackgroundAlpha` (l'opacité, seul jeton déclencheur),
`adornmentIconBackgroundRadius` et `adornmentIconSize`. Sans l'alpha, aucun conteneur
n'est ajouté à l'arbre ; sans teinte résolue non plus, car le fond d'une pastille n'a pas
d'autre source de couleur qu'elle, et le paquet n'en invente aucune. Un ornement
**interactif** (`ZFieldAdornment.onTap`) n'est jamais pastillé : il garde sa cible de
48 dp et son affordance de bouton.

Deux limites à connaître. Le rendu `bare` — celui d'un champ en carte large, dont le décor
appartient à la carte — ne teinte rien. Et `ZFieldTintPresets.classic` est une **table de
données copiable**, une teinte par grande famille de champ : le paquet ne la lit jamais.
Elle sert de point de départ à recopier ou référencer dans votre propre résolveur, pas de
défaut actif.

### L'accent supérieur d'un champ {#accent-de-champ}

Un champ peut porter une fine barre colorée à son sommet, dans la même grammaire que le
filet supérieur d'une section (`ZEditionSectionStyle.topAccent`). Elle est gouvernée par
un **double opt-in**, et aucun des deux termes ne peint seul :

1. `ZcrudTheme.accentBarHeight` fixe sa hauteur — `null` ou valeur ≤ 0 : aucune barre ;
2. une couleur doit se résoudre pour le champ via `zResolveFieldAccent` — sinon, aucune
   barre non plus.

La barre est purement décorative : elle n'ajoute ni ne réduit aucune cible tactile, et
s'étend sur toute la largeur, à l'identique dans les deux sens de lecture.

**`accentBarHeight` est un jeton partagé** : les chromes de carte de `zcrud_study` et de
`zcrud_flashcard` le lisent aussi. Le poser pour vos cartes alors qu'un résolveur de
teinte de type est en place fera donc apparaître la barre **sur vos champs** — l'effet
conjoint de deux déclarations, chacune correcte prise seule. Si ce n'est pas l'effet
voulu, retirez l'une des deux.

La réciproque est le piège le plus coûteux : **sans hauteur déclarée, un résolveur
parfaitement correct ne peint rien**. Le liseré de la carte de révision de
`zcrud_flashcard` est monté sous la même condition — à ceci près qu'il accepte aussi une
hauteur par carte (`accentHeight`), qui prime ce jeton global.

### Toutes les familles de clés de dégradé {#familles-de-cles}

Les deux familles ci-dessus ne sont pas les seules à parvenir à
`ZcrudScope.gradientResolver`. Un résolveur ne sert que les clés qu'il reconnaît : voici
l'inventaire de ce que le socle lui soumet, cœur et satellites confondus.

| Famille de clé | Construite par | Qui la soumet |
|---|---|---|
| `zcrud.fieldType.<type>` | `zFieldTypeTintKey(EditionFieldType)` | la décoration d'un champ (ci-dessus) |
| `zcrud.fieldAccent.<nom du champ>` | `zFieldAccentKey(String)` | l'accent supérieur d'un champ nommé (ci-dessus) |
| `zcrud.signature.<identité>` | `zSignatureKey(String)` | tout ce qui se colore par **identité libre** : en-tête de section d'un formulaire ou d'une page d'étude, carte et barre de progression de dossier, app-bar et bouton flottant d'une page, puce d'identité, résumé de session |
| `flashcard.type.<type de carte>` | `kZFlashcardTypeGradientKeyPrefix` (`zcrud_study`) et `kZFlashcardReviewTypeGradientKeyPrefix` (`zcrud_flashcard`), même valeur | la bande d'accent de la carte de flashcard par défaut **et** le liseré de la carte de révision |
| le **nom nu** d'un type de carte (`openQuestion`…) | — | la carte de révision, quand la clé préfixée reste sans réponse |
| la clé que **vous** passez | — | les paramètres `gradientKey` de l'app-bar, du bouton flottant, de la carte de dossier et du chrome Markdown — ce dernier valant le **nom du champ** quand vous ne le déclarez pas |

`zcrud.signature.*` est la seule famille à porter une **valeur de référence** : quand
aucun résolveur ne répond, elle retombe sur `ZcrudTheme.signaturePalette`, puis sur la
palette auditée du socle — cette dernière uniquement sous le profil de référence `legacy`
(`ZcrudTheme.referenceProfile`, neutre par défaut). Les clés de champ n'ont **aucun
repli** : sans résolveur, rien n'est peint. Les clés de type de carte se replient dans leur
satellite : le jeton `ZcrudTheme.flashcardTypeGradients`, puis, pour la carte de liste de
`zcrud_study`, sa propre table de référence.

La recette [Teinter les cartes de flashcard par type](../guides/cookbook.md#degrade-flashcard-type)
montre un résolveur complet, du `ZcrudScope` jusqu'à la bande peinte.

### `ZColorCycle` — le signal « tâche en cours »

`ZColorCycle` fait parcourir une palette en boucle et confie la teinte courante
à un `builder`. C'est une primitive de présentation **sans domaine** : elle ne
connaît ni le chat, ni les flashcards, ni la carte mentale, si bien que le même
signal sert partout où quelque chose se génère.

`palette` et `period` sont **requis, par principe** : le cœur n'invente ni
couleur ni tempo. Les deux appartiennent à la table de référence du
module appelant, elle-même remplaçable par jeton et par paramètre.
`ZColorCycle.busy(context, builder: …)` les lit dans le thème (`busyPalette`,
`busyCycleInterval`) ; sans palette déclarée ni profil `legacy`, il rend une seule
teinte fixe, `ColorScheme.primary`.

| Paramètre | Rôle et défaut |
|---|---|
| `palette` | Les teintes parcourues, en boucle. Vide ⇒ `idle` (ou `null`). Une seule teinte ⇒ teinte fixe, aucun contrôleur. |
| `period` | Durée d'un **tour complet** — jamais d'un segment : une palette courte défile au même rythme d'ensemble qu'une longue au lieu de clignoter. Durée nulle ou négative ⇒ animation désactivée, sans rien casser. |
| `active` | `false` rend `idle` **sans créer le moindre contrôleur** ; repasser à `false` libère celui qui tournait. |
| `idle` | Teinte rendue hors cycle. `null` ⇒ couleur ambiante. |
| `surface` | Non nulle, chaque teinte rendue — celles de `palette` **comme** `idle` — passe par `zReadableTintOn` avant d'atteindre le `builder`. `null` rend les teintes inchangées. |
| `minContrast` | Plancher appliqué quand `surface` est fournie (défaut `kZNonTextMinContrast`). |
| `child` | Sous-arbre **stable** transmis tel quel au `builder` — ce qui ne dépend pas de la teinte n'est pas reconstruit à chaque frame. |

Sous `MediaQuery.disableAnimations`, **aucun `AnimationController` n'est créé**
— pas même un contrôleur de durée nulle qui continuerait de battre — et le
`builder` reçoit la **première teinte de la palette**, fixe. Un état qui
disparaîtrait quand on réduit les animations serait un défaut d'accessibilité,
pas une simplification.

Ce que la primitive **ne fait pas** : annoncer l'état. Une couleur qui bouge
n'est lisible ni au lecteur d'écran, ni pour qui ne distingue pas les teintes :
le canal textuel reste à la charge de l'appelant
([AD-13](../concepts/invariants.md#ad-13)). La fonction pure `zColorCycleAt`
donne la teinte à un avancement donné, sans jamais lever.

## CRUD inline d'une entité liée : trois gestes, trois droits {#relation-crud}

Depuis un sélecteur de champ `relation`, un utilisateur peut **créer**,
**modifier** ou **copier** l'entité liée sans quitter le formulaire ; l'option
résultante est **auto-sélectionnée**. Le cœur ne connaît ni formulaire
d'édition, ni repository : il rend les affordances et appelle le port
`ZRelationCrudHandler`, que l'application ou un binding implémente et enregistre
dans un `ZRelationCrudRegistry`, injecté par
`ZcrudScope(relationCrudRegistry: …)` et résolu par `ZRelationConfig.crudKey`.
Sans clé, sans registre ou sans handler : **aucun** bouton — le rendu est celui
d'une sélection ordinaire.

Chaque opération rend un `Future<ZFieldChoice?>` : l'option à sélectionner, ou
`null` si l'utilisateur annule ou si l'opération échoue. Un `Future` en erreur
est capté défensivement — aucune écriture, aucun crash
([AD-10](../concepts/invariants.md#ad-10)).

**Les trois gestes se gouvernent séparément.** `canCreate`, `canEdit` et
`canCopy` valent `true` par défaut : un handler qui ne les redéfinit pas ouvre
les trois boutons. Redéfinissez-les pour en fermer : un utilisateur peut avoir
le droit de *modifier* sans avoir celui de *créer*.

| Point du contrat | Ce qu'un appelant doit savoir |
|---|---|
| **Frontière ACL** | Les trois booléens sont **calculés par l'implémentation du port**, seule à connaître les permissions de l'application ; le socle ne fait que les lire ([AD-16](../concepts/invariants.md#ad-16)). |
| **Absent, pas inerte** | Un geste refusé n'est **pas rendu** : ni bouton, ni icône, ni action sémantique. Un bouton laissé en place qui ne fait rien est pire qu'un bouton absent — l'usager clique, rien ne se passe, et rien ne lui dit pourquoi. |
| **Repli fermant** | Le socle ne lit jamais `canCreate`/`canEdit`/`canCopy` en direct : il passe par `ZRelationCrudOffer` (`offersCreate`/`offersEdit`/`offersCopy`/`offersAnyGesture`), qui capte un getter qui **lève** et **ferme** le geste. Retomber sur `true` transformerait un incident d'ACL en autorisation silencieuse. |
| **Getters, pas méthodes** | Le droit se décide au grain du couple utilisateur × ressource liée, et un handler est résolu **par ressource**. La valeur est lue une fois à la construction du rendu — aucun code d'ACL n'entre dans le chemin de défilement de la liste d'options ([AD-2](../concepts/invariants.md#ad-2)). |
| **Non réactif** | Les droits d'un utilisateur ne changent pas pendant qu'un sélecteur est ouvert : aucun abonnement, aucune invalidation. |

`copy` **crée** une entité : une ACL qui refuse la création refuse en général
aussi la copie. Les deux restent néanmoins distincts — le socle n'en déduit
rien, il lit ce que l'hôte déclare.

Cette gouvernance vaut à l'identique pour le rendu natif du cœur et pour tout
présentateur riche enrôlé via `ZcrudScope.selectPresenter`, dont
[zcrud_select](zcrud_select.md).

## Le formulaire groupé : sections, ordre et en-têtes {#formulaire-groupe}

`DynamicEdition` dispose de deux voies de rendu. La voie **plate** aligne les champs les
uns sous les autres, dans l'ordre de `fields`, et pose le titre d'une section à chaque
changement de section. La voie **groupée** y ajoute la grille, l'habillage et le repli ;
elle s'active dès qu'une mise en page responsive est déclarée (`layout`) ou qu'une des
`sections` est `collapsible`, porte une `icon` ou un `style`.

**Le titre identifie la section.** Donnez-en un différent à chacune : dans la voie
groupée, deux sections de même titre — deux titres vides compris — n'en font qu'une, et
les champs de la seconde ne sont pas rendus.

**L'ordre déclaré de `fields` fait loi.** Une section est émise à la position de son
**premier membre visible** ; les champs qui n'appartiennent à aucune section forment des
blocs intercalés, à leur place. Un champ indépendant peut donc suivre une section décorée
sans avoir à être enveloppé dans une section factice pour trouver sa place. À l'intérieur
d'une section, les membres suivent l'ordre de la déclaration de la section.

**Une section sans titre ni icône ne rend aucun en-tête** : ni chrome, ni rembourrage, ni
nœud sémantique. C'est la règle générale du paquet — rien de déclaré, rien d'ajouté à
l'arbre. Le corollaire mérite d'être connu : une section `collapsible` sans en-tête n'a
aucun déclencheur de repli, et **reste dépliée**.

**Une section repliée garde ses valeurs.** Ses champs quittent l'écran, pas le contrôleur.

**Deux champs empilés sont séparés de 12 dp.** `DynamicEdition(interFieldGap: …)` règle cet
écart pour un formulaire, `ZcrudTheme.fieldGap` pour toute l'application ; `0` le supprime.
Une grille (`layout`) a ses propres gouttières.

**`DynamicEdition(readOnly: true)` affiche une fiche de consultation** : chaque champ montre
sa valeur, et un champ vide disparaît, sauf s'il déclare `showIfNull: true`.

`ZEditionSection` porte deux canaux d'habillage, `null` par défaut l'un comme l'autre :
`icon`, le glyphe de préfixe rendu avant le titre, et `style`, un `ZEditionSectionStyle`.

Ce style est un objet `const` à dix propriétés, **toutes nullables** : une propriété non
déclarée conserve le rendu natif. `background`, `topAccent`, `radius`, `titleStyle`,
`headerPadding` et `iconColor` habillent l'en-tête ; `collapsedIcon` et `expandedIcon`
remplacent les chevrons d'une section repliable ; `startRailColor` et `startRailWidth`
tracent un **filet vertical côté début**, courant sur toute la hauteur des champs de la
section. Ce filet est directionnel : il passe de l'autre côté en écriture de droite à
gauche (invariant [AD-13](../concepts/invariants.md#ad-13)). Sans `startRailColor`, aucun
filet — l'épaisseur seule ne trace rien.

```dart
import 'package:material_ui/material_ui.dart';
import 'package:zcrud_core/zcrud_core.dart';

const section = ZEditionSection(
  title: 'Identité',
  fields: <String>['firstName', 'lastName'],
  icon: Icons.person_outline,
  style: ZEditionSectionStyle(
    topAccent: BorderSide(color: Color(0xFF667EEA), width: 2),
    startRailColor: Color(0xFF667EEA),
  ),
);
```

## La sous-liste : ordre, actions et aération {#sous-liste}

Un champ `subItems` rend un mini-CRUD imbriqué à partir d'un sous-schéma déclaré
(`ZSubListConfig.itemFields` — voir [ZFieldSpec](../concepts/zfieldspec.md#sous-schemas)).
Quatre familles de canaux gouvernent sa présentation : le geste d'ordre, les actions de
ligne, l'en-tête et l'aération verticale.

### Réordonner : une poignée, jamais des flèches

Quand l'ordre est éditable, chaque ligne porte une **poignée de glissement** (cible ≥ 48
dp, libellée) et la collection est rendue par le port `ZReorderRenderer` : celui injecté
par `ZcrudScope(reorderRenderer: …)`, sinon un **repli interne** qui ne demande aucune
injection. Contrairement au port de liste, l'absence d'injection ne lève pas — la capacité
reste fonctionnelle, seulement non spécialisée.

Le contrat du port impose une **voie non gestuelle** : chaque ligne expose des actions
sémantiques « déplacer avant » et « déplacer après », la première ligne sans « avant », la
dernière sans « après ». C'est l'équivalent accessible du glissement ; il n'existe aucun
bouton de déplacement en fin de ligne.

`ZSubListConfig.reorderable` est **tri-état** :

| Valeur | Effet |
|---|---|
| `null` (défaut) | L'ordre n'est éditable qu'en mode `inline`. Les modes `compact` et `tags` ne rendent aucun contrôle d'ordre. |
| `true` | L'ordre est éditable en `inline` **et** en `compact`. En `tags`, la déclaration n'a pas de sens — une puce n'a ni rangée ni poignée — et elle est signalée par une assertion de debug, jamais ignorée en silence. |
| `false` | Aucun réordonnancement, dans aucun mode, même avec un renderer injecté au scope. |

Conséquence de présentation à connaître : **le résumé tabulaire et l'ordre éditable
s'excluent**. Une `Table` fige ses lignes, aucun glissement n'y est possible ; quand
l'ordre est éditable, le mode `compact` rend donc une liste de lignes à poignée, ses
en-têtes de colonnes conservés par une réserve de tête. Si la compacité de la table compte
plus que le réordonnancement, `reorderable: false` la rétablit.

Un hôte qui fournit son propre conteneur de liste (`ZSubListSeams.listViewBuilder`) garde
la main : les lignes qui lui sont servies **n'emportent pas de poignée**, et il reçoit le
rappel `ZSubListViewData.onReorder` — `null` quand l'ordre n'est pas éditable. Le socle
n'ajoute aucun contrôle du seul fait qu'un conteneur est déclaré.

### Ce qui est montré, et ce qui est permis

Trois préférences gouvernent les actions de fin de ligne du mode `compact` :
`showViewAction`, `showEditAction` et `showDeleteAction`, toutes `true` par défaut.

Elles ne sont **pas** un canal de droits. Une action n'est rendue que si elle est
**permise** (`ZAcl`) **et** préférée : une préférence ne peut jamais faire apparaître un
geste que l'ACL refuse, seulement retirer un geste qu'elle autorise. L'action
« restaurer » d'une ligne en soft-delete échappe à `showDeleteAction` — sans elle, la ligne
serait un cul-de-sac.

L'ACL lue est celle du `ZcrudScope`, sauf si `ZSubListSeams.acl` en déclare une pour ce
champ. **Sans ACL, le mode `compact` n'offre aucun geste, pas même l'ajout** : c'est le refus
par défaut du scope. `ZSubListConfig.aclCollectionId` n'est que le nom de collection transmis
à `ZAcl.can`. Les modes `inline` et `tags` ne consultent pas l'ACL : pour les fermer,
déclarez le champ `readOnly`.

### L'en-tête

`ZSubListSeams.headerBuilder` reçoit une `ZSubListHeaderView` : le `field` conteneur, le
`itemCount` réellement agrégé (items en soft-delete exclus), le `addControl` natif
déjà filtré par l'ACL, et `onAdd` — le rappel qui ouvre le formulaire de création natif,
`null` quand la création n'est pas autorisée. C'est ce rappel qui permet d'**habiller**
l'ajout, et pas seulement de le positionner, sans renoncer à la machinerie native.

`headerBuilder` prime sur `captionBuilder` quand les deux sont déclarés.

### Six jetons pour l'aération verticale

L'espacement vertical **interne** d'une sous-liste se règle par six jetons de `ZcrudTheme`,
tous nullables et **inertes par défaut** : tant qu'aucun n'est posé, la géométrie est
exactement celle du rendu natif.

| Jeton | Ce qu'il règle | Valeur appliquée à défaut |
|---|---|---|
| `subListCaptionTopPadding` | réserve au-dessus du libellé du bloc, dans les trois modes | 8 |
| `subListHeaderTopPadding` | réserve au-dessus de la ligne d'en-têtes d'un résumé **non tabulaire** | 8 |
| `subListRowVerticalPadding` | de part et d'autre de chaque ligne (résumé non tabulaire, carte `inline`) | 4 |
| `subListCellVerticalPadding` | à l'intérieur d'une cellule du résumé **tabulaire** | 8 |
| `subListTableVerticalMargin` | au-dessus et au-dessous de la table de résumé | 4 |
| `subListBlockEndPadding` | fin de bloc, sous le contrôle d'ajout des modes `inline` et `tags` | 8 |

La recette la plus compacte pose les six à la fois. `derive` et `copyWith` gardent les
droits et les autres jetons de l'application :

```dart
import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart';

Widget compactSubLists(BuildContext context, {required Widget child}) =>
    ZcrudScope.derive(
      context,
      theme: ZcrudTheme.of(context).copyWith(
        subListCaptionTopPadding: 0,
        subListHeaderTopPadding: 0,
        subListRowVerticalPadding: 0,
        subListCellVerticalPadding: 2,
        subListTableVerticalMargin: 0,
        subListBlockEndPadding: 0,
      ),
      child: child,
    );
```

Deux autres jetons règlent l'horizontale des lignes hors table :
`subListRowHorizontalPadding` (16), la marge externe, qui compte aussi dans la largeur sous
laquelle la table s'empile, et `subListRowInnerPadding` (12), l'intérieur du cadre en mode
`compact`. Trois habillent la poignée : `subListDragHandleIcon`, `subListDragHandleSize` et
`subListDragHandleColor`.

Un poste **n'est délibérément pas réglable** : le jeu qui porte la cible tactile de 48 dp
d'une poignée de réordonnancement. C'est un plancher d'accessibilité
([AD-13](../concepts/invariants.md#ad-13)), et offrir de le régler reviendrait à offrir de
le casser. Sur une sous-liste réordonnable, c'est pourtant le poste dominant ;
l'échappatoire est `reorderable: false`, qui bascule sur le résumé tabulaire — plus compact
et plus réglable.

## Ce qu'un champ déclare {#champs-declares}

### Le clavier

`ZTextConfig.keyboardType` est une **chaîne neutre**, jamais un `TextInputType` — celui-ci
ferait entrer Flutter dans le domaine pur. La table de correspondance est **fermée** :

| Valeur | Clavier |
|---|---|
| `'text'` | alphabétique standard |
| `'multiline'` | multi-ligne (touche retour) |
| `'email'` | e-mail |
| `'url'` | URL |
| `'phone'` | téléphone |
| `'number'` | numérique signé |
| `'decimal'` | numérique signé, séparateur décimal |
| `'name'` | nom de personne |
| `'address'` | adresse postale |
| `'datetime'` | date et heure |
| `'none'` | aucun clavier logiciel |

`null` ou une chaîne hors table : le clavier est dérivé du rendu — multi-ligne pour un
champ multi-ligne, texte sinon — jamais une exception. Et un champ **rendu** multi-ligne
garde le clavier multi-ligne quelle que soit la déclaration : la touche retour lui est
nécessaire, la déclaration ne porte que sur les champs mono-ligne.

Un champ nombre choisit son clavier lui-même. La virgule tapée ou collée y vaut le point
décimal, sauf dans les langues où elle groupe les milliers, comme l'anglais ;
`zDecimalCommaFormatters(context)` donne la même règle à vos propres champs. Un champ
`integer` n'accepte que des chiffres : ni séparateur, ni signe.

### Une règle de texte pour tout un formulaire

`ZcrudScope(defaultTextConfig: …)` pose une `ZTextConfig` **par défaut**, appliquée à tout
champ `text`, `multiline` ou `password` qui ne déclare **aucune** config. La précédence est
simple et joue **en bloc** : une config déclarée par le champ l'emporte entièrement, sans
fusion membre à membre. C'est le canal qui évite de re-déclarer la même capitalisation ou
le même clavier champ par champ sur un formulaire entier.

`ZTextCapitalization` compte un mode `lowercase` en plus des trois modes conventionnels.
Comme les autres, la garantie est portée par un formateur de saisie : elle tient au collage
et au clavier physique, là où l'indice de clavier logiciel du système ne dit rien. Elle ne
touche ni une valeur préremplie, ni une valeur écrite par programme.
`ZTextConfig.textTransform` couvre le reste — une fonction pure et totale, appliquée
**après** la capitalisation, donc le dernier mot revient à l'hôte.

### Le formatage d'affichage des nombres

`ZNumberDisplayFormatter` est le port de **projection** d'un nombre, jumeau du port de
dates : injecté par `ZcrudScope(numberDisplayFormatter: …)`, consommé par la fiche de
lecture d'un champ numérique, par le résumé d'une sous-liste et par les cellules d'une
liste. Le cœur n'invente aucun format — un rendu localisé exige `intl`, dont il ne dépend
pas ([AD-1](../concepts/invariants.md#ad-1)). [zcrud_intl](zcrud_intl.md) fournit une
implémentation prête, `ZIntlNumberDisplayFormatter`.

Le repli est **défini et total** ([AD-10](../concepts/invariants.md#ad-10)) : la chaîne
brute, dans tous les chemins dégradés — aucun port injecté, valeur non numérique, port qui
rend `null` ou une chaîne vide, port qui lève. Le formatage n'est donc visible que pour qui
injecte le port. Les suffixes neutres de `ZNumberConfig` (pourcentage, symbole monétaire)
restent apposés **après** ce formatage : le port n'a pas à les connaître.

### Des bornes lues dans un autre champ

`ZNumberConfig.minValueKey` et `maxValueKey` nomment un autre champ dont la valeur fixe la
borne. Elle est lue **à la validation**, et le champ borné est **revalidé quand le champ
référencé change** — par un abonnement ciblé à sa tranche, jamais par un rebuild du
formulaire ([AD-2](../concepts/invariants.md#ad-2)). Une référence absente ou non numérique
est non bloquante, jamais une exception.

**Une date se borne autrement.** `ZDateConfig.firstDateKey` et `lastDateKey` sont lues à
l'**ouverture du sélecteur** : elles limitent les jours proposés, elles ne valident rien. Si
la date de début change ensuite, la date de fin déjà choisie reste acceptée. Pour refuser une
plage inversée, ajoutez `ZValidatorSpec.minKey('date_debut')` au champ de fin : ce validateur
compare aussi les dates ISO, et son message se règle par `errorText`.

### La lecture seule conditionnelle

`ZDerivation` porte cinq cibles : `value`, `options`, `visible`, `bounds` et `readOnly`.
La cinquième dérive la **lecture seule** d'un champ depuis la valeur d'autres champs.
Synchrone comme `visible`, elle se propage exactement comme le `readOnly` statique de la
spec — toutes familles comprises, champs servis par un registre inclus.

Une règle à retenir : **le statique prime**. Une dérivation qui rend `false`, ou qui lève,
laisse le `readOnly` déclaré sur la spec reprendre seul la main ; elle ne rend jamais
éditable un champ déclaré `readOnly: true`.

Les deux n'ont pas le même aspect. Un champ **déclaré** `readOnly` s'affiche en fiche de
lecture, libellé et valeur, au lieu d'une zone de saisie grisée ;
`ZcrudScope(readOnlyFieldsAsCards: false)` rétablit la zone grisée. Une lecture seule
**dérivée** verrouille le champ sans changer sa forme.

### L'œil du mot de passe, et l'ornement qui répond au tap

Un champ `password` éditable porte nativement une bascule **afficher/masquer** dans son
slot suffixe : cible ≥ 48 dp, sémantique à état, masqué à chaque montage. Elle prime sur un
ornement `suffix` en icône que le champ déclarerait — le geste de la famille n'est jamais
évincé par un décor. Un champ `password` en lecture seule n'en reçoit pas.

`ZFieldAdornment.onTap` rend un ornement **interactif**. `null` (le défaut) le laisse
purement décoratif ; non nul, la présentation l'enveloppe dans une cible accessible (≥ 48
dp, sémantique de bouton) et appelle la fonction au tap. C'est le seul membre de
`ZFieldAdornment` à porter une closure : il n'est donc pas émissible par le générateur, et
il est volontairement **exclu de l'égalité de valeur** — deux ornements ne diffèrent jamais
par l'identité d'une closure.

### La valeur par défaut, réellement appliquée

`ZFieldSpec.defaultValue` est amorcé par le moteur d'édition sur toute tranche que les
valeurs initiales n'ont **pas** fournie. Le discriminant est la **présence de la clé**,
jamais la valeur : une clé fournie à `null` **explicite** est autoritaire et n'est pas
remplacée par le défaut. Sont également préservées une tranche déjà saisie et une tranche
déjà écrite à une valeur non nulle.

L'amorçage écrit la tranche **et** la ligne de base : un défaut appliqué n'est pas une
modification, le champ reste vierge. Seuls les écouteurs de la tranche amorcée sont
notifiés, jamais un canal global ([AD-2](../concepts/invariants.md#ad-2)). Le point
d'entrée est `ZFormController.seedDefaultValue(name, value)`, idempotent.

## Types clés

| Type | Rôle |
|---|---|
| `ZFieldSpec` / `EditionFieldType` | Schéma déclaratif `const` d'un champ, source unique pour l'édition et la liste. |
| `ZFormController` | Contrôleur `ChangeNotifier` du formulaire — une `ValueListenable` par champ (invariant [AD-2](../concepts/invariants.md#ad-2)). |
| `ZFormSnapshot` / `ZPendingInput` | Ce qui part à l'enregistrement, et une saisie affichée mais pas encore écrite ([l'état du formulaire](#etat-du-formulaire)). |
| `ZEditionSubmitController` / `ZSubmitButton` | Validation, envoi et état de l'envoi, avec le bouton qui les montre. |
| `ZDiscardGuard` | Retient la fermeture d'un formulaire qui a quelque chose à perdre. |
| `DynamicEdition` / `DynamicList` | Formulaire et liste de référence, dispatchés par type de champ / mise en page. |
| `ZListController` / `ZColumnPolicy` | Requête, état et relecture d'une liste ; choix et réglage de ses colonnes ([la liste](#liste)). |
| `ZWidgetRegistry` / `ZFieldWidgetContext` | Branche le widget d'un type de champ, ou celui d'un `widgetKind` propre à l'application (`ZcrudScope(widgetRegistry: …)`). |
| `ZRelationCrudHandler` / `ZRelationCrudOffer` | Port du CRUD inline d'une entité liée, et la lecture **défensive et fermante** des trois droits (`offersCreate`/`offersEdit`/`offersCopy`). |
| `ZRepository<T>` / `ZReadOnlyRepository<T>` / `ZFailure` | Contrat repository backend-agnostique, sa moitié en lecture seule et la hiérarchie d'erreurs maison (invariant [AD-5](../concepts/invariants.md#ad-5)/[AD-11](../concepts/invariants.md#ad-11)). |
| `ZcrudScope` / `ZcrudTheme` | Injection zéro-dépendance (droits, libellés, thème, registres, ports de rendu) et jetons visuels thémés. |
| `ZAcl` / `ZKeyedAcl` | Port des droits, refusant par défaut ([AD-16](../concepts/invariants.md#ad-16)) ; la seconde décide aussi des gestes propres à l'application. |
| `ZLoadingIndicator` | L'indicateur d'attente de l'application, à poser aussi dans vos propres écrans. |
| `ZTextInput` / `showZChoiceSheet` | Champ de texte et feuille de choix au style du paquet, utilisables hors de tout formulaire. |
| `zReadableTintOn` / `ZColorCycle` | Teinte portée à un plancher de contraste **mesuré sur la surface passée**, et cycle de teintes « tâche en cours » (palette et tempo requis). |
| `zResolveFieldTint` / `zResolveFieldAccent` / `zResolveTintedAdornment` | Chaîne publique de la teinte par type de champ : teinte normalisée, couleur d'accent, ornement prêt à poser pour un présentateur riche. |
| `ZReorderRenderer` | Port neutre de rendu réordonnable — injecté par `ZcrudScope`, repli interne zéro-injection, voie non gestuelle garantie par le contrat. |
| `ZEditionSection` / `ZEditionSectionStyle` | Section visuelle d'un formulaire et son habillage déclaré (icône, filets, chevrons) — tout nullable, rendu natif à défaut. |
| `ZNumberDisplayFormatter` | Port neutre de formatage d'affichage d'un nombre, à repli total sur la chaîne brute. |
| `ZAudioPlaybackPort` | Port de lecture audio, consommé par [zcrud_note](zcrud_note.md) et [zcrud_study](zcrud_study.md) ; l'application fournit le moteur. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_core/README.md) — installation, démarrage rapide, API complète.
- [ZFieldSpec](../concepts/zfieldspec.md) — l'anatomie de la déclaration qui pilote tout ce qui précède.
- [Charte documentaire](../charte.md#jetons-de-theme) — la règle qui gouverne les jetons de thème.
- [Réactivité granulaire](../concepts/reactivite-granulaire.md) — AD-2 en pratique.
- [Artefacts de message déclarés](../concepts/artefacts-de-message.md) — un consommateur de `ZColorCycle` et `zReadableTintOn`.
- [Architecture hexagonale](../concepts/architecture-hexagonale.md) — couches et ports.
- [Offline-first](../concepts/offline-first.md) — AD-9 en pratique.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
