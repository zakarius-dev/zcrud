---
title: zcrud_chat_study
description: Pont entre une conversation zcrud et le domaine d'étude par répétition espacée, satellite opt-in sans dépendance croisée.
---

# zcrud_chat_study

## Rôle

`zcrud_chat_study` relie une conversation IA au domaine d'étude par
répétition espacée sans faire dépendre l'un de l'autre : `zcrud_chat`/
`zcrud_chat_kernel` ignorent `zcrud_flashcard`, et réciproquement. Ce
paquet fournit le mapper (conversation → requête de génération), le pool
de session dédoublonné (cartes du dossier union cartes de la conversation),
la sélection des modes offerts par un parcours « commencer à apprendre » et
le routage par tâche des générations d'étude — sans redéclarer aucun des
contrats existants du domaine d'étude.

## Quand l'utiliser

- Pour générer des flashcards depuis un message ou une conversation, en
  s'appuyant sur un `ZFlashcardGenerationPort` déjà implémenté par
  l'application.
- Pour construire une session de révision qui mélange des cartes déjà
  rangées et des cartes tout juste produites par l'assistant, sans exiger
  que ces dernières soient d'abord persistées dans un dossier.
- Pour servir chaque génération d'étude (carte mentale, résumé, explication,
  podcast, flashcards) par sa propre route, avec ses droits d'accès, depuis le
  même catalogue que le chat.

## Quand ne pas l'utiliser

- Si votre chat n'a aucun usage d'étude : montez seulement `zcrud_chat`/
  `zcrud_chat_kernel`, qui ne tirent jamais ce paquet ni le domaine
  flashcards.
- Pour l'écran du parcours d'étude lui-même : ce paquet ne contient aucun
  widget, l'écran appartient à l'application ou à
  [zcrud_study](zcrud_study.md).

## Générer des cartes {#generer}

```dart
final generateur = ZChatFlashcardGenerator(monPort); // votre ZFlashcardGenerationPort
final resultat = await generateur.generateFromMessage(
  message,
  folderId: dossierId, // null : cartes non rangées
  count: 12,
);
```

- Le contenu envoyé au port réunit **tous les blocs** du message, tableaux et
  définitions compris.
- `generateFromConversation` retient les messages de l'utilisateur et de
  l'assistant ; `roles` change ce choix.
- `count` est ramené entre 1 et 50, et vaut 10 sans précision.
- Chaque carte reçoit sa provenance et son dossier, sauf si votre port les a
  déjà posés.
- **Rien n'est enregistré** : vous persistez les cartes. Un port qui lève donne
  un échec typé, jamais une exception.

## Réunir dossier et conversation {#pool}

`zBuildStudyPool` réunit les cartes d'un dossier et celles de la conversation
en une seule session.

- Deux cartes de même type, même question et même réponse n'en font qu'une. La
  carte du dossier l'emporte : son historique de révision est conservé.
- Le filtre de dossier ne touche que les cartes du dossier. Les filtres
  d'étiquette et de type valent pour les deux origines, et le nombre maximal
  pour l'ensemble dédoublonné.
- Donnez les identifiants supprimés dans `softDeletedIds` : une carte ne porte
  pas cette marque elle-même.

## Router les générations {#routage}

`buildRoutedStudyPorts` branche les six ports d'étude sur un même
[catalogue de routes](../concepts/routage-par-tache.md). Chacun reste un port
d'étude ordinaire, à donner partout où ce port est attendu.

```dart
final ports = buildRoutedStudyPorts(
  catalog: catalogue, // votre ZChatRouteCatalogPort
  routerId: 'standard',
  gate: MonGate(offre), // sans gate, tout est refusé
  taskKeys: const ZRoutedStudyTaskKeys(
    mindmap: 'mindmap',
    noteSummary: 'summary',
    explanation: 'explain',
    explanationStream: 'explain',
    podcast: 'podcast',
    flashcards: 'flashcards',
  ),
  flashcardHandlers: {'cartes-standard': monPort},
);
final generateur = ZChatFlashcardGenerator(ports.flashcards);
```

- Les **clés de tâche** sont les vôtres : celles que votre routeur déclare.
- Une génération va au port rangé sous le `handlerId` de la route, sinon sous
  son nom, sinon au repli de sa famille (`flashcardFallback`…). Sans port, elle
  échoue avec `ZNotFoundFailure`.
- Une carte mentale ou une explication peut nommer un `routeId` : il passe avant
  le nom de la route, jamais avant le `handlerId`, et votre port le reçoit. Le
  résumé, le podcast et les flashcards arrivent tels quels : leur `routeId` ne
  change pas le port choisi.
- **Votre port ne reçoit ni le modèle ni les paramètres de la route.** Déclarez
  un port par route, ou relisez le catalogue.

## Types clés

| Type | Rôle |
|---|---|
| `ZChatFlashcardGenerator` | Câble un port de génération existant sur un message ou une conversation. |
| `zChatMessageGenerationRequest` / `zChatConversationGenerationRequest` | Construisent la requête de génération. |
| `ZStudyPoolRequest` / `ZStudyPool` / `zBuildStudyPool` | Constitution du pool de session dédoublonné. |
| `kZChatStudyLaunchModes` | Les modes offerts par un parcours « commencer à apprendre » : apprentissage, répétition espacée, examen blanc. |
| `buildRoutedStudyPorts` / `ZRoutedStudyPorts` / `ZRoutedStudyTaskKeys` | Les six ports d'étude routés, leur câblage en une expression et les clés de tâche attendues. |
| `ZChatRoutedFlashcardGenerationPort` et les cinq autres `ZChatRouted…Port` | Un seul port d'étude routé, quand une seule génération passe par le catalogue. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_chat_study/README.md) — installation, démarrage rapide, API complète.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
- [Routage par tâche](../concepts/routage-par-tache.md) — le catalogue, le gate et la résolution que partagent le chat et l'étude.
- [zcrud_chat_kernel](zcrud_chat_kernel.md) — le domaine pur de conversation, source du mapper.
- [zcrud_study](zcrud_study.md) — les ports de génération et l'écran de session.
