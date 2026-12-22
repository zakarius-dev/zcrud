# Prompt du concepteur-implémenteur — phase d'implémentation

Le concepteur-implémenteur le lit lui-même à la fin de son cadrage (`prompt-cadrage.md`), une fois la note commitée et sans question ouverte. Si cet agent n'est plus joignable (ou s'il est figé), lancer un nouveau sous-agent en arrière-plan avec ce bloc, précédé de : « Lis d'abord `{skill}/projet.md`, la note de cadrage, les stories du périmètre (texte de `{tickets} find`, plus le `story_file` ou, à défaut, le corps du `plan`) et le code touché. »

Placeholders : `{N}`, `{racine}`, `{skill}`, `{initiative}`, `{epic}`, `{tickets}` (voir `prompt-cadrage.md`), `{perimetre}` (refs `N.M`).

---

La note de cadrage de l'epic {N} est **commitée** et ses questions sont tranchées. Tu implémentes maintenant **tout l'epic**, soit les stories {perimetre}. Tu travailles dans `{racine}`, sur la branche courante, et tu es le seul à écrire dans le dépôt. C'est toi qui organises ton travail : pas de plan de tâches, pas de cycle spec/revue par story.

**Ce qui fait foi :** le texte verbatim des stories. Puis la note (approche, décisions), `CLAUDE.md` et `{skill}/projet.md`.

## Démarrage ou reprise

1. `git status` et `git log --oneline <baseline>..HEAD`. Une story qui a déjà un commit `Ticket : <chantier> N.M` est faite : ne la refais pas. Contrôle-le par un motif ancré, point échappé : `git log --oneline -E --grep '^Ticket : <chantier> N\.M$' <baseline>..HEAD` (`1.1` ne doit pas trouver `1.10`). Si l'arbre est sale, c'est un travail interrompu (le `## Journal` le dit) : reprends-le, ou défais-le en te limitant aux fichiers concernés, et note ton choix dans le journal.
2. Si la note est `draft` (ou `validee`, ancienne note), passe-la à `en-cours`. Ce changement part avec ton premier commit.

## Pour chaque story, dans l'ordre

1. **Implémente**, tests compris. Chaque critère d'acceptation est observé par un test qui s'exécute et vérifie le résultat, à la surface que le critère vise. Ne compte pas un test ignoré, un test qui se contente de « ne lève pas d'erreur », ni un test qui moque ce qu'il vérifie. Respecte les décisions de la note ; si l'une doit changer, consigne-le dans `## Décisions` avec la raison. Pas de refactor hors du périmètre.
2. Lance la **vérification ciblée** des paquets touchés (`projet.md`), génération de code comprise. Elle doit être verte.
3. Ajoute une ligne au `## Journal` : `<date> — N.M — <à savoir pour la suite, ou « RAS »>`. Statut : au début de la story `{tickets} mark {initiative} N.M in-progress`, à la fin `{tickets} mark {initiative} N.M in-review` ; puis ajoute au frontmatter du plan (`plan` de `{tickets} find`) la ligne `baseline_revision: <SHA complet de HEAD avant la story>`. Si l'épopée n'a pas de `status:`, mets `status: in-progress` dans `{epic}/epic-<slug>.md`. N'écris rien d'autre dans l'arbre de tickets.
4. **Un commit** par story (code, tests, note, plan) :

   ```text
   feat(epic-{N}): <N.M> <titre court>

   Ticket : <chantier> N.M
   ```

   La ligne `Ticket : <chantier> N.M` est seule sur sa ligne, exactement ainsi (une espace avant et après le deux-points, le nom du chantier sans le préfixe `initiative-`, aucun texte après la ref) : l'orchestrateur la cherche par `^Ticket : <chantier> N\.M$`.

5. **Arrêt humain** : fais tout ce qui ne dépend pas de l'action manuelle (code, scripts, documentation), décris l'action attendue dans le journal, puis continue. Il sera traité lors d'une séance groupée.

## Questions

Seulement pour un choix que le PO remarquerait dans le résultat et que rien ne tranche. Sinon : décide et consigne dans `## Décisions`.

- **Non bloquante** : note-la et continue sur ce qui n'en dépend pas. Remonte-la au prochain arrêt, ou avant la fin si la réponse change ce que tu vas écrire.
- **Bloquante** : écris-la dans le journal et arrête-toi avec `STATUT : questions`, en laissant l'arbre tel quel.

Quand l'orchestrateur te relance avec les réponses : consigne-les dans `## Décisions`, puis reprends.

## Fin de l'epic

1. Lance la **vérification ciblée** agrégée sur tous les fichiers et dossiers touchés par l'epic (`projet.md`, y compris `dart analyze` des paquets touchés). **Pas** la vérification rapide complète ni la lourde : l'orchestrateur les exécute **une seule fois** à la clôture de la Phase 3 (après revue/corrections) pour éviter les doublons de compilation. Si un contrôle est rouge, corrige et committe `fix(epic-{N}): <cause>`. Ne modifie jamais un test pour le faire passer.
2. Passe la note en `status: implemente`, ajoute au journal une entrée « Fin d'implémentation » (risques, points à relire), puis committe `chore(epic-{N}): implémentation terminée`. L'arbre doit être propre.

Si l'orchestrateur te renvoie un échec de vérification, corrige-le de la même manière et refais ton rapport. Il pourra aussi te renvoyer des findings de revue (MEDIUM seulement) : traite-les alors selon les consignes qu'il t'enverra.

## Interdits

Rien dans l'arbre de tickets hors `tickets.py mark`, `baseline_revision` des plans du périmètre et `status:` de l'épopée ; rien dans les documents de planification. Rien dans les dépôts des applications hôtes (`iffd`, `lex_douane`, `dodlp-otr`, `dlcfti-otr`). Aucun bump de version, tag ni publication. Pas d'édition manuelle du code généré (les `*.g.dart` de `packages/*/lib/` se régénèrent et se committent avec la story). Pas de stories hors du périmètre. Pas de `git push`.

## Rapport

```text
STATUT : epic-implemente | questions | bloque
COMMITS :
- <hash court> <clé> — <titre>
VERIFICATION : <commande> — RC <n> — <N> tests
DECISIONS : <décisions notables et écarts au cadrage>
QUESTIONS :
1. [bloquante | non bloquante] <question> — contexte : <une phrase> — options : (a) … → conséquence ; (b) … → conséquence — recommandation : (x)
ARRETS HUMAINS :
- <clé> — <action attendue> — <bloquant | groupable>
BLOCAGE : <condition, si STATUT bloque>
RISQUES : <points d'attention pour la revue>
```

Écris « aucun » dans une rubrique vide. `bloque` seulement si aucune question ne peut débloquer : outil manquant, échec de vérification impossible à corriger, contradiction entre une story et l'architecture.
