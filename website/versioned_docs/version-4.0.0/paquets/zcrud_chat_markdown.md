---
title: zcrud_chat_markdown
description: Backend de rendu riche Markdown/LaTeX pour le chat zcrud, satellite opt-in adossé à zcrud_markdown.
---

# zcrud_chat_markdown

## Rôle

`zcrud_chat_markdown` est le paquet **satellite** qui branche un rendu
Markdown/LaTeX riche sur le port `ZChatRenderer` de `zcrud_chat`. Le rendu
neutre du socle affiche volontairement le Markdown comme du texte source ;
ce paquet fournit l'implémentation qui l'interprète réellement, avec une
politique de streaming pensée pour éviter le clignotement visuel et le
re-décodage coûteux d'un Markdown reçu fragment par fragment.

## Quand l'utiliser

- Pour rendre en gras/listes/tableaux/formules les réponses d'un modèle qui
  produit du Markdown ou du LaTeX, sans réécrire un rendu maison.
- Pour bénéficier d'une politique de streaming déjà arbitrée (neutre pendant
  le flux, riche à la complétion) plutôt que de gérer soi-même le
  clignotement d'un Markdown incomplet.

## Quand ne pas l'utiliser

- Si vos messages sont du texte brut sans mise en forme : le rendu neutre du
  socle suffit, sans dépendance supplémentaire.
- Si vous devez rendre du LaTeX/Markdown en dehors d'un contexte de chat :
  passez directement par `zcrud_markdown`, dont ce paquet n'est qu'un pont.

## Brancher le rendu {#branchement}

Enveloppez l'écran, ou la seule vue du fil, dans un `ZChatRendererScope` :

```dart
ZChatRendererScope(
  renderer: const ZChatMarkdownRenderer(),
  child: ZChatConversationScreen(
    controller: conversation, // votre ZChatConversationController
    cursorColor: theme.colorScheme.primary,
  ),
)
```

Le renderer est comparé par identité. Gardez-le `const`, ou créez-le une seule
fois hors de `build` : sinon, la conversation se reconstruit à chaque passage.

Ce que ce rendu prend, et ce qu'il laisse :

- **Les blocs de texte seulement**, tableaux écrits en Markdown compris. Un
  *bloc* tableau, définition ou sources garde le rendu du socle.
- **Le texte de l'utilisateur reste littéral** : ses astérisques sont les
  siennes. Le paramètre `roles` change ce choix.
- **Pendant le flux, le texte s'affiche tel quel** ; le rendu riche le remplace
  à la fin du tour. `ZChatMarkdownStreamingMode.richWhileStreaming` l'applique
  dès le premier fragment, au prix d'un décodage complet à chaque fragment.
- **Les formules** s'écrivent `$…$`, `$$…$$`, `\(…\)` ou `\[…\]`. Un montant
  comme `5$` reste du texte. Avec `latex: false`, aucune formule n'est
  reconnue.
- **Les renvois `[1]` ne sont pas activables** dans un texte rendu ici :
  `onCitationTap` n'agit que dans le rendu du socle.
- **Un lien s'ouvre par le système**, sans passer par votre application.

## Régler la typographie {#typographie}

Sans réglage, le rendu suit le thème.

| Paramètre | Portée |
|---|---|
| `textStyle` | Tout le texte rendu. |
| `styleSet` | Un axe à la fois : titres, gras, italique, citation, code. Chaque style fourni se fusionne par-dessus `textStyle` ; un jeu partiel suffit. |
| `textScaleFactor` | L'échelle du texte. Elle **remplace** celle du système : multipliez-la par celle de l'utilisateur, sinon son réglage d'accessibilité est perdu. |

`ZRichTextStyleSet`, le type de `styleSet`, vient de
[zcrud_markdown](zcrud_markdown.md) : déclarez aussi ce paquet dans vos
dépendances pour l'importer.

## Types clés

| Type | Rôle |
|---|---|
| `ZChatMarkdownRenderer` | Le backend de rendu, injecté via `ZChatRendererScope` — politique de streaming, LaTeX, rôles couverts, typographie. |
| `ZChatMarkdownStreamingMode` | Politique de rendu pendant un flux en cours (`neutralWhileStreaming` par défaut). |
| `kZChatMarkdownDefaultRoles` | Les rôles dont le texte est interprété comme du Markdown — tout sauf `user`. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_chat_markdown/README.md) — installation, démarrage rapide, API complète.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
- [zcrud_chat](zcrud_chat.md) — le socle Flutter dont ce paquet implémente le port `ZChatRenderer`.
- [zcrud_markdown](zcrud_markdown.md) — l'éditeur/lecteur Markdown neutre sur lequel ce paquet s'appuie.
