---
title: "Concept : artefacts de message déclarés"
description: Déclarer par message ce qu'une réponse a produit — clé opaque, lectures d'état, verbes ordonnés, teinte et occupation.
sidebar_position: 6
---

# Artefacts de message déclarés

Dans un usage **notebook**, une réponse n'est pas seulement du texte : elle a produit — ou
peut produire — une carte mentale, un jeu de flashcards, un résumé, une note. Ces
**artefacts** s'affichent sous le message : un glyphe par artefact, teinté quand le
contenu existe, avec un compte et un menu de verbes.

zcrud rend cette rangée à partir d'une **déclaration** : l'hôte dit *quoi* montrer et
*comment lire l'état* ; le socle rend, teinte, annonce, confirme. Il ne connaît aucun type
d'artefact.

## Deux façons de déclarer {#deux-voies}

| Vous montez | Vous déclarez | Qui exécute les verbes |
|---|---|---|
| une vue : `ZChatNotebookView` ou `ZChatConversationView` | des `ZChatArtifactSpec`, avec vos lectures d'état et vos rappels | vous, dans `onSelected` |
| l'écran assemblé `ZChatNotebookScreen` | un `ZChatArtifactRegistry`, et des `ZChatArtifactResolvers` qui traduisent ses jetons en icônes, libellés et couleurs | le contrôleur : il crée, régénère et supprime par vos ports de génération et de stockage, et transmet tout autre verbe à votre `actionExecutor` |

Le registre est une donnée pure, sans Flutter :

```dart
final ZChatArtifactRegistry registre = ZChatArtifactRegistry(
  <ZChatArtifactDeclaration>[
    ZChatArtifactDeclaration(
      key: 'mindmap',
      iconKey: 'mindmap',
      labelToken: 'mindmap',
      verbs: <ZChatArtifactVerb>[
        ZChatArtifactVerb.create(labelToken: 'create'),
        ZChatArtifactVerb.open(labelToken: 'open'),
        ZChatArtifactVerb.regenerate(labelToken: 'regenerate'),
        ZChatArtifactVerb.delete(labelToken: 'delete'),
      ],
    ),
  ],
);

final ZChatArtifactResolvers resolveurs = ZChatArtifactResolvers(
  icon: (cle) => mesIcones[cle],
  label: (jeton) => mesLibelles[jeton],
);
```

Le socle n'invente rien : un jeton d'icône non résolu donne un glyphe absent, un jeton de
libellé non résolu donne un libellé vide. Donnez donc un `labelToken` à l'artefact **et** à
chacun de ses verbes.

La suite décrit `ZChatArtifactSpec`. Un registre produit la même rangée ; ce qui change
avec lui est signalé au passage.

## Une clé opaque, jamais une identité {#cle-opaque}

`ZChatArtifactSpec.key` est un `String` que le socle **n'interprète pas**. La clé sert à
retrouver un accent dans la chaîne de teinte et à distinguer deux entrées dans l'arbre de
widgets (`ValueKey(spec.key)`). Avec un registre, elle nomme aussi l'artefact auprès de vos
ports de génération et de stockage.

C'est la même discipline que `ZChatCustomAction.verb` : les identités, le stockage et le
vocabulaire métier restent chez l'hôte. Une clé `classroom` peut parfaitement désigner
une entité stockée sous un tout autre nom.

```dart
ZChatArtifactSpec(
  key: 'mindmap',                       // opaque, choisie par l'hôte
  icon: Icons.map_outlined,
  label: l10n.mindmap,                  // DÉJÀ localisé par l'hôte
  presence: (m) => aUneCarte(m.id),
  count: (m) => compterNoeuds(m),        // null ⇒ aucune pastille
  busy: (m) => generationEnCours(m.id),
  actions: <ZChatArtifactAction>[
    ZChatArtifactAction.create(onSelected: creer),
    ZChatArtifactAction.open(onSelected: ouvrir),
    ZChatArtifactAction.regenerate(onSelected: regenerer),
    ZChatArtifactAction.delete(onSelected: supprimer),
  ],
)
```

`key`, `label` et `presence` sont les seuls champs requis. Sans `icon`, le `label` teinté
tient lieu de glyphe. Un artefact **sans aucun verbe** est un indicateur d'état, et c'est
une déclaration légitime.

## Trois lectures d'état, sur le message brut {#lectures-etat}

Les trois lectures reçoivent le `ZChatMessage` **tel que l'hôte le connaît**. Le socle
n'en dérive aucun modèle : un artefact peut donc vivre dans un champ, dans une collection
annexe ou dans une paire de messages, sans que le socle ait à le savoir.

| Lecture | Signature | Ce que le socle en fait |
|---|---|---|
| `presence` | `bool Function(ZChatMessage)` | décide si le glyphe est **teinté** et quels verbes sont visibles |
| `count` | `int? Function(ZChatMessage)` | pastille de compte ; `null` **et** toute valeur `<= 0` ⇒ aucune pastille |
| `busy` | `bool Function(ZChatMessage)` | anime **ce** glyphe pendant une génération |

Chaque lecture est appelée **dans un `try`** par le rendu. Une lecture qui lève retombe
sur un repli **fermant** (invariant [AD-10](invariants.md#ad-10)) : artefact traité comme
absent, compte nul, occupation fausse, verbe masqué — et l'échec est relayé à
`FlutterError`. Jamais l'inverse : un repli ouvrant offrirait un verbe destructeur sur un
état qu'on n'a pas pu lire.

Les méthodes publiques `isPresent`, `countOf`, `isBusy` et `visibleActions` exposent
exactement ces replis, et sont testables sans monter de widget.

Les lectures sont refaites quand la vue se reconstruit, pas avant. Si votre état change
**hors du message** — une génération en cours dans votre dépôt —, reconstruisez la vue, ou
passez par un registre : sa rangée écoute l'état de chaque artefact.

### Un artefact n'est rendu que s'il a quelque chose à dire

Une entrée n'apparaît que si l'artefact est **présent**, **occupé**, ou porte **au moins
un verbe visible**. Aucune affordance inerte n'est jamais rendue
([AD-4](invariants.md#ad-4)).

La rangée ne regarde ni le rôle du message, ni son avancement. `create` est visible dès que
l'artefact est absent : son glyphe apparaît donc aussi sous une question de l'utilisateur,
et sous une réponse en cours d'arrivée, que le socle représente par un message provisoire
sans contenu. Portez la condition dans le verbe :

```dart
ZChatArtifactAction(
  labelKey: kZChatLabelArtifactCreate,
  visible: (m, present) =>
      !present && m.role == ZChatRole.assistant && m.contentBlocks.isNotEmpty,
  onSelected: creer,
)
```

Avec un registre, le contrôleur l'écarte lui-même : il n'offre aucun verbe sur un message
d'utilisateur, ni sur une réponse qui n'est pas encore entrée dans le fil.

## Des verbes ordonnés, avec leurs conditions {#verbes}

`ZChatArtifactAction` porte un rappel, une condition de visibilité, un glyphe facultatif
et une teinte propre. Les verbes sont rendus **dans l'ordre déclaré** : le socle ne les
réordonne pas, parce qu'une application rend couramment « Régénérer » à une place
différente selon l'artefact.

| Constructeur | Visible quand | Destructeur |
|---|---|---|
| `ZChatArtifactAction.create` | l'artefact est **absent** | non |
| `ZChatArtifactAction.open` | l'artefact est **présent** | non |
| `ZChatArtifactAction.regenerate` | l'artefact est présent | non |
| `ZChatArtifactAction.edit` | l'artefact est présent | non |
| `ZChatArtifactAction.delete` | l'artefact est présent | **oui** |
| `ZChatArtifactAction(...)` | `visible` (`null` ⇒ toujours) | `destructive` au choix |

La condition reçoit `(message, present)` où `present` est le résultat **déjà résolu** de
`presence` : la même lecture n'est jamais réécrite deux fois. Les prédicats
`zChatArtifactWhenAbsent` et `zChatArtifactWhenPresent` sont publics et réutilisables.

Le libellé vient soit de `label` (texte **déjà localisé** par l'hôte, prioritaire), soit
de `labelKey`, résolu par les libellés injectés au `ZcrudScope` puis par la table de
repli du socle. Les cinq constructeurs nommés posent la clé correspondante : un hôte
obtient un menu libellé sans rien alimenter.

**Toucher le glyphe ouvre un menu**, même pour un seul verbe visible : rien ne part d'un
simple toucher. `activation` change ce choix quand **un seul** verbe est visible :

| `ZChatArtifactActivation` | Au toucher, avec un verbe unique |
|---|---|
| `menu` (défaut) | le menu s'ouvre |
| `direct` | le verbe s'exécute ; un verbe destructeur pose d'abord sa question |
| `confirm` | une question (`activationPrompt`), puis le verbe |

Dès que deux verbes sont visibles, le menu s'ouvre toujours.

### Présenter le menu {#menu}

Le menu par défaut est une grille de trois colonnes (`artifactMenuCrossAxisCount`, `1` pour
une colonne). Il s'ouvre vers le bas, ou vers le haut quand la place manque dans la liste
(`artifactMenuAnchor`).

Il ne peint **aucun fond** : ses libellés se posent sur ce qu'il recouvre. Fournissez
`artifactMenuBuilder` pour le rendre dans une surface de votre application. Le builder
reçoit les verbes visibles et `select`, qui garde la confirmation et la fermeture :

```dart
Widget menuDArtefact(
  BuildContext context,
  List<ZChatArtifactAction> actions,
  void Function(ZChatArtifactAction action) select,
) => Material(
  elevation: 3,
  child: Column(
    mainAxisSize: MainAxisSize.min,
    children: <Widget>[
      for (final ZChatArtifactAction action in actions)
        TextButton(
          onPressed: () => select(action),
          child: Text(action.label ?? zChatLabel(context, action.labelKey!)),
        ),
    ],
  ),
);
```

`ZChatNotebookView` et `ZChatNotebookScreen` prennent ces trois paramètres.
`ZChatArtifactBar.slot` les nomme `menuBuilder`, `menuCrossAxisCount` et `menuAnchor`.

Les glyphes répondent au toucher, à la souris, au clavier et aux lecteurs d'écran. Au
clavier, chaque glyphe qui porte un verbe et chaque entrée de menu s'atteignent par Tab,
s'activent par Entrée ou Espace et sont cerclés. Le menu ouvert au clavier place le focus sur
sa première entrée (sur « annuler » pour une question posée en place) ; Échap le ferme et
rend le focus au glyphe. Avec `artifactMenuBuilder`, les entrées portent leur propre focus :
utilisez des boutons, pas un simple détecteur de gestes.

### Confirmation d'un verbe destructeur

`destructive: true` fait demander une confirmation **avant** d'appeler `onSelected`.
Deux chemins :

- sans couture, le socle confirme **en place**, à l'endroit du menu et sans fond lui non
  plus — il ne dépend d'aucune surface stylée et ne peut donc pas pousser un dialogue
  Material ;
- avec `ZChatArtifactConfirm` (passé en `confirm` / `confirmArtifactAction`), l'hôte rend
  sa propre confirmation. Elle reçoit un `ZChatArtifactConfirmRequest` (message, artefact,
  verbe) et rend `Future<bool>` ; `false` n'exécute rien.

`confirmMessage` porte un texte **déjà localisé** ; `null` laisse le socle poser sa
question générique.

Avec un registre, le contrôleur pose la question, une seule fois, par le paramètre
`confirmArtifactVerb` de l'écran. Son défaut **refuse** : tant que vous ne branchez pas
votre dialogue, « supprimer » n'a aucun effet.

## La chaîne de résolution de l'accent {#accent}

La teinte d'un artefact est cherchée dans cet ordre, **par clé**, et le premier niveau
renseigné gagne :

```
ZChatArtifactSpec.accent              ← paramètre, ici et maintenant
      ↓ (si null)
ZChatNotebookSkin.capabilityAccents   ← paramètre de surface, table clé → couleur
      ↓ (si null)
ZcrudTheme.chatCapabilityAccents      ← jeton, pour toute l'application
      ↓ (si null)
ZChatNotebookReference                ← valeurs de référence auditées
```

Les deux tables du milieu sont lues **par clé** : un accent déclaré pour une clé que la
référence ne connaît pas est honoré — c'est ainsi qu'un hôte teinte un artefact qu'il
invente. La référence connaît neuf clés, publiées en constantes `kZChatCapability…`
(`mindmap`, `flashcards`, `summary`…). Toute autre clé garde la couleur ambiante tant que
vous ne déclarez rien.

Pour remplacer d'un coup les neuf couleurs de référence par le rôle `primary` de votre
thème, déclarez `ZcrudTheme(referenceProfile: ZReferenceProfile.neutral)`. Le profil doit
être **déclaré** : laissé à `null`, le carnet garde ses couleurs de référence.

Deux règles à connaître avant de choisir une couleur :

1. **La teinte n'est peinte que si l'artefact existe.** Un glyphe teinté en permanence
   est une décoration ; un glyphe qui se teint quand le contenu arrive est une
   information. Un artefact absent garde la couleur ambiante.
2. **La teinte déclarée est portée au plancher de contraste avant d'être peinte**, par
   `zReadableTintOn` (voir [le thème et la couleur dans zcrud_core](../paquets/zcrud_core.md#theme-couleur)).
   Une couleur qui satisfait déjà le plancher est rendue **inchangée**. Si aucune surface
   n'est résolvable, **aucune** teinte n'est peinte — repli fermant, là encore.

L'information ne repose donc jamais sur la seule couleur : `Semantics.value` porte
« déjà généré » / « aucun contenu », l'occupation et le compte
([AD-13](invariants.md#ad-13)).

## L'occupation : animée par artefact {#occupation}

Quand `busy` rend `true`, **le glyphe de cet artefact** parcourt une palette en boucle.
L'animation est déléguée à `ZColorCycle`, la primitive de `zcrud_core` — elle ne connaît
ni le chat ni les artefacts.

Trois propriétés structurelles :

- **Indexée par artefact, par construction.** Le cycle est monté *dans* le bouton d'un
  artefact et alimenté par la lecture `busy` de *sa* spec. Il n'existe aucun endroit où
  écrire « tout est occupé » : une occupation qui animerait tous les glyphes à la fois
  est inexprimable.
- **L'animation prime sur la teinte de présence**, et la teinte d'état revient dès que
  l'occupation retombe (elle est passée en `idle` au cycle).
- **Montée seulement si elle est déclarée.** Sans lecture `busy` sur la spec : aucun
  `ZColorCycle`, aucun contrôleur, aucune animation.

La palette est cherchée dans cet ordre : `ZChatNotebookSkin.busyPalette` >
`ZcrudTheme.chatBusyPalette` > `ZcrudTheme.busyPalette` >
`ZChatNotebookReference.busyPalette` (sept teintes). Sous le profil neutre déclaré, le
glyphe occupé prend une seule teinte, le rôle `primary`, sans animation. Le tempo vient de
`ZChatNotebookReference.busyCycleDuration` : deux secondes pour un **tour complet**, pas
pour un segment.

### Sous « Réduire les animations »

Avec `MediaQuery.disableAnimations`, `ZColorCycle` **n'arme aucun contrôleur** — pas même
un contrôleur de durée nulle qui continuerait de battre — et fige la **première teinte de
la palette**. L'occupation reste donc perceptible sur deux canaux : cette teinte, et
l'annonce sémantique qui la portait déjà. Un état qui disparaîtrait avec l'animation
serait un défaut d'accessibilité, pas une simplification
([AD-13](invariants.md#ad-13)).

## Où la rangée se monte {#montage}

Un point d'entrée par surface :

| Surface | Déclaration |
|---|---|
| `ZChatNotebookView` | paramètre `artifacts` (+ `skin`, `confirmArtifactAction`) — le socle monte la rangée lui-même |
| `ZChatConversationView` | `ZChatArtifactBar.slot(artifacts: …, host: …)` passé en `actionsBuilder` |
| `ZChatNotebookScreen` | paramètres `registry` et `resolvers` — l'écran monte la rangée et la branche sur son contrôleur |
| votre propre écran, avec un `ZChatNotebookController` | `zChatNotebookArtifactsSlot(controller: …, resolvers: …)` passé en `actionsBuilder` |

Votre propre créneau d'actions **cohabite** avec la rangée, jamais remplacé par elle. Il est
rendu au-dessus. Avec des `ZChatArtifactSpec`, `artifactHostPosition` (`hostPosition` sur
`ZChatArtifactBar.slot`) le place aussi en dessous, ou dans la même grille que les glyphes.
Sans artefact déclaré, seul votre créneau est rendu.

Les glyphes sont disposés en `Wrap`, pas en `Row` : quel que soit le nombre d'artefacts,
chaque cible garde ses 48 dp et reste dans l'écran — la rangée passe à la ligne au lieu
de rétrécir ou de déborder. Un appelant n'a donc **aucun mécanisme de débordement à
prévoir**, et ne devrait pas en ajouter : cela déplacerait des cibles déjà atteignables
derrière une affordance de plus. `spacing` règle l'écartement dans les deux axes.

## Coiffer une réponse de sa question {#coquille}

`ZChatTileShell` est la **coquille déclarée** d'une tuile : carte, filet, coiffe, style du
bouton de dépli, format d'horodatage. Elle est un **interrupteur** : tant qu'aucune coquille
n'est déclarée, la tuile n'a ni conteneur, ni filet, ni coiffe, ni horodatage. Déclarer
`const ZChatTileShell()` demande le rendu **de référence** ; chaque champ renseigné le
corrige. Le filet borne le contenu du message : la rangée d'artefacts et vos actions restent
sous la carte.

`topicOf` (`ZChatTurnTopicResolver`) choisit le **sujet du tour** qui coiffe un message.
Ce n'est **pas** l'identité de l'interlocuteur — celle-ci a son propre créneau
(`ZChatMessageTile.identityBuilder`) et reste structurellement absente de la surface
notebook. Le résolveur prêt à l'emploi `zChatPrecedingRequestTopic` coiffe une réponse du
texte de la question qui l'a produite ; rendre `null` (ou une chaîne vide) signifie
« aucune coiffe pour ce message ». `topicTrailing` place les commandes de la carte en fin de
coiffe.

`timestampFormatter` (`ZChatTimestampFormatter`) est l'échappatoire du format : le socle
n'a aucune dépendance de date et ne connaît donc ni locale ni calendrier. Un formateur
qui **lève** ne casse rien — l'horodatage retombe sur `zChatReferenceTimestamp` et
l'échec est relayé à `FlutterError`.

La coquille se déclare sur `ZChatNotebookSkin.tile` pour un carnet, et par le paramètre
`shell` de `ZChatConversationView` et `ZChatConversationScreen` pour une conversation. Les
deux surfaces partagent la même fabrique de tuile.

## Actions par groupe dans la liste de conversations {#actions-de-groupe}

Le pendant côté liste : `ZChatConversationList.groupActionsBuilder`
(`ZChatGroupActionsBuilder`) déclare les actions rendues **dans l'en-tête d'un groupe**.
Le builder reçoit un `ZChatConversationGroup` — la **clé opaque** produite par
`groupKeyOf` et le **compte** du groupe — et rend des `ZChatGroupAction` (icône, libellé
d'accessibilité, info-bulle, rappel), tous fournis par l'hôte : le socle ne fabrique ni
glyphe, ni libellé.

Un groupe n'a aucune action dans ces quatre cas :

- `groupActionsBuilder` est nul ;
- il n'y a ni `groupKeyOf`, ni `groupHeaderBuilder`, ou l'en-tête rend `null` : le builder
  **n'est pas appelé** ;
- le builder rend une liste vide : l'en-tête est rendu seul ;
- le builder **lève** : ce **seul** groupe est rendu sans action, la liste n'est jamais
  cassée ([AD-10](invariants.md#ad-10)).

Chaque bouton est neutre et complet : `Semantics(button:)`, cible de 48 dp, activation au
clavier.

## Voir aussi

- [zcrud_chat](../paquets/zcrud_chat.md) — le paquet qui porte le rendu, le contrôleur et l'écran de carnet.
- [zcrud_chat_kernel](../paquets/zcrud_chat_kernel.md#notebook) — le registre et les ports de génération et de stockage.
- [zcrud_core](../paquets/zcrud_core.md#theme-couleur) — `ZColorCycle` et `zReadableTintOn`.
- [Réactivité granulaire](reactivite-granulaire.md) — pourquoi le menu et l'animation ne reconstruisent pas la tuile.
- [Invariants d'architecture](invariants.md) — définitions canoniques AD-1 à AD-16.
