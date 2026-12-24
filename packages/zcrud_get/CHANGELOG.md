# Changelog

Toutes les modifications notables de `zcrud_get` sont documentées dans ce
fichier. Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `get_it` passe à `^9.3.0`.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `get` vient de la copie corrigée du dépôt (`third_party/`) : l'application pose son override (`docs/private-git-consumption.md`), sinon `pub get` échoue.

### Ajouté

- `ZStudyWatchController.error` : dernière erreur signalée par le flux du dépôt, ou `null`. Elle laisse `items` inchangé et s'efface à l'émission suivante.

### Modifié

- `ZGetFormPresenter` rend le voile du thème, sinon celui de `material_ui` (32 %), comme `ZAdaptivePresenter`. Il gardait celui de GetX (54 %).

### Corrigé

- Une erreur du flux n'est plus une exception asynchrone non interceptée.

## 3.23.0 — 2026-08-26

### Garde
- **Le présentateur GetX n'a PAS le défaut d'encart clavier** du présentateur adaptatif, et n'y touche pas : son châssis borne déjà la feuille à la hauteur moins les encarts. La réservation y a été posée, **mesurée nuisible** (zone utile réduite de 288 à 200 dp) puis retirée ; une garde interdit désormais le double comptage.

## 3.3.1 — 2026-08-21

### Corrigé — la dartdoc inversait le défaut d'autorisation

Le constructeur annonçait un défaut **permissif** là où le code pose un refus
par défaut (`ZDenyAllAcl`) — le fichier se contredisait d'ailleurs quelques
lignes plus bas. Une documentation qui inverse un défaut de sécurité est pire
qu'une absence de documentation.

Le comportement n'a jamais changé : seul le texte était faux.

## 3.1.0 — 2026-08-18

### Modifié — le binding COMPLÈTE le scope ambiant au lieu de le masquer

Le binding construisait un `ZcrudScope` **à neuf**, avec le résolveur et l'ACL
seuls. Or le constructeur **n'hérite pas** de l'ambiant : un scope imbriqué
**masque** son parent. Un hôte qui posait son propre `ZcrudScope` — thème,
registres, canaux de rendu déclaratif — **au-dessus** du binding perdait donc
**21 seams sur 23**, en silence, sous ce binding.

Le binding **dérive** désormais du scope ambiant : ce qu'il déclare (résolveur,
ACL) prime, **tout le reste est hérité**.

**Sans scope ambiant, rien ne change** — le cas le plus courant est gardé par un
contre-témoin, repli d'ACL compris. Le cycle de vie du contrôleur est intact.

## [0.86.0] — Chantier documentation

### Ajouté

- `README.md` du paquet réécrit en français au gabarit de la charte
  documentaire : aperçu, installation, démarrage rapide, concepts clés, API
  principale, cas limites et invariants.
- Fiche `docs/site/paquets/zcrud_get.md` (rôle, quand l'utiliser, types
  clés).
- `public_member_api_docs` activé dans `analysis_options.yaml` : l'exhaustivité
  de la documentation de l'API publique devient un invariant vérifié par
  l'analyse statique.

### Modifié

- Normalisation de la dartdoc de l'ensemble de l'API publique exportée par le
  barrel : purge des références de story/epic (`E2-9`, `E7`, `fp-2-2`,
  `ES-11.1`, `ES-10.1`, codes `AC`/`R2x`/`R3-Ix`) et des mentions
  `origine:`, conservation des invariants citables (`AD-1` à `AD-7`, `AD-10`,
  `AD-12`, `AD-15`). Aucun changement de code — la revue ne porte que sur des
  commentaires.

### Inchangé

- `doc/parameter-matrix-z-get-form-presenter.md` — comparé byte à byte par
  des tests, jamais touché dans ce chantier.

Historique antérieur : voir `git log` sur `packages/zcrud_get/`.
