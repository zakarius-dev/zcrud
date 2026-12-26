# Handoff v4.1.0 — formulaire protégé, synchronisation hors ligne et défauts anciens

Préparée le 2026-12-25.

## Monter

Passez `ref: v4.1.0` sur **toutes** les lignes `zcrud_*` et sur les copies `third_party/`,
dans `dependencies` et `dependency_overrides`, puis régénérez votre code
(`dart run build_runner build --delete-conflicting-outputs`).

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

Limites : une ligne devenue invalide après son ajout, sans droit de la modifier, bloque
encore l'enregistrement. La lecture seule dérivée ne s'applique ni aux sous-listes ni au
`dynamicItem`.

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

## Examen (`zcrud_exam`)

Une heure de rappel abîmée ne rend plus l'examen illisible : elle est absente, et `toMap()`
ne la réécrit pas. Rien à faire.
