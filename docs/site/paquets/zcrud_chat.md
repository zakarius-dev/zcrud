---
title: zcrud_chat
description: Contrôleur de conversation IA Flutter-natif — état réactif granulaire, composer par défaut, Notebook et conversation persistée, routage par tâche côté écran.
---

# zcrud_chat

## Rôle

`zcrud_chat` est le paquet **satellite Flutter** de la capacité chat : il
porte l'**état réactif** — `ZChatController`, un `ChangeNotifier` pur
Flutter exposant des tranches `ValueListenable` granulaires (composer,
messages, texte en cours par requête, progression, échec typé) — sur le
domaine pur exposé par `zcrud_chat_kernel` (modèle, contrat d'action, ports
IA). Il fournit aussi le rendu par défaut d'une conversation, un composer
complet, une feuille de réglages où se projettent les outils de l'application,
deux écrans assemblés (conversation et Notebook), la gestion des pièces
jointes, l'export agrégé et une liste de conversations, sans aucune dépendance
tierce (ni Markdown, ni Syncfusion, ni gestionnaire d'état).

## Quand l'utiliser

- Pour construire un **écran de conversation** Flutter — envoi, streaming,
  annulation, régénération, édition — sans reconstruire la logique de
  contrôleur ni risquer le rafraîchissement global du formulaire à chaque
  frappe (invariant [AD-2](../concepts/invariants.md#ad-2)).
- Pour monter un **Notebook** — un fil dont les réponses portent des
  artefacts générés (carte mentale, flashcards, résumé…) — à partir d'un
  écran assemblé, en ne fournissant que des adaptateurs de domaine.
- Pour assembler un **composer**, une **liste de conversations** ou une
  **feuille de réglages et d'outils** à partir de pièces remplaçables
  individuellement, sans repartir d'un widget monolithique.
- Pour brancher un **rendu riche** (Markdown/LaTeX, grille de données) sur
  une portion de la conversation, via le port `ZChatRenderer`, sans que
  votre build tire une dépendance dont vous n'avez pas besoin.

## Quand ne pas l'utiliser

- Pour traiter des conversations IA **hors Flutter** (migration de données,
  traitement serveur, script) : passez directement par
  [zcrud_chat_kernel](zcrud_chat_kernel.md), dont le code est en Dart pur.
- Pour du rendu Markdown/LaTeX ou une coquille Syncfusion AI AssistView : ce
  sont les rôles des satellites dédiés qui dépendent, eux, de ce paquet et
  du kernel.

## Le composer par défaut {#composer}

`ZDefaultChatComposer` assemble le champ de saisie, les pièces jointes, le
déclencheur d'outils et le bouton d'envoi. Quatre comportements à connaître :

- **Entrée envoie sur bureau et sur le Web** ; Maj+Entrée et Ctrl+Entrée
  insèrent une nouvelle ligne ; sur une plateforme **tactile**, Entrée
  insère toujours une nouvelle ligne — un clavier virtuel n'a pas de
  modificateur. La convention est **déclarable** :
  `ZChatComposerSubmitPolicy` inverse le sens (`modifierSubmits`), retire
  tout raccourci (`ZChatComposerSubmitPolicy.disabled`) ou étend le
  raccourci au tactile (`desktopAndWebOnly: false`). Le raccourci invoque le
  même site que le bouton d'envoi — jamais un second chemin d'envoi.
- **Un badge compte les réglages actifs** sur le déclencheur « Outils »
  (`showToolsBadge`, actif par défaut). Sur un écran assemblé qui déclare un
  `toolCatalog`, il compte les outils actifs à la place. Sous le seuil
  compact, le badge **remplace** le libellé dès que le compte est non nul.
- **Les pièces jointes en attente** sont rendues en rangée, chaque cible de
  retrait à 48 dp ([AD-13](../concepts/invariants.md#ad-13)).
- **Les menus prennent le focus** à l'ouverture (`+`, choix du modèle,
  longueur de réponse). Échap les ferme et rend le focus au déclencheur, y
  compris quand l'application fournit son propre menu (voir
  [Au clavier](#clavier)).

Il s'appuie sur `ZChatComposer`, le cadre à créneaux. Descendez à ce niveau
pour rappeler les messages envoyés avec la flèche haut (`history`), proposer
des mentions ou des commandes sur `@` et `/` (`affordance`), ou brancher une
session vocale continue (`voice`).

Hors d'une conversation, `ZChatPromptField` donne un simple champ de question,
par exemple sur un écran d'accueil.

## La feuille d'outils déclarative {#feuille-outils}

Les outils propres à une application (bascules, cycles, choix, échelles,
catalogues, actions) se déclarent en **données** dans un `ZChatToolCatalog`
(porté par le [kernel](zcrud_chat_kernel.md#outils)) et se pilotent par un
`ZChatToolController` : **un seul état pour deux surfaces** — le badge du
composer et la feuille lisent le même contrôleur, un outil ne peut donc jamais
diverger entre les deux. Sur un écran assemblé, vous déclarez :

| Paramètre | Effet |
|---|---|
| `toolCatalog` | Les outils. L'écran crée leur contrôleur et le libère. |
| `presentTools` | La façon d'ouvrir la feuille : votre bottom sheet, votre panneau. Sans lui, le bouton « Outils » est **absent**. |
| `toolReasonOf` | Le texte d'un outil grisé, à partir du jeton de raison du catalogue. |
| `onToolCommand` | Le geste d'une action ponctuelle. Sans lui, l'action n'est pas rendue. |
| `toolsSheetBuilder` | Une autre feuille que celle du socle. |

La feuille du socle, `ZChatSettingsSheet`, rend les réglages et les sections
d'outils. Une entrée fermée par une règle reste visible et grisée (joindre un
document peut fermer un outil, par déclaration — jamais en dur). Une entrée
sans libellé n'est pas rendue : le socle n'affiche pas une clé technique.

L'en-tête des outils actifs, leur remise à zéro et la recherche sont apportés
par `ZChatMaterialToolsSheet`
([zcrud_chat_material](zcrud_chat_material.md#feuille-outils)). Les réglages
**standard** (longueur, budget, corpus…) restent portés par
`ZChatSettingsController` — un outil d'hôte ne redéclare jamais un réglage
standard, sous peine de deux états pour une même donnée.

## Le contrôleur de conversation {#controleur}

`ZChatController` est le point d'entrée unique des verbes (`runAction`) et
tient une tranche réactive par facette. Son contrat le plus important est
celui de l'**annulation** : interrompre une génération **conserve le texte
partiel** déjà reçu (la réponse passe en phase `cancelled`, jamais
supprimée) et **prévient le port**, à qui il revient de couper la requête
réseau ; `ZChatSseStreamPort` le fait. Un arrêt voulu n'est pas une panne :
l'échec d'interruption porte `cancelledByUser`.

Une réponse encore sans identité serveur est identifiable par convention :
son identifiant est `<requestId>/reply` — inutile de la chercher par
`requestId`.

L'édition d'un message envoyé et la régénération passent par `runAction`.
Avec un `lifecycle` (`ZChatConversationLifecyclePort`), le contrôleur élague
le fil et rejoue le tour lui-même ; sans lui, il délègue à votre
`actionExecutor`, qui **refuse** par défaut. `previewEditImpact` donne le
nombre de **messages** que l'édition invaliderait (l'écran n'a rien à
balayer), et la régénération ne propose aucun enum de variantes — la
transformation de la requête est déclarée par l'hôte. Les lectures
`messageById`, `replyToOf` et `contentOf` évitent tout parcours manuel du fil.

Un verbe demande `confirm` dès qu'il supprime, qu'il entraîne d'autres messages
ou qu'il en touche plus d'un ; une édition au milieu du fil en fait partie. Sur
les écrans assemblés, le défaut **refuse** : branchez votre dialogue.

Quand l'application ouvre elle-même un tour, hors du composer, `adoptTurn`
l'affiche dans le fil à partir de ses événements, sans rappeler le port.

## Notebook : contrôleur et écran assemblé {#notebook}

`ZChatNotebookController` orchestre un fil dont les réponses portent des
artefacts : abonnement au transcript, génération en flux, occupation par
artefact, confirmation des verbes destructeurs, persistance de chaque tour
réglé. Il compose les ports du kernel (transcript, registre d'artefacts,
génération, stockage) sans en connaître les identités métier.

`ZChatNotebookScreen` est l'**assemblage complet** : l'hôte ne fournit que
des adaptateurs de domaine (port de flux, transcript, registre, exécuteur
d'actions, confirmations, résolveurs de glyphes et libellés) et des
paramètres de peau — l'écran câble tout le reste. Descendre d'un cran vers
le contrôleur et les vues reste possible sans rien perdre.

Trois surfaces apparaissent quand vous les déclarez :

| Surface | À déclarer |
|---|---|
| Panneau des sources rattachées, avec leur état d'ingestion | `sourcesPort`, puis `onAttachSource` pour le bouton d'ajout et `confirmRemoveSource` pour confirmer un retrait |
| Barre de transformations sur tout le carnet | `transformPalette` **et** `artifactScopeId` |
| Bouton d'export PDF | `exportPort` |

Quatre défauts à connaître avant de livrer :

- sans `store`, les artefacts générés vivent **en mémoire** et disparaissent
  avec l'écran ;
- sans `generationPort`, créer et régénérer un artefact sont refusés ;
- sans `confirmArtifactVerb`, tout verbe destructeur d'artefact est refusé ;
- sans `confirmRemoveSource`, le panneau des sources retire une source **sans
  demander confirmation**. Pour remplacer ses états de chargement, vide et
  d'échec (`loadingBuilder`, `emptyBuilder`, `failureBuilder`), montez
  vous-même `ZNotebookSourcesPanel` dans `headerBuilder`, sans `sourcesPort`.

Pour générer un artefact sur un dossier sans ouvrir de fil, utilisez
`ZChatScopeGeneration`.

## Conversation persistée : le transcript partagé {#conversation}

La mécanique « flux → messages, envoi → persistance » est écrite **une
fois** — `ZChatTranscriptBinding` : abonnement unique au
`ZChatTranscriptPort`, attachement au premier instantané, `append`/`update`
à chaque tour réglé, échecs d'**écriture** (y compris une exception
**synchrone** du port) publiés en `Left` sur `lastFailure`. Le Notebook et la
conversation simple la composent tous deux : les deux surfaces ne peuvent pas
diverger.

Une **lecture** en échec, elle, affiche un fil vide et ne publie rien. Si
votre dépôt peut échouer à l'ouverture, signalez-le depuis votre port.

`ZChatConversationController` réunit un `ZChatController` (sa propriété
`chat`) et ce binding ; `ZChatConversationScreen(transcript:)` est l'écran
assemblé correspondant :

```dart
ZChatConversationScreen(
  streamPort: monStreamPort,
  transcript: monTranscriptPort,        // le même port que le Notebook
  conversationId: conversation.id,
  cursorColor: theme.colorScheme.primary,
  failureBuilder: (_, f) => Text(l10n.of(f)), // tours ET écritures du fil
  key: ValueKey(conversation.id),       // changer de conversation = nouvelle clé
)
```

Avec `transcript`, le fil vient du dépôt et chaque tour s'y persiste ;
`initialMessages` n'est pas lu. Sans lui, le fil part d'`initialMessages` et
rien n'est écrit.

## Régler un écran assemblé {#creneaux}

Un paramètre absent garde le défaut. Pour une pièce du composer, le widget que
vous rendez la remplace, et `null` la retire. Les points de branchement les
plus utiles :

| Besoin | Paramètre |
|---|---|
| Changer une seule pièce du composer | `composerSlots` : le reste du câblage est conservé |
| Changer tout le composer | `composerBuilder` : vous reprenez le câblage des outils, du routeur et des sélecteurs |
| Montrer les étapes de travail du modèle | `thinkingBuilder` ([ci-dessous](#etapes-de-travail)) |
| Ouvrir une source citée `[1]` dans une réponse | `onCitationTap` reçoit le message et le numéro ; `chat.citationSource(numero, message: message)` rend la source. Sans effet sous le [rendu Markdown](zcrud_chat_markdown.md#branchement) |
| Montrer un échec d'envoi ou d'écriture | `failureBuilder` |
| Poser un bandeau au-dessus du fil | `headerBuilder` |
| Superposer un bouton ou un voile au fil, sans couvrir la saisie | `threadOverlayBuilder` (conversation) |
| Ajouter un contenu local après le dernier message, hors requête et hors dépôt | `footerBuilder` (conversation) |
| Habiller un fil vide | `emptyBuilder` (conversation) |

Vous pouvez aussi passer votre propre contrôleur (`controller:`) : l'écran ne
le crée pas et ne le libère pas.

### Étapes de travail {#etapes-de-travail}

Un serveur peut annoncer ce qu'il fait (« recherche », « rédaction ») avant et
pendant sa réponse. `ZChatTurnWorkSteps` en fait une liste d'étapes : en
direct pendant le tour, puis repliée derrière un bouton une fois la réponse
établie. Elle a besoin du contrôleur : créez-le vous-même.

```dart
ZChatConversationScreen(
  controller: conversation, // votre ZChatConversationController
  cursorColor: theme.colorScheme.primary,
  thinkingBuilder: ZChatTurnWorkSteps.slot(
    controller: conversation.chat,
    labelOf: (avis) => libelles[avis.phase], // null garde le texte du serveur
  ),
)
```

Elle lit les événements `status`. Les événements `reasoning` et `thinking`
n'ont pas de rendu par défaut : ils restent dans `chat.progress(requestId)`,
et ne rejoignent pas le message établi.

## Routage par tâche, côté écran {#routage}

Le [routage par tâche](../concepts/routage-par-tache.md) — quel fournisseur
et quel modèle pour quelle tâche — se déclare au kernel ; ce paquet en porte
la moitié écran :

- **`ZChatRouteSession`**, possédée par l'hôte : tranches granulaires
  (`routerId`, `router`, `routeOf(taskKey)` — seule la route qui change
  notifie), gestes `selectRouter`/`refresh`/`setModelOverride`. **Aucun
  membre n'envoie** : la session résout, elle ne transporte pas.
- **Les ports routés** (`ZChatRoutedStreamPort`,
  `ZChatRoutedArtifactGenerationPort`) : répartition
  `handlerId → providerId → routeName → fallback` vers les ports concrets
  déclarés (`ZChatRouteHandlers`). Ils ne résolvent ni ne gatent. Déclarez un
  `fallback` : une route sans gestionnaire échoue avec
  `ZUnsupportedOperationFailure`, que les écrans assemblés n'affichent pas.
- **Le câblage vit dans le cycle d'envoi** : `ZChatController(routeResolver:)`
  résout la route **avant** l'état, le message optimiste et tout appel de
  port ; un refus du gate publie `lastFailure` (`upgradeRequired`) et laisse
  la saisie intacte. `ZChatNotebookScreen` et `ZChatConversationScreen`
  partagent le même assembleur (`routeSession:`, `routerOptions:`,
  `modelLabelOf:`, `taskLabelKeyOf:`) : sélecteur de routeur au composer,
  choix du repli par tâche dans la feuille de réglages.

Sans session ni résolveur déclarés, la requête reçue par le port est
identique à celle du builder. Si vous fournissez votre propre contrôleur,
donnez-lui `routeResolver: session.resolve`.

## Artefacts déclarés par message

Dans un usage notebook, une réponse a produit — ou peut produire — une carte
mentale, des flashcards, un résumé, une note. `ZChatArtifactSpec` déclare ces
**artefacts** par message : une clé **opaque**, un glyphe facultatif, un
libellé déjà localisé, trois lectures d'état sur le message brut, et des
verbes ordonnés.
Le socle rend le glyphe **teinté si le contenu existe**, la pastille de compte,
le menu des verbes dont la condition tient, la confirmation d'un verbe
destructeur, l'animation d'occupation **par artefact** et l'annonce
d'accessibilité — sans jamais connaître le vocabulaire métier de l'hôte.

Avec `artifacts` vide — le défaut — la barre n'ajoute aucun widget.

Dans un Notebook, le registre du kernel produit ces déclarations pour vous :
vous n'écrivez pas de `ZChatArtifactSpec`. Le choix entre les deux voies et le
contrat complet sont décrits dans
[Artefacts de message déclarés](../concepts/artefacts-de-message.md) : chaîne de
résolution de l'accent, replis fermants, comportement sous « Réduire les
animations », coquille de tuile (`ZChatTileShell`) et actions par groupe de la
liste de conversations.

## Au clavier {#clavier}

Toutes les commandes du chat se pilotent au clavier, sans rien déclarer :
envoi, artefacts, transformations, sources, étapes de travail, capture,
diffusion, rangée du composeur, candidats de saisie, citations, feuille de
réglages, export, pièces jointes, tuiles et liste de conversations.

| Touche | Effet |
|---|---|
| Tab, Maj+Tab | Parcourt les commandes dans l'ordre de lecture. Une commande désactivée est sautée. |
| Entrée ou Espace | Active la commande, Web compris. |
| Maj+Entrée, touche de menu ou Maj+F10 | L'équivalent de l'appui long d'une conversation. |
| Échap | Ferme le menu ouvert et rend le focus au déclencheur ; sur la feuille de réglages, appelle `onClose`. |

L'anneau de focus, à la couleur de focus du thème, n'apparaît qu'au clavier.
Au toucher et à la souris, rien ne change, hormis le curseur de clic. Dans le
champ de saisie, Entrée garde son rôle (voir
[Le composer par défaut](#composer)). Les zones « toucher à côté » qui ferment
un menu ne sont pas focalisables : Échap fait le même travail.

Le contenu d'un `ZChatObscuredPreview` n'est pas atteint au clavier.

Dans un message replié, chaque commande est jugée sur elle-même, y compris dans
un bloc rendu par votre `ZChatRenderer` : entièrement visible, elle s'atteint et
s'active ; cachée sous « Afficher plus », même à moitié, elle s'atteint une fois
le message déplié, et celle qui avait le focus au moment du repli ne s'active
plus. Un champ de saisie garde ses touches.

Pour un lecteur d'écran, chaque commande porte son propre nom. Le corps d'une
réponse reste annoncé d'un seul tenant, et ses renvois `[n]` sont des boutons à
part. Les boutons d'un bloc rendu par votre `ZChatRenderer` restent couverts par
ce résumé : pour les annoncer, posez
`ZChatAccessibleTextScope(announce: false, …)` et assurez l'annonce dans votre
rendu.

Les widgets que vous fournissez (`menuBuilder`, `actionsMenuBuilder`,
`triggerBuilder`, `headerBuilder`, `groupHeaderBuilder`, `sourceItemBuilder`…)
portent leur propre cible clavier : un bouton Material ou un
`FocusableActionDetector` suffit. N'enveloppez pas une commande du socle dans un
`Focus` ou un bouton : elle est déjà atteignable, vous ajouteriez un second
arrêt de tabulation.

## Types clés

| Type | Rôle |
|---|---|
| `ZChatController` | Le contrôleur de conversation — tranches réactives granulaires, jeton par requête, point d'entrée unique des verbes (`runAction`), lectures `messageById`/`replyToOf`/`contentOf`/`previewEditImpact`, résolution de route optionnelle. |
| `ZChatConversationController` / `ZChatConversationScreen` | Conversation simple ou **persistée** : le contrôleur (`.chat`) accompagné du transcript, et l'écran assemblé. |
| `ZChatNotebookController` / `ZChatNotebookScreen` | Le Notebook : orchestration des artefacts par message et l'écran assemblé complet, branchés sur les ports du kernel. |
| `ZChatTranscriptBinding` | La mécanique « flux → messages, envoi → persistance », écrite une fois et composée par les deux contrôleurs. |
| `ZDefaultChatComposer` / `ZChatComposerSubmitPolicy` | Le composer assemblé et sa politique de raccourci clavier déclarable (Entrée envoie sur bureau/Web par défaut). |
| `ZChatComposer` / `ZChatComposerSlots` | Le cadre nu à créneaux, et les créneaux remplaçables d'un écran assemblé. |
| `ZChatTurnWorkSteps` | Les étapes de travail d'un tour, en direct puis repliées. |
| `ZNotebookSourcesPanel` / `ZTransformPaletteBar` | Les sources rattachées à un carnet, et les transformations offertes sur l'ensemble. |
| `ZChatToolController` | L'état **unique** des outils d'hôte, partagé par le badge du composer et la feuille d'outils. |
| `ZChatRouteSession` | Session de routage possédée par l'hôte : tranches granulaires par tâche, sélection et repli — aucun membre n'envoie. |
| `ZChatRoutedStreamPort` / `ZChatRoutedArtifactGenerationPort` | Ports routés du flux et des artefacts : répartition `handlerId → providerId → routeName → fallback`, sans résolution ni gouvernance. |
| `ZChatRenderer` / `ZChatRendererScope` | Port de rendu neutre et sa chaîne de résolution, sur le patron de `ZListRenderer` (invariant [AD-8](../concepts/invariants.md#ad-8)). |
| `ZChatSettingsSheet` / `ZChatSettingsController` | Feuille de réglages composable et l'état de génération qu'elle rend, sans réinventer d'enum. |
| `ZChatAttachmentController` / `ZChatExportService` | Cycle de vie d'une pièce jointe en attente ; export agrégé d'une conversation en cinq formats (`markdown`, `plainText`, `html`, `references`, `pdf` — ce dernier mis en page par la couture `ZChatPdfComposer`). |
| `ZChatArtifactSpec` / `ZChatArtifactAction` / `ZChatArtifactBar` | Artefacts déclarés par message : clé opaque, lectures d'état, verbes ordonnés avec conditions, et leur rendu. |
| `ZChatTileShell` / `ZChatTileToggleStyle` | Coquille **déclarée** d'une tuile (carte, filet, coiffe du sujet du tour, bouton de dépli, horodatage). Rien n'est peint tant qu'elle n'est pas déclarée. |
| `ZChatShellRenderer` / `ZChatShellRendererScope` | Port de rendu du **cadre défilant** d'une conversation — `null` garde la liste neutre ; la région live et la tuile restent hors de portée d'une coquille tierce. |
| `ZChatCaptureController` | Dictée et reconnaissance de texte : l'insertion **concatène**, jamais ne remplace, et la transcription est un `ZUnreviewedText` — l'envoi sans relecture est inexprimable. |
| `ZChatDiffusionService` | Sortir la conversation de l'application : export, partage, lecture à voix haute. N'ajoute aucun format et ne redéfinit ni le rendu ni le partage de `ZChatExportService`. |
| `ZChatQuickAnswer` | Une réponse courte hors du fil, sans contrôleur : le début du texte et quelques sources. |
| `ZChatConversationList` | Liste de conversations : recherche, tri, groupes, sélection multiple ; états vide, échec et chargement remplaçables. Dans moins de 360 dp de large, les actions d'une ligne se replient dans un menu. |
| `ZChatConversationList.groupActionsBuilder` | Actions déclarées dans l'en-tête d'un groupe, sur la **clé opaque** et le compte ; un builder qui lève replie ce seul groupe. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_chat/README.md) — installation, démarrage rapide, API complète.
- [Routage par tâche](../concepts/routage-par-tache.md) — l'entité routeur, sa résolution et sa gouvernance, dont ce paquet porte la moitié écran.
- [Artefacts de message déclarés](../concepts/artefacts-de-message.md) — le contrat de `ZChatArtifactSpec`, de la coquille de tuile et des actions de groupe.
- [zcrud_chat_kernel](zcrud_chat_kernel.md) — le domaine pur : modèle, ports, outils, routeurs.
- [zcrud_chat_material](zcrud_chat_material.md) — l'habillage Material du composer, des réglages et de la feuille d'outils.
- [Réactivité granulaire](../concepts/reactivite-granulaire.md) — AD-2 en pratique.
- [Architecture hexagonale](../concepts/architecture-hexagonale.md) — le patron kernel/satellite.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
