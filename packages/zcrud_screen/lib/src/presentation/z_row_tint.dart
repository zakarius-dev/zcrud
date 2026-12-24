/// `ZRowTintBuilder<T>` — le seam qui décide la **teinte d'une ligne** sur
/// l'entité typée ; `ZRowTint` — la teinte elle-même, **définie dans
/// `zcrud_core`** et réexportée ici.
///
/// `ZRowTint` appartient au cœur : un rendu tabulaire, qui ne connaît pas
/// l'entité, la reçoit ligne par ligne (`ZListInteraction.tintFor`). Importer
/// l'un ou l'autre barrel donne la même classe.
///
/// Le builder est propre à l'écran : il est typé sur son entité `T`.
library;

import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart' show ZRowTint;

export 'package:zcrud_core/zcrud_core.dart' show ZRowTint;

/// Décide la [ZRowTint] d'une ligne à partir de l'**entité typée** [entity].
///
/// Rend `null` quand la ligne n'a **aucune** teinte : elle est alors rendue
/// strictement telle qu'elle le serait sans ce seam. Le [BuildContext] permet
/// de dériver la couleur du thème ambiant (invariant FR-26 : aucune couleur
/// codée en dur, ni dans zcrud, ni dans l'application) ; il est situé sous
/// l'ACL de l'écran, sur les tuiles comme sur la grille de données.
///
/// Une exception levée ici est signalée par `FlutterError.reportError`, et la
/// ligne est rendue sans teinte.
typedef ZRowTintBuilder<T> = ZRowTint? Function(
  BuildContext context,
  T entity,
);
