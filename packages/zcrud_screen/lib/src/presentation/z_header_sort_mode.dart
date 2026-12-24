/// Où un `ZCrudScreen` offre le **tri au geste sur l'en-tête** d'une colonne.
library;

/// Règle d'offre du tri d'en-tête d'un `ZCrudScreen`.
///
/// Le tri d'en-tête n'existe que sur un rendu qui affiche des en-têtes de
/// colonnes — la grille de données (`ZListDataGridLayout`) et son renderer.
/// Quand il est offert, un geste sur un en-tête emprunte exactement le chemin
/// de `ZCrudScreenActions.sortBy` : le tri demandé remplace le tri par défaut
/// de `ZListQueryPolicy.sort`, et retirer toute demande rend la main à ce
/// défaut.
///
/// Un tri demandé par un en-tête ne suit que vers les listings de l'écran où
/// l'en-tête l'offre ; ailleurs, le tri par défaut s'applique. Un tri demandé
/// par `sortBy` suit partout.
enum ZHeaderSortMode {
  /// **Défaut** : le tri est offert là où le socle ordonne lui-même le listing
  /// en mémoire — la voie `items`, ou un listing de dépôt lu en entier puis
  /// ordonné par le socle (`ZListPaginationMode.inMemory`, post-filtre
  /// `itemFilter`, disjonctions `baseFilterGroups`).
  ///
  /// Sur un listing **servi par la source**, il n'est pas offert : chaque tri
  /// y deviendrait une requête ordonnée par la source, qui peut exiger un
  /// index par colonne et par sens, et écarter les éléments dépourvus du
  /// champ trié. Y offrir le tri se déclare par [always].
  auto,

  /// Le tri est offert sur **tous** les listings de l'écran, servis par la
  /// source compris. Sur un listing servi par la source, l'application répond
  /// alors des index et des exclusions que chaque tri demande à la source.
  always,

  /// Aucun tri d'en-tête n'est offert. Le tri par programme
  /// (`ZCrudScreenActions.sortBy`) reste disponible.
  never,
}
