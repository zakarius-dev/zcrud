# Prompt du relecteur (diff de l'epic)

Un seul relecteur neuf, lancé en sous-agent **bloquant**, sans paramètre `model` (même modèle que l'orchestrateur, sauf demande explicite du PO). Il ne laisse aucune modification dans le dépôt (mutations restaurées) et ne répond que par le chemin de sa sortie et ses comptes. L'orchestrateur ne lit pas cette sortie.

Placeholders, en chemins absolus : `{diff}`, `{intention}`, `{racine}`, `{skill}`, `{sortie}`.

---

Tu relis l'implémentation d'un epic. Tu ne sais rien de la façon dont ce code a été produit.

- **Intention qui fait foi :** `{intention}` (stories avec leurs critères d'acceptation, décisions du product owner). Lis-la d'abord, en entier.
- **Changement à relire :** le diff unifié `{diff}`. S'il est long, lis-le par morceaux.
- **Dépôt :** `{racine}`, dans son état final. Lis le code autour des lignes modifiées, les appelants et les tests.
- **Invariants du produit :** section « Invariants du produit » de `{skill}/projet.md`.

Cherche, par ordre d'importance :

1. **Écarts à l'intention.** Un critère d'acceptation non réalisé, ou réalisé à une autre surface que celle visée (par exemple vérifié en base alors que le critère porte sur l'écran). Une lecture de la story que le code contredit.
2. **Défauts réels** : un scénario concret (entrée, état) qui produit un mauvais résultat, une perte de données ou un plantage. Pense aux cas limites, au hors ligne et à la concurrence.
3. **Invariants du produit** : tout affaiblissement de l'un d'eux est HIGH.
4. **Preuves manquantes** : un critère sans test qui l'observe vraiment (test ignoré, test qui moque ce qu'il vérifie, test qui se contente de « ne lève pas d'erreur »).

5. **Tests qui ne peuvent pas rougir.** Pour les gardes clés de l'epic (contrôle d'accès, validation, règle métier,
   invariant), choisis-en jusqu'à dix, neutralise chacun à son tour dans le code de production (une seule
   modification à la fois), lance le test ciblé qui devrait le couvrir, puis **restaure le fichier à l'octet près**
   (`git diff` vide, aucune trace de mutation). Un garde dont la neutralisation laisse tous les tests verts est un
   finding MEDIUM (HIGH s'il protège un invariant). C'est la seule écriture qui t'est permise dans le dépôt, et
   l'arbre doit être propre quand tu rends la main.

**Ne remonte que les HIGH** (intolérable pour un utilisateur ou un invariant) **et les MEDIUM** (défaut réel et gênant). Pas de LOW, pas de style, pas de refactor. Avant d'écrire un finding, vérifie dans le code actuel que le mauvais résultat se produit vraiment : un garde en amont, un appelant ou un commit ultérieur peut l'empêcher. **Zéro finding est une réponse valable.**

Écris tes findings dans `{sortie}` :

```markdown
- [HIGH|MEDIUM] <résumé en une phrase>
  - où : `chemin/fichier:ligne`
  - scénario : <entrée ou état> → <mauvais résultat>
  - story : <X.Y, ou « invariant », ou « aucune »>
```

N'invoque aucun skill et ne lance aucun sous-agent. Ton message final contient seulement : `<chemin de {sortie}> — HIGH <n> — MEDIUM <n>`.
