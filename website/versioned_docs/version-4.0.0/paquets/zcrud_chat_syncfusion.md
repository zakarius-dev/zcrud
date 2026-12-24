---
title: zcrud_chat_syncfusion
description: Coquille Syncfusion AI AssistView et lecture d'un fil de texte balisé pour le chat zcrud, satellite opt-in.
---

# zcrud_chat_syncfusion

## Rôle

`zcrud_chat_syncfusion` porte deux frontières d'intégration du chat,
indépendantes l'une de l'autre :

- la **coquille** `SfAIAssistView` de Syncfusion (`ZSfAssistShellRenderer`,
  backend du port `ZChatShellRenderer` — jamais une vue de conversation
  concurrente) ;
- la **lecture d'un fil de texte balisé** (`ZIffdTextStreamPort`), traduit en
  événements typés du kernel.

`syncfusion_flutter_chat` est une arête de ce seul paquet du monorepo. Il
demande la majeure 36 de Syncfusion : mettez toutes vos lignes `syncfusion_*`
sur la même. Il se dessine avec `package:material_ui` : votre application
utilise le `MaterialApp` de ce paquet (voir
[Démarrage rapide](../demarrage-rapide.md#ajouter-la-dependance)).

## Quand l'utiliser

- Pour afficher le chat avec le widget `SfAIAssistView` de Syncfusion,
  sans perdre la région live, le dépli inline ou le rendu de message du
  socle.
- Pour brancher un backend de génération qui n'expose qu'un flux de texte
  brut (marqueurs de ligne, sentinelles pseudo-XML, erreurs écrites en
  clair) plutôt que des événements typés.

## Quand ne pas l'utiliser

- Si votre application n'utilise ni Syncfusion, ni un backend émettant ce
  format de fil : monter `zcrud_chat` seul ne tire aucun octet de ce
  paquet.
- Si votre serveur envoie déjà des événements typés en JSON :
  `ZChatSseStreamPort`, du [kernel](zcrud_chat_kernel.md#sse), suffit.
- Pour du rendu Markdown/LaTeX riche : c'est le rôle de
  `zcrud_chat_markdown`, un satellite distinct.

## La coquille Syncfusion {#coquille}

```dart
ZChatShellRendererScope(
  renderer: const ZSfAssistShellRenderer(),
  child: ZChatConversationScreen(
    controller: conversation, // votre ZChatConversationController
    cursorColor: theme.colorScheme.primary,
  ),
)
```

Syncfusion dessine le cadre et les bulles. Le contenu de chaque message reste
la tuile du socle, avec ses créneaux et votre rendu riche éventuel. Gardez le
renderer `const`, ou créez-le hors de `build`.

- **Un seul composer.** Un écran assemblé garde le sien, sous la coquille :
  laissez `composerBuilder` à `null`. Ne le renseignez qu'autour d'une
  `ZChatConversationView` sans composer.
- **Le défilement appartient à Syncfusion.** `scrollController`, `reverse`,
  `padding` et `footerBuilder` n'ont pas d'effet sous cette coquille.
- **Fil vide** : utilisez le `placeholderBuilder` de la coquille. Un
  `emptyBuilder` donné à l'écran la remplace tant que le fil est vide.
- **Les bulles** sont celles de Syncfusion. `notebookSkin` leur donne la
  largeur, l'arrondi et l'en-tête (auteur, heure) d'un `ZChatNotebookSkin`.
- **Les noms d'auteur**, « Vous » et « Assistant », se changent par les clés de
  libellé `kZSfAssistLabelKeys`.

## Lire un fil de texte balisé {#fil-textuel}

`ZIffdTextStreamPort` s'adresse à un serveur qui mêle, dans un même flux de
texte, sa réponse, sa trace et ses erreurs. Vous ouvrez le transport, le port
fait la lecture :

```dart
final port = ZIffdTextStreamPort(
  // Rendez le texte seul, sans l'habillage du transport, et coupez la requête
  // quand le jeton est annulé.
  open: (requete, jeton) => ouvrirMonFlux(requete, jeton),
);
```

| Dans le fil | Ce que reçoit le contrôleur |
|---|---|
| `###LINE###` | Un saut de ligne. |
| Texte hors balise, ou dans `<RESPONSE>` | La réponse, au fil de l'eau. |
| `<FINAL_ANSWER_PAYLOAD>` | Un événement ouvert (`kZIffdFinalAnswerPayloadKind`) : le JSON décodé, ou le texte sous la clé `raw` s'il est illisible. |
| Une balise dont le nom contient `ERROR`, ou `<ERREUR>` | Un échec typé. Il termine le tour. |
| Une ligne qui commence par `kZIffdPlainErrorPrefix` | Un échec typé. Il termine le tour. |
| Toute autre balise en majuscules | Une étape de raisonnement, jamais du texte de réponse. |

Quatre points à prévoir :

- **La charge finale n'est ni affichée ni gardée** par `ZChatController`.
  Enveloppez le port pour la lire, ou pour la traduire en
  `ZChatContentBlockEvent`.
- **Aucun widget du socle n'affiche les étapes de raisonnement.** Elles
  arrivent dans `chat.progress(requestId).value.thinking` et ne rejoignent pas
  le message établi ; montrez-les depuis votre `thinkingBuilder`.
- **Un nom en majuscules entre chevrons est lu comme une balise**, même dans un
  extrait de code : après `List<T>`, la suite de la réponse part dans la trace.
- **Un flux coupé ne reprend pas** : ce fil ne porte aucun point de reprise. Le
  tour échoue et le texte déjà reçu est conservé.

## Types clés

| Type | Rôle |
|---|---|
| `ZSfAssistShellRenderer` | Backend Syncfusion du port `ZChatShellRenderer`. |
| `ZIffdTextStreamPort` / `ZIffdRawStreamOpener` | Port de streaming adossé au fil balisé, et la fonction de transport que vous fournissez. |
| `zIffdDecodeNonStreamResponse` / `zIffdDecodeNonStreamBody` | Lecture d'une réponse complète du même serveur, reçue sans flux : des blocs de contenu, ou un échec typé. |
| `ZIffdLexer` | Découpage incrémental du fil brut en segments. |
| `ZIffdStreamNormalizer` | Classement des segments en canaux et production des événements typés. |
| `ZIffdChannel` | Le canal logique d'une balise (réponse, trace, échec, charge utile). |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_chat_syncfusion/README.md) — installation, démarrage rapide, API complète.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
- [zcrud_chat](zcrud_chat.md) — le socle Flutter dont ce paquet implémente le port `ZChatShellRenderer`.
