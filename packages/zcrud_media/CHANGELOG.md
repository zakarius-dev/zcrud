# Changelog

Toutes les modifications notables de `zcrud_media` sont documentées dans ce
fichier. Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `file_picker` passe à `^13.6.3`, `image_cropper` à `^14.1.0`, `image_picker` à `^1.2.4` et `dotted_border` à `^3.1.0`.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `video_thumbnail` vient de la copie corrigée du dépôt (`third_party/`) : l'application pose son override (`docs/private-git-consumption.md`), sinon `pub get` échoue.
- Une application qui emploie `file_picker` directement reprend ses appels : `FilePicker.platform` et `FilePickerResult` n'existent plus.

### Corrigé

- Sur le web, un fichier choisi est rendu : `AppFile.localPath` porte son adresse `blob:`, valable tant que la page reste ouverte, et `sizeBytes` sa taille. Il était écarté.
- Le paquet se construit sur Android sous Gradle 9.

## [0.86.0] — Chantier documentation

### Ajouté

- `README.md` du paquet réécrit en français au gabarit de la charte
  documentaire : aperçu, installation, démarrage rapide, concepts clés, API
  principale, cas limites et invariants.
- Fiche `docs/site/paquets/zcrud_media.md` (rôle, quand l'utiliser, types
  clés).
- `public_member_api_docs` activé dans `analysis_options.yaml` : l'exhaustivité
  de la documentation de l'API publique devient un invariant vérifié par
  l'analyse statique.

### Modifié

- Normalisation de la dartdoc de l'ensemble de l'API publique exportée par le
  barrel : purge des références de story/epic (`fp-1-2`, `fp-4-2`, codes
  `AC`/`ET`/`MED`) et des comparatifs à une application legacy, conservation
  des invariants citables (`AD-1`, `AD-2`, `AD-10`). Aucun changement de
  code — la revue ne porte que sur des commentaires.

## [0.2.1]

Substrat initial du satellite média.

- Arbre `pubspec`, barrel, `lib/src/{domain,data,presentation}`, garde de
  confinement.
- Ne dépend que de `zcrud_core` parmi les paquets zcrud.
- Publié sous licence MIT.

Historique antérieur : voir `git log` sur `packages/zcrud_media/`.
