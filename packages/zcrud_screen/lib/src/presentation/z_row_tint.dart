/// `ZRowTintBuilder<T>` — le seam qui décide la **teinte d'une ligne** sur
/// l'entité typée ; `ZRowTint` — la teinte elle-même, **définie dans
/// `zcrud_core`** et réexportée ici.
///
/// La teinte a rejoint le cœur pour qu'un rendu tabulaire, qui ne connaît pas
/// l'entité, puisse la recevoir ligne par ligne (`ZListInteraction.tintFor`).
/// Rien ne change pour les consommateurs : `ZRowTint` reste visible depuis
/// `package:zcrud_screen/zcrud_screen.dart`, à l'identique, et un consommateur
/// des deux barrels voit une seule et même classe.
///
/// Le builder, lui, reste ici : il est typé sur l'entité `T` de l'écran.
library;

import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart' show ZRowTint;

export 'package:zcrud_core/zcrud_core.dart' show ZRowTint;

/// Décide la [ZRowTint] d'une ligne à partir de l'**entité typée** [entity].
///
/// Rend `null` quand la ligne n'a **aucune** teinte : elle est alors rendue
/// strictement telle qu'elle le serait sans ce seam. Le [BuildContext] permet
/// de dériver la couleur du thème ambiant (invariant FR-26 : aucune couleur
/// codée en dur, ni dans zcrud, ni dans l'application).
typedef ZRowTintBuilder<T> = ZRowTint? Function(
  BuildContext context,
  T entity,
);
