# Points douteux — préparation de v4.0.0

Relevé du 2026-12-24, sur `c2bae0b20`. Tout a été établi par lecture : aucun test ni build joué.

## 1. À trancher ou à faire avant le tag

1. **Section « Vérification » du handoff à compléter** : les résultats du balayage en cours n'y sont pas.
2. **« Compilation de toute l'application » chez DLCFTI** : la copie isolée contient un test, `test/_compile_test.dart`, qui importe `main.dart`, et son dossier `build/` ne porte que des sorties de test. C'est une compilation Dart, pas un build Android ni web. Le handoff le dit.
3. **DLCFTI, Android** : `android/app/build.gradle:59` déclare minSdk 23. `google_maps_flutter_android` 2.19.12, déjà dans son verrou, et 2.21.0 demandent 24. Le problème précède v4.0.0 ; un build est à faire.
4. **DODLP ne compile pas sans geste** : `dodlp_z_acl.dart:165` est un `switch` sans défaut sur `ZCrudAction`, et `move` manque depuis `v3.26.0`. Aucun rapport ne le signale. Certain à la lecture, non compilé.
5. **`flutter_cache_manager_firebase`** (DODLP, DLCFTI) : sa dernière version publiée, 2.2.0, borne `firebase_storage` sous 14. Firebase génération 5 demande la 14. L'override passe la résolution ; la compilation est inconnue.
6. **lex_douane, risque actuel** : `syncfusion_* ^35.1.37`, `pubspec.lock` ignoré par git, aucun paquet zcrud pour borner. Une résolution neuve peut prendre une version où le thème sombre est illisible. À signaler sans attendre la montée. Non reproduit chez lex.
7. **`zcrud_riverpod` est déclaré mais jamais importé** par DODLP, IFFD et lex (grep des imports vide). Le retirer éviterait Riverpod 3.5 ; à arbitrer, puisque la consigne est de tout monter.

## 2. Affirmations du handoff non vérifiées par exécution

- Tableaux de montée de DODLP, lex et IFFD : contraintes lues dans leurs `pubspec.yaml`, dans le cache de paquets et sur pub.dev. **Aucune résolution jouée.**
- IFFD, générateurs : `auto_route_generator` 10.6.0 (analyzer 10 à 13), `freezed` 4.0.1 (13 et 14) et `riverpod_generator` 4.0.10 (13 et 14) se recouvrent sur analyzer 13. Compatibilité de l'ensemble non essayée.
- `hide Type` chez IFFD : sept fichiers trouvés par grep. Il peut y en avoir d'autres. Chez DODLP, aucun trouvé.
- DODLP, cinq écrans sans tri d'en-tête : sources sur dépôt et absence de `query` vérifiées ; leur comportement ne l'est pas.
- La largeur de 340 dp qui évince une colonne est mesurée chez DLCFTI, déduite pour DODLP (même réglage).
- « Essayer 1400 » pour les surfaces de test : non joué.
- Le test de contrat du dépôt proposé aux hôtes n'a pas été exécuté.
- Contraste 1,08 sous Syncfusion 36 : repris du rapport D1 et du commentaire des `pubspec.yaml`.
- Perte de la sélection de la page 1 avec un pager : lue dans `_handleSelectionChanged`, non testée.
- `ZIntlNumberDisplayFormatter` a été mis au point sur `intl` 0.20. DLCFTI force `intl ^0.18.1` par override : son rendu y est inconnu.
- `lib/modules/zcrud/`, `test/` et `docs/` de DLCFTI ne sont pas suivis par git : les numéros de ligne valent pour l'arbre de travail du jour.

## 3. Rapports contredits par le code à HEAD

| Rapport | Affirmation | État réel |
|---|---|---|
| `lot4-grille` | inverser le sens d'une clé la déplace en fin de priorité ; de deux colonnes de même clé, seule la première est indiquée | corrigé par `050d45450` : le rang ne change pas, les deux colonnes sont indiquées |
| `lot4-ecran` | `rowColor` qui lève n'est pas gardé ; le tri suit tout onglet rejoint | gardé ; un tri d'en-tête ne suit que là où l'en-tête l'offre |
| `c1-coeur` | `ZIntlNumberDisplayFormatter` n'implémente pas la précision imposée | implémentée par `430da113f` |
| `c1-coeur` | une mutation entre la lecture et l'état courant est toujours perdue | relue si l'état courant arrive après la réponse (`401cef75c`) ; reste le cas inverse |
| `c2-grille` | le PDF Markdown efface les caractères hors police | corrigé par `430da113f` |
| `c3-ecran` | le groupement des lectures est fait dans le dépôt décoré | remplacé par `ZListController.setQuery` |
| `d1-deps` | les paquets déclarent `sdk: ^3.12.2` | `^3.13.0` à HEAD |
| `d1-deps` | cause de « Date de sortie » non établie | établie : la largeur de 340 dp, figée |
| `cadrage-correctifs-socle` | « aucune rupture d'API » | `ZCurrencyFormat.textFor` a deux paramètres de plus : une redéfinition casse |

## 4. Documentation devenue fausse ou incomplète

- `zcrud_core/lib/src/presentation/list/z_row_tint.dart`, doc de `ZRowTint` : dit qu'un rendu peut ne repeindre « que sur écart », alors que `ZListInteraction.tintFor` demande une relecture à chaque nouvelle interaction.
- `packages/zcrud_export_pdf/README.md:72-74` : « tout autre caractère devient `?` ». Les caractères courants prennent un équivalent, et `fontBytes` vaut maintenant pour le tableau et le Markdown.
- `packages/zcrud_intl/README.md` : `ZIntlNumberDisplayFormatter` absent.
- `packages/zcrud_get/README.md:80` : `ZStudyWatchController.error` absent.
- `docs/site/paquets/zcrud_screen.md` : `headerSort`, `searchSubject`, `mutationScope` absents ; la teinte en tableau et le suivi de `sortBy` / `filterBy` entre onglets n'y sont pas dits.
- `docs/site/paquets/zcrud_list.md` : « toutes opt-in » ; la colonne d'actions figée ne l'est pas. Tri d'en-tête et teinte absents.
- `docs/site/concepts/architecture-hexagonale.md` : le port `ZRepository` y est décrit sans l'obligation d'émettre l'état courant.
- `tool/compat_check/README.md:32-36` : cite analyzer 8, build 3 et `json_serializable` 6.11 ; le `pubspec.yaml` est à 14.8, 5.0 et 6.15.
- `docs/private-git-consumption.md` : ne parle ni de la fenêtre Syncfusion, ni de `html`. Un primo-intégrant ne les découvrira que par le solveur ou à l'écran.
- Instructions du dépôt (fichier racine) : disent le rouge de `zcrud_generator` environnemental. Le rapport D1 mesure 214 tests verts sous `dart test`, après `generate` ; seul `flutter test` échoue.
- `docs/analyses/…/cadrage-correctifs-socle.md`, section 5 : « la grille est démontée à chaque requête » n'est plus vrai. Document daté, à laisser tel quel ou à annoter.
