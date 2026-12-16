---
type: "epic"
title: "Conversation, diffusion et outils d’étude"
parent: "initiative-zcrud"
status: "done"
covers: ["R130"]
after: []
risk: "low"
---

# Conversation, diffusion et outils d’étude

## Description

Les applications partagent un modèle de conversation neutre et des ports de diffusion. Le noyau zcrud_chat_kernel reste indépendant des moteurs de rendu, du transport et des outils de révision.

## Outcome

Un hôte peut restituer un fil, relire une transcription et préparer des cartes de révision sans imposer ses dépendances au noyau.

## Requirements

- R1 (parent R130) — Conversation, diffusion et outils d’étude

## Constraints

- C1 — Isoler les dépendances des satellites et préserver la compatibilité des données persistées.
- C2 — Ne reconstruire que les champs concernés. Préserver la sélection, le focus, le thème, les traductions et le sens de lecture.

## Done when

- Vérifier les capacités suivantes dans les plans associés.
  - modèle de conversation neutre (`zcrud_core`)
  - Relocalisation kernel
  - contrat d'action de message (`zcrud_core`)
  - Ports ia
  - Reprise et effort
  - Controller
  - Rendu neutre
  - Menu decouple
  - Seam conversation
  - Migration menu
  - Attachments export
  - Adapter syncfusion
  - Rag confiance configuration
  - Conversation vers srs
  - Rendu enrichi diffusion
  - Saisie assistee
- Pour les nouvelles stories, vérifier les critères, la génération, l’analyse et les tests, puis consigner la revue et les corrections.

## References

- parent — _bmad-output/initiative-zcrud/initiative-zcrud.md

## Notes

Épopée v6 `epic-chat`.

Retrospective: epic-chat-retrospective.md
