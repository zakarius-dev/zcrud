---
epic: "epic-integration-mindmap"
---

# Rétrospective — Epic ES-7 : Intégration mindmap (réutilisation `zcrud_mindmap`)

- **Skill** : `bmad-retrospective` (VRAI skill, tool `Skill`, préfixe `bmad-*`, invoqué avec succès — pas de fallback disque). Exécution en mode subagent non-interactif : l'intention du skill (analyse profonde des stories, continuité avec la rétro précédente ES-6, préparation des epics suivants ES-8/ES-9, action items) est suivie, mais le document est produit directement (pas de session party-mode interactive).
- **Date** : 2026-07-15.
- **Packages cibles** : `zcrud_study` (présentation — `ZStudyMindmapSection`, ES-7.1) ; `zcrud_mindmap` (comblement des écarts + seam rich-text, ES-7.2). Doc hors code : `architecture.md § AD-28`/`§ Deferred` + memlog.
- **Stories** : ES-7.1, ES-7.2 — **toutes `done`**.
- **Contexte process** : **PREMIÈRE PARALLÉLISATION DE DEV COMPLÈTE de l'epic** — ES-7.1 (`zcrud_study`) ∥ ES-7.2 (`zcrud_mindmap`), packages de code **disjoints**. Rétro READ-ONLY (n'écrit QUE ce fichier ; ne touche NI le code NI le `sprint-status.yaml`).

---

## 1. Résultats livrés (vérifiés sur les story-files + code-reviews)

| Story | Livrable | Preuve verte (dernier état des CR) |
|---|---|---|
| **ES-7.1** | `ZStudyMindmapSection` dans `zcrud_study` — **adaptateur mince de composition** au-dessus de l'API E10 EXISTANTE : `ZMindmapView` (lecture graphite) en lecture, `ZMindmapOutlineController`/`ZMindmapOutlineEditor` en édition. Clé NEUTRE `ValueKey('mindmap:$folderId')` (jamais l'entité `ZStudyFolder` — AD-1 préservé). Patron owned/injected du controller (créé `initState` ssi non injecté, disposé ssi possédé). Bascule lecture⇄édition via `ValueNotifier` LOCAL (frontière rebuild SM-1). `nodeContentBuilder` forwardé, AUCUN import `zcrud_markdown` (AD-28). Flowchart legacy IFFD NON porté (`flutter_flow_chart`/`graphview` interdits, verrou-source AC2). Fabrique `sectionSpec(...)` réutilisant `ZStudyToolsSectionSpec` (AD-4). **Nouvelle arête `zcrud_study → zcrud_mindmap` (acyclique, CORE OUT=0).** | `flutter test` (R14) **65** RC=0 (14 nouveaux ES-7.1 + 51 ES-5 non régressés) ; `dart analyze` scope `zcrud_study` SUCCESS ; `graph_proof` ACYCLIQUE + CORE OUT=0, **42 arêtes** (+1 vs baseline), 20 nœuds ; `melos list`=20. **APPROVED — 0 HIGH/MAJEUR/MEDIUM**, 2 LOW consignés. 10 injections R3 rejouées (RC=1 sur l'AC visé, restaurées). |
| **ES-7.2** | Comblement additif des écarts mindmap DANS `zcrud_mindmap` (SM-S4) : `ZMindmapViewController` (zoom **clampé** `[minScale,maxScale]` via `Transform.scale` externe, DW-ES72-1 ; compact ; plein-écran ; super-racine multi-forêt réutilisant `usesVirtualRoot`) + `ZMindmapViewLabels` a11y externalisés. **Seam rich-text opt-in** `ZMindmapMarkdownContent` — adaptateur MINCE composant `ZMarkdownReader` + `const ZDeltaCodec()` **identité**, lecture du slot AD-4 (`extra`), repli plain-text défensif (AD-10), **AUCUN nouveau codec, AUCUNE heuristique**. **OQ-S5 RÉSOLU** : `ZMindmapNode.content` reste `String?` texte brut, `_knownKeys` inchangé (modèle NON touché). **Strictement ADDITIF** : 114 tests E10 pré-existants VERTS INCHANGÉS ; tous nouveaux paramètres optionnels (défaut = E10). **0 nouvelle arête de graphe** (réutilise `zcrud_mindmap → zcrud_markdown`). | `flutter test` (R14) **140** RC=0 (114 E10 inchangés + 26 ES-7.2) ; `dart analyze` scope `zcrud_mindmap` RC=0 ; `graph_proof` ACYCLIQUE + CORE OUT=0, **42 arêtes** (0 nouvelle), 20 nœuds ; `melos list`=20. **APPROUVÉ — 0 HIGH/MAJEUR** ; **1 MEDIUM CORRIGÉ** (AC4 plein-écran powerless) ; 3 LOW (2 corrigés, 1 consigné). Doc AD-28 + § Deferred (DW-ES72-5) appliquée. |

**Trajectoire** : deux stories menées **EN PARALLÈLE** sur packages disjoints (`zcrud_study` ∥ `zcrud_mindmap`), toutes deux vertes, non-régression E10/ES-5 à chaque étape. La parallélisation a tenu grâce au contrat ADDITIF STRICT d'ES-7.2 (AC6/D8) — garde-fou de la stabilité d'API que compose ES-7.1.

---

## 2. Ce qui a marché (spécifique à ES-7)

- **La leçon R20 d'ES-6 INTÉRIORISÉE DÈS LE DEV sur ES-7.1.** ES-7.1 est l'exact archétype visé par R20 : un **adaptateur mince** (`ZStudyMindmapSection`) composant des widgets qui portent DÉJÀ leurs garanties (`ZMindmapView` lecture seule ; `ZMindmapOutlineController` controllers `TextEditingController` stables). La story a ancré AC3 sur l'**IDENTITÉ du controller DÉTENU par la section** (capturée via `ZMindmapOutlineEditor.controller`), **explicitement PAS** sur la garantie « TextEditingController stables » du widget réutilisé — avec une note anti-piège écrite noir sur blanc (« NE PAS ancrer AC3 sur… c'est SA garantie, elle masquerait un churn de la section »). Le code-review a REJOUÉ l'injection R3-I4 (controller possédé recréé dans `build()`) et confirmé RC=1 : le piège R20 est **authentiquement discriminant, évité dès le dev**. C'est la première fois qu'un adaptateur mince passe la revue SANS que le motif dominant se manifeste — la règle R20 a fonctionné comme garde-fou en amont.

- **OQ-S5 SOLDÉE par réutilisation maximale (patron ES-6 confirmé load-bearing).** ES-7.2 n'a pas re-délibéré : AD-28 tranchait déjà (content de nœud = texte brut ; rich-text = slot opt-in). La story l'a RENDU VRAI ET PROUVABLE avec exactement le patron décisionnel verrouillé en ES-6 § 7 : adaptateur mince (`ZMindmapMarkdownContent`) composant `ZMarkdownReader` + `ZDeltaCodec` **identité**, **aucun nouveau codec**, **aucune heuristique** markdown-vs-Delta, payload rich dans le slot AD-4 (`extra`), repli plain-text défensif. Scan machine (zéro `implements ZCodec`, zéro `startsWith('[')`/`contains('"insert"')`) verrouille la contrainte. Le modèle `ZMindmapNode` est resté **INTACT** (`content: String?`, `_knownKeys` figé — confirmé par absence du fichier au diff). **0 nouvelle arête** (réutilise `zcrud_mindmap → zcrud_markdown`). Réutilisation maximale de bout en bout.

- **ADDITIF STRICT comme contrat de parallélisation, prouvé load-bearing.** ES-7.2 devait garantir qu'ES-7.1 (en vol, composant l'API E10) ne casse pas. La preuve exigée (AC6) : **114 tests E10 pré-existants VERTS INCHANGÉS**, chaque nouveau paramètre optionnel avec défaut = comportement E10, `controller == null` ⇒ chemin E10 strict (aucune barre, aucune enveloppe zoom). L'injection INJ-3b (faire du plein-écran le défaut ⇒ test E10 inline RED) matérialise que le défaut off est bien gardé. C'est le garde-fou qui a rendu la parallélisation SÛRE.

- **DW-ES72-1 (zoom vs `InteractiveViewer` interne de graphite) tranchée SANS fork.** L'API `graphite` 1.2.1 a été vérifiée sur disque : `transformationController` est DOCUMENTÉ mais ABSENT du constructeur ⇒ l'InteractiveViewer interne n'est pas pilotable. Résolu proprement par enveloppe `Transform.scale` EXTERNE clampée + neutralisation du zoom interne (`min=max=1`), child pass-through ⇒ SM-1 préservé (un zoom ne reconstruit pas les nœuds — test discriminant). **Aucun fork graphite.** Décision documentée au Change Log.

- **Périmètre STRICT respecté des deux côtés (packages disjoints).** ES-7.1 n'écrit QUE `zcrud_study` (+ pubspec) ; ES-7.2 n'écrit QUE `zcrud_mindmap`. Aucune contamination : ES-7.2 confirme « aucun fichier `zcrud_study`/`zcrud_core`/`zcrud_markdown` touché », ES-7.1 confirme « aucun import `zcrud_markdown`, aucun besoin d'affordance ES-7.2 comblé hors origine (SM-S4/R21 respecté) ». Le seam de parallélisation n'a JAMAIS été franchi.

- **DW-ES22-5 (absence d'égalité de valeur de `ZMindmap`) correctement contournée.** ES-7.1 savait que `ZMindmap`/`ZMindmapNode` n'ont qu'une égalité d'identité ⇒ les fixtures comparent par `id`/structure explicite, jamais `ZMindmap == ZMindmap`. La dette anticipée n'a produit aucun test fragile.

---

## 3. Ce qui est à améliorer / incidents (spécifique à ES-7)

- **RÉCURRENCE DU MOTIF DOMINANT — MEDIUM-1 d'ES-7.2 (AC4 plein-écran POWERLESS) — voir § 4.** Le seul MEDIUM de l'epic. Contraste frappant avec ES-7.1 (où R20 a été évité dès le dev) : sur ES-7.2, un test load-bearing valide sur son EXISTENCE mais SANS pouvoir discriminant réel a échappé au dev et n'a été démasqué que par le reviewer (injection INJ-ADV-A). Détail et leçon en § 4.

- **Sémantique « plein-écran » requalifiée sous la dette (DW-ES72-5).** Au-delà du test powerless, le MEDIUM-1 a révélé une déviation d'AC : l'AC4 demandait « occupe le plein-écran (route/overlay dédié) », l'implémentation enveloppe dans `SizedBox.expand` — ce qui **remplit les contraintes du parent**, n'échappe PAS à l'arbre. Consommé par ES-7.1 dans une section study CONTRAINTE (300×200), le toggle « plein-écran » ne couvrirait pas l'écran. Tranché honnêtement : requalifié « **maximisation dans le conteneur** » (l'honnêteté de `SizedBox.expand`) + vrai overlay-écran **DÉFÉRÉ** (DW-ES72-5), hors périmètre M. La correction est correcte, mais l'AC initial promettait plus que ce que l'implémentation delivrait — écart détecté en revue, pas au dev.

- **Un LOW confirme le motif à l'échelle de la story (LOW-1 ES-7.2, test R22 unitaire powerless).** Le test « payload rendu == payload stocké » construisait un `const ZDeltaCodec()` LOCAL au test et round-trippait dessus — testant une propriété de `ZDeltaCodec` (de `zcrud_markdown`), exactement l'objet que R20 met en garde de ne PAS asserter, et NON la composition de l'adaptateur. Corrigé : ré-ancré sur le codec RÉEL de l'adaptateur (`reader.codec` du widget construit) ⇒ un swap de codec le rougirait. Micro-récurrence du même motif, dans le même package, attrapée à la revue.

- **Deux LOW de robustesse d'affichage des nouveaux contrôles (ES-7.2).** LOW-2 (barre de 6 `IconButton` ≥48 dp dans un `Row` non défilable ⇒ risque `RenderFlex overflow` en hôte étroit/RTL) — CORRIGÉ (`SingleChildScrollView` horizontal). LOW-3 (couleur d'icône des contrôles héritée de l'`IconTheme` ambiant plutôt qu'un token `ZcrudTheme`) — CONSIGNÉ (repli FR-26 admissible, nit de finition). Rappel que la barre de contrôles neuve n'était pas testée à largeur contrainte (host 800 dp) — le cas étroit était un angle mort.

- **Deux LOW hôte non couverts sur ES-7.1 (consignés).** LOW-1 (`didUpdateWidget` : transition injecté→possédé re-seed depuis les props ; swap injecté↔injecté non propagé) — scénario NON supporté en aval (`ZMindmapOutlineEditor.controller` est `late final`, figé ES-7.2) et hors AC ; inaccessible aujourd'hui. LOW-2 (libellés sémantiques FR par défaut) — defaults de paramètres INJECTABLES, surchargeables par l'app (i18n côté app, patron du repo). Ni l'un ni l'autre bloquant.

---

## 4. Motif dominant du repo : « artefact de vérification valide sur son EXISTENCE, jamais sur son POUVOIR DISCRIMINANT observé »

**Occurrence en ES-7 — MEDIUM-1 d'ES-7.2 (énième récurrence, après R12/R13/R18/R20), avec un CONTRASTE instructif côté ES-7.1.**

AC4 (plein-écran) prouvait bien, sur son EXISTENCE, « toggle plein-écran ⇒ affordance de sortie étiquetée apparaît ». **MAIS** son seul test de comportement n'assérait QUE le **libellé du bouton** (`exitFullscreen`), lequel vit dans la barre de contrôles présente dans `body` **dans LES DEUX branches** (plein-écran ON et OFF). **Aucune assertion n'observait la présence STRUCTURELLE du wrapper plein-écran** (`SizedBox.expand(ColoredBox(...))`) — la ligne de prod que l'AC est censé protéger.

Preuve du trou (démontrée par le reviewer, INJ-ADV-A) : en supprimant INTÉGRALEMENT le wrapper plein-écran (`return body;` brut dans la branche `fullscreen`), **les 2 tests AC4 sont restés VERTS** (RC=0). Pire, le commentaire de la story « faire du plein-écran le défaut ⇒ test E10 de layout inline RED » était **inexact** : aucun test de layout ne cassait. Le code livré rendait bien le wrapper ; c'était une **lacune de pouvoir discriminant** pure — le libellé du bouton (présent dans les deux branches) masquait l'invariant de layout réellement visé.

**Ce qui a attrapé la récurrence** : le code-review adversarial (R12) a posé l'injection fidèle (suppression du wrapper) et constaté le VERT — démasquant le trou. **Remédiation** : le wrapper porte désormais `key: ValueKey(kMindmapMaximizedSurfaceKey)` ; le test assère sa présence/absence STRUCTURELLE (`find.byKey`), plus seulement le libellé. Prouvé par l'orchestrateur : INJ-ADV-A ⇒ `Found 0 widgets with key`, RC=1 ; restauré ⇒ RC=0. Pouvoir discriminant re-prouvé.

**LE CONTRASTE ES-7.1 ↔ ES-7.2 est la leçon centrale de cet epic.** Les DEUX stories sont des adaptateurs minces exposés au même piège. La différence :
- **ES-7.1 a ancré ses AC load-bearing (AC3/AC4) sur les LIGNES PROPRES à la section DÈS LE DEV** — identité du controller détenu (capturée via l'éditeur composé), localité du notifier de mode (R3-I6 prouve la régression si lifté) — avec la note anti-R20 écrite dans la story. Toutes ses injections rougissaient dès le dev ; **zéro trou en revue.**
- **ES-7.2 (AC4) a ancré son AC sur un ARTEFACT ADJACENT stable (le libellé du bouton, présent dans les deux branches)** plutôt que sur la ligne de prod visée (le wrapper de layout) — trou invisible au dev, démasqué en revue.

Autrement dit : ES-7.1 a appliqué R20 à un adaptateur de PRÉSENTATION (identité d'objet détenu) ; ES-7.2 a répété le motif générique R12 sur une garde de LAYOUT (existence d'un libellé ≠ pouvoir sur la structure). **R20 protège contre le sous-cas « adaptateur réutilisant un composant garanti » ; le motif générique reste plus large** : tout AC doit ancrer sur la LIGNE DE PROD qu'il protège, et le prouver par injection qui la neutralise — libellé, clé structurelle, identité d'objet, ou branche de layout confondus.

---

## 5. Bilan de la PREMIÈRE PARALLÉLISATION DE DEV COMPLÈTE de l'epic

ES-7 est le **premier epic dont les DEUX stories ont été développées EN PARALLÈLE** (ES-7.1 `zcrud_study` ∥ ES-7.2 `zcrud_mindmap`), packages de code disjoints. Bilan de la parallélisation encadrée (garde-fous CLAUDE.md) :

### Ce qui a marché
- **`create-story` en parallèle SANS point de contact.** Les deux stories ont été enrichies indépendamment ; chacune documente explicitement l'absence de dépendance de code entrante (ES-7.1 § « DÉPENDANCE envers ES-7.2 : NON » ; ES-7.2 § « Dépendance inverse : NON — PARALLÉLISABLES par conception, architecture l.107 »).
- **Dev en parallèle à fichiers disjoints, aucune collision.** ES-7.1 n'écrit QUE `zcrud_study`, ES-7.2 QUE `zcrud_mindmap`. Aucune écriture concurrente d'un même fichier ; aucune écriture concurrente de `zcrud_core` (le seul point de contact possible selon le garde-fou n°2 — jamais franchi ici).
- **Contrat ADDITIF STRICT comme joint d'étanchéité.** La seule relation entre les deux stories est un contrat de STABILITÉ d'API : ES-7.2 ADDITIF STRICT (AC6/D8) ⇒ ES-7.1 (qui compose l'API E10) ne peut pas se casser. AC6 EST le garde-fou de la parallélisation, et il a tenu (114 tests E10 inchangés).
- **Code-reviews SÉRIALISÉS.** Les deux CR ont été menés l'un après l'autre (chacun périmètre `zcrud_study` OU `zcrud_mindmap` UNIQUEMENT), avec `zcrud_mindmap` FIGÉ (« ES-7.2 DONE ») au moment de la revue ES-7.1 — évitant toute contamination croisée d'injections en production (une injection R3 d'un package ne pouvait pas polluer l'autre).

### Le risque géré (leçon actionnable la plus importante)
- **`zcrud_study` (ES-7.1) DÉPEND de `zcrud_mindmap` (ES-7.2) — un DÉPENDANT et sa DÉPENDANCE étaient en vol simultanément.** Ce n'est PAS une parallélisation à packages indépendants classique : ES-7.1 compose l'API de `zcrud_mindmap`. Le risque : si la vérif REPO-WIDE de `zcrud_study` était rejouée pendant qu'ES-7.2 réécrivait `zcrud_mindmap` (surface en mouvement), elle aurait pu RED sur un état transitoire, ou pire, verdir sur une API qu'ES-7.2 s'apprêtait à changer.
- **Mitigation appliquée** : **vérif de `zcrud_study` DIFFÉRÉE jusqu'au REPOS d'ES-7.2.** Tant qu'ES-7.2 écrivait `zcrud_mindmap`, seules les vérifs CIBLÉES par package étaient rejouées (jamais `melos test` global en dev actif — garde-fou n°3) ; la vérif de l'ensemble `zcrud_study`+`zcrud_mindmap` n'a été rejouée qu'une fois les deux workstreams au repos. Le contrat ADDITIF STRICT garantissait par ailleurs qu'ES-7.2 ne pouvait modifier QUE de façon additive la surface qu'ES-7.1 consommait.

**LEÇON ACTIONNABLE → R23 (voir § 6)** : quand un package en vol DÉPEND d'un autre package en vol, la parallélisation reste sûre à deux conditions non négociables — (1) la story-dépendance est **ADDITIVE STRICTE** (aucune signature existante cassée, prouvé par la suite du dépendant/du réutilisé inchangée), et (2) la **vérif du DÉPENDANT est DIFFÉRÉE au repos de la DÉPENDANCE** (jamais rejouée sur une surface en mouvement), les code-reviews étant **sérialisés** avec la dépendance FIGÉE au moment de revoir le dépendant.

---

## 6. Nouvelles règles (suite R1..R22)

### R23 — Parallélisation où un package en vol DÉPEND d'un autre package en vol : ADDITIF STRICT de la dépendance + vérif du dépendant DIFFÉRÉE au repos + code-reviews sérialisés
Quand deux stories volent en parallèle et que l'une (le DÉPENDANT, ex. ES-7.1 `zcrud_study`) consomme l'API de l'autre (la DÉPENDANCE, ex. ES-7.2 `zcrud_mindmap`), ce n'est PAS une parallélisation à packages indépendants : la surface consommée est EN MOUVEMENT. Trois garde-fous obligatoires : (1) **la story-dépendance est ADDITIVE STRICTE** — aucune signature publique existante modifiée, aucun défaut de comportement changé, tout nouveau paramètre optionnel avec défaut = comportement actuel ; preuve load-bearing = la suite de tests pré-existante de la dépendance passe INCHANGÉE (contrat de stabilité qui protège le dépendant en vol) ; (2) **la vérif du DÉPENDANT est DIFFÉRÉE jusqu'au REPOS de la dépendance** — en dev actif, seules les vérifs CIBLÉES par package sont rejouées ; la vérif de l'ensemble dépendant+dépendance n'est rejouée qu'une fois les deux workstreams au repos (jamais sur une surface en mouvement, qui pourrait RED transitoirement ou verdir sur une API en cours de changement) ; (3) **code-reviews sérialisés, dépendance FIGÉE au moment de revoir le dépendant** — chaque CR de périmètre mono-package, la dépendance marquée `done`/figée quand on revoit le dépendant, pour éviter toute contamination croisée d'injections R3 en production. Corollaire des garde-fous de parallélisation de CLAUDE.md, spécialisé au cas « dépendant ∥ dépendance ».

### R24 — Le motif dominant n'est pas éteint par R20 : une garde de LAYOUT doit ancrer sur la ligne de prod (branche/wrapper), pas sur un artefact adjacent stable
R20 protège le sous-cas « adaptateur mince réutilisant un composant garanti » (ancrer sur l'identité de l'objet DÉTENU). Mais le motif générique (R12/R18) reste plus large et s'applique aux gardes de LAYOUT/branchement : un AC qui prouve « l'affordance X apparaît » en assérant un ARTEFACT ADJACENT présent dans TOUTES les branches (ex. le libellé d'un bouton présent en plein-écran ON *et* OFF) est POWERLESS sur la branche de layout réellement visée (cf. MEDIUM-1 ES-7.2 : supprimer le wrapper plein-écran laissait AC4 VERT). Règle : pour toute garde d'une branche de layout/état conditionnel, poser une **clé structurelle** (`ValueKey`) sur le widget que la branche produit et asserter sa **présence/absence** (`find.byKey`) selon l'état — jamais un libellé/attribut qui survit dans les deux branches. Prouver par injection qui NEUTRALISE la branche (retirer le wrapper) ⇒ RC=1. Vérifier de surcroît que la SÉMANTIQUE de l'AC est honnête vis-à-vis de l'implémentation (« occupe le plein-écran » ≠ `SizedBox.expand` qui « remplit le parent ») — requalifier l'AC ou différer le vrai comportement plutôt que de sur-promettre (cf. DW-ES72-5).

---

## 7. État des dettes après ES-7

| Dette | État | Détail |
|---|---|---|
| **OQ-S5** (rich-text du `content` de nœud mindmap) | ✅ **SOLDÉE (ES-7.2)** | Conforme AD-28, MATÉRIALISÉE ET PROUVÉE : `content` reste `String?` texte brut, modèle `ZMindmapNode` INTACT (`_knownKeys` figé) ; rich-text = slot AD-4 opt-in rendu par `ZMindmapMarkdownContent` (adaptateur mince `ZMarkdownReader` + `ZDeltaCodec` identité, aucun nouveau codec/heuristique) ; builder par défaut texte brut (aucune app forcée). 0 nouvelle arête. Note appliquée `architecture.md § AD-28` (OQ-S5 RÉSOLU ET IMPLÉMENTÉ) + memlog. |
| **DW-ES72-1** (zoom vs `InteractiveViewer` interne de graphite) | ✅ **RÉSOLUE (ES-7.2)** | graphite 1.2.1 sans `TransformationController` au constructeur ⇒ zoom piloté via `Transform.scale` EXTERNE clampé `[minScale,maxScale]` + neutralisation zoom interne (`min=max=1`), child pass-through (SM-1). **Aucun fork graphite.** Choix documenté au Change Log. |
| **DW-ES72-5** (plein-écran = maximisation-dans-le-conteneur ; vrai overlay-écran) | 🟡 **OUVERTE (DÉFÉRÉE)** | Le plein-écran ES-7.2 est `SizedBox.expand` = « maximisation dans le conteneur hôte », PAS un overlay/route échappant à l'arbre. AC4 requalifié honnêtement ; le vrai overlay-écran (route/`OverlayEntry`) est déféré, hors périmètre M. Épinglé `architecture.md § Deferred`. À revisiter si un hôte réel exige un vrai plein-écran (consommation par ES-7.1 dans une section contrainte). |
| **DW-ES22-5** (`ZMindmap`/`ZMindmapNode` sans égalité de valeur, `==` d'identité) | 🟡 **OUVERTE (contournée)** | Non aggravée par ES-7. Les tests ES-7.1 comparent par `id`/structure explicite (jamais `ZMindmap ==`) ; aucun test fragile introduit. À solder si un besoin de déduplication/`expect(relu, original)` de valeur émerge (hors périmètre ES-7). |
| **DW-ES72-2** (écart `zcrud_markdown` révélé ⇒ non-∥) | ⚪ **NON DÉCLENCHÉE** | Aucun écart `zcrud_markdown` révélé par ES-7.2 (composition seule via `ZMarkdownReader`/`ZDeltaCodec` existants). La story est restée ∥-safe (aucune écriture `zcrud_markdown`). |
| **DW-ES72-4** (flowchart legacy IFFD non porté) | ⚪ **HORS PÉRIMÈTRE — confirmée non introduite** | `flutter_flow_chart`/`graphview` absents des deux packages (verrous-source ES-7.1 AC2 + ES-7.2). Non réintroduits par la voie « plein-écran ». |
| MEDIUM-1 ES-7.2 (AC4 plein-écran powerless) | ✅ **REMÉDIÉ + verrouillé** | Wrapper porte `ValueKey(kMindmapMaximizedSurfaceKey)` ; test assère présence/absence STRUCTURELLE ; INJ-ADV-A ⇒ RC=1 re-prouvé. Sémantique tranchée (maximisation-dans-conteneur) + overlay déféré DW-ES72-5. |
| LOW-1 ES-7.2 (test R22 unitaire powerless) | ✅ **CORRIGÉ** | Ré-ancré sur le codec RÉEL de l'adaptateur (`reader.codec`) ⇒ swap de codec rougirait. |
| LOW-2 ES-7.2 (barre de contrôles overflow étroit/RTL) | ✅ **CORRIGÉ** | `Row` enveloppée dans `SingleChildScrollView(horizontal)`. |
| LOW-3 ES-7.2 (couleur d'icône hors `ZcrudTheme`) | 🟡 consigné | Repli `IconTheme` ambiant admissible (FR-26) ; nit de finition. |
| LOW-1/LOW-2 ES-7.1 (`didUpdateWidget` swap ; libellés FR par défaut) | 🟡 consignés | LOW-1 = swap de controller injecté non supporté en aval (`late final`, hors AC, inaccessible) ; LOW-2 = defaults de paramètres injectables surchargeables (i18n côté app). |

**Aucune dette bloquante.** Aucun HIGH/MAJEUR sur tout l'epic ; le seul MEDIUM (ES-7.2) est remédié et re-prouvé non-powerless. **OQ-S5 SOLDÉE** ; **DW-ES72-1 résolue** ; **DW-ES72-5 déférée** (seule vraie dette produit à porter) ; DW-ES22-5 contournée.

---

## 8. Décisions verrouillées réutilisables pour ES-8+

- **Adaptateur mince + slot AD-4 opt-in pour le rich-text — patron confirmé une 2e fois (ES-6 puis ES-7).** Pour tout contenu rich-text futur : composer un widget `zcrud_markdown` (`ZMarkdownReader`/`ZMarkdownField`) + `ZDeltaCodec` **identité**, stocker le payload dans le slot AD-4 (`extra`/`extension`), repli plain-text défensif, **AUCUN nouveau codec, AUCUNE heuristique** markdown-vs-Delta, builder par défaut texte brut (aucune app forcée). Le modèle de l'entité n'accueille JAMAIS un champ rich-text. `ZMindmapMarkdownContent` (ES-7.2) est l'analogue exact de `ZSmartNoteReader` (ES-6.1). Directement réutilisable pour `zcrud_document` (ES-8) si un champ rich-text y émerge.
- **Parallélisation encadrée « dépendant ∥ dépendance » (R23).** Réutilisable dès qu'un package en vol consomme un autre package en vol : ADDITIF STRICT de la dépendance (prouvé par suite pré-existante inchangée) + vérif du dépendant DIFFÉRÉE au repos de la dépendance + code-reviews sérialisés avec la dépendance figée. C'est le patron qui a rendu ES-7.1 ∥ ES-7.2 sûr.
- **Ancrer une garde de LAYOUT sur une clé structurelle, jamais sur un artefact adjacent (R24).** `ValueKey` sur le widget produit par une branche conditionnelle + `find.byKey` présence/absence + injection neutralisant la branche. Vérifier l'honnêteté sémantique de l'AC vs l'implémentation ; requalifier/différer plutôt que sur-promettre.
- **R20 confirmé mais NON suffisant seul.** L'ancrage sur l'objet PROPRE à l'adaptateur (R20) a marché sur ES-7.1 (identité de controller détenu) mais le motif dominant a resurgi sur ES-7.2 sur une garde de layout que R20 ne couvre pas — d'où R24. À combiner : R20 (adaptateurs réutilisant un composant garanti) + R24 (gardes de branche/layout).

---

## 9. Recommandations de séquencement / parallélisation pour ES-8+

- **La CHAÎNE SÉRIELLE `zcrud_study` reste la contrainte structurante (rappel ES-6 § 8, toujours valide).** `ES-8.1` (`ZTagEditor`/`ZTagChips`), `ES-9.1`/`ES-9.3`/`ES-9.4` écrivent TOUTES `zcrud_study` — sprint-status les marque `SÉQ … NON ∥`. **Une seule story écrivant `zcrud_study` à la fois.** Ne JAMAIS mettre deux de ces stories en vol simultanément. ES-7 vient de valider ce point empiriquement : ES-7.1 (série `zcrud_study`) a volé SEULE sur son package.
- **ES-8 : parallélisation encadrée recommandée — ES-8.1 (`zcrud_study`, SÉQ dans la chaîne) ∥ ES-8.2 (`zcrud_document`, package disjoint).** ES-8.1 écrit `zcrud_study` en SÉRIE (chaîne) ; ES-8.2 (`zcrud_document/presentation` — `ZAnnotationToolbar`/`Panel`, WCAG) est un package DISJOINT ⇒ parallélisable avec ES-8.1. Si ES-8.1 consomme une API qu'ES-8.2 livre (dépendant ∥ dépendance), appliquer **R23** (ADDITIF STRICT + vérif du dépendant différée au repos + CR sérialisés). Sinon (packages strictement indépendants), parallélisation classique. Garde-fous R14-R17 obligatoires (vérifs CIBLÉES par package en dev actif, health-check).
- **ES-9 : chaîne SÉRIELLE stricte.** `ES-9.1`/`ES-9.3`/`ES-9.4` écrivent `zcrud_study` en CHAÎNE — une seule en vol à la fois, ordre du sprint-status respecté. Aucune parallélisation interne à ES-9 sur `zcrud_study`. Une éventuelle story ES-9 sur un package disjoint pourrait voler ∥, mais PAS deux stories `zcrud_study`.
- **NON-NÉGOCIABLE au gate de commit d'epic** (workstreams au repos) : rejouer `melos run analyze` **ET** `melos run verify` **REPO-WIDE** — d'autant plus qu'ES-7.2 a AJOUTÉ à la surface publique de `zcrud_mindmap` (nouveaux exports : `ZMindmapViewController`, `ZMindmapViewLabels`, `ZMindmapMarkdownContent`) et qu'ES-7.1 a créé l'arête `zcrud_study → zcrud_mindmap`. Une régression cross-package (un consommateur du barrel `zcrud_mindmap`) n'est visible que repo-wide (leçon `ZExportApi`). Un `graph_proof`/isolation vert NE remplace PAS `melos analyze`.
- **Doc `architecture.md` : sérialiser les écritures (DW-ES72-3, appliqué).** Les notes AD-28/§ Deferred d'ES-7.2 ont été DÉFÉRÉES à l'orchestrateur et appliquées sérialisées (jamais deux écritures concurrentes du même artefact planning). Reconduire pour ES-8/ES-9 si plusieurs stories touchent la doc.
- **Bascule Flutter acquise, réutilisable.** `zcrud_study`, `zcrud_mindmap`, `zcrud_note`, `zcrud_markdown` sont déjà Flutter (`flutter test`, R14, hors `gate:web`) — les futures stories sur ces packages n'ajoutent aucune nouvelle dette de plateforme. `zcrud_document` (ES-8.2) : vérifier son statut runner (Flutter vs pur-Dart) avant parallélisation.

---

## Transition sprint-status
`epic-es-7-retrospective` (actuellement `optional`/`pending`) → `done` et report des dettes (OQ-S5 soldée, DW-ES72-1 résolue, DW-ES72-5 déférée, DW-ES22-5 ouverte contournée), transition `epic-es-7` → `done` : **ressort de l'orchestrateur** (écriture ciblée et sérialisée). **Cette rétro NE touche NI le code NI le `sprint-status.yaml`.**
