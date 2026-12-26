---
title: zcrud_exam
description: Domaine des examens datés — rappels, calcul de proximité par horloge injectée.
---

# zcrud_exam

## Rôle

`zcrud_exam` fournit l'entité canonique `ZExam` — un examen rattaché à un
dossier, avec une date, des seuils de rappel en jours, une récurrence
hebdomadaire optionnelle et une heure de rappel typée (`ZReminderTime`).
C'est un paquet **pur-Dart** : son code n'importe ni Flutter, ni gestionnaire
d'état, ni SDK Firebase. Il tourne sur la seule VM Dart, mais `zcrud_core`
déclare le SDK Flutter : il doit être installé pour que les dépendances se
résolvent. Toute sa logique de proximité (`daysUntil`, `isPast`,
`isApproaching`) est pure et déterministe — l'horloge courante est un paramètre
explicite, jamais un `DateTime.now()` implicite.

## Quand l'utiliser

- Pour modéliser une échéance d'examen datée, rattachée à un dossier
  d'étude, avec ses seuils de rappel.
- Pour calculer la proximité d'une échéance (« ce rappel est-il dû
  aujourd'hui ? ») de façon testable, sans dépendre de l'horloge système.
- Pour combiner un modèle de rappel relatif (« N jours avant ») et un modèle
  hebdomadaire (« ces jours de la semaine ») sur la même échéance, avec
  `ZReminderRecurrence`.

## Quand ne pas l'utiliser

- Pour de la planification générale hors du domaine d'étude : `ZExam` est
  spécifiquement une échéance rattachée à un dossier, pas un événement de
  calendrier générique.
- Pour représenter l'état de répétition espacée d'une flashcard : voir
  [`zcrud_flashcard`](./zcrud_flashcard.md), dont l'état SRS est un domaine
  séparé.
- Pour **envoyer** les rappels : le paquet dit si un rappel est dû, il ne
  programme aucune notification.
- Pour l'écran de saisie d'un examen : `ZExamEditor` vit dans
  [`zcrud_study`](./zcrud_study.md).

## Cas limites {#cas-limites}

- **Les rappels sont coupés par défaut.** `isApproaching` rend `false` tant que
  `reminderEnabled` vaut `false`, même si des seuils sont posés.
- **Un rappel relatif reste dû jusqu'au jour de l'examen.** Avec le seuil `7`,
  `isApproaching` rend `true` chaque jour de J-7 à J0. À vous de ne pas répéter
  l'alerte.
- **Une récurrence remplace les seuils de l'examen.** Dès que
  `reminderRecurrence` est posée, `reminderDaysBefore` n'est plus lu. Pour
  garder les deux, mettez-les dans la récurrence :
  `ZReminderRecurrence(daysBefore: [7], weekdays: {DateTime.monday})`.
- **Les jours se comparent sans conversion de fuseau.** Passez un `now` exprimé
  dans le même fuseau que `date`, sinon le décompte peut se tromper d'un jour.
- **`reminderTime` n'entre pas dans le calcul.** C'est une donnée pour votre
  planificateur. Ni elle ni `reminderRecurrence` n'apparaissent dans un
  formulaire généré ; `ZExamEditor` édite l'heure, et les jours de la semaine si
  vous passez `showWeeklyReminders: true`.
- **Une heure de rappel illisible devient `null`.** `reminder_time` attend une
  chaîne `'HH:mm'` : une autre forme (nombre, map) ou une heure hors bornes
  (`'99:99'`) est ignorée à la lecture, et `toMap()` n'écrit alors pas la clé.
  Si vos données portent une autre forme, convertissez-les avant la lecture pour
  ne pas les perdre à la réécriture.

## Types clés

| Type | Rôle |
|---|---|
| `ZExam` | Entité canonique — dossier, intitulé, date, rappels, calcul de proximité. |
| `ZReminderRecurrence` | Récurrence de rappel combinant seuils relatifs et jours de semaine absolus. |
| `ZReminderTime` | Value-object d'heure `'HH:mm'`, défensif et total. |
| `ZExamExtensionParser` | Signature du décodeur d'extension fourni par l'application appelante. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_exam/README.md) — installation,
  démarrage rapide, API complète.
- [`zcrud_study`](./zcrud_study.md) — l'éditeur d'examen et les tâches du
  jour, où `zExamAsApproaching` branche un `ZExam`.
- [`zcrud_flashcard`](./zcrud_flashcard.md) — domaine voisin de répétition
  espacée.
- [Invariants d'architecture](../concepts/invariants.md) — définitions
  canoniques AD-1 à AD-16.
