# Changelog

Toutes les modifications notables de `zcrud_session` sont documentées dans ce
fichier. Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.

## 3.55.0 — 2026-09-19

### Ajouté

- CR Lex-102 : `ZQueuePolicy` sépare le seuil de retrait de la file du seuil
  de réussite SRS. Réinsertion bornée, sans compter q3/q4 comme des lapses.
- `ZLearningFeedback` et retour personnalisable ; `ZCardAdvanceBehavior.confirm`
  laisse choisir le palier avant confirmation. `onConfirm` permet une écriture
  asynchrone et une nouvelle tentative après échec ; `onAdvanceWithQuality`
  conserve le palier sans casser le callback historique `onAdvance`.
- `ZSrsQualityButtons.square` : boutons carrés avec puces d’intervalle,
  accessibles en RTL et avec texte agrandi. Options désactivées par défaut.

## 3.54.0 — 2026-09-09

### Ajouté

- **Examen blanc « toutes les questions à la fois » — `ZWhiteExamListView`.**
  Une seconde surface d'examen, sur le **même** moteur et le **même** barème
  que la coquille « une question à la fois » : liste virtualisée où chaque
  question porte son en-tête (rang, « je ne sais pas », marquage) et sa carte,
  fournie par l'hôte. Répondre à la question `i` ne reconstruit **que** la
  question `i`. Deux examens répondus à l'identique par les deux surfaces
  produisent le même `ZStudySessionResult` — c'est gardé.
- **État d'examen par index.** `ZWhiteExamSessionEngine` accepte désormais
  `answerAt(index, quality)`, `dontKnowAt(index)` et `toggleMarkAt(index)`, et
  publie `answersByIndex` (`Map<int, ZExamAnswer>`), `marked` (`Set<int>`),
  `answeredCount` et `unansweredCount`. La note est rangée **sous sa
  question** : répondre dans le désordre ou sauter une question ne peut plus
  attribuer une note à la mauvaise carte. Une réponse est remplaçable tant que
  l'examen n'est pas soumis.
  - **Règle de comptage** : « je ne sais pas » compte **répondue et fausse**
    (borne basse `ZSrsConfig.minQuality`, jamais un littéral) ; une question
    sans réponse ne compte pas répondue, et n'entre au barème que si la
    soumission compte les blanches fausses.
  - Le marquage est une note de parcours : il n'entre dans aucun calcul de
    score et ne touche à aucune réponse.
  - Les deux voies d'écriture — parcours linéaire `answer` et saisie par
    index — sont **exclusives** sur un même examen : les mêler lève
    `StateError` plutôt que de compter deux fois la même question.
- **`submit(countUnansweredAsIncorrect:)`.** Une copie rendue incomplète peut
  être notée sur **toute** l'épreuve, chaque question blanche comptant fausse.
  Le défaut (`false`) est le comportement historique, au bit près.
- **`ZWhiteExamSubmitPolicy`.** Quand demander confirmation (par défaut :
  seulement si des questions restent blanches), et ce que compte alors la
  copie. Le dialogue porte le **compte exact** des questions sans réponse, à
  l'œil comme au lecteur d'écran ; annuler ne soumet rien.
- **`ZWhiteExamScoreBanner`.** Bandeau de fin : taux atteint, réponses
  correctes, temps total et temps moyen par réponse. Le verdict est **lu** de
  la fonction pure du domaine, jamais recalculé ; les teintes passent par des
  **clés** résolues contre le thème. Le seuil est une donnée de
  l'application : sans `successRatio` déclaré, aucun verdict n'est prononcé et
  le bandeau rend ses statistiques sur une teinte neutre.
- **`ZWhiteExamSessionEngine(startImmediately:)`.** Une épreuve peut naître
  commencée — pas de phase de réglage, l'épreuve démarre à l'ouverture de la
  surface.

### Modifié

- **`ZWhiteExamSessionView` : `remaining` et tous les libellés deviennent
  facultatifs.** Sans `remaining`, aucun minuteur à rebours ; un chronomètre
  **écoulé** (`elapsed`) prend sa place si les libellés portent son annonce.
  Sans `startAction`, aucune affordance de démarrage (l'épreuve a commencé
  seule). Sans libellé injecté, ceux de l'application sont rendus — un hôte
  peut désormais monter la surface avec `const ZWhiteExamSessionLabels()`.
  Additif : à paramètres inchangés, la coquille rend un arbre **identique**,
  phase par phase (arbre gelé et gardé).
  - ⚠️ **Hôtes qui compensaient** : ceux qui passaient des libellés
    « bouchons » (un `Text('')` pour `startAction`, un chronomètre figé à
    `Duration.zero` pour `remaining`) peuvent les **retirer** — la surface les
    omet désormais d'elle-même. Un hôte **passif** n'a rien à faire.

## 3.53.0 — 2026-09-09

### Corrigé

- **`ZFlashcardAnswerInput` : une soumission rédigée VIDE n'atteint plus le
  port d'évaluation.** « Valider » sur un champ resté blanc appelait le port
  d'évaluation (une requête IA facturée sur une copie vide), puis émettait une
  `ZFlashcardSubmission` au **seuil de passage** — la carte était notée sur
  rien. Le validateur `zcrud.flashcard.answerRequired` existait déjà mais
  n'était consulté par **aucun** chemin de soumission, et son message restait
  invisible : `AutovalidateMode.onUserInteraction` n'affiche rien tant que
  l'utilisateur n'a pas tapé — exactement le cas d'une copie blanche.
  La soumission est désormais **refusée** avant tout appel : aucun appel au
  port, aucune `ZFlashcardSubmission`, **aucune exception** (AD-10), le message
  de validation existant s'affiche et la saisie **reste éditable** (aucun
  verrou posé, l'apprenant corrige et resoumet).
  - Le refus couvre aussi la voie « évaluer sans IA » (`allowSkipEvaluation`) :
    la vacuité est une propriété de la **saisie**, pas du barème — sans quoi
    cette voie notait la copie blanche au seuil de passage.
  - Une saisie de **blancs seuls** est vide (`trim()`).
  - Les chemins **volontaires** sont inchangés : « Je ne sais pas » soumet
    toujours, sans le port, à la borne basse ; les QCM / Vrai-Faux (voie
    d'évaluation locale) ne sont pas concernés.
  - ⚠️ **Hôtes qui compensaient** : ceux qui désactivaient eux-mêmes le bouton
    « Valider » tant que le champ était vide peuvent **retirer** cette
    compensation ; ceux qui s'appuyaient sur une soumission vide pour « passer »
    une carte doivent basculer sur « Je ne sais pas ».

### Ajouté

- **`ZFlashcardAnswerInput.qualityPreviewLabelForCard`**
  (`String Function(ZFlashcard card, int quality)?`) — seam d'aperçu
  d'intervalle prévisionnel recevant la **carte affichée**. Un aperçu SM-2
  dépend de l'état de répétition de la carte de devant ; l'ancien seam
  `qualityPreviewLabelFor` ne la fournissait pas, obligeant l'appelant à tenir
  en parallèle un miroir de la file pour la retrouver.
  Ajout **strictement additif** : `qualityPreviewLabelFor` conserve son type et
  son comportement. Ordre de résolution de l'aperçu rendu —
  **1.** `qualityPreviewLabelForCard` s'il est fourni ; **2.** sinon
  `qualityPreviewLabelFor` ; **3.** sinon aucun aperçu. La carte passée est
  celle rendue **au moment de l'appel** : après un changement de carte,
  l'aperçu porte sur la nouvelle.
  `ZSrsQualityButtons` reste **inchangé** et sans carte : la surface compose la
  closure et lui relaie le seam historique.

## 3.51.0 — 2026-09-09

### Ajouté

- **Quatre réglages de FORME sur `ZFlashcardAnswerInput`**, tous **nullables**
  et tous branchés sur la chaîne `paramètre > jeton `ZcrudTheme` > référence`.
  Avant ce lot la surface n'avait **aucun** seam de forme : changer la forme de
  trois boutons imposait de réimplémenter par `gradingBuilder` le champ de
  réponse, les choix, la correction, les indices, l'évaluation et la
  soumission.
  - `choiceLayout` (`ZAnswerChoiceLayout?`) — `tile` transforme une ligne de
    choix en **tuile pleine largeur** (fond, liseré, coins arrondis, marge
    verticale), glyphe radio/case inchangé. Vaut aussi pour le **Vrai/Faux**,
    dont les deux affordances deviennent alors deux tuiles empilées. La
    sélection **épaissit le trait** (une forme, jamais la seule couleur) et la
    sémantique reste **strictement** celle de la puce.
  - `actionsLayout` (`ZAnswerActionsLayout?`) — `sideBySide` pose « Indice » et
    « Je ne sais pas » sur une **même ligne, à parts égales**, pourtour
    **tracé**. La teinte du trait est résolue par **clé**
    (`ZFlashcardAnswerInput.hintOutlineColorKey` /
    `dontKnowOutlineColorKey`) via le seam `ZcrudScope.colorKeyResolver` ;
    sans résolveur, elle retombe sur un **rôle** du `ColorScheme`.
  - `submitWidth` (`ZAnswerSubmitWidth?`) — `full` étire la soumission sur la
    **largeur entière** ; dans la saisie rédigée, la ligne d'action occupe
    toute la largeur et ses boutons s'en partagent la place.
  - `gradingVisibility` (`ZAnswerGradingVisibility?`) — `always` monte la
    rangée de paliers **avant** la soumission (voir l'avertissement ci-dessous).
- **`ZAnswerInputReference`** — les géométries de référence des formes (rayon
  et marge de tuile, épaisseurs de liseré et de pourtour), centralisées et
  auditées, exportées par le barrel. Aucune couleur : une couleur de référence
  serait une couleur en dur (FR-26).

Repli défini partout où la contrainte manque (AD-10) : sous une **largeur non
bornée**, `full` retombe sur la largeur du contenu et `sideBySide` sur la
colonne — jamais une exception.

**Inertie** : sans aucun réglage ni aucun jeton, l'arbre rendu et la matière
peinte sont **identiques** à ceux d'avant ce lot (dumps figés, égalité stricte).

### ⚠️ Avertissement de COMPORTEMENT — `ZAnswerGradingVisibility.always`

Sous `always`, la rangée de paliers est montée **et active AVANT** la
soumission, et **un palier tapé avant d'avoir répondu EST une notation
manuelle** : elle part par `onQualitySelected` — la voie de notation
habituelle, aucune autre — et **verrouille** la surface (saisie inerte,
soumission et contrôles d'aide retirés). Une carte notée à la main produit
**exactement une** notation, jamais deux (AD-9/AD-33), et **aucune**
`ZFlashcardSubmission` n'est fabriquée. Aucune rangée n'est montée sans
`onQualitySelected`, ni en correction reportée.

Sans `always`, l'ordre des gestes est **strictement** celui d'avant.

### Corrigé

- **La pile de session laissait voir la carte suivante dans la cellule de la
  carte de devant.** `CardSwiper` impose à chaque carte la hauteur exacte de sa
  cellule ; le `Stack` que `ZSessionCardSwiper` bâtit autour de chaque carte
  **desserrait** cette contrainte (`StackFit.loose` par défaut). Une carte qui
  se dimensionne sur son contenu restait donc collée en haut, et la carte
  suivante — décalée et mise à l'échelle par le paquet — se voyait dans tout
  l'espace laissé libre. **Mesuré** : carte de devant haute de 100 dp dans une
  cellule de 528, et **416 dp** de la carte suivante peints dessous ; après
  correction, **13,6 dp** — le liseré de profondeur attendu.

  ⚠️ **Impact selon l'hôte.** Un hôte **passif** voit ses cartes courtes
  remplir désormais leur cellule (le contenu se répartit sur toute la hauteur,
  comme le fait déjà `ZcrudTheme.studyCardContentAlignment`). Un hôte qui
  **compensait** — hauteur imposée à la carte, `SizedBox`/`Expanded` ajouté
  dans son `cardBuilder` pour combler le vide — doit **retirer sa
  compensation** : elle s'additionnerait au correctif. Les cartes qui
  remplissaient déjà leur cellule ne bougent **pas d'un dp** (inertie mesurée
  au rectangle).

## 3.50.0 — 2026-09-09

### Ajouté

- **`ZSessionDotsGeometry` — la géométrie des points devient paramétrable.**
  Value-object immuable passé à `ZSessionProgressIndicator.dotsGeometry` (et
  relayé par `ZSessionCardSwiper.progressDotsGeometry`) : `inactiveSize`
  (taille d'un point non courant), `activeScale` (rapport largeur/hauteur du
  point courant), `gap` (écart entre deux points), `alignment` (placement de la
  file, directionnel), `scrollable` (débordement : défiler sur une rangée, ou
  passer à la ligne).

  **Tous les champs sont nullables et le rendu par défaut est INCHANGÉ à
  l'octet** : point carré de `gapM` (8×8), point courant à 1,5 fois sa hauteur
  (12×8), écart `gapS` (4), aligné au début, retour à la ligne. Une application
  qui ne pose rien voit exactement l'arbre, les rectangles, les couleurs et les
  rayons d'avant — un dump figé le garde ligne à ligne. La forme d'un design se
  **pose**, elle n'est jamais imposée par le socle.

  Bornes (invariant AD-10) : une dimension non finie, nulle ou négative est
  ignorée au profit du défaut — jamais une exception, jamais un point
  invisible. `gap: 0` reste accepté (des points jointifs sont un design, pas
  une donnée corrompue).

- **`ZSessionProgressStyle.segmentedMarker` — une barre segmentée à repère
  triangulaire.** Cinquième style de `ZSessionProgressIndicator` : des segments
  **détachés**, chacun pleinement arrondi, surmontés d'un triangle sur le seul
  segment courant. Là où `segmentedBar` signale la carte courante en
  l'épaississant — signal qui se perd sur une file longue —, le marqueur est un
  repère hors bande, repérable quelle que soit la longueur de la file.

  Peint par un `CustomPainter` interne, sans aucune dépendance tierce. Toute la
  géométrie dérive de `segmentedMarkerThickness` (défaut `ZcrudTheme.gapS`) :
  intervalle entre segments, rayon des coins, taille du marqueur — régler
  l'épaisseur suffit à mettre le style à l'échelle. Les couleurs viennent de
  `zResolveColorKeyOrSlot`, le marqueur reprenant la teinte du segment qu'il
  désigne (aucun rôle supplémentaire introduit).

  **RTL** (invariant AD-13) : le sens de lecture vient du `Directionality`
  ambiant — le premier segment est à gauche en LTR, à droite en RTL, en miroir
  strict. **A11y** : contrat identique aux quatre autres styles, le nœud
  `ZSessionProgressIndicator.progressKey` porte seul label et `value`, la
  position n'est annoncée qu'une fois. Le marqueur suit la **même** source
  bornée que l'annonce : un `currentIndex` hors file laisse le repère sur la
  dernière carte, là où le nœud annonce « N/N ».

  Le défaut de l'enum reste `dots`.

- **`ZSessionCardSwiper` relaie les réglages de l'indicateur** :
  `progressDotsGeometry`, `progressLinearThickness` et
  `progressSegmentedMarkerThickness`. Les deux derniers ferment un manque
  préexistant : la pile choisissait le style sans pouvoir en régler
  l'épaisseur. Tous `null` par défaut, aucun défaut substitué par la pile — un
  hôte qui ne pose rien obtient le rendu d'avant.

- **`ZSessionProgressStyle.pill` — une pilule compacte « X/Y ».** Un quatrième
  style de `ZSessionProgressIndicator`, à côté de `dots`, `segmentedBar` et
  `linear` : la position écrite en toutes lettres dans une forme de stade, sans
  aucun élément par carte. C'est le seul style dont l'information passe par du
  texte plutôt que par une géométrie — il tient dans un en-tête ou une barre
  d'outils, et reste lisible quel que soit le nombre de cartes.

  Rien n'y est codé en dur : le fond et le premier plan viennent de
  `zResolveColorKeyOrSlot` (clé `ZSessionProgressIndicator.pillColorKey`, donc
  remplaçables par `ZcrudScope.colorKeyResolver`), la forme d'un
  `StadiumBorder` dont le rayon suit la hauteur du contenu, les marges internes
  des tokens `gapM`/`gapS`. Le rôle d'**erreur** est délibérément écarté : une
  progression n'est pas une alerte.

  **Contrat d'accessibilité identique aux trois autres styles** : le nœud
  `ZSessionProgressIndicator.progressKey` porte le même couple (label, `value:
  'position/total'`), et le texte de la pilule est retiré de l'arbre sémantique
  — sans quoi la même position serait annoncée deux fois. Le texte peint et la
  valeur annoncée sont la **même expression**, donc structurellement incapables
  de diverger : un `currentIndex` hors bornes est borné dans les deux.

  **Rendu par défaut strictement inchangé** : le défaut de l'enum reste `dots`,
  et une garde compare l'arbre rendu sans `style:` à un dump figé pris avant
  l'ajout du style, en égalité stricte de suite.

## 3.49.0 — 2026-09-08

### Corrigé

- **La bande de verdict de `ZSessionSummaryView` est enfin pilotable par
  l'application.** Elle appelait directement la fonction pure
  `zSignatureGradientFor`, qui indexe la palette de référence sans lire ni le
  scope ni le thème : le résolveur `ZcrudScope.gradientResolver` et le jeton
  `ZcrudTheme.signaturePalette` ne l'atteignaient jamais, et la stratégie
  d'index déclarée par le thème (`signaturePaletteIndexStrategy`) était ignorée.
  La seule prise qui restait à une application était d'**éteindre** la bande en
  basculant `referenceProfile` sur `neutral`.

  Le site passe désormais par `zResolveGradient(context, zSignatureKey(…))`,
  la voie commune à tous les dégradés du socle : résolveur de l'application,
  puis jeton de thème, puis — sous `ZReferenceProfile.legacy` seulement —
  palette de référence.

  **Rendu par défaut strictement inchangé**, sous les deux profils : sans
  résolveur et sans jeton, `legacy` peint exactement le même dégradé de
  référence qu'avant, et `neutral` (le défaut) le même aplat
  `colorScheme.primaryContainer`. Les gardes d'inertie mesurent la décoration
  du `RenderDecoratedBox` monté **et** l'appel de peinture réel (couleur du
  `Paint` enregistré, en égalité stricte).

  ⚠️ Une conséquence de comportement pour qui posait déjà un résolveur : le
  profil `neutral` n'annule plus une décision explicite de l'application. Un
  résolveur qui répond à la clé `zcrud.signature.zcrud.session.summary.verdict`
  teinte la bande sous les deux profils — c'est l'arbitrage de
  `zResolveGradient`, où le seam est prioritaire et profil-indépendant. Une
  application qui veut la bande neutre ne doit pas répondre à cette clé.

### Ajouté

- **Garde anti-récidive de source** (`test/z_gradient_chain_guard_test.dart`) :
  aucun fichier de `lib/` n'appelle `zSignatureGradientFor` ni ne lit
  `ZSignaturePaletteReference` directement — les deux voies qui court-circuitent
  la chaîne de résolution. Les commentaires sont retirés avant le scan : c'est
  l'appel qui est interdit, pas la mention.

## 3.48.0 — 2026-09-08

### Ajouté

- **`ZFlashcardAnswerInput` relaie les quatre seams de présentation de la rangée
  de notation** — `qualityLabelKeyFor`, `qualityColorKeyFor`,
  `qualityPreviewLabelFor`, `qualityEmphasis`. Ils sont transmis tels quels à
  `ZSrsQualityButtons` (`labelKeyFor` / `colorKeyFor` / `previewLabelFor` /
  `emphasis`). Une application peut donc peindre ses paliers avec sa propre
  palette, leur donner ses propres libellés et afficher l'aperçu d'intervalle
  sous chaque cran **sans fournir `gradingBuilder`**, c'est-à-dire sans
  réimplémenter la saisie entière (champ, choix, correction, indices,
  évaluation, soumission).

  Strictement **additif** : les défauts (`zDefaultQualityLabelKey`, `null`,
  `null`, `ZSrsQualityEmphasis.none`) reproduisent l'arbre et les couleurs
  peintes historiques à l'identique — une garde d'inertie compare le montage
  par défaut à un montage nu de `ZSrsQualityButtons`, en égalité stricte.

  Le préfixe `quality*` est délibéré : sur une surface qui porte déjà des slots
  de contenu, d'indice et de minuteur, un `colorKeyFor` nu ne dirait pas de
  quoi il colore.

  `scale`, `passThreshold`, `selectedQuality` et `onQualitySelected` restent la
  propriété de l'assemblage (dérivés de `srsConfig` et de la correction) ; le
  `bottomInset` de la rangée aussi : la surface possède déjà son inset et le
  **consomme** pour son sous-arbre, un second inset imbriqué rendrait une
  gouttière double.

## 3.47.0 — 2026-09-08

### Ajouté

- **`ZFlashcardAnswerInput.bottomInset`** et **`ZSrsQualityButtons.bottomInset`**
  (`double?`) : réserve d'espace sous les surfaces d'actions basses de la
  session. `null` (défaut) ⇒ l'inset système du bas
  (`MediaQuery.paddingOf(context).bottom`) ; une valeur explicite ⇒ celle-là ;
  `0` ⇒ aucune réserve. Corrige le fait que « Valider », « Indice », « Je ne
  sais pas » et la rangée de notation tombaient **sous la barre de navigation
  système** en portrait — donc hors d'atteinte du doigt.
- **`ZFlashcardAnswerInput.bottomInsetKey`** / **`ZSrsQualityButtons.bottomInsetKey`** :
  clés de repérage de la réserve, présentes **seulement** quand elle est non
  nulle.
- **`ZSessionCardSlot` (item, rang, `isFront`)** + slot de construction de carte
  qui le reçoit, et **`ZSessionCardSwiper.visibleCardCount`**.

### Notes d'intégration

- La réserve se lit sur `MediaQuery.padding`, **jamais** sur `viewPadding` :
  elle est donc **déjà nulle** sous un `SafeArea` ancêtre, et nulle aussi quand
  le clavier est ouvert. Aucune gouttière double n'est possible.
- `ZFlashcardAnswerInput` est **propriétaire de l'inset de tout son sous-arbre** :
  elle le consomme pour ses descendants, si bien que la rangée de notation
  qu'elle contient ne le réserve pas une seconde fois.
- Sans inset système déclaré et sans paramètre, l'arbre rendu est **strictement
  identique** à celui d'avant ces paramètres (aucun widget intercalé).
- ⚠️ Un hôte qui **compensait** ce défaut (un `SafeArea` ou un `Padding` maison
  autour de `ZFlashcardAnswerInput` / `ZSrsQualityButtons` **dans le seul but**
  de remonter les boutons au-dessus de la barre système) doit **retirer** sa
  compensation : un `Padding` maison s'additionne désormais à la réserve du
  socle. Un `SafeArea` hôte, lui, reste sans effet cumulatif (le socle lit
  `padding`) — le garder ne casse rien. Une déclaration qui **décide** un inset
  (une valeur de design, pas un contournement) se conserve en la passant par
  `bottomInset:`.

### Tests

- `test/presentation/z_session_bottom_inset_test.dart` (10 gardes) : égalité
  **stricte** réserve = inset ; absence de réserve sous `SafeArea` hôte et
  clavier ouvert (clé **absente**, pas seulement nulle) ; `bottomInset: 0` ;
  **non-double-application** de la rangée imbriquée (48 dp, jamais 96) ;
  inertie par égalité stricte de la signature d'arbre contre un dump figé.

## 3.34.0 — 2026-08-29

### Modifié

- 🔴 **Le défaut du socle devient `ZReferenceProfile.neutral`** (décidé dans
  `zcrud_core`). Sans profil déclaré, la **bande de verdict** de
  `ZSessionSummaryView` peint désormais les rôles `primaryContainer` /
  `onPrimaryContainer` du `ColorScheme` de l'hôte, au lieu du dégradé de la
  palette signature auditée.
- Le dégradé de référence reste disponible par
  `ZcrudScope(theme: ZcrudTheme(referenceProfile: ZReferenceProfile.legacy))`.

### Tests

- Garde ajoutée « 🔴 K1b — DÉFAUT du socle : indiscernable du profil
  `neutral` » ; la garde K2 de l'habillage déclare `legacy` explicitement, ses
  assertions inchangées.

## 3.29.0 — 2026-08-28

### Corrigé

- 🔴 **`ZTestFiltersDialog` effaçait `sourceIds`.** Le dialog reconstruisait un
  `ZFlashcardTestFilters` sans ce critère : un `initial.sourceIds` non vide était
  **perdu** au simple aller-retour « ouvrir → Valider », sans aucun signal. Il est
  désormais repris à l'ouverture et restitué au `pop`, **même quand aucune section
  d'identifiants n'est rendue** — le dialog compose des filtres, il n'en efface
  aucun. Un hôte qui compensait en re-fusionnant lui-même `sourceIds` après le
  `pop` obtient maintenant le bon ensemble des deux côtés : **la compensation peut
  et doit être retirée** (une ré-union est idempotente, mais elle masquerait une
  future divergence).

### Ajouté

- **Seuil de réussite de l'examen blanc et verdict.**
  `ZWhiteExamSessionEngine` accepte un `successRatio` (`double?`, défaut `null`) :
  la part de réponses correctes exigée pour réussir. **Le seuil est une donnée de
  l'application** — aucune valeur n'est écrite dans le paquet, et une garde de
  source interdit qu'un `0.7`/`70` y réapparaisse. Le moteur expose
  `ZWhiteExamVerdict? verdict` (`{passed, ratio, correct, total}`), **dérivé** du
  résultat par la fonction pure `zWhiteExamVerdictFor(result, {successRatio})` et
  jamais stocké ; `ZWhiteExamSessionController` le relaie dans
  `ZWhiteExamSessionViewState.verdict`.
  Normalisation défensive : seuil borné à `[0, 1]` (un `1.4` ne rend pas l'examen
  ingagnable), `NaN` vaut « aucun seuil » (jamais un recalage silencieux), ratio
  borné (`total == 0` donne `0`, aucune division par zéro), comparaison **large**
  (atteindre exactement le seuil réussit — c'est un `>=`, et la garde tape sur
  cette frontière exacte).
  Sans `successRatio`, `verdict` reste `null` après soumission : **le défaut ne
  juge rien**.
- **`ZSessionSummaryView.verdict`** (défaut `null`) — un verdict réussi déclenche
  la célébration existante (`ZCelebrationSpec`), avec la durée
  `ZcrudTheme.celebrationDuration` et la courbe `celebrationCurve` (jetons déjà
  lus, désormais gardés). Un verdict qui réussit **promeut** la célébration par
  défaut à `confetti`, mais respecte une variante explicitement demandée par
  l'hôte (`subtle` reste `subtle`) ; un verdict manqué **éteint** toute
  célébration, même demandée — on ne fête pas un échec.
  Les couleurs de la bande de verdict passent par `zLegacyOrIn` : palette
  signature auditée sous le profil `legacy` (le défaut), rôles M3
  `primaryContainer`/`onPrimaryContainer` sous `neutral`. L'échec est dit par le
  **texte** (`label(context, 'zcrud.session.summary.verdict.failed', fallback:)`),
  sans couleur sémantique inventée : le style du thème est rendu tel quel.
  Sans verdict, **l'arbre monté est identique à l'octet près** au précédent — une
  garde le compare à un dump figé capturé sur le code d'avant.
- **`ZLapseRequeuePolicy`** — les offsets de réinsertion d'une carte ratée
  deviennent paramétrables : `offsetSevere` (défaut 2), `offsetLight` (défaut 4),
  `severeMaxQuality` (défaut 1). Injectable par le constructeur de
  `ZStudySessionEngine` et de `ZLinearSessionState` (`lapsePolicy:`) et par les
  reducers purs `reduceGrade` / `requeueCramming` (`policy:`). Le défaut **est**
  la table historique (les constantes `kLapseOffsetSoft`/`kLapseOffsetHard`/
  `kLapseSoftMaxQuality`, réutilisées et non recopiées) : sans injection, les
  positions de file sont identiques au dp près.
  Les dartdocs lèvent l'ambiguïté du mot « soft » : il qualifiait la **longueur de
  l'offset**, pas la sévérité de l'échec — l'offset court (+2) sert le lapse le
  plus **sévère**, parce qu'une carte totalement ratée doit revenir **plus tôt**.
  Les noms publics des constantes sont conservés (compatibilité).
- **`ZSessionCardSwiper.preserveIndexOnMutation`** (défaut `false`) — conserve la
  carte courante quand la file change d'identité, au lieu de ramener la pile à sa
  première carte. La position est ramenée dans les bornes de la nouvelle file (une
  file qui rétrécit sous l'index le ramène sur la dernière carte). Ni la remise à
  zéro ni la conservation n'émettent `onIndexChanged` : une mutation de file n'est
  pas une avancée. Le paramètre conserve la **position**, jamais l'identité de la
  carte — un hôte qui veut suivre une carte précise pilote l'index par
  `indexController`.
- **5ᵉ seau « carte passée »** — `ZFlashcardSubmission.skipped` (défaut `false`) et
  `ZFeedbackTier.skipped`, alimenté par `zFeedbackTierFor(skipped:)`. Une carte
  passée (« Je ne sais pas ») et une carte ratée portaient la même note et étaient
  donc indistinguables : le retour pédagogique reprochait une erreur à qui n'avait
  rien tenté. Le seau **ne se déduit d'aucune note** — il n'est atteint que sur
  déclaration explicite. Les quatre seaux historiques et tous les agrégats par
  qualité sont inchangés. La banque FR/EN par défaut couvre le nouveau seau.
  ⚠️ `ZFeedbackTier` gagne une valeur : un `switch` **exhaustif sans `default`**
  sur cet enum, chez un hôte, cessera de compiler. Vérifié : aucun des quatre
  dépôts hôtes ne référence `ZFeedbackTier` (`grep` sur `iffd`, `lex_douane`,
  `dodlp-otr`, `dlcfti-otr` — aucune occurrence).
- **`ZFlashcardAnswerInput.markSkippedSubmissions`** (défaut `false`) — marque
  `skipped` sur la soumission émise par « Je ne sais pas », et sur elle seule
  (« Évaluer sans IA » reste une réponse ordinaire). Note, verdict, verrou de
  soumission et auto-passage sont inchangés.
- **`ZTestFiltersDialog.availableSourceIds`** — section de filtre par identifiant
  de provenance (`noteId`, `documentId`, `messageId`…), rendue **uniquement** si
  l'hôte propose des candidats. Libellés par `label(context,
  'zcrud.study.sourceId.<id>')`, repli sur l'identifiant lui-même. Clé de bascule :
  `ZTestFiltersDialog.sourceIdKey(id)`.
  Dossier, tags et types de question restent **hors** de ce dialog : ils
  appartiennent à `ZStudySessionConfig` / `ZStudySessionSelector`, et les porter
  ici créerait deux sources du même filtre.
- **`ZSessionCardSwiper.onSwipeDirection`** + **`enum ZSwipeDirection { start,
  end }`** — seam de **direction du geste**, jamais de notation. Le socle dit
  *un swipe a eu lieu, vers `start` ou vers `end`, sur telle carte* ; ce qu'on
  en fait appartient à l'hôte. L'invariant AD-33 (« le swipe navigue, il ne
  note jamais ») est **tenu et non amendé** : aucun symbole de notation
  n'entre dans le fichier du swiper, et la garde de source qui le vérifie
  (`z_swipe_never_grades_test.dart`) est **inchangée à l'octet**.
  Contrat : appelé **une fois par geste**, avec l'index de la carte
  **chassée**, et **avant** `onIndexChanged(index + 1)` — l'ordre est gardé
  par un journal unique. La direction est **logique** (`start`/`end`, résolues
  contre la `TextDirection` — jamais `left`/`right`, invariant AD-13) : sous
  `rtl`, le même geste physique donne la direction opposée.
  N'émet **que sur un geste** : ni une commande `ZIndexController`, ni le
  bouton accessible « carte suivante » n'appellent le callback. Ces avances
  n'expriment aucune direction, et en relayer une par défaut attribuerait à
  l'utilisateur de lecteur d'écran — le seul à passer par ce bouton — une
  intention qu'il n'a pas formulée. Conséquence pour un hôte qui dérive une
  décision de la direction : cette décision doit rester atteignable sans
  geste (une rangée `ZSrsQualityButtons` en frère y suffit).
  Sans le paramètre, inertie absolue : arbre rendu et suite des index émis
  strictement identiques à l'état antérieur (empreinte de 89 widgets figée
  sur la source d'avant le lot, comparée en égalité stricte).

### Renforcé

- La garde de source anti-« navigation à gauche » du swiper
  (`z_session_card_swiper_a11y_test.dart`) portait sur la **mention** du jeton
  `CardSwiperDirection.left`. Elle porte désormais sur l'**argument de chaque
  appel `swipe(`**, qui doit être `CardSwiperDirection.right` littéral. Plus
  strict (elle attrape maintenant `final d = …; swipe(d);`, que l'ancien
  ancrage laissait passer) et correctement ancré (comparer une direction
  reçue en entrée d'`onSwipe` ne commande aucune navigation).

### Note pour les hôtes

Hôte **passif** : rien à faire, tous les nouveaux paramètres sont opt-in et leur
défaut reproduit le comportement antérieur (arbres et files gelés, mesurés).
Hôte ayant **compensé** :
- celui qui re-fusionnait `sourceIds` après le `pop` de `ZTestFiltersDialog` peut
  retirer sa compensation ;
- celui qui notait lui-même sur `onIndexChanged` de `ZSessionCardSwiper` doit
  savoir que ce rappel n'a **pas** changé (aucune note n'est émise par la pile) ;
- celui qui remontait `ZSessionCardSwiper` par une `key` pour compenser la remise
  à zéro sur mutation peut passer à `preserveIndexOnMutation: true` et retirer la
  clé — les deux ensemble laisseraient la pile repartir de zéro malgré le
  paramètre.

## 3.28.0 — 2026-08-28

### Ajouté

- `ZFlashcardAnswerInput` devient **contrôlable et pluggable**, par cinq
  contrats strictement optionnels :
  - `choiceContentBuilder` — remplace le `Text` brut d'un choix de QCM, sans
    toucher à la sélection, aux sémantiques ni à la cible tactile. Un hôte qui
    rendait ses choix en markdown avait dû **cloner le widget entier** pour y
    parvenir ; il peut revenir au socle.
  - `writtenAnswerFieldBuilder` — remplace le `TextFormField` de la réponse
    rédigée. Le builder reçoit le `controller` et le `focusNode` **détenus par
    la surface** : le texte saisi dans le champ injecté part au barème sans
    câblage supplémentaire.
  - `initialAnswer` — préremplit la réponse rédigée, **une seule fois, au
    montage**. Jamais réinjectée : une valeur repoussée à chaque build
    écraserait la sélection et le curseur en pleine frappe (invariant AD-2).
  - `onAnswerChanged` — observe la réponse courante
    (`ZFlashcardAnswerDraft` : texte, positions cochées, réponse Vrai/Faux).
    Passe par un écouteur, jamais par un `setState` : observer la saisie ne
    reconstruit aucun frère.
  - `isSubmitted` — impose le verrou de soumission (`null` : la correction
    locale décide seule). `true` rend inertes les choix, les boutons
    Vrai/Faux, le champ rédigé, « Indice » et « Je ne sais pas », **sans
    peindre de correction** : la surface n'en fabrique pas. `false` ne rouvre
    pas une soumission déjà consommée.
- `ZFlashcardAnswerDraft` et les typedefs `ZFlashcardChoiceContentBuilder` /
  `ZFlashcardWrittenAnswerFieldBuilder`.

### Corrigé

- L'observation de la réponse rédigée ne suit plus les notifications de
  **sélection** du `TextEditingController` : poser le focus dans le champ
  (l'offset passe de `-1` à `0`) émettait une « saisie » vide avant la
  première frappe. Défaut trouvé par la garde de granularité pendant sa
  propre mise au point, avant toute publication.

### Inertie

- Sans aucun de ces paramètres, l'arbre de widgets des trois variantes (QCM,
  Vrai/Faux, rédaction) est **strictement identique** à celui de la 3.27.0 —
  garde d'égalité stricte sur la séquence complète des types descendants,
  jamais un `contains`.

## [Non publié] — Chantier documentation

### Ajouté

- `README.md` du paquet (gabarit de la charte documentaire) : aperçu,
  installation, démarrage rapide, concepts clés, API principale, cas
  limites et invariants.
- Fiche `docs/site/paquets/zcrud_session.md` (rôle, quand l'utiliser, types
  clés).
- `public_member_api_docs` activé dans `analysis_options.yaml` : l'exhaustivité
  de la documentation de l'API publique devient un invariant vérifié par
  l'analyse statique.
- `CHANGELOG.md` (ce fichier).

### Modifié

- Normalisation de la dartdoc de l'ensemble de l'API publique exportée par le
  barrel (trois moteurs de runtime, surface de saisie, boutons de notation,
  pile swipeable, sélecteur de session, écran de fin, dialog de filtres) :
  première phrase autonome, exemples compilables sur les entités
  principales, invariants d'architecture cités par leur nom stable
  (`docs/site/concepts/invariants.md`). Purge des références de story et
  d'epic, des emoji de journal et des historiques de correctifs — conservation
  des invariants, cas limites et avertissements de contrat (notamment la
  voie d'écriture SRS unique, l'arène des gestes de la surface de saisie et
  la correspondance carte ↔ réponse de l'examen blanc en liste). Aucun
  changement de code — la revue ne porte que sur des commentaires.

Historique antérieur : voir `git log` sur `packages/zcrud_session/`.
