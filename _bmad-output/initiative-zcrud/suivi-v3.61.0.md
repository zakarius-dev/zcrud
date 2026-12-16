# zcrud au 25 octobre 2026 · v3.61.0

**La version de référence est [v3.61.0](../../docs/handoff-v3.61.0.md), commit `6771628ad`.** Les 42 manifestes de packages à ce tag indiquent `3.61.0`. La distribution repose sur les tags Git. Les commits de migration BMAD ultérieurs ne changent pas cette version.

[Initiative](initiative-zcrud.md) · [Épopées](tickets/tickets.toml) · [Registre des 193 commits](livraisons.md) · [Sprint v6 figé](archive-v6/sprint-status.yaml)

## État du travail

| Périmètre | Terminé | Bloqué ou en cours | Remplacé | Total |
|---|---:|---:|---:|---:|
| Épopées | 34 | 1 | 2 | 37 |
| Stories issues du sprint | 186 | 7 | 3 | 196 |
| [Dossier Lex CR-102/103](../backlog/story-cr-102-103-release.md) | 1 | 0 | 0 | 1 |

Les sept stories que la vue agrégée range dans `in-progress` ont le statut précis `blocked`. Aucune story n’est prête au développement ou en revue. Les 33 rétrospectives réalisées reposent sur 29 rapports, dont une rétrospective commune aux cinq épopées FP.

### Points en attente de preuve externe

| Ticket | Dépendance | Preuve attendue |
|---|---|---|
| [e1-5-revocation-cle-google-maps](tickets/epic-fondations-monorepo/tickets/story-e1-5-revocation-cle-google-maps-plan.md) | Propriétaire Google Cloud | Confirmation de révocation, sans divulguer de clé. |
| [e7-2-reflectablecodec-zcrudregistry-bootstrap](tickets/epic-integration-dodlp/tickets/story-e7-2-reflectablecodec-zcrudregistry-bootstrap-plan.md) | DODLP | Validation côté application de la tâche « `ReflectableCodec` + `ZcrudRegistry` au bootstrap ». |
| [e7-3-migration-ecrans-generiques-imports](tickets/epic-integration-dodlp/tickets/story-e7-3-migration-ecrans-generiques-imports-plan.md) | DODLP | Validation côté application de la tâche « Migration des écrans génériques + imports (par lots) ». |
| [e7-4-verification-parite](tickets/epic-integration-dodlp/tickets/story-e7-4-verification-parite-plan.md) | DODLP | Validation côté application de la tâche « Vérification de parité (SM-2) ». |
| [e8-2-migration-ecrans-admin](tickets/epic-integration-lex/tickets/story-e8-2-migration-ecrans-admin-plan.md) | Lex Douane Admin | Validation côté application de la tâche « Migration de ≥3 écrans admin (article/code/tec) ». |
| [e8-3-non-regression-resolution-contraintes](tickets/epic-integration-lex/tickets/story-e8-3-non-regression-resolution-contraintes-plan.md) | Lex Douane Admin | Validation côté application de la tâche « Non-régression de résolution & contraintes lex ». |
| [es-11-3-suppression-data-crud-legacy-god-controller](tickets/epic-binding-get/tickets/story-es-11-3-suppression-data-crud-legacy-god-controller-plan.md) | IFFD | Validation côté application de la tâche « Suppression du `data_crud` legacy + god-controller (apparence préservée) ». |

Les bindings E7 et E8 ont été remplacés par ES-11 et ES-10. La grille EX-UI.4 est déjà couverte par le cœur. L’état de ces dossiers concerne le périmètre zcrud. Un tag publié ne prouve ni la migration d’un hôte ni la révocation d’une clé.

## Changements à retenir depuis le dernier sprint

Le sprint s’arrêtait à `v0.31.0`. Le registre ajoute 72 tags de la série 0.x, 12 de la série 1.x, 6 de la série 2.x et 63 de la série 3.x. Il conserve les corrections et les notes intermédiaires sans les compter comme des stories revues.

- [v0.31.1](../../docs/handoff-v0.31.1.md) corrige la cible tactile des pièces jointes signalée à la fin du chantier Chat.
- [v1.0.0](../../docs/handoff-v1.0.0.md) préserve les lignes au tri et permet un dépôt en lecture seule.
- [v2.0.0](../../docs/handoff-v2.0.0.md) affiche par défaut les sous-listes en tableau.
- [v3.0.0](../../docs/handoff-v3.0.0.md) change le rendu par défaut du menu d’actions en grille et corrige une régression de la couche étude.

### Dernières livraisons Lex

| Version | Demandes documentées | Résultat |
|---|---|---|
| [3.55.0](../../docs/handoff-v3.55.0.md) | 102–103 | Apprentissage confirmé et instantané des cartes visibles |
| [3.56.0](../../docs/handoff-v3.56.0.md) | 104–114 | Tour de chat, citations, carnet et export PDF |
| [3.57.0](../../docs/handoff-v3.57.0.md) | 115–124 | Flux segmenté, citations, PDF et cache par compte |
| [3.58.0](../../docs/handoff-v3.58.0.md) | 125–131 et 140–143 | Tour adopté, menus et stockage cloisonné |
| [3.59.0](../../docs/handoff-v3.59.0.md) | 144–153 | Ajustements des intégrations Lex et des dépendances |
| [3.60.0](../../docs/handoff-v3.60.0.md) | 162 | Ancrage du tour adopté dans le fil |
| [3.61.0](../../docs/handoff-v3.61.0.md) | 163–171 | Feuille de choix, recherche persistante, état vide et compatibilité Firestore 7 et analyzer 14 |

Les intervalles absents ne reçoivent aucun statut par déduction. Dans la version 3.61.0, un toucher suffit pour confirmer une sélection simple. Le lecteur Markdown garde des limites de fidélité. Les applications doivent conserver les contournements encore nécessaires. Les fenêtres de compatibilité ne signifient pas que toutes les dépendances du workspace ont changé de version.

## Reproduire le point de suivi

```sh
uv run _bmad/method/scripts/tickets.py --project-root "$PWD" status _bmad-output/initiative-zcrud
uv run _bmad/method/scripts/tickets.py --project-root "$PWD" trace _bmad-output/initiative-zcrud
git rev-list --count v0.31.0..v3.61.0
git tag --merged v3.61.0 --no-merged v0.31.0
```

Les états proviennent du sprint et des plans historiques. La migration documentaire ne réexécute pas les tests Flutter des releases.
