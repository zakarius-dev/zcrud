---
title: "Concept : routage par tâche"
description: Un catalogue de routeurs IA déclaré — fournisseur et modèle par tâche, gouvernance par plan refusant par défaut, catalogue récupérable avec TTL et cascade.
sidebar_position: 8
---

# Routage par tâche

Une application de chat IA ne parle pas à « un modèle » : elle exécute des
**tâches** — répondre, résumer, générer des flashcards — et chaque tâche
peut appeler un fournisseur, un modèle, des replis et des paramètres
différents. Deux modes de transport coexistent : un point d'entrée unique à
corps riche, et **une route par intention**. zcrud prend en charge les deux.
Le second porte naturellement la **gouvernance** (une route se rattache à un
plan d'abonnement) et la **déclaration par tâche**. Les identifiants de
fournisseur et de modèle restent opaques : le socle ne les interprète jamais.

Tout le domaine vit dans [zcrud_chat_kernel](../paquets/zcrud_chat_kernel.md#routeurs) ;
la moitié écran dans [zcrud_chat](../paquets/zcrud_chat.md#routage) ; la
persistance Firestore dans
[zcrud_chat_firestore](../paquets/zcrud_chat_firestore.md).

## L'entité : `ZChatRouter` {#entite}

Un **routeur** est une entité canonique : identité, activation, `tier`
opaque (le plan requis), un modèle et des replis **racine**, et des
`routes` — une par tâche (`ZChatRouteSpec`). Chaque modèle est nommé par un
`ZChatModelRef {providerId?, modelId}` : le fournisseur voyage **par tâche
et par repli**. Une route peut aussi porter un nom, un gestionnaire
(`handlerId`), un budget de calcul, des paramètres et des jetons d'accès
exigés.

L'entité est **éditable par l'éditeur zcrud sans code hôte** :
`registerZChatRouter(registry)` enregistre son codec et ses `ZFieldSpec`. Un
écran d'administration des routeurs est alors un
[`ZCrudScreen<ZChatRouter>`](../paquets/zcrud_screen.md) de quelques lignes,
routes en sous-listes et replis en sous-listes imbriquées.

## La résolution : par `style.kind` {#resolution}

La clé de tâche d'une requête est le **`kind` de son style** ; pour un
artefact sans style, c'est la clé de l'artefact. La résolution
(`ZChatRouteResolution.from(router, taskKey)`) cherche la route de cette
tâche et replie sur la racine — le couple (modèle, replis) replie
**ensemble**, jamais le modèle d'une route avec les replis de la racine.

Appliquée à une requête, la résolution ne recouvre jamais un choix explicite :

| Donnée | Ordre de priorité |
|---|---|
| modèle et fournisseur | celui que la requête nomme, puis le repli choisi par l'utilisateur, puis la route, puis la racine |
| budget de calcul | requête, puis route, puis racine |
| paramètres (`extra`) | requête, puis route, puis racine, clé par clé |

La résolution s'exécute **dans le cycle d'envoi** du contrôleur — avant
l'état, le message optimiste et tout appel de port : la requête qui part est
déjà routée, et aucun site d'appel ne recopie « le modèle courant ».

Deux cas sont refusés sans appeler le port : aucun routeur n'est encore
chargé, ou la tâche n'est pas déclarée et la racine est vide. Le socle ne
fabrique jamais un modèle.

## La gouvernance : refus par défaut {#gouvernance}

`ZChatRouteGate` répond à une seule question : cette tâche est-elle
autorisée pour ce palier et ces jetons d'accès ? Le défaut est
**`ZDenyAllChatRouteGate`** — un
catalogue déclaré **sans** gate refuse tout envoi, avec le code
`upgradeRequired` ; l'ouverture se déclare
(`const ZAllowAllChatRouteGate()`), elle n'est jamais un défaut silencieux
(même posture que l'ACL de l'écran CRUD,
[AD-16](invariants.md#ad-16)). Un refus laisse la saisie **intacte** :
l'échec est publié, rien n'est perdu.

Le gate client est un contrôle de confort : il évite d'envoyer une requête
condamnée. **L'autorité est le serveur.** Le socle ne lit aucun statut HTTP :
votre adaptateur traduit le refus du serveur avec
`zChatFailureFromWire({'code': 'upgradeRequired'})`, et l'interface le
présente alors comme un refus du gate. Pour montrer un routeur inaccessible
sans le laisser choisir, déclarez son option `locked: true`
(`ZChatModelOption`).

## Le catalogue : récupérable, avec repli déclaré {#catalogue}

Les routeurs viennent d'où l'application décide, par **sources composables** :

| Source | Rôle |
|---|---|
| statique | `ZChatStaticRouteCatalogSource` — des routeurs déclarés dans le code |
| sur dépôt | `ZChatRepositoryRouteCatalogSource` — un `ZReadOnlyRepository<ZChatRouter>` : Firestore via [zcrud_chat_firestore](../paquets/zcrud_chat_firestore.md), ou tout autre |
| distante | `ZChatRemoteRouteCatalogSource(open:, decode:)` — l'hôte ouvre et authentifie le HTTP, le socle décode |

Le **décodeur est défensif** ([AD-10](invariants.md#ad-10)) : un routeur
illisible est écarté et signalé au journal (`log:`), les autres passent. Les
formes de document se **déclarent** par une `ZChatRouteCatalogShape` :
canonique, objet de routes nommées, ou paires à suffixe comme
`<tâche>Model`/`<tâche>FallbackModels`. `taskAliases` traduit les noms de
tâche d'un document vers les clés de style réelles, en un seul endroit.

Au-dessus des sources : `ZChatTtlRouteCatalog` (TTL, cache négatif, service
du **périmé** plutôt que rien sur panne distante, invalidation ciblée) et
`ZChatCascadeRouteCatalog` (les sources dans l'ordre déclaré ; une panne
distante passe à la suivante ; une panne du store local remonte ;
l'épuisement rend le repli **déclaré par l'hôte**, sinon un échec — le socle
n'invente jamais un routeur par défaut).

Quand le même dépôt sert à administrer et à lire,
`ZChatInvalidatingRouterRepository` vide l'entrée du cache après chaque
écriture réussie : le changement se voit sans attendre la fin du TTL.

## La session : partagée par le Chat et le Notebook {#session}

Côté écran, `ZChatRouteSession` (possédée par l'hôte) expose des tranches
granulaires — le routeur choisi, et **la route de chaque tâche** : seule la
route qui change notifie ([AD-2](invariants.md#ad-2)). Aucun membre de la
session n'envoie quoi que ce soit ; l'envoi reste au contrôleur, la
répartition aux **ports routés** (`handlerId → providerId → routeName →
repli`).

```dart
final session = ZChatRouteSession(
  catalog: ZChatCascadeRouteCatalog(
    sources: [
      ZChatTtlRouteCatalog(
        ZChatRepositoryRouteCatalogSource(depot),
        ttl: const Duration(minutes: 10),
      ),
      ZChatStaticRouteCatalogSource([routeurEmbarque]),
    ],
  ),
  gate: MonGate(offre),            // sans gate, tout est refusé
  initialRouterId: 'standard',
);
```

Créez-la hors de `build` et libérez-la par `dispose()`.

Les deux écrans assemblés — conversation et Notebook — partagent le même
assembleur : la même session alimente le sélecteur de routeur du composer et
le choix du repli par tâche dans la feuille de réglages. Sans session ni
résolveur, le port reçoit telle quelle la requête du builder.

Un écran qui reçoit votre propre contrôleur (`controller:`) ne route pas à sa
place : construisez ce contrôleur avec `routeResolver: session.resolve` et,
pour un Notebook, `artifactRouteResolver: session.resolveArtifact`.

## Voir aussi

- [zcrud_chat_kernel](../paquets/zcrud_chat_kernel.md#routeurs) — l'entité, la résolution, le gate et les sources.
- [zcrud_chat](../paquets/zcrud_chat.md#routage) — la session, les ports routés et le câblage dans le cycle d'envoi.
- [zcrud_chat_firestore](../paquets/zcrud_chat_firestore.md) — la persistance du catalogue.
- [zcrud_chat_study](../paquets/zcrud_chat_study.md) — les générations d'étude servies par les mêmes routes.
- [Invariants d'architecture](invariants.md) — AD-2, AD-10 et AD-16, à l'œuvre ci-dessus.
