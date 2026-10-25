# Handoff v3.61.0 — feuille de choix, recherche, état vide, Firestore 7 et analyzer 14

Release du 2026-10-25, tag `v3.61.0`. Origine : Lex CR-163 à CR-171. Aucun document déjà persisté n'est invalidé.

Les compensations de `docs/handoff-v3.60.0.md`, `docs/handoff-v3.59.0.md` et `docs/handoff-v3.58.0.md` qui n'ont pas encore été retirées le restent : cette note ne les annule pas.

Le mode de confirmation d'une sélection simple, demandé puis retiré, n'existe pas. Le toucher confirme et ferme.

Le lecteur Markdown ne fournit pas un rendu Markdown sans perte. Un hôte qui contourne les pertes du codec ne retire pas ce contournement.

## Hôte passif

Un hôte qui n'appelle pas les paramètres nouveaux compile encore.

- Sans matcher, section, option épinglée, tuile, grille, barre de saut ni groupe, la feuille de choix reste une liste filtrée sur le libellé.
- Sans `persistent`, la recherche d'app-bar apparaît encore au toucher de la loupe.
- Sans `card` ni les autres paramètres de la variante, l'état vide reste centré.
- Sans `onLinkTap`, le lecteur ouvre les liens comme avant.
- Firestore 6 et analyzer 13 restent des résolutions valides. Le workspace reste sur `cloud_firestore` 6.10.0, `firebase_core` 4.15.0 et analyzer 13.3.0.

Le select simple est désormais un `DropdownButton` piloté par la valeur courante. Un test ou un repérage qui cherchait un `DropdownButtonFormField` sur ce select doit chercher un `DropdownButton`. Le champ relation n'a pas changé de widget.

## Hôte qui compensait

Retirer la compensation, sinon elle s'ajoute au comportement natif.

| Compensation locale | Retrait |
|---|---|
| Clé ou génération relevée pour qu'un refus dans la même trame réaffiche l'ancienne valeur | Rien : le select lit `value` à chaque reconstruction. |
| Feuille de choix locale (filtre par alias, sections collantes, options épinglées, tuile ou grille, saut de section, groupe repliable) | `showZChoiceSheet`, ou les mêmes paramètres sur `ZSelectFieldWidget`. |
| Section de liste recopiée en sliver, en-tête épinglé, éléments construits même repliés | `ZCollapsibleSliverSection`. |
| Champ de recherche toujours visible, recherche seulement à la touche, action en bout de champ, bande sous l'app-bar | `ZAppBarSearchConfig.persistent`, `onSubmitted`, `trailing`, et `ZSearchHeader.sliver`. |
| Carte d'état vide locale (ton, deux actions, alignement au début, titre séparé du message) | `ZEmptyState` avec `card`, `tone`, `secondaryAction`, `alignStart`. |
| Ouverture des liens `sh://` ou `lexpos://` avant le lecteur | `onLinkTap`. Retourner `true` si le lien est traité. `false` l'ouvre encore. |
| Contrainte forcée de `cloud_firestore` 6 ou d'analyzer 13 imposée par le socle | Retirer le forçage si l'hôte veut la 7 ou la 14. Les deux fenêtres compilent. |

`zcrud_chat_firestore` suit la même fenêtre Firestore que `zcrud_firestore`. `fake_cloud_firestore` 4 continue d'exiger la 6 pour les tests du socle.

## Versions

Les 42 versions de packages et leurs dépendances internes sont alignées sur `3.61.0`. La recette `docs/private-git-consumption.md` épingle `v3.61.0`. Les outils `tool/binding_conformance` et `tool/reserved_keys_gate` restent en `0.0.1`. Pas de publication pub.dev, pas de dépôt hôte, pas de site.
