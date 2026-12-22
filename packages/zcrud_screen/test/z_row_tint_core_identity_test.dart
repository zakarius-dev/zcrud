// `ZRowTint` est défini dans `zcrud_core` et RÉEXPORTÉ par `zcrud_screen` :
// un seul type, visible depuis les deux barrels.
//
// Ce que cette garde mesure : la teinte qu'un consommateur construit en
// n'important que `zcrud_screen` EST la teinte du cœur — celle qu'attend
// `ZListInteraction.tintFor`, par laquelle elle atteint un rendu tabulaire.
// Si l'écran redéclarait sa propre classe, la teinte d'un écran ne pourrait
// plus voyager jusqu'à la grille, et un consommateur des deux barrels
// tomberait sur un conflit de nom.
//
// Imports PRÉFIXÉS à dessein : c'est ce qui laisse ce fichier compiler même
// si les deux barrels exportaient deux types distincts, et fait rougir la
// garde par ASSERTION plutôt que par une erreur de compilation.
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:zcrud_core/zcrud_core.dart' as core;
import 'package:zcrud_screen/zcrud_screen.dart' as screen;

/// Passe une closure par le typedef de l'écran, sans laisser l'analyseur
/// juger du type de retour : c'est l'exécution qui le compare à celui du cœur.
Object _asBuilder<T>(screen.ZRowTintBuilder<T> builder) => builder;

void main() {
  test('la teinte construite par le barrel de l\'écran EST celle du cœur', () {
    // Construite comme le ferait un consommateur de `zcrud_screen` seul.
    const Object tint =
        screen.ZRowTint(Color(0xFF00FF00), semanticLabel: 'ok');

    expect(tint, isA<core.ZRowTint>(),
        reason: 'zcrud_screen doit réexporter la classe du cœur, pas une copie');
    expect(screen.ZRowTint, core.ZRowTint);
  });

  test('elle passe là où le cœur l\'attend : `ZListInteraction.tintFor`', () {
    const Object tint = screen.ZRowTint(Color(0xFF00FF00));
    const row = core.ZListRow(id: 'r', cells: <String, Object?>{});

    final interaction = core.ZListInteraction(
      tintFor: (r) => tint is core.ZRowTint ? tint : null,
    );

    expect(interaction.tintFor!(row), same(tint),
        reason: 'la teinte de l\'écran doit atteindre le contrat du rendu');
  });

  test('le builder typé de l\'écran rend la teinte du cœur', () {
    // `ZRowTintBuilder<T>` reste dans `zcrud_screen` ; son type de retour est
    // la teinte du cœur.
    final Object builder = _asBuilder<String>(
      (context, entity) => const screen.ZRowTint(Color(0xFF00FF00)),
    );
    expect(builder, isA<core.ZRowTint? Function(BuildContext, String)>());
  });
}
