## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `file_picker` passe à `^13.6.3`, `image_cropper` à `^14.1.0`, `image_picker` à `^1.2.4` et `dotted_border` à `^3.1.0`.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `video_thumbnail` vient de la copie corrigée du dépôt (`third_party/`) : l'application pose son override (`docs/private-git-consumption.md`), sinon `pub get` échoue.
- Une application qui emploie `file_picker` directement reprend ses appels : `FilePicker.platform` et `FilePickerResult` n'existent plus.

### Corrigé

- Sur le web, un fichier choisi est rendu : `AppFile.localPath` porte son adresse `blob:`, valable tant que la page reste ouverte, et `sizeBytes` sa taille. Il était écarté.
- Le paquet se construit sur Android sous Gradle 9.
