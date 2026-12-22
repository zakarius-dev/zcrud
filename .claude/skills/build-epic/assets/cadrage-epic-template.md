---
title: "Cadrage de l'epic {N} : {titre}"
type: build-epic
chantier: '' # initiative-<chantier>
epic: {N} # id de l'épopée dans tickets.toml
tranche: '' # facultatif : nom de la tranche (ex. demo, jalon-1)
stories: [] # refs N.M, dans l'ordre d'implémentation
created: '{date}'
status: 'draft' # draft | en-cours | implemente | revue | done | bloquee | suspendue (validee : anciennes notes)
baseline: '' # HEAD avant la note de cadrage
---

<!-- Gabarit de note de cadrage (build-epic). Une page au plus : 30 à 60 lignes. Supprimer les commentaires en le remplissant.
     Le texte des stories fait foi : ne pas le recopier, ne pas le découper en tâches. -->

## But et approche

<!-- Deux à quatre phrases : ce que l'epic livre, et comment, à grands traits. -->

## Invariants en jeu

<!-- Seulement ceux de projet.md que l'epic risque de casser, une ligne chacun. « aucun » sinon. -->

## Arrêts humains

<!-- « - <clé> — <action attendue du PO> — <bloquant | groupable> », ou « aucun ». -->

## Décisions

<!-- Ajout seul. Datées : « AAAA-MM-JJ — <décision> — <raison> (story X.Y) ». Réponses du PO comprises. -->

## Questions ouvertes

<!-- Choix visibles du PO que rien ne tranche. Vidée quand il a répondu (réponses dans « Décisions »). -->

## Journal

<!-- Ajout seul, une ligne par story commitée : « <date> — N.M — <à savoir pour la suite, ou RAS> ».
     Plus une entrée « Fin d'implémentation » (risques, points à relire). -->
