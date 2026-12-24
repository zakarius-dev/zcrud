/// Libellés de `zcrud_html`.
///
/// Chaque libellé passe par `label()` : une application le remplace en
/// déclarant sa clé dans les libellés de son `ZcrudScope`. Sans surcharge, le
/// français ou l'anglais intégrés répondent selon la langue ambiante.
library;

import 'package:flutter/widgets.dart';
import 'package:zcrud_core/zcrud_core.dart';

const Map<String, String> _fr = <String, String>{
  'z.html.toolbar': 'Mise en forme',
  'z.html.insertTable': 'Insérer un tableau',
  'z.html.insertImage': 'Insérer une image',
  'z.html.insertRule': 'Insérer un filet',
  'z.html.source': 'Modifier le code HTML',
  'z.html.clearFormat': 'Effacer la mise en forme',
  'z.html.editTable': 'Modifier le tableau',
  'z.html.editElement': 'Modifier cet élément',
  'z.html.editCell': 'Modifier la cellule',
  'z.html.rows': 'Lignes',
  'z.html.columns': 'Colonnes',
  'z.html.addRow': 'Ajouter une ligne',
  'z.html.addColumn': 'Ajouter une colonne',
  'z.html.removeRow': 'Supprimer la dernière ligne',
  'z.html.removeColumn': 'Supprimer la dernière colonne',
  'z.html.imageAddress': 'Adresse de l’image',
  'z.html.imageDescription': 'Description de l’image',
  'z.html.imageInvalid': 'Adresse http, https ou image intégrée attendue',
  'z.html.image': 'Image',
  'z.html.media': 'Contenu intégré, non affiché ici',
  'z.html.hidden': 'Élément HTML sans affichage',
  'z.html.emptyCell': 'Cellule vide',
};

const Map<String, String> _en = <String, String>{
  'z.html.toolbar': 'Formatting',
  'z.html.insertTable': 'Insert a table',
  'z.html.insertImage': 'Insert an image',
  'z.html.insertRule': 'Insert a rule',
  'z.html.source': 'Edit the HTML code',
  'z.html.clearFormat': 'Clear formatting',
  'z.html.editTable': 'Edit the table',
  'z.html.editElement': 'Edit this element',
  'z.html.editCell': 'Edit the cell',
  'z.html.rows': 'Rows',
  'z.html.columns': 'Columns',
  'z.html.addRow': 'Add a row',
  'z.html.addColumn': 'Add a column',
  'z.html.removeRow': 'Remove the last row',
  'z.html.removeColumn': 'Remove the last column',
  'z.html.imageAddress': 'Image address',
  'z.html.imageDescription': 'Image description',
  'z.html.imageInvalid': 'Expected an http, https or embedded image address',
  'z.html.image': 'Image',
  'z.html.media': 'Embedded content, not shown here',
  'z.html.hidden': 'HTML element with no display',
  'z.html.emptyCell': 'Empty cell',
};

/// Résout le libellé [key] du paquet.
String zHtmlLabel(BuildContext context, String key) {
  final String? language = Localizations.maybeLocaleOf(context)?.languageCode;
  return label(
    context,
    key,
    fallback: (language == 'fr' ? _fr : _en)[key] ?? key,
  );
}
