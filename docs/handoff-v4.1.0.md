# Handoff v4.1.0 — formulaire protégé, synchronisation hors ligne et défauts anciens

Préparée le 2026-12-26.

## Monter

Passez `ref: v4.1.0` sur **toutes** les lignes `zcrud_*` et sur les copies `third_party/`,
dans `dependencies` et `dependency_overrides`, puis régénérez votre code
(`dart run build_runner build --delete-conflicting-outputs`).

Vous venez de la 4.0.0 : lisez aussi le [handoff 4.0.1](handoff-v4.0.1.md) (quatre défauts de
l'éditeur), dont le contenu est inclus. Deux de ces corrections sont dans la copie de
`flutter_quill` : laissée sur `v4.0.0`, elle garde ces deux défauts, et `pub get` ne le signale
pas.

## Formulaire de `ZCrudScreen`

Le formulaire construit par `ZCrudScreen` n'enregistre plus tant qu'une valeur que l'usager
peut corriger est invalide (sous-listes et `dynamicItem` compris) et demande confirmation
avant d'abandonner une saisie. Il peut remplacer un formulaire écrit à la main écran par
écran. Aucun paramètre public n'est ajouté à `ZCrudScreen`.

À vérifier :

- **Validation que vous faisiez dans `beforeSubmit`** : elle est redondante. `beforeSubmit`
  n'est plus appelé quand la saisie est invalide.
- **Champ exigé et éditable que seul `beforeSubmit` remplit** : il bloque désormais. Déclarez-le
  `readOnly` ou `hidden`. De même pour un sous-champ que seul `onCrud` remplit, sur une ligne
  que l'usager ne pourra plus ni modifier ni supprimer.
- **Fiches anciennes** dont un champ exigé est vide : il faut le remplir avant d'enregistrer
  autre chose.
- **Confirmation que vous aviez ajoutée** autour de la fermeture : retirez-la, la question
  serait posée deux fois.
- **GetX** (`ZGetFormPresenter`) : on ne ferme plus un formulaire modifiable en le faisant
  glisser.
- **Essais d'application** qui touchent « Annuler » après une saisie : ils voient la question.

Ces protections sont celles du formulaire de `ZCrudScreen`. Un formulaire que vous montez
vous-même (`ZFormOnly`, `ZEditionSubmitController`) ne juge toujours pas les sous-champs :
appelez `zValidateSubFields`. Deux effets valent aussi pour lui : la boîte d'ajout refuse une
ligne invalide qu'on ne pourrait plus corriger, et les sous-champs d'un `dynamicItem` suivent
la saisie.

Limites :

- Une ligne devenue invalide après son ajout, sans droit de la modifier, bloque encore
  l'enregistrement.
- La lecture seule dérivée ne s'applique ni aux sous-listes ni au `dynamicItem`.
- Pour un sous-champ déjà affiché, un changement de **validateurs seuls** (sous-schéma dérivé)
  n'est repris qu'à son prochain montage : son message peut dater. Le refus d'enregistrement,
  lui, juge les règles en vigueur.

## Sous-listes, `dynamicItem` et boîte d'ajout (tous les formulaires)

Ces corrections valent aussi pour un formulaire que vous montez vous-même :

- Ouvrir une fiche dont une sous-liste a un sous-schéma dérivé ne lève plus
  `markNeedsBuild called during build` et ne passe plus pour une saisie.
- Les sous-champs d'un `dynamicItem` qui dépendent de la saisie se mettent à jour à chaque
  frappe. Un sous-champ dont le type ou la lecture seule change est rendu dans son nouvel état.
- La boîte d'ajout montre les champs qu'un refus réclame.
- `reset()` après un refus et `reseed()` ne laissent plus une sous-liste à sous-schéma dérivé
  réécrire la saisie d'avant.

**Si vous aviez compensé** l'un de ces défauts (formulaire recréé par une nouvelle clé après
`reset()`, second `reset()`, remontage forcé d'un sous-champ), retirez la compensation.

## `reset()` et `reseed()` : deux notifications de `reseedRevision`

`ZFormController.reset()` et `reseed()` notifient `reseedRevision` **deux fois** : une fois avant
les écritures, une fois quand l'état est final. Le compteur avance donc de 2 à chaque appel.

À vérifier :

- Un code qui comparait la nouvelle révision à « la précédente + 1 » ne le fait plus.
- Un écouteur est appelé deux fois, la première avec les valeurs **encore anciennes** : il doit
  le supporter, ou n'agir que sur l'état qu'il lit à la seconde. Auparavant chaque appel
  notifiait une fois, après l'écriture.

## Texte riche (`zcrud_markdown`)

Une fiche chargée juste après la première image (`reseed()` posé depuis un rappel de fin d'image)
n'est plus remplacée par l'ancienne valeur, donnée perdue et formulaire annoncé non modifié.
Le défaut existait avant la 4.0.0 ; à partir de la 4.0.0, le formulaire s'annonçait en plus non
modifié.

- **Si vous aviez retardé le chargement** (délai, second rappel de fin d'image) pour
  l'éviter, vous pouvez retirer le délai.
- **Widget d'hôte qui convertit à l'ouverture** avec `ZFieldWidgetContext.normalizeValue` :
  si la conversion s'écrit plus tard que sa lecture, comparez d'abord avec `liveValue`, sinon le
  même écrasement reste possible.

## Synchronisation hors ligne (`zcrud_firestore`)

`ZOfflineFirstBoxRepository` renvoie désormais, à l'écoute et à `sync()`, les modifications et
les suppressions dont l'envoi avait échoué. Il ne renvoie que ce qui n'est jamais parti (marque
posée à l'écriture, levée à la confirmation du serveur), jamais par-dessus un document sans
`updated_at` lisible, ni d'après le cache de Firestore.

À vérifier :

- **Les modifications restées bloquées avant la 4.1.0 ne repartent pas** : elles n'ont pas de
  marque. Les réenregistrer les envoie.
- **Store local écrit par vous**, ou décorateur de `HiveZLocalStore` : sans
  `ZUnsentWritesStore`, seules les entrées absentes du serveur sont envoyées, comme avant.
- **Si vous aviez compensé** (renvoi maison au démarrage, réenregistrement périodique),
  retirez-le : il s'ajouterait au renvoi.
- `sync()` n'envoie plus rien tant que Firestore ne répond que de son cache.
- Revenir en 4.0.0 sur une boîte déjà écrite peut envoyer au serveur la clé locale
  `_zcrud_unsent`.

Inchangé : une fiche vivante absente du serveur est envoyée, même sans marque. Une fiche
supprimée définitivement par un appareil peut donc revenir depuis un autre qui l'a encore.
`ZOfflineFirstRepository` (l'autre dépôt) n'est pas modifié : il envoie toute copie locale plus
récente et tient un document sans date pour le plus ancien.

## Listes dans les modèles (`zcrud_generator`)

Les listes se lisent et s'écrivent élément par élément, comme le champ simple du même type :
les listes de dates et de plages de dates ne sont plus relues vides, et une `List<double>`
garde les valeurs enregistrées en entier.

À vérifier, **après régénération** :

- `toMap()` écrit une `List<DateTime>` en textes ISO-8601 et une `List<ZDateRange>` en maps.
  Retirez les conversions que vous aviez ajoutées autour : elles lèvent désormais.
- **Firestore** : sans `persistAs: timestamp`, ces listes sont enregistrées en texte et non
  plus en `Timestamp`. Les anciennes valeurs restent lisibles, mais une requête serveur sur ces
  champs ne verra plus les nouvelles. Pour garder `Timestamp`, déclarez le champ
  `persistAs: ZPersistAs.timestamp`.
- Sans `persistAs: timestamp`, une date en heure locale est écrite sans fuseau, comme pour un
  champ simple.
- Une liste de listes annotée fait échouer le build (le code émis ne compilait pas).

## Chat au clavier (`zcrud_chat`)

Toutes les commandes du chat s'atteignent par Tab et s'activent par Entrée ou Espace ; les
menus se ferment par Échap. Dans un message replié, Tab ne descend pas sous « Afficher plus ».
Le toucher et la souris ne changent pas.
`ZChatNotebookScreen.confirmRemoveSource` demande une confirmation avant de retirer une
source.

À vérifier :

- **Doublons pour le clavier** (boutons superposés, `Focus` ou `Shortcuts` autour d'une
  commande du chat) : retirez-les, chaque commande aurait deux arrêts de tabulation.
- **Widgets que vous fournissez** (`menuBuilder`, `triggerBuilder`, `actionsMenuBuilder`,
  `headerBuilder`, `groupHeaderBuilder`, `sourceItemBuilder`) : rendez-les focalisables.
- **Panneau des sources monté à la main** dans `headerBuilder` pour obtenir la confirmation :
  passez à `sourcesPort` et `confirmRemoveSource`, sinon deux panneaux s'affichent.
- **Essais d'application** qui comparent l'arbre ou les libellés sémantiques du chat : chaque
  commande forme son propre nœud, et une réponse qui cite ses sources a des nœuds enfants.
  Un nœud comparé par `matchesSemantics` ajoute `isFocusable` et `hasFocusAction`.

Limites :

- Un `nextFocus()` appelé par programme, avant toute touche depuis un message replié, peut
  poser le focus sous la coupe ; aucune touche d'activation n'agit alors.
- Un raccourci propre à l'application, sur une autre touche (Suppr, une lettre), n'est pas
  bloqué sur une commande restée focalisée sous la coupe.
- Un champ de saisie garde ses touches, même sous la coupe (choix voulu).
- Un `FocusScope` posé par l'application dans un message retient le Tab, replié ou non ;
  `traversalEdgeBehavior: TraversalEdgeBehavior.parentScope` le laisse sortir.
- Les boutons d'un rendu d'hôte restent muets pour un lecteur d'écran sous le résumé ; la fiche
  `zcrud_chat` indique comment les annoncer.

## Examen et nombres illisibles

- `ZExam.fromMap` ne lève plus quand l'heure de rappel est abîmée : elle est absente et
  `toMap()` ne la réécrit pas. `reminder_days_before` garde un seuil écrit en texte ou en
  décimal. Un seuil ou un jour de récurrence non fini est écarté.
- Un nombre enregistré en `NaN` ou infini (ordre, compte, série, intervalle, qualité, page,
  taille, entiers d'un modèle) retombe sur la valeur de repli au lieu de faire lever la lecture
  (`zcrud_study_kernel`, `zcrud_flashcard`, `zcrud_document`, `zcrud_generator`).

Rien à faire, sauf si une application comptait sur cette exception.

## Vérification

Rejouée le 2026-12-26 sous Flutter 3.50.4 :

- `melos run generate` : RC=0, aucun fichier généré modifié.
- `melos run analyze` : RC=0 sur tout le dépôt, sans erreur ni avertissement.
- `flutter test --no-pub` depuis le dossier de chaque paquet : 41 verts, 16 349 essais, aucun
  sauté. `example` : 197.
- `zcrud_generator`, par `dart test` : 238 verts.
- `melos run verify` : RC=0. `scripts/ci/prove_gates.dart` : 69 sur 69.
- Une application neuve qui prend les 42 paquets et les copies `third_party/` en dépendances
  git résout et s'analyse sans problème.

Les applications hôtes n'ont pas été rejouées.
