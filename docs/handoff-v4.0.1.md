# Handoff v4.0.1 — quatre défauts de l'éditeur

Préparée le 2026-12-25. Aucun document déjà persisté n'est invalidé. Aucune API ni aucune
dépendance ne change.

## Monter

Passez `ref: v4.0.1` sur **toutes** les lignes `zcrud_*` et sur les copies `third_party/`,
dans `dependencies` et `dependency_overrides`. La copie de `flutter_quill` porte deux des
quatre corrections : restée sur `v4.0.0`, elle les garde, et `pub get` ne le signale pas.
Son numéro de version reste `11.6.0+zcrud.1`.

## Ce qui est corrigé

| Défaut | Champs concernés |
|---|---|
| Le dialogue de lien ne montrait que le premier morceau du lien et effaçait le texte mis en forme et les images liées | le champ HTML (`registerZHtmlFields`), `ZMarkdownField`, `ZSmartNoteEditor` |
| Une adresse collée sur une sélection était tronquée ; une espace ou une ponctuation tapée après un lien en changeait l'adresse | les mêmes |
| Un tableau ou une image mis dans un bloc de code disparaissaient à l'enregistrement | le champ HTML |
| Insérer un filet ou un bloc, ou coller plusieurs lignes, retirait le titre, la puce ou le conteneur de la ligne coupée | le champ HTML |

Les overrides s'appliquent à toute l'application : si votre code emploie `flutter_quill`
directement, son dialogue de lien et ses règles de saisie changent aussi.

## Un comportement change au collage

Au milieu ou à la fin d'une ligne non vide, la ligne garde son format et le premier paragraphe
collé s'y joint. Avant, elle prenait le format du texte collé : coller un titre au milieu d'un
paragraphe le transformait en titre. En début de ligne ou sur une ligne vide, le texte collé
garde le sien. Coller sur une ligne vide ou en fin de document n'ajoute plus de ligne vide.

## Ce que vous avez à faire

- **Vous n'aviez rien contourné** : le `ref:` suffit.
- **Vous compensiez un de ces défauts** : retirez la compensation, elle s'additionnerait au
  correctif (reconstruction d'un lien après le dialogue, correction d'une adresse après un
  collage, rétablissement du format d'une ligne après une insertion, retrait des lignes vides
  après un collage). Un test qui affirmait la perte doit maintenant échouer : il désigne le
  doublon.

## Limite connue

Un lien contenant du gras est écrit en deux liens voisins de même adresse dès que sa ligne est
retouchée. C'était déjà le cas en 4.0.0.

## Vérification

Rejouée le 2026-12-25 sous Flutter 3.50.4 :

- `melos run generate` : RC=0, aucun fichier généré modifié.
- `melos run analyze` : RC=0 sur tout le dépôt, sans erreur ni avertissement.
- `flutter test --no-pub` depuis le dossier de chaque paquet : 41 verts, 16 086 essais, aucun
  sauté. `example` : 197.
- `zcrud_generator`, par `dart test`, rejoué seul : 214 verts.
- `melos run verify` : RC=0. `scripts/ci/prove_gates.dart` : 69 sur 69.
- Les corrections sont gardées par 23 essais ajoutés : 21 échouent sur la v4.0.0, les 2 autres
  gardent des comportements qui marchaient déjà.
- Une application neuve qui prend les 42 paquets en dépendances git résout et s'analyse sans
  problème.

Les applications hôtes n'ont pas été rejouées : aucune API ne change.
