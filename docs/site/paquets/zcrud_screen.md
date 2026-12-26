---
title: zcrud_screen
description: Écran CRUD assemblé et déclaratif — liste, recherche, onglets, édition, fiche de détail, corbeille, gouvernance par ligne, sélection et export.
---

# zcrud_screen

## Rôle

`zcrud_screen` fournit `ZCrudScreen<T>` : la pièce qui **assemble** les briques
zcrud existantes (`DynamicList`/`ZTabbedList`, `ZRowAction`, `presentEdition` +
`ZPresentationPolicy`, `DynamicEdition`/`ZFormController`, `ZRepository` +
`ZDataRequest.deletedScope`) en un écran CRUD complet, à partir d'une
déclaration (`title` + `ZCrudSource`). `ZCrudScreen` est à `DynamicList` ce que
`DynamicEdition` est aux champs : il prend une déclaration et rend un écran
fonctionnel, sans que l'assemblage ne monte jamais dans le cœur
([invariant AD-1](../concepts/invariants.md#ad-1)).

L'écran est **bâti sur `zcrud_ui_kit`** : la coquille de page
(`ZPageScaffold`/`ZSearchableAppBar`, actions `ZAppBarAction` avec menu de
débordement, recherche `ZAppBarSearchConfig`), la **confirmation** des gestes
destructifs (`showZConfirmDialog`, `ZConfirmTone.destructive`) et la
**notification** d'échec des actions de ligne (`ZToaster`/`ZToasterScope`)
viennent du socle — aucune n'est réinventée ici. Les états vide / chargement /
erreur du listing restent ceux de `DynamicList` (aucun état doublé).

## Quand l'utiliser

- Pour un écran « liste dont on crée, édite et met à la corbeille les
  éléments » — le cas nominal d'un paquet qui s'appelle zcrud — sans réécrire
  le câblage écran par écran.
- Pour les variantes en consultation, **par déclaration** :
  `mode: ZScreenMode.details`, `canCreate: false`,
  `trash: ZTrashMode.none`, une source `ZCrudSource.items(rows)` sans rappels
  d'écriture, ou `ZCrudSource.readOnlyRepository(repo)` quand un tiers écrit la
  donnée (aucun geste d'écriture, quelle que soit l'ACL).
- En cohabitation avec un chemin de données hôte (`ZCrudSource.items` +
  rappels `onSave`/`onSoftDelete`/`onRestore`/`onPurge`).

## Quand ne pas l'utiliser

- Pour une vue qui n'est pas une liste (carte géographique, organigramme) :
  composez directement `DynamicList`/`ZListController`/`presentEdition` —
  l'assemblage est mince, descendre d'un cran ne fait rien perdre.

## Une déclaration minimale, et ses conditions

```dart
import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_screen/zcrud_screen.dart';

Widget buildConsigneesScreen(
  ZRepository<Consignee> repo,
  ZcrudRegistry registry,
) {
  return ZCrudScreen<Consignee>(
    title: 'Consignataires',
    source: ZCrudSource<Consignee>.repository(repo),
    registry: registry,
  );
}
```

Cette déclaration tient en cinq lignes parce que **trois conditions** sont
réunies. Ôtez-en une et elle s'allonge : ce n'est pas un défaut de
l'assemblage, c'est le prix de ce qu'il ne peut plus dériver.

| Condition | Ce qui est dérivé | Si elle n'est pas remplie |
|---|---|---|
| Le modèle est **enregistré au registre** (`@ZcrudModel` + registrar appelé au bootstrap) | champs de liste et de formulaire, projection en cellules, reconstruction d'entité | déclarer `listFields` et `cellsOf`, et fournir un `editionBuilder` : sans registre, l'écran ne sait pas reconstruire l'entité saisie |
| La source est un **`ZRepository`** | lecture, tri, recherche, corbeille, observation des mutations | `ZCrudSource.items` + les rappels d'écriture correspondants |
| Les lignes sont rendues par la **tuile générique** | l'affichage d'une ligne | un `itemBuilder` — c'est-à-dire tout le code de votre carte métier |

Deux conséquences à connaître avant de compter les lignes gagnées :

- une **carte métier** reste du code de l'application ; sur un écran à carte,
  l'assemblage n'apporte pas la brièveté mais le **cycle** (édition, corbeille,
  recherche, gouvernance, notifications) qu'il n'y a plus à recoudre ;
- sans `layout`, l'écran rend une **liste verticale**, sans backend à fournir.
  La **grille de données** (`layout: const ZListDataGridLayout()`) passe par un
  backend de rendu que le cœur n'embarque pas : injectez-le une fois
  (`ZcrudScope(listRenderer: const ZSfDataGridRenderer())`, paquet
  [zcrud_list](zcrud_list.md)). Sans lui, la liste lève une `ZScopeError`
  explicite au premier rendu de ses lignes.

## Autorisation : refus par défaut

Sans ACL déclarée — ni `ZCrudScreen(acl:)`, ni `ZcrudScope(acl:)` — l'écran
n'offre **aucun** geste, et `ZCrudAction.view` refusé bloque l'écran entier :
il rend un état « accès refusé », sans bouton ni recherche, et **n'interroge
pas le dépôt**. L'ouverture totale reste possible, mais **déclarée** :
`ZCrudScreen(acl: const ZAllowAllAcl())`. Le paramètre de l'écran l'emporte sur
le scope ([invariant AD-16](../concepts/invariants.md#ad-16)).

`ZCrudScreen(acl:)` ne gouverne que l'écran : les sous-listes de son formulaire
lisent l'ACL du `ZcrudScope`. `collectionId` est la clé remise à l'ACL ; elle ne
change pas l'endroit où le dépôt écrit.

## Modes d'écran et fiche de détail

`mode` (`ZScreenMode`) décide de ce que l'écran **entier** est ; `detailsEnabled`
ajoute la fiche à un écran complet.

| Déclaration | L'écran offre |
|---|---|
| `mode: ZScreenMode.full` (défaut) | création, édition, corbeille, selon l'ACL et la source |
| `mode: ZScreenMode.full` + `detailsEnabled: true` | tout ce qui précède **et** la fiche de chaque ligne |
| `mode: ZScreenMode.details` | consultation seule : ni création, ni corbeille ; chaque ligne ouvre sa fiche |
| `mode: ZScreenMode.locked` | consultation verrouillée : rien ne s'ouvre (`detailsEnabled` y est ignoré) |

La fiche n'est pas dérivée des colonnes : elle rend **tous** les champs du
formulaire, en lecture seule. Le retour vers l'édition reste offert si l'ACL
accorde `ZCrudAction.update` — `ZCrudEditionScope.onEditOf(context)` rend ce
geste (ou `null`), et **bascule la surface courante sans la refermer** :
aucune route n'est fermée ni rouverte, l'état du formulaire de l'application
survit, seul le titre change. Un formulaire applicatif lit
`ZCrudEditionScope.readOnlyOf(context)` pour se rendre lui-même en lecture.

## Enregistrer et fermer : ce que garantit le formulaire dérivé {#formulaire-derive}

Sans rien déclarer de plus, le formulaire dérivé du registre protège la donnée et
la saisie.

**Il n'enregistre qu'une saisie valide.** Tant qu'une valeur que l'usager peut
corriger est invalide, « Enregistrer » n'écrit rien : les champs fautifs
affichent leur erreur, le premier est amené à l'écran, et un message près des
boutons nomme ce qui retient l'envoi (cinq entrées au plus, le reste est
compté). `beforeSubmit` n'est appelé qu'après cette vérification.

Sont vérifiés :

- les validateurs des champs visibles, comparaisons entre champs comprises ;
- toute saisie illisible, comme « 1.2.3 » dans un nombre ;
- les sous-champs de chaque ligne d'une sous-liste et d'un `dynamicItem`, à toute
  profondeur : leurs validateurs, leurs conditions évaluées sur la ligne, et le
  sous-schéma résolu (`subSchemaResolver`, `itemFieldsResolver`). Les sous-champs
  en lecture seule, `hidden` ou non rendus sont écartés.

Une ligne se désigne par son champ, son rang parmi les lignes conservées, le
sous-champ et son erreur (« Lignes, ligne 2 : Libellé (obligatoire) ») : en
dehors de ce message, la ligne n'affiche pas son erreur d'elle-même. La boîte
d'une ligne accepte une valeur invalide ; c'est l'enregistrement de la fiche qui
la refuse.

Une exception : en mode compact, quand une ligne ajoutée ne pourra plus être ni
modifiée ni supprimée (droits ou actions masquées), la boîte d'ajout la vérifie
avec les mêmes règles avant de l'accepter, et montre le refus, avec les champs
qu'il réclame et qu'elle ne rendait pas. Un gabarit sans
formulaire (`opensForm: false`) dont les valeurs sont alors invalides ouvre la
boîte pour les compléter, sauf si `onCrud` est déclaré : c'est lui qui remplit la
ligne. Un sous-champ que seul `onCrud` remplit se déclare `readOnly` ou `hidden`.

Ne retiennent pas l'enregistrement, faute de pouvoir être corrigés :

- un champ masqué (condition, dérivation ou type `hidden`) ;
- un champ en lecture seule, déclaré ou dérivé. La lecture seule dérivée ne
  s'applique pas aux sous-listes ni au `dynamicItem`, qui restent modifiables et
  vérifiés ;
- un type servi par le `ZWidgetRegistry` sans builder enregistré (géographie,
  téléphone, markdown…), ou un type non rendu (`stepper`) ;
- un champ fichier sans `ZcrudScope.filePicker` ;
- une sous-liste compacte vide à laquelle aucune ligne ne peut être ajoutée ;
- en mode compact, une ligne inchangée qui ne peut pas être modifiée (droit refusé
  ou action de modification non affichée) — pouvoir la supprimer n'y change rien.

Les droits sur les lignes viennent du `ZcrudScope` (ou des seams du champ), pas
de l'`acl` de l'écran. Et ce que l'usager a lui-même changé depuis l'ouverture
reste exigé : une ligne retirée sans droit d'en ajouter, ou un fichier retiré
sans sélecteur, retient l'enregistrement.

Un formulaire que vous dessinez vous-même juge les champs avec
`zValidateFormFields`, et les sous-champs avec `zValidateSubFields`.

**Il ne perd pas une saisie sans le demander.** « Annuler », le retour, un appui
sur le voile, la touche Échap ou le glissement d'une feuille demandent
confirmation quand une saisie n'est pas enregistrée. Sans changement, et après un
enregistrement réussi, aucune question n'est posée. Les trois libellés
(`discardChanges`, `discard`, `keepEditing`) se remplacent par les libellés du
`ZcrudScope`.

Le glissement d'une feuille n'est consulté que chez un présentateur qui le
déclare (`ZGuardedSheetDrag`), comme le présentateur par défaut. Chez un autre
qui permet de le régler (`ZImplicitDismissControl`, dont `ZGetFormPresenter` de
`zcrud_get`), il est coupé sur un formulaire qui peut être édité. Un présentateur
qui n'offre aucun de ces deux ports garde la charge de son geste.

Une règle que les validateurs des champs n'expriment pas se vérifie dans
`beforeSubmit` : une exception levée retient l'enregistrement. Un `editionBuilder`
remplace tout le formulaire, protections comprises ; la recette pour les rendre
à un formulaire applicatif est dans le
[cookbook](../guides/cookbook.md#formulaire-valide).

## Retoucher les valeurs avant l'enregistrement {#before-submit}

Le formulaire dérivé normalise la saisie (types convertis, dates en ISO-8601),
puis la **reconstruit en entité** par le registre. `beforeSubmit` est le seul
point où l'application s'intercale entre ces deux moments — pour y verser un état
qu'aucun champ ne porte (droits, pièces jointes, horodatage métier) sans
redéclarer un formulaire complet.

```dart
ZCrudScreen<Dossier>(
  title: 'Dossiers',
  source: ZCrudSource<Dossier>.repository(repo),
  registry: registry,
  beforeSubmit: (Map<String, Object?> values, Dossier? original) async {
    return <String, Object?>{
      ...values,
      'piecesJointes': await monDepotDeFichiers.publierLesEnAttente(),
    };
  },
);
```

- **La signature est `(values, original) → map`**, et la map rendue peut être
  attendue (`FutureOr`). `values` est la map complète destinée à la
  reconstruction : les valeurs initiales encodées, recouvertes par la saisie
  normalisée du formulaire.
- **`original` est l'entité sur laquelle la surface s'est ouverte** — `null` en
  création, l'entité éditée en édition, la **copie éphémère** (sans identité) en
  duplication.
- **Un seul site pour les trois chemins** : création, édition et duplication
  passent tous par lui. Il n'y a pas de quatrième chemin à couvrir.
- **Il n'est appelé qu'une fois les champs validés.** Un champ que seul le
  crochet remplit se déclare `readOnly` ou `hidden` : éditable et obligatoire, il
  retiendrait la saisie avant que le crochet ne soit appelé.
- **La map rendue remplace `values` telle quelle** sur le chemin
  d'enregistrement : ce qu'on y recopie est persisté avec l'entité.
- **Une exception échoue proprement** : l'enregistrement emprunte le canal
  d'échec de la surface — message affiché dans le formulaire, **aucune
  écriture** — et ne remonte jamais à l'appelant. Le texte affiché est le
  `toString()` de l'objet levé : levez un type dont `toString()` est votre
  message.
- **Un champ fichier dit ce qu'il a perdu** : `values[zRemovedFilesKey('photos')]`
  liste les fichiers que l'usager a retirés du champ `photos`.
- **Sans crochet, le chemin est strictement inchangé** : c'est la même instance
  de map qui poursuit sa route.
- **Sans effet sous `editionBuilder`** : un formulaire applicatif maîtrise déjà
  ses valeurs avant d'appeler `save`.

## Corbeille à trois gestes

`trash` (`ZTrashMode`) décide si la corbeille **existe** ; `trashPolicy`
(`ZTrashPolicy`) décide des gestes qu'elle **offre** : mise à la corbeille,
restauration, suppression définitive. La purge n'apparaît que si la source la
déclare — dépôt appliquant le mixin `ZPurgeable` du cœur, ou
`ZCrudSource.items(onPurge:)`. Sans l'un ni l'autre : aucun bouton, aucune
erreur, la corbeille garde ses deux autres gestes.

Les gestes destructifs passent par la confirmation du socle
(`confirmDestructive`, `true` par défaut) ; annuler n'écrit rien. La
restauration, non destructive, n'est jamais confirmée. `trashRowActions`
déclare les actions de ligne propres à la vue corbeille — `rowActions` ne
s'applique qu'à la vue vivante. `trashCount` (`ValueListenable<int>?`) affiche
une pastille de comptage sur le bouton d'accès, et
`ZTrashPolicy(visibleWhenEmpty: false)` évite un bouton qui mène à une
corbeille vide. Sur une source `items` qui déclare `isDeleted`, l'écran compte
seul.

L'accès à la corbeille est offert à qui peut y agir : restaurer ou supprimer
définitivement. `ZTrashPolicy(viewAccess:)` remplace ce critère d'entrée, sans
ouvrir aucun geste.

## Gouvernance par ligne

`rowAcl` (`ZRowAclResolver<T>`) reçoit l'entité d'une ligne et rend ses droits
effectifs — une seule déclaration gouvernant la vue vivante **et** la
corbeille, les actions rendues en boutons **comme** en menu :

```dart
ZCrudScreen<Dossier>(
  title: 'Dossiers',
  source: ZCrudSource<Dossier>.repository(repo),
  registry: registry,
  rowAcl: (dossier) => dossier.cloture
      ? const ZRowPermissions.locked(reasonKey: 'dossierCloture')
      : const ZRowPermissions.unrestricted(),
);
```

Le résolveur **restreint, il n'élargit jamais** : sa composition avec l'ACL de
l'écran (ou du scope) est une intersection. La présentation d'une action fermée
suit la nature du refus — un **droit** refusé obéit à `actionAclMode`
(`hide` masque, `disable` montre inerte avec son motif), tandis qu'une action
simplement **inapplicable** à la ligne (`ZRowAction.enabledFor`) reste toujours
rendue, inerte et motivée.

## Requête, onglets et recherche

`query` (`ZListQueryPolicy`) porte le **tri par défaut**, les **filtres
permanents**, la **taille de page**, et la sémantique de la recherche —
`searchScope` (les colonnes interrogées), `searchFolding` (ce qui est ignoré
en comparant) et `searchSubject` (la valeur stockée, ou le texte affiché). Sans
déclaration, les requêtes émises sont exactement celles d'un écran non
gouverné : aucun filtre, aucun tri, aucune limite, recherche sur les seuls
champs `searchable`. `ZListQueryPolicy.legacySearch()` réunit les réglages d'une
recherche large : toutes les colonnes, sans accents ni espaces, dans le texte
affiché.

Sur un dépôt, trois réglages coûtent la lecture du jeu entier : `itemFilter`
(prédicat Dart sur l'entité) et `baseFilterGroups` (« cette valeur **ou** un champ
jamais renseigné ») à chaque requête, `legacySearch()` tant qu'un terme est saisi.
Un dépôt qui déclare `ZDelegatesSearch`, comme ceux de
[zcrud_firestore](zcrud_firestore.md), lit aussi son jeu entier pendant une
recherche. Réservez ces voies aux listes qui tiennent en mémoire.

**Une taille de page borne la liste.** Sur un dépôt, avec `pageSize`, l'écran
affiche la première page et n'en charge pas d'autre ; sans elle, il lit tout le jeu
filtré. Pour une liste qui charge la suite, descendez à `DynamicList` et
`ZListController.loadMore()`
([recette](../guides/cookbook.md#liste-recherche-tri)).

`mutationScope` (`ZListMutationScope`) fixe ce que la liste **écoute** pour se
relire : par défaut, sa propre requête ; `collection` l'étend à toute la
collection, `none` la coupe. Avec une taille de page, l'écoute par défaut ne
couvre que la première. Une relecture garde les lignes affichées jusqu'à
l'arrivée des nouvelles.

**Ce que l'écoute attend du dépôt** : `watch` remet l'état courant à chaque abonné,
dès l'abonnement, liste vide comprise. La liste ignore cette première émission et
se relit à chacune des suivantes. Un dépôt qui n'émet rien à l'abonnement voit donc
sa première écriture passer inaperçue. Sur un flux de diffusion :

```dart
@override
Stream<List<Dossier>> watch(ZDataRequest request) =>
    Stream<List<Dossier>>.multi((out) {
      out.add(_select(request)); // l'état courant, pour CET abonné
      final sub = _changes.stream.listen((_) => out.add(_select(request)));
      out.onCancel = sub.cancel;
    });
```

Sur la grille de données, un clic d'**en-tête** trie la colonne, là où le socle
ordonne lui-même la liste : voie `items`, ou dépôt lu en entier.
`headerSort` (`ZHeaderSortMode`) l'étend à tous les listings (`always`, index à
la charge de l'application) ou le retire (`never`). Une colonne qui affiche un
libellé se trie sur une autre cellule par `ZColumnOverride(sortField:)`. Un tri
**par défaut** ordonne la liste sans flèche dans l'en-tête : la flèche signale un
tri demandé par l'usager.

En mode **onglets** (`tabs`, `ZListTab`), un onglet porte son filtre de
catégorie, ses **droits** (`acl`), ses **intitulés de formulaire** (`titles`) et
son **compteur** (`countOf`), appliqués à l'onglet actif. La cascade
**onglet > écran > scope** est une intersection : un onglet ne peut pas rouvrir
un geste refusé plus haut. La politique de requête reste lisible par les pages
via `ZListQueryPolicy.of(context)`, et se compose avec le filtre de catégorie
— jamais à sa place.

Un onglet a deux formes. **Assemblé** (sans `builder`), il partage le schéma, les
tuiles, les actions de ligne et la recherche de l'écran. **À builder**, il rend
votre widget : l'écran n'y accroche ni action ni recherche. Un seul onglet à
builder retire à toute la barre la recherche partagée et la corbeille par onglet.

Depuis n'importe quelle vue posée sous l'écran,
`ZCrudScreenScope.maybeOf(context)` donne accès à `sortBy` et `filterBy` : un
tri demandé remplace le tri par défaut, des filtres demandés s'**ajoutent** aux
filtres permanents, qu'aucun appel ne peut lever. Ces deux demandes suivent
l'usager d'un onglet à l'autre, et vers la corbeille.

`tabsStore` (`ZListTabsStore`) fait **survivre l'onglet actif et le défilement
de chaque onglet** à la fermeture de l'écran — deux choses, pas une : un onglet
retrouvé en haut de sa liste n'a restitué que la moitié du geste. Le paquet ne
connaît pas le stockage, seulement le port (quatre méthodes synchrones qui ne
lèvent jamais, même patron que `ZSectionCollapseStore`). L'écriture est **par
emplacement**, jamais par portée entière : mémoriser l'offset d'un onglet
n'efface ni l'index, ni l'offset du voisin. La **clé de portée est dérivée** —
type d'entité, identité de l'écran (`collectionId`, à défaut le titre) et jeu
d'onglets —, si bien que deux écrans ne se marchent jamais dessus et qu'un
changement de jeu d'onglets invalide naturellement l'ancienne préférence
(`tabsScopeKey` reste la voie d'échappement). Lecture tolérante
([AD-10](../concepts/invariants.md#ad-10)) : index absent ou **hors bornes** ⇒
premier onglet, offsets absents ⇒ zéros, store qui lève ⇒ traité comme absent.
Sans `tabsStore`, ni lecture, ni écriture, ni widget supplémentaire.

## Actions d'app-bar dépendantes de l'état

`actions` (`List<ZAppBarAction>`) est le bon défaut : une action déclarée en
**données** porte son `semanticLabel`, sa cible tactile et son débordement, là
où le chemin déprécié `appBarActions` transmet des widgets muets pour un
lecteur d'écran. Mais une liste figée ne sait exprimer qu'une action
**constante**.

`actionsBuilder` la complète — **exclusif** avec elle (assertion au montage) —
et rend lui aussi des `ZAppBarAction`, jamais des widgets : la conditionnalité
sans rien perdre de l'accessibilité. Il reçoit un `ZAppBarActionsContext`
portant l'**ACL résolue** (restriction de l'onglet actif déjà composée), le
**tabIndex**, l'**itemCount** de la vue courante, `isEmpty` et `isTrashView` —
et rien de l'état interne de l'écran.

Le builder est réévalué quand l'onglet, le comptage ou la portée changent, et
**seule la coquille est rebâtie** ([AD-2](../concepts/invariants.md#ad-2)) : le
corps est construit une fois, au-dessus des abonnements, et transmis tel quel.
Le comptage vient de `entitiesInViewListenable`, dont le notifieur n'est créé
qu'au premier accès — **un écran sans `actionsBuilder` ne paie rien**.

## Sélection multiple et actions de masse

`selection` (`ZSelectionPolicy`) câble la case à cocher par ligne et la barre
d'actions de masse, qui apparaît au premier élément coché. `null` — le défaut —
laisse l'écran strictement inchangé. Les actions assemblées suivent la vue
(corbeille sur les vivants ; restauration et suppression définitive en
corbeille) et sont gouvernées par la **même** voie que les actions de ligne :
une entité que `rowAcl` ou `enabledFor` n'admet pas est **exclue du lot avant
toute écriture**. Un lot partiellement en échec le dit — succès, échecs,
éléments écartés, et le nom des éléments en échec ; le `ZBatchReport` complet
est remis à l'application par `ZSelectionPolicy.onReport`. `batchActions`
ajoute les actions de masse de l'application après les actions assemblées.

La sélection porte sur la liste que l'écran possède : elle n'est pas offerte
quand il rend des onglets.

## Export du listing

`export` (`ZExportPolicy`) offre l'export de la liste : un format déclaré = une
entrée dans le menu de débordement de l'app-bar. **Aucun format par défaut** —
sans politique, ni entrée, ni menu, ni dépendance : l'écran ne connaît que le
port `ZListExporter` du cœur et ne dépend d'**aucun** paquet d'export.

```dart
ZCrudScreen<Dossier>(
  title: 'Dossiers',
  source: ZCrudSource<Dossier>.repository(repo),
  registry: registry,
  export: ZExportPolicy(
    exporters: const <ZListExporter>[ZCsvListExporter()],
    onExported: (context, file) => maPlateforme.enregistrer(file),
  ),
);
```

Ce qui est exporté est **ce qui est affiché** : les lignes réellement listées
(tri, filtres, recherche et vue déjà appliqués), avec les colonnes dérivées du
schéma et leurs valeurs **formatées**. Les ornements d'écran — numéro d'ordre,
cases à cocher, boutons — n'entrent jamais dans le fichier. Une sélection en
cours restreint l'export aux seuls éléments cochés. Le fichier va où
l'application décide (`onExported` reçoit octets, nom suggéré et type MIME).
Les exporteurs concrets vivent dans [zcrud_export](zcrud_export.md) (CSV,
Excel) et [zcrud_export_pdf](zcrud_export_pdf.md) (PDF). L'export est gouverné par
la permission `ZCrudAction.view`.

## Menus, appui long et coloration

Les actions de ligne se rendent en boutons ou en menu, selon
`rowActionsPresentation` :

| Valeur | Rendu |
|---|---|
| `inline` (défaut) | un bouton par action |
| `menu` | un déclencheur de menu par ligne, à la place des boutons |
| `contextMenu` | le déclencheur, plus le clic droit et l'appui long |
| `auto` | des boutons jusqu'à `inlineActionLimit` actions (2 par défaut), le déclencheur au-delà ; le geste contextuel dans les deux cas |

Sur la grille de données, le déclencheur prend place dans la cellule d'actions et
le geste contextuel n'est pas posé. Une vue `ZListCustomLayout` ne reçoit aucune
action. Dans votre propre tuile, `ZRowActionsTrigger` rend le même déclencheur et
`ZRowActionsMenu` y ajoute les gestes.

L'appui long étant réclamé par plusieurs fonctions, son propriétaire se
**déclare** une fois pour l'écran — `longPressOwner` (`ZRowLongPressOwner`) : menu
contextuel (défaut), ouverture de la **sélection multiple**, ou copie de cellule du
backend de rendu. Un choix unique et déclaré, plutôt que trois réglages qui
permettraient d'en désigner deux à la fois. Le clic droit reste au menu.

`rowColor` teinte les lignes selon un état métier, dans une vue à tuiles comme
en tableau, la décision se prenant sur l'**entité typée** — jamais sur une
cellule formatée :

```dart
ZCrudScreen<Convocation>(
  title: 'Convocations',
  source: ZCrudSource<Convocation>.repository(repo),
  registry: registry,
  rowColor: (context, c) => c.enRetard
      ? ZRowTint(
          Theme.of(context).colorScheme.errorContainer,
          semanticLabel: 'convocation.enRetard',
        )
      : null,
);
```

**Aucune couleur n'est codée dans zcrud** : la teinte vient entièrement du
thème de l'application, d'où le `BuildContext` passé au seam. Sans `rowColor`
— ou pour une ligne rendant `null` — le rendu est strictement inchangé, pas un
widget de plus dans l'arbre. Une information portée par la **seule** couleur
étant perdue pour un usager daltonien, à l'impression et pour un lecteur
d'écran, `ZRowTint.semanticLabel` la rend audible ; la rendre visible autrement
(icône, pastille, mot d'état) reste l'affaire de la tuile
([invariant AD-13](../concepts/invariants.md#ad-13)).

## Navigation de l'application {#navigation}

L'écran **construit** le `Scaffold` : il relaie donc `drawer` et `endDrawer` au
socle, tels quels, pour qu'une application à modules puisse attacher son menu à
un écran assemblé sans imbriquer un second `Scaffold`.

```dart
ZCrudScreen<Navire>(
  title: 'ships',
  source: ZCrudSource<Navire>.repository(repo),
  drawer: MonMenuLateral(), // votre menu, votre ACL, votre responsive
);
```

**Le menu appartient à l'application** : le paquet n'en fournit aucun, n'impose
aucun comportement responsive et n'y applique aucune règle de droits.

**Le bouton d'ouverture est inséré par Material**, pas par zcrud : il n'apparaît
que si la place du `leading` est libre (`automaticallyImplyLeading`, non
réimplémenté ici).

| Situation | Bouton de menu | Tiroir atteignable ? |
|---|---|---|
| Vue normale, pas de `leading` | inséré par Material | oui (bouton + glissement) |
| `leading:` déclaré par l'hôte | absent — le `leading` prime | oui, par glissement depuis le bord |
| Vue **corbeille** | absent — le bouton de retour occupe la place | oui, par glissement depuis le bord |
| **Recherche ouverte** | absent — le bouton de fermeture occupe la place | oui, par glissement |

La règle de la corbeille est **figée et gardée** : sortir de la corbeille prime
sur changer de module. L'état **« accès refusé » porte lui aussi le tiroir** —
c'est l'écran où la navigation manque le plus, l'usager n'y ayant ni contenu ni
sortie. Sans `drawer`/`endDrawer` déclarés : aucun tiroir, aucun bouton.

## Journal d'une entité {#journal}

`history` (`ZEntityHistorySource<T>`, port du cœur) ajoute à chaque ligne une
action **Journal** qui présente les versions antérieures de l'entité dans une
feuille modale, avec les différences d'une entrée à la suivante. Sans source
déclarée, **aucun geste, aucun abonnement, aucun nœud de rendu** d'historique
n'est créé. L'action est gouvernée comme toutes les autres, par la permission
`ZCrudAction.history`.

Le port a une seule méthode — `Stream<List<ZHistoryEntry>> watchHistory(T)` —
et le socle **ne connaît ni le stockage, ni la forme du journal métier** : une
entrée est écrite, ordonnée et désérialisée par l'application.

### Ce qu'une entrée porte

| Champ | Contrat |
|---|---|
| `at` | Instant fourni par l'hôte. `null` reste une donnée **invalide**, jamais remplacée par l'heure courante. |
| `action` | Opération CRUD standard (`ZCrudAction`), **localisée par le socle**. |
| `operationLabel` | Libellé métier **déjà résolu** par l'hôte, pour une opération absente de `ZCrudAction`. |
| `authorLabel` | Auteur **déjà résolu** par l'hôte. |
| `previousValue` | État immédiatement **avant** cette mutation, si l'hôte le conserve. |

Une entrée n'est rendue que si `at` est non nul **et** qu'elle porte soit une
`action`, soit un `operationLabel` non vide. Les entrées incomplètes sont
simplement ignorées ([AD-10](../concepts/invariants.md#ad-10)) — comme un flux
en erreur, traité en liste vide.

### Le contrat de diff : à quoi chaque entrée est comparée

Les différences affichées sous une entrée ne comparent pas l'entrée à
elle-même : le socle compare le `previousValue` de l'entrée à **son état
d'après**, qui est

- pour la **première** entrée de la liste : l'**entité courante** telle que
  l'écran la projette en cellules ;
- pour toute autre entrée : le `previousValue` de l'entrée **immédiatement plus
  récente**.

Les clés présentes d'un seul côté sont rendues comme un ajout ou un retrait ;
les valeurs différentes comme `avant → après`. Les maps et listes imbriquées
sont comparées **atomiquement** — un changement à l'intérieur d'une structure
est signalé, mais pas détaillé clé par clé.

### Le socle ne trie pas : l'ordre est une obligation de l'hôte

`watchHistory` est consommé **dans l'ordre où il émet**. Le socle ne réordonne
rien, et il ne peut pas le faire : `at` est nullable et l'ordre métier
appartient à l'application.

Or le contrat de diff ci-dessus suppose un ordre **antichronologique** (du plus
récent au plus ancien). **Un flux ordonné autrement produit des différences
fausses** — pas une liste mal triée, mais des « avant → après » inversés ou
sans rapport. Trier le flux du plus récent au plus ancien est donc une
obligation de l'implémentation du port, pas une préférence d'affichage.

`showZEntityHistory<T>(context, entity:, source:, currentValue:)` est exporté :
un hôte peut présenter le même journal depuis sa propre surface, en fournissant
lui-même l'état courant projeté.

## Types clés

| Type | Rôle |
|---|---|
| `ZCrudScreen<T>` | Écran CRUD assemblé et déclaratif. |
| `ZCrudSource<T>` | Source déclarative : `.repository(…)`, `.readOnlyRepository(…)` ou `.items(…)` (avec `onSave`/`onSoftDelete`/`onRestore`/`onPurge`). |
| `ZScreenMode` | Portée de l'écran : `full` / `details` / `locked`. |
| `ZTrashMode` / `ZTrashPolicy` | Existence de la corbeille / gestes qu'elle offre. |
| `ZListQueryPolicy` | Tri, filtres permanents, pagination, sémantique de recherche et périmètre d'écoute du listing. |
| `ZHeaderSortMode` | Où l'écran offre le tri au clic d'en-tête : `auto` / `always` / `never`. |
| `ZListTabsStore` | Persistance de l'onglet actif **et** du défilement par onglet — port neutre, écriture par emplacement, clé de portée dérivée. `ZInMemoryListTabsStore` sert les tests. |
| `ZAppBarActionsBuilder` / `ZAppBarActionsContext` | Actions d'app-bar dépendantes de l'état, rendues en données (`ZAppBarAction`). Exclusif avec `actions`. |
| `ZRowAclResolver<T>` / `ZRowPermissions` | Droits effectifs d'une ligne, en intersection avec l'ACL de l'écran. |
| `ZEntityHistorySource<T>` / `ZHistoryEntry` | Port de lecture du journal d'une entité et ses entrées. Ordre **antichronologique à la charge de l'hôte** — le socle ne trie pas. |
| `ZRowActionsPresentation` / `ZRowLongPressOwner` | Rendu des actions de ligne / propriétaire de l'appui long. |
| `ZRowActionsTrigger` / `ZRowActionsMenu` | Déclencheur de menu et gestes contextuels, à poser dans une tuile de l'application. |
| `ZSelectionPolicy` | Sélection multiple et barre d'actions de masse. |
| `ZExportPolicy` | Formats d'export offerts et remise du fichier à l'application. |
| `ZRowTint` | Teinte d'une ligne, doublée d'un libellé annoncé. |
| `ZCrudTitles` | Porte-titres de la surface d'édition (`create`/`copy`/`update`/`read`). |
| `ZCrudScreenScope` / `ZCrudScreenActions` | Accès, depuis une tuile, au cycle d'édition et de consultation **de l'écran**. |
| `ZCrudEditionScope` | Transport de la lecture seule et du retour vers l'édition jusqu'au formulaire applicatif. |
| `ZCrudEditionBuilder<T>` | Formulaire applicatif, voie d'échappement de l'édition dérivée. |
| `ZCrudBeforeSubmit<T>` | Transformation de la map normalisée, avant reconstruction en entité — création, édition et duplication. |
| `presentFormEdition` | Présente un formulaire hors de tout écran CRUD, le valide et rend ses valeurs, ou `null` à l'abandon. |
| `ZFormOnly` / `ZFormOnlyController` | Le formulaire seul, dans votre page, et son pilotage : `validate()`, `submit()`, `hasUnsavedChanges`. |
| `ZCrudItemBuilder<T>` | Tuile de liste (reçoit l'entité `T`), voie d'échappement du rendu par défaut. |

## Cas limites

- **Une tuile ouvre le cycle de l'écran, pas le sien.** Depuis une carte
  descendante de l'écran, `zCrudEditionOpener(context, entity)` et
  `zCrudDetailsOpener(context, entity)` rendent le rappel d'ouverture — ou
  `null` quand le geste n'est pas possible, pour qu'on ne dessine pas un bouton
  mort. La surface ouverte est celle de l'écran à l'identique (même politique,
  même poids de formulaire, même `onSave`, mêmes titres). Un rappel d'édition
  passé à vos cartes par fermeture court-circuiterait tout cela.
- **Refus fail-closed, jamais d'exception**
  ([AD-10](../concepts/invariants.md#ad-10)) : hors d'un `ZCrudScreen`,
  `maybeOf` rend `null` ; une capacité refusée rend `false` ; une ouverture
  demandée malgré tout ne présente rien.
- **Le champ « widget libre » n'est pas dispensé.** Un widget hôte servi par le
  `ZWidgetRegistry` dessine ses propres contrôles : le socle lui transmet bien
  `ctx.field.readOnly`, mais c'est au widget de l'honorer, sinon la fiche
  « lecture seule » reste cliquable.
- **Un champ vide disparaît de la fiche.** En lecture, il n'apparaît que s'il
  déclare `showIfNull: true`.
- **La page pleine est nue.** Une fenêtre d'au moins 840 dp avec
  `formWeight: ZFormWeight.heavy` ouvre le formulaire en page pleine. Cette route
  n'apporte ni `Scaffold` ni `Material` : fournissez un `editionBuilder` qui rend
  son `Scaffold`. Elle ne reprend pas non plus le `ZcrudScope` posé sur l'écran, là
  où la feuille et le dialogue le reprennent. Posez le scope au-dessus du
  `Navigator` : autour de `MaterialApp`, ou dans son `builder` ; sinon le
  formulaire s'ouvre sans registre de widgets, sans vos libellés et avec l'ACL
  refusante.
- **`emptyStateBuilder` parle d'une source vide**, pas d'une recherche sans
  résultat, qui garde son propre état.
- **Le `MaterialApp` attendu est celui de `package:material_ui`.** Sous celui de
  `package:flutter/material.dart`, les widgets de zcrud ne trouvent ni thème, ni
  localisations, et lèvent.

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_screen/README.md) — installation, démarrage rapide, API complète.
- [zcrud_core](zcrud_core.md) — les briques assemblées (liste, édition, registre, ACL).
- [zcrud_navigation](zcrud_navigation.md) — `presentEdition` et la politique de présentation.
- [zcrud_ui_kit](zcrud_ui_kit.md) — coquille de page, app-bar recherchable, confirmation et toaster consommés par l'écran.
- [zcrud_list](zcrud_list.md) — backend de **rendu** Syncfusion (`ZListRenderer`), à injecter pour le layout `dataGrid`.
- [zcrud_export](zcrud_export.md) et [zcrud_export_pdf](zcrud_export_pdf.md) — les exporteurs de liste déclarés sur `export`.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
