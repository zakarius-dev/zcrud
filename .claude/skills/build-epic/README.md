# build-epic — installation dans un projet

> Copie reprise de Lex Douane le 2026-12-16 et adaptée à zcrud : `projet.md` (initiative `zcrud`, vérification composée par paquet, invariants AD, aucun push sans consigne), relecteur unique avec contrôle par mutation, revue renforcée multi-lentilles sur déclencheur ou sur demande.

Flux d'implémentation **epic par epic** pour Claude Code. Il remplace le cycle story par story (plan, dev, revue à chaque story) :

1. **Conception** : un sous-agent écrit une note courte (80-150 lignes) ; le product owner la valide.
2. **Implémentation** : le **même** sous-agent implémente tout l'epic, un commit par story.
3. **Revue** : un relecteur neuf lit le diff complet face au texte des stories (HIGH/MEDIUM vérifiés seulement) ; correcteur neuf s'il y a un HIGH, sinon l'implémenteur corrige les MEDIUM.
4. **Clôture** : vérification lourde une seule fois, stories à `done` par `tickets.py mark`. Arrêts humains groupés tous les 2-3 epics.

La session principale orchestre seulement : elle ne lit ni n'écrit de code, ce qui lui permet de tenir plusieurs epics.

## Prérequis

- BMAD 7 avec le module `method` (`_bmad/method/scripts/tickets.py`) et un arbre de tickets : `initiative-<chantier>/tickets/epic-<slug>/tickets/tickets.toml`.
- Une vérification qui rend un code non nul à la moindre erreur (`projet.md`).
- Facultatif : `bmad-retrospective` (v7) pour la Phase 4, `bmad-code-review` pour la revue renforcée.

## Utilisation

- Seul fichier propre au projet : **`projet.md`** (product owner, arbre de tickets, vérification, invariants, arrêts humains, git).
- Lancer : `/build-epic zcrud <N>`, N étant l'id de l'épopée dans `_bmad-output/initiative-zcrud/tickets/tickets.toml`.
