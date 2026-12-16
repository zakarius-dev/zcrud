---
title: "Conception de l'epic {N} : {titre}"
type: build-epic
chantier: '' # initiative-<chantier>
epic: {N} # id de l'épopée dans tickets.toml
tranche: '' # facultatif : nom de la tranche (ex. demo, jalon-1)
stories: [] # refs N.M, dans l'ordre d'implémentation
created: '{date}'
status: 'draft' # draft | validee | en-cours | implemente | revue | done | bloquee | suspendue
baseline: '' # HEAD avant la note de conception
---

<!-- Gabarit de note de conception (build-epic). 80 à 150 lignes. Supprimer les commentaires en le remplissant.
     Le texte des stories fait foi : ne pas le recopier, ne pas le découper en tâches. -->

## But et approche

<!-- Deux à quatre phrases : ce que l'epic livre, et comment, à grands traits. -->

## Invariants

**Toujours :** <!-- invariants du produit concernés par l'epic (voir projet.md) -->

**Jamais :** <!-- hors périmètre et approches interdites -->

## Conception d'ensemble

<!-- Ce que toutes les stories partagent : modèles et schéma, paquets et modules touchés,
     contrats entre couches (API, commandes, événements), conventions propres à l'epic. -->

## Arrêts humains

<!-- « - <clé> — <action attendue du PO> — <bloquant | groupable> », ou « aucun ». -->

## Décisions

<!-- Ajout seul. Datées : « AAAA-MM-JJ — <décision> (story X.Y) ». -->

## Questions ouvertes

<!-- Remplie à la conception, vidée à la validation (réponses dans « Décisions »). -->

## Journal

<!-- Ajout seul, une ligne par story commitée : « <date> — N.M — <à savoir pour la suite, ou RAS> ».
     Plus une entrée « Fin d'implémentation » (risques, points à relire). -->
