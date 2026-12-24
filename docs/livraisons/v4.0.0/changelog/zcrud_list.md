## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `syncfusion_flutter_datagrid` passe à `^36.1.30`. Il se dessine avec `material_ui`. Une application aligne toutes ses lignes `syncfusion_*` sur la 36.
- La colonne d'actions prend une largeur déduite du nombre d'actions (48 dp chacune, plus 16) et reste figée en fin de grille tant qu'elle tient dans la moitié de la largeur. Une largeur déclarée dans `columnSizing` prime toujours : une largeur fixe posée pour rendre les boutons visibles est à retirer.

### Ajouté

- `ZSfDataGridRenderer.freezeActionsColumn` (défaut `true`).
- Tri au clic d'en-tête, au clavier aussi (Entrée, Espace), sur plusieurs colonnes et en trois états, dès que l'interaction porte `onSortChanged`. L'en-tête annonce son état de tri et fait au moins 48 dp.
- Bouton « plus d'actions » fourni par `ZListInteraction.actionsTrigger` : il remplace les boutons quand les actions sont repliées ou ne tiennent pas.
- Teinte de ligne par `ZListInteraction.tintFor`, avec son libellé annoncé.
- Une action inerte annonce son motif.

### Modifié

- Une recherche, un filtre ou un tri nouveau ramène en page 1 et en haut ; une mutation ne déplace rien. Le défilement horizontal est conservé.
- Tab passe par les en-têtes triables et les actions de ligne avant la grille.

### Corrigé

- La cellule affiche et copie le format complet de la colonne : `ZCurrencyFormat` et `formatWithRow` n'agissaient que dans les exports.
- La copie par appui long vise la cellule sous le doigt, même après un tri, un changement de page ou avec des en-têtes empilés.
- La colonne d'actions n'est plus triable.
- Une exception dans `formatWithRow`, `cellStyleBuilder`, `cellColorBuilder`, les actions ou la teinte ne fait plus tomber la grille : elle est signalée une fois par jeu de données.
