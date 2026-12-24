---
title: zcrud_note
description: Note intelligente zcrud à contenu partageable et typé — jamais une String ambiguë entre markdown et Delta.
---

# zcrud_note

## Rôle

`zcrud_note` porte l'entité `ZSmartNote` : une note rattachée à un dossier
dont le corps est une `List<Map<String, dynamic>>` d'ops Delta neutres — le
type dit le format, sans heuristique de lecture à deviner. L'éditeur et le
lecteur (`ZSmartNoteEditor`/`ZSmartNoteReader`) composent les widgets de
`zcrud_markdown`. Le paquet fournit aussi un slot d'extension typé pour
l'audio (`ZNoteAudio`) avec son mini-lecteur, une coercition défensive du
contenu hérité, et un canal optionnel qui garde une note double-persistée
cohérente pendant une migration.

## Quand l'utiliser

- Pour une note au corps rich-text dans une application zcrud — carnet,
  mémo, pièce jointe textuelle à un dossier d'étude.
- Pour migrer un corpus de notes hérité (markdown brut, Delta déjà
  sérialisé, texte plat) vers un contenu typé, sans perte silencieuse.

## Quand ne pas l'utiliser

- Si le contenu n'a pas besoin de rich-text : un `String` simple dans votre
  propre modèle suffit.
- Hors d'une application Flutter, par exemple sur un serveur. Le code du
  domaine n'importe pas Flutter, mais le paquet n'a qu'un point d'entrée, qui
  exporte aussi les widgets et amène l'éditeur Quill de `zcrud_markdown`.

## Écouter l'audio d'une note {#audio}

Une note peut porter un enregistrement dans son extension, sous la forme d'un
`ZNoteAudio` (fichier local ou URL). `ZSmartNoteReader` et `ZSmartNoteEditor`
affichent un mini-lecteur si trois conditions sont réunies : vous passez un
`audioPort`, ce port est disponible, et la note porte une source. Le fichier
local passe avant l'URL.

Le décodage d'un dépôt passe par un registre. Donnez-lui de quoi reconnaître
l'audio :

```dart
final registre = ZcrudRegistry(
  decodeContext: ZDecodeContext(
    extensionParser: (kind, json) =>
        kind == 'smart_note' ? ZNoteAudio.fromJsonSafe(json) : null,
  ),
);
registerZSmartNote(registre);
```

Sans registre, écrivez
`ZSmartNote.fromMap(map, extensionParser: ZNoteAudio.fromJsonSafe)`. Si vous
oubliez ce décodeur, l'audio reste stocké et se réécrit tel quel, mais le
mini-lecteur ne s'affiche pas.

Le paquet ne produit pas d'audio et ne fournit pas de moteur de lecture :
implémentez `ZAudioPlaybackPort`, un port de `zcrud_core`, avec le lecteur de
votre choix. Vous le créez, vous le libérez. Pour changer les libellés du
mini-lecteur, redéfinissez les clés `note.audio.*` dans `ZcrudScope(labels: …)`.

## Cas limites {#cas-limites}

- **Donnez une `key` par note à `ZSmartNoteEditor`**, par exemple
  `ValueKey(note.id)`. L'éditeur lit le corps une seule fois, à sa création. Si
  vous passez à une autre note sans changer la clé, l'ancien texte reste affiché
  et la première frappe l'écrit dans la nouvelle note.
- **Le corps n'apparaît pas dans un formulaire généré** : `content` n'a pas de
  `ZFieldSpec`. Placez `ZSmartNoteEditor` à côté du formulaire. Il ne modifie que
  le corps ; le titre et le dossier restent au formulaire.
- **Un Markdown hérité est conservé, pas mis en forme** : `# Titre` s'affiche avec
  son dièse. `zUpgradeLegacyNoteContent` convertit en plus les tableaux Markdown.
  Pour une conversion complète, donnez à `content` le résultat de
  `const ZMarkdownCodec().decode(texte)`, de `zcrud_markdown`.
- **Une map `{'ops': […]}` donne un corps vide.** `normalizeNoteContentOps` attend
  la liste d'ops, ou son texte JSON : passez `map['ops']`.
- **Le corps ne défile pas seul** : l'éditeur et le lecteur prennent la hauteur du
  texte, placez-les dans une zone défilante. Quand le mini-lecteur s'affiche, ils
  exigent au contraire une hauteur bornée. Pour une note longue avec audio, ne
  passez pas `audioPort` : posez vous-même `ZNoteAudioPlayer` au-dessus du corps,
  dans votre zone défilante.
- **`faithChannel` recopie le corps à chaque modification**, dans la clé de `extra`
  que vous désignez : gardez `encode` rapide. S'il rend `null`, la clé est retirée.
  Prenez un nom qui vous est propre : une clé du schéma (`content`, `title`…) est
  ignorée, et un `assert` le signale en debug.
- **La note ne porte pas sa date de modification.** `updated_at` et `is_deleted`
  appartiennent au dépôt : `fromMap` les écarte, même de `extra`. Voir
  [Offline-first](../concepts/offline-first.md).

## Types clés

| Type | Rôle |
|---|---|
| `ZSmartNote` | Entité note — titre, dossier, corps typé, extension et `extra` additifs. |
| `normalizeNoteContentOps` | Coercition défensive et totale d'un corps hérité vers des ops Delta neutres. |
| `zUpgradeLegacyNoteContent` / `zMigrateNoteTables` | La même coercition, suivie de la conversion des tableaux Markdown ; la conversion seule, sur des ops. |
| `ZNoteAudio` / `ZOpaqueNoteExtension` | Slot audio typé, opt-in ; canal de survie d'un payload d'extension non typé. |
| `ZSmartNoteEditor` / `ZSmartNoteReader` | Adaptateurs minces sur `ZMarkdownField`/`ZMarkdownReader`. |
| `ZNoteAudioPlayer` | Mini-lecteur audio, utilisable seul : `canPlay` dit si une note est lisible, `sourceOf` rend sa source. |
| `ZNoteContentFaithChannel` | Garde une double-persistance (corps typé + copie legacy) cohérente à chaque édition. |

## Voir aussi

- [README du paquet](https://github.com/zakarius-dev/zcrud/blob/main/packages/zcrud_note/README.md) — installation, démarrage rapide, API complète.
- [Invariants d'architecture](../concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
- [`zcrud_markdown`](./zcrud_markdown.md) — l'éditeur/lecteur rich-text composé par la présentation de ce paquet.
- [`zcrud_study`](./zcrud_study.md) — la carte de note (`ZDefaultNoteCard`) et les écrans d'un dossier d'étude.
