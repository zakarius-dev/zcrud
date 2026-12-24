# Handoff v4.0.0 — nouveau Material, dépendances au plus haut, tableau triable, saisie protégée

Release du 2026-12-24, tag `v4.0.0`. Développée et vérifiée sous Flutter 3.50.4.

Aucun document déjà persisté n'est invalidé.

**Si vous venez d'avant `v3.63.0`** : les handoffs intermédiaires s'appliquent d'abord, et leurs compensations non retirées restent à retirer.

## La décision à prendre d'abord

zcrud se dessine désormais avec `package:material_ui`, le Material que Flutter a sorti de son SDK. Une application qui prend cette version bascule **tous** ses écrans d'un coup. Sous l'ancien `MaterialApp`, les widgets zcrud ne trouvent ni thème, ni `Material`, ni localisations, et lèvent.

L'inverse est vrai aussi : **vos paquets tiers restés sur l'ancien Material lèvent sous la nouvelle application**, à l'affichage, sans rien annoncer à la compilation. La page de connexion de `firebase_ui_auth` en fait partie. Un pont, posé une fois à la racine, les répare : voir « Vos paquets tiers restés sur l'ancien Material ».

Un hôte qui n'est pas prêt reste en 3.x : ses étiquettes restent consommables.

## Pourquoi une majeure

1. **Nouveau Material**, et toutes les dépendances à leur dernière version : Firebase génération 5, Riverpod 3.5, Syncfusion 36, `file_picker` 13, `printing` 6, `pinput` 7, Dart 3.13.
2. **L'éditeur HTML n'est plus une WebView** : c'est un éditeur natif, sans `html_editor_enhanced`.
3. **Le tableau change** : en-têtes triables, booléens « Oui » / « Non », colonne d'actions figée en fin de grille.
4. **Une relecture ne vide plus l'écran** : les lignes restent affichées jusqu'à la réponse. Un écran qui guettait l'état de chargement ne le voit plus passer.
5. **Un dépôt doit émettre son état courant dès l'abonnement** : la première émission n'est plus prise pour une mutation.
6. **Le texte affiché n'est plus perdu** : une saisie que le formulaire n'avait pas encore reçue retient la fermeture et part avec l'enregistrement.

IFFD et lex_douane n'emploient ni l'écran assemblé ni le tableau : les points 3 à 5 ne les concernent pas.

## Monter, étape par étape

1. **Flutter 3.47 au moins**, donc Dart 3.13. Si vous montez jusqu'à 3.50, voir « Android ».
2. `ref: v4.0.0` sur toutes les lignes `zcrud_*`, dans `dependencies` **et** `dependency_overrides`. La [recette](private-git-consumption.md#ce-que-chaque-paquet-entraîne) donne désormais, pour chaque paquet, les overrides exacts à poser.
3. `material_ui: ^1.14.0` en dépendance, et `cupertino_ui: ^1.1.8` si vous l'employez.
4. Les overrides des copies tierces (bloc ci-dessous), limités à votre colonne du tableau.
5. Les lignes de votre section « Par hôte ».
6. `flutter pub get` en gardant le `pubspec.lock`.
7. `dart fix --apply --code=migrate_design_widgets` à la racine, tests compris. Rétablissez ensuite vos `pubspec.yaml` : l'outil y ajoute une ligne `any` par paquet importé sans être déclaré, et redéclare ceux que vous venez de retirer tant qu'un fichier les importe. N'enchaînez pas `--code=directives_ordering` sans relire : chez nous il a perdu ou déplacé des commentaires dans dix fichiers.
8. Délégués de langue : `dart fix` n'y touche pas. `...GlobalMaterialLocalizations.delegates` de `material_ui` remplace les trois délégués de `flutter_localizations` ; garder les deux imports donne un nom ambigu. **Si vos textes viennent de `flutter gen-l10n`**, déclarez `material_ui` dans le `pubspec.yaml` du paquet qui porte `l10n.yaml`, puis régénérez : sans cette ligne, l'outil écrit les anciens délégués. Avec eux, l'anglais fonctionne et toute autre langue lève à l'affichage.
9. Le pont vers l'ancien Material, si un de vos paquets y est resté.
10. Analysez, puis **compilez** : un test d'une ligne qui importe `main.dart`, ou `flutter build web`. L'analyse ne voit pas les erreurs situées dans les paquets tiers.
11. Retirez vos compensations, jouez vos tests, puis ouvrez les écrans qui emploient un paquet resté sur l'ancien Material.

### Copies tierces à déclarer

Dix paquets tiers sont livrés corrigés dans `third_party/`. Il vous faut l'override de chacun de ceux que votre graphe atteint. Un oubli échoue à `pub get`, avec le nom du paquet manquant.

| Copie | lex_douane | DODLP | IFFD | DLCFTI |
|---|---|---|---|---|
| `flutter_colorpicker`, `flutter_math_fork`, `flutter_quill` | oui | oui | oui | oui |
| `awesome_select`, `get`, `intl_phone_number_input`, `video_thumbnail` | — | oui | oui | oui |
| `irondash_engine_context`, `super_native_extensions` | — | oui | — | seulement avec `zcrud_dnd` |
| `reorderable_grid_view` | — | — | oui | — |

```yaml
dependency_overrides:
  awesome_select:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/awesome_select }
  flutter_colorpicker:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/flutter_colorpicker }
  flutter_math_fork:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/flutter_math_fork }
  flutter_quill:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/flutter_quill }
  get:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/get }
  intl_phone_number_input:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/intl_phone_number_input }
  irondash_engine_context:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/irondash_engine_context }
  reorderable_grid_view:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/reorderable_grid_view }
  super_native_extensions:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/super_native_extensions }
  video_thumbnail:
    git: { url: git@github.com:zakarius-dev/zcrud.git, ref: v4.0.0, path: third_party/video_thumbnail }
```

### Paquets tiers qui bloquent la montée

Liste complète, obtenue en résolvant les dépendances des quatre applications contre cette version.

| Paquet | Pourquoi il bloque | Geste |
|---|---|---|
| `html_editor_enhanced` 2.7.1, `quill_html_editor` 2.2.8, `form_builder_file_picker` 5.1.0 | tiennent `file_picker` en 10 ou en 6, jusque dans leur dernière version. Forcer la 13 fait passer `pub get`, mais la compilation échoue (vérifié pour le premier et le troisième) | remplacer l'éditeur par `registerZHtmlFields` (`zcrud_html`) ou par le champ Markdown, **avant** de monter |
| `flutter_quill_extensions` | reste sur l'ancien Material | retirer |
| `font_awesome_flutter` 10 (IFFD, DLCFTI) | ne compile plus depuis Flutter 3.44, où `IconData` est `final` | `^11.0.0` ; `Icon(FontAwesomeIcons.x)` devient `FaIcon(FontAwesomeIcons.x)`, et `FontAwesomeIcons.x.data` là où un `IconData` est attendu |
| `flutter_html` 3.0.0 | ne compile pas avec `html` 0.15.7 et suivantes | déclarer `html: ">=0.15.6 <0.15.7"` |
| `date_time_picker` 2.1.0 | veut `intl` 0.17 | override `intl: ^0.20.3` |
| `google_maps_webservice`, `flutter_google_places` | veulent `http` 0.13 | override `http: ^1.6.0` |
| `flutter_google_places_hoc081098` et `flutter_google_places` | veulent une ancienne `google_api_headers`, qui retient `win32` 5 | override `google_api_headers: ^5.4.5` |
| `flutter_cache_manager_firebase` 2.2.0 | refuse `firebase_storage` 14 | override `firebase_storage: ^14.0.0` |

Les paquets forcés par ces overrides **compilent** (vérifié) ; aucun n'a été exécuté.

### Remplacer un écran d'édition HTML

DODLP, IFFD et DLCFTI ont chacun un écran bâti sur `html_editor_enhanced`. Celui-ci le remplace, avec `zcrud_core`, `zcrud_html` et `zcrud_screen` (essayé) :

```dart
// Un registre pour l'application. Si votre scope racine en porte déjà un,
// appelez-y registerZHtmlFields et retirez le ZcrudScope.derive ci-dessous.
final ZWidgetRegistry _champs = _champsHtml();

ZWidgetRegistry _champsHtml() {
  final registre = ZWidgetRegistry();
  registerZHtmlFields(registre);
  return registre;
}

class EditeurHtml extends StatefulWidget {
  const EditeurHtml({super.key, required this.titre, this.initial = ''});

  final String titre;
  final String initial;

  @override
  State<EditeurHtml> createState() => _EditeurHtmlState();
}

class _EditeurHtmlState extends State<EditeurHtml> {
  late final _form = ZFormOnlyController(
    fields: <ZFieldSpec>[
      ZFieldSpec(name: 'html', type: EditionFieldType.html, label: widget.titre),
    ],
    initialValues: <String, Object?>{'html': widget.initial},
  );

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  void _enregistrer() {
    final valeurs = _form.submit(); // null si un champ est refusé
    if (valeurs != null) Navigator.of(context).pop(valeurs['html'] as String?);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.titre),
      actions: <Widget>[
        IconButton(icon: const Icon(Icons.save), onPressed: _enregistrer),
      ],
    ),
    body: ZcrudScope.derive(
      context,
      widgetRegistry: _champs,
      child: ZFormOnly(controller: _form),
    ),
  );
}
```

### `file_picker` 13, `device_info_plus` 13 et `win32` 6 : un seul geste

`zcrud_media` exige `file_picker ^13.6.3`. `zcrud_geo_location` et `syncfusion_flutter_pdfviewer` 36 exigent `win32` 6, que `file_picker` 8 à 11 refuse. Dans le même commit :

- `file_picker: ^13.6.3` partout où il est déclaré, `dependencies` **et** `dependency_overrides` ;
- les overrides `device_info_plus`, `package_info_plus` et `win32` supprimés.

⚠️ **Un `pub get` vert ne prouve rien tant qu'un override retient `file_picker`** : la résolution passe et `zcrud_media` ne compile pas.

| Avant | Après |
|---|---|
| `FilePicker.platform.pickFiles(...)` | `FilePicker.pickFiles(...)` pour plusieurs fichiers, `FilePicker.pickFile(...)` pour un seul |
| `FilePickerResult?` et `.files`, `null` si l'on annule | `List<PlatformFile>`, vide si l'on annule ; `PlatformFile?` avec `pickFile` |
| `allowMultiple`, `withData`, `withReadStream`, `lockParentWindow` | supprimés |
| `file.bytes`, `file.size` | `await file.readAsBytes()`, `file.lengthSync()` ou `await file.length()` (`int?`) |
| `file.path` | `null` hors fichier local (web, contenu Android) ; `file.uri` est toujours là |
| `saveFile()` rend `String?` | rend `Uri?` ; `fileName` et `bytes` sont obligatoires |
| `FileType.image` ouvre les documents | ouvre la galerie ; `allowedExtensions` y est ignoré sur Android |
| `PlatformFile(name: …, bytes: …)` | ne se construit plus : travaillez avec `XFile(chemin)`, ou `platformFile.xFile` |

### `google_sign_in` 7 (DODLP, DLCFTI)

`firebase_ui_oauth_google` 3 l'impose, et son API a changé. Dans les deux dépôts, `signInWithGoogle()` (`lib/modules/auth/services/auth.dart`) n'est appelée nulle part : la connexion passe par la page de `firebase_ui_auth`. Supprimez-la. Si vous y tenez :

```dart
await GoogleSignIn.instance.initialize();
final compte = await GoogleSignIn.instance.authenticate(scopeHint: scopes);
final acces = await compte.authorizationClient.authorizeScopes(scopes);
final credential = GoogleAuthProvider.credential(
  accessToken: acces.accessToken,
  idToken: compte.authentication.idToken,
);
```

Compilé, pas exécuté. Sur le web, `authenticate` n'existe pas : le paquet y impose son propre bouton.

### Vos tests

- Chaque `MaterialApp` d'essai prend les nouveaux délégués (étape 8) et, si l'écran emploie un paquet resté sur l'ancien Material, le pont.
- **Flutter 3.50** : un test qui charge une police (`FontLoader.load()`) **dans** le corps d'un `testWidgets` peut finir par « An animation is still running even after the widget tree was disposed ». Le même test échoue sans zcrud 4 : ce n'est pas un effet de la montée. Aucun remède essayé ici ; charger la police avant (`setUpAll`, `flutter_test_config.dart`) est la piste à suivre.
- `find.byTooltip` ne trouve plus une infobulle qui porte `excludeFromSemantics: true` : `flutter_test` ne reconnaît que l'ancien `Tooltip`. Écrivez `find.byWidgetPredicate((w) => w is Tooltip && w.message == '…')`.

## Par hôte

Mesuré le 2026-12-24 sur les dépôts GitHub, dans des copies isolées, sous Flutter 3.50.4 :

| Hôte | Dépendances résolues | Code de l'application |
|---|---|---|
| lex_douane | oui, outils de développement compris | migré, analysé, tests joués ; pas compilé |
| DODLP | oui, outils de développement compris | migré, analysé, compilé jusqu'au web, tests joués |
| DLCFTI | oui | migré, analysé, compilé jusqu'au web ; **le pilote zcrud n'est pas dans le dépôt** |
| IFFD | oui | non compilé : le dépôt est en retard sur votre poste |

Rien n'a été lancé sur un appareil, ni contre de vraies données.

### lex_douane — `v3.61.0`, dépôt au 2026-12-24

Aucun paquet à retirer, aucun override à forcer. Ces lignes suffisent, outils de développement compris :

| Ligne | Actuel | Requis |
|---|---|---|
| `firebase_core`, `cloud_firestore` | `^4.15.0`, `^6.10.0` | `^5.3.0`, `^7.3.0` |
| `firebase_auth`, `firebase_storage`, `cloud_functions`, `firebase_app_check` | `^6.7.0`, `^13.6.0`, `^6.5.0`, `^0.4.8` | `^7.0.0`, `^14.0.0`, `^7.0.0`, `^0.5.0` |
| `firebase_messaging`, `firebase_crashlytics`, `firebase_analytics` | `^16.7.0`, `^5.4.0`, `^12.6.0` | `^17.0.0`, `^6.0.0`, `^13.0.0` |
| `flutter_riverpod`, `riverpod_annotation`, `riverpod_generator` | `3.4.3`, `4.0.7`, `4.0.9` | `3.5.0`, `4.0.8`, `4.0.10` |
| `syncfusion_*` | `^35.1.37` | `^36.1.30` |
| `pinput`, `material_ui` | `^6.0.2`, `^1.7.0` | `^7.0.0`, `^1.14.0` |

- **Copies tierces** : les trois se déclarent dans le bloc `dependency_overrides` **racine** du workspace.
- **`material_ui: ^1.14.0`** se déclare dans `lex_core`, `lex_ui`, l'application **et `lex_localizations`**. Pour ce dernier, relancez ensuite `flutter gen-l10n` : c'est ce qui fait écrire les nouveaux délégués dans `app_localizations.dart`, et règle d'un coup les 527 lectures d'`AppLocalizations.localizationsDelegates`. Régénérez aussi le code des quatre paquets.
- **Le pont vers l'ancien Material est nécessaire** : sans lui, les réponses de l'assistant (`gpt_markdown`), le champ de téléphone de la connexion et le calendrier des plans de lecture lèvent à l'affichage. À poser dans `apps/lex_douane/lib/main.dart:328`.
- **Trois sites** restent à reprendre après `dart fix` : `phone_login_screen.dart:239-249` (`ancien.InputDecoration`, `ancien.OutlineInputBorder`), `update_changelog_view.dart:44` (`MarkdownStyleSheet.fromTheme(ancien.Theme.of(context))`), et les délégués de `search_skeleton_list_test.dart:13`.
- **Les transitions de page reviennent.** `go_router` 18 cherche le nouveau `MaterialApp` : sous l'ancien, vos routes à `builder` s'ouvrent aujourd'hui sans transition. Un test qui attend 400 ms après un retour voit alors encore l'écran quitté ; 100 ms de plus suffisent (vérifié sur les dix cas de `reading_fiches_states_test.dart`).
- **Quatre tests** changent de recherche d'infobulle (`find.byTooltip`, voir « Vos tests ») : `article_screen_sliver_test.dart`, `valuation_detail_sliver_test.dart` et deux dans l'application.
- **Flutter 3.50, sans rapport avec zcrud** : les tests qui chargent une police dans leur propre corps échouent, sur votre code actuel aussi (voir « Vos tests »).

### DODLP — `v2.5.0`, dépôt au 2026-10-29

Lire d'abord les handoffs `v3.0.0` à `v3.63.0`.

- **À retirer avant** : `html_editor_enhanced` et `quill_html_editor`. `lib/src/presentation/views/markdown_editor_screen.dart` n'est importé nulle part : supprimez-le. `html_editor_screen.dart` sert encore (`task_edition_screen.dart:468`, `event_editon_screen.dart:908`) : remplacez-le par l'écran ci-dessus et déclarez `zcrud_html`.
- **Overrides à avoir**, outre `zcrud_*` et les copies : `intl: ^0.20.3`, `http: ^1.6.0`, `google_api_headers: ^5.4.5`, `firebase_storage: ^14.0.0`, `rxdart: ^0.28.0`.
- **Overrides à supprimer** : `file_picker`, `device_info_plus`, `package_info_plus`, `chewie`, `chewie_audio`, `uuid`, `graphview`, `web`, `webview_flutter_android`, et `awesome_select` depuis son dépôt séparé.

| Ligne | Actuel | Requis |
|---|---|---|
| 11 lignes `syncfusion_*` | `^34.1.31` | `^36.1.30` |
| `firebase_core`, `cloud_firestore` | `^4.1.1`, `^6.0.2` | `^5.3.0`, `^7.3.0` |
| `firebase_auth`, `cloud_functions`, `firebase_app_check` | `^6.1.0`, `^6.0.2`, `^0.4.1` | `^7.0.0`, `^7.0.0`, `^0.5.0` |
| `firebase_ui_auth` ; `firebase_ui_firestore`, `_oauth_google`, `_oauth_facebook`, `_localizations` | `^3.0.0` ; `^2.0.0` | `^4.0.0` ; `^3.0.0` |
| `file_picker`, `package_info_plus`, `share_plus` | `^10.3.3`, `^9.0.0`, `^12.0.1` | `^13.6.3`, `^10.2.2`, `^13.3.1` |
| `flutter_cache_manager_firebase` | `^2.1.1` | `^2.2.0` |
| `html` (vous employez `flutter_html`) | absente | `">=0.15.6 <0.15.7"` |
| `pinput` ; `get_it` et `printing` si vous prenez `zcrud_get` et `zcrud_export_ui` | `^3.0.1` ; `^8.2.0`, `^5.14.2` | `^7.0.0` ; `^9.3.0`, `^6.0.0` |
| `flutter_riverpod`, `riverpod_annotation`, `riverpod_generator` | `^3.3.0`, `^4.0.0`, `^4.0.1` | contraintes suffisantes ; le verrou doit passer à 3.5.0, 4.0.8, 4.0.10 |
| Pour le nouveau Material : `google_fonts`, `flex_color_picker`, `flutter_slidable`, `cached_network_image`, `flutter_expandable_fab` | `^7.0.0`, `^3.7.1`, `^4.0.3`, `^3.4.1`, `^2.5.2` | `^9.0.0`, `^4.0.0`, `^5.0.0`, `^4.0.0`, `^3.0.0` |

À reprendre à la main après `dart fix` :

| Où | Geste |
|---|---|
| `lib/main.dart:11`, et 59 fichiers de test | délégués de langue (étape 8) |
| `alerts_capri_screen.dart:586`, `bep_non_appure_screen.dart:126`, `situation_t1_screen.dart:72`, `demandes_depotage_screen.dart:2743`, `resource_files_screen.dart:302-383`, `dodlp_zcrud_file_seams.dart:122` et `:149` | `file_picker` 13 |
| `lib/src/presentation/zcrud/dodlp_z_acl.dart:165` | ranger `ZCrudAction.move` (`v3.26.0`) : le `switch` ne compile plus sans elle, et `dodlp_z_acl_test.dart:62` rougit |
| `darg_and_drop_list_footer.dart:166-168` | types de l'ancien Material, pour `autocomplete_textfield` |
| `lib/modules/auth/auth_theme.dart` | rétablir l'import `package:flutter/material.dart` : ce thème habille la page de connexion, restée sur l'ancien Material |
| `test/src/zcrud/presentation/firebase_auth_factice.dart:60-87` | `PigeonUserDetails` et `PigeonUserInfo` s'appellent `InternalUserDetails` et `InternalUserInfo` |
| `cotation_role_setting_form_migrated_test.dart:140-143` | un select simple n'est plus un `DropdownButtonFormField` depuis `v3.61.0` |
| `agent_form_migrated_test.dart:307-310` | le select d'un item de sous-liste passe par votre `selectPresenter` depuis `v3.9.0` : toucher la tuile qu'il dessine |

### IFFD — `v3.53.0`, dépôt au 2026-02-24

Le dépôt GitHub est en retard sur votre poste. La résolution a été mesurée sur le dépôt ; la colonne « Actuel » donne l'état de votre poste, sauf mention « dépôt ». Les numéros de ligne plus bas sont ceux du dépôt.

- **À retirer avant** : `html_editor_enhanced`, encore employé (`html_editor_wrapper.dart`, monté par `rich_text_editor_screen.dart`) ; `form_builder_file_picker`, jamais importé ; `flutter_quill_extensions`, dont le seul import est en commentaire.
- **Override à avoir**, outre `zcrud_*` et les copies : `google_api_headers: ^5.4.5`.
- **Overrides à supprimer** : `package_info_plus`, `device_info_plus`.

| Ligne | Actuel | Requis |
|---|---|---|
| 9 lignes `syncfusion_*` ; `timezone` | `^34.1.31` ; `^0.10.1` | `^36.1.30` ; `^0.11.0`, exigé par `syncfusion_flutter_calendar` 36 |
| `firebase_core`, `cloud_firestore` | `^4.7.0`, `>=6.2.0 <6.3.0` | `^5.3.0`, `^7.3.0` |
| `cloud_firestore_platform_interface` | `>=7.1.0 <7.2.0` | retirer l'épingle |
| `firebase_auth`, `firebase_storage`, `cloud_functions`, `firebase_app_check`, `firebase_performance` | `^6.4.0`, `^13.3.0`, `^6.2.0`, `^0.4.3`, `^0.11.3` | `^7.0.0`, `^14.0.0`, `^7.0.0`, `^0.5.0`, `^0.12.3` |
| `file_picker`, `package_info_plus`, `google_api_headers` | `^10.3.8`, `^9.0.0`, `^4.6.2` | `^13.6.3`, `^10.2.2`, `^5.4.5` |
| `flutter_form_builder`, `form_builder_extra_fields` | `^10.2.0`, `^12.1.0` (dépôt) | `^11.0.0`, `^13.0.0` |
| `font_awesome_flutter` | `^10.10.0` (dépôt) | `^11.0.0` : l'application ne compile pas sans |
| Pour le nouveau Material : `flex_color_picker`, `flutter_expandable_fab`, `printing` | 3, 2, 5 (dépôt) | `^4.0.0`, `^3.0.0`, `^6.0.0` |
| `flutter_riverpod`, `riverpod_annotation` | `^3.1.0`, `^4.0.0` (dépôt) | contraintes suffisantes ; le verrou doit passer à 3.5.0 et 4.0.8 |
| `html` (vous employez `flutter_html`) | absente | `">=0.15.6 <0.15.7"` |
| Générateurs : `freezed`, `auto_route_generator`, `riverpod_generator` | verrou à analyzer 9 | 4.0.1, 10.6.0, 4.0.10, sous analyzer 13.3 ou 14 |

À reprendre à la main :

- **`hide Type`** sur sept fichiers de `lib/src/data/repositories/` qui importent `cloud_firestore.dart` en entier : `firebase_crud_repository_impl.dart:3` et les six `z_backed_*` qui déclarent `Type get objectType`.
- **`file_picker` 13** : `html_editor_wrapper.dart:341`, `mindmap/widgets/hooks_mobile.dart:22`, `hooks_web.dart:22` et `:31`, `folder_modal_dialogs.dart:460`, `folder_content_add_dialog_widget.dart:36` et `:246`, `folder_details_page.dart:286`, `folder_study_tools_page.dart:53`, `folder_content_creating_buttons.dart:15` et `:76`, `empty_folder_content.dart:51`, `flashcards_dialogs.dart:149`, `ai_flashcards_generator_dialog_widget.dart:48` et `:958`, `subject_details_page.dart:155`, `document_selector_dropdown.dart:26` et `:180`.
- **Font Awesome 11** : `edition_screen.dart:1885`, `dynamic_list_screen.dart:1054` et `:1067`, `empty_folder_content.dart:87`, `event_reminders_widget.dart:57`, `appointment.dart:291`, `tasks_screen.dart:670`, `agenda_screen.dart:557`.

### DLCFTI — dépôt au 2025-06-22, sans zcrud

**Le pilote zcrud n'est pas sur GitHub : son essai sur cette version reste à faire.** Le reste de l'application a été migré avec 21 paquets zcrud au graphe.

- **À retirer avant** : `html_editor_enhanced`. `html_editor_screen.dart` sert à `edition_screen.dart:2272` et `:2282`, `task_edition_screen.dart:422`, `event_editon_screen.dart:910` : remplacez-le par l'écran ci-dessus. `models.dart:9` n'en tire que le type `Toolbar` : retirez aussi le paramètre `htmlEditorToolbarButtons`.
- **Overrides à avoir**, outre `zcrud_*` et les copies : `intl: ^0.20.3`, `http: ^1.6.0`, `google_api_headers: ^5.4.5`, `firebase_storage: ^14.0.0`.
- **Overrides à supprimer** : tous les autres, dont `file_picker`, `win32`, `device_info_plus`, `flutter_svg` et `timezone`.

| Ligne | Actuel | Requis |
|---|---|---|
| `firebase_core`, `cloud_firestore`, `firebase_auth` | `^3.13.0`, `^5.6.7`, `^5.5.3` | `^5.3.0`, `^7.3.0`, `^7.0.0` |
| `cloud_functions`, `firebase_storage`, `firebase_app_check` | `^5.5.0`, `^12.4.5`, `^0.3.2+5` | `^7.0.0`, `^14.0.0`, `^0.5.0` |
| `firebase_ui_auth` ; `firebase_ui_localizations`, `_oauth_facebook`, `_oauth_google` | `^1.16.1` ; `^1.13.1`, `^1.3.1`, `^1.4.1` | `^4.0.0` ; `^3.0.0` |
| 10 lignes `syncfusion_*` ; `timezone` | `^29.1.40` ; `^0.9.2` | `^36.1.30` ; `^0.11.2` |
| `file_picker`, `image_cropper`, `open_file`, `share_plus`, `package_info_plus` | `^5.3.0`, `^9.1.0`, `^3.3.1`, `^7.0.0`, `^8.3.0` | `^13.6.3`, `^14.1.0`, `^4.0.0`, `^13.3.1`, `^10.2.2` |
| `pinput`, `printing`, `dotted_border`, `reflectable` | `^3.0.1`, `^5.14.2`, `^2.0.0+3`, `^4.0.5` | `^7.0.0`, `^6.0.0`, `^3.1.0`, `^5.2.3` |
| `form_builder_validators`, `font_awesome_flutter` ; `html` | `^9.0.0`, `^10.4.0` ; absente | `^11.3.0`, `^11.0.0` ; `">=0.15.6 <0.15.7"` |
| Pour le nouveau Material : `flutter_form_builder`, `flutter_slidable`, `flex_color_picker`, `cached_network_image` | `^9.0.0`, `^4.0.0`, `^3.2.2`, `^3.2.3` | `^11.0.0`, `^5.0.0`, `^4.0.0`, `^4.0.0` |

Les autres lignes peuvent garder leur contrainte actuelle.

À reprendre à la main après `dart fix` :

| Geste | Où |
|---|---|
| `hide Type` sur l'import de `cloud_firestore` | 53 fichiers l'importent ; obligatoire là où le `Type` de Dart est écrit |
| `hide Country` sur l'import d'`intl_phone_number_input` | `lib/modules/data_crud/models.dart:30`, `edition_screen.dart:31` |
| `TabBarTheme`, `DialogTheme`, `CardTheme`, `BottomAppBarTheme` prennent le suffixe `Data` | `lib/themes.dart:75`, `:104`, `:128`, `:131` |
| `file_picker` 13 | `resource_files_screen.dart:303` et `:368`, `controle_co_screen.dart:205`, `dossiers_pp_port_screen.dart:400` |
| `google_sign_in` 7 | `auth.dart:136` et `:159`, dans deux méthodes jamais appelées |
| `FirebaseAppCheck.activate` : `providerWeb`, `providerAndroid: const AndroidDebugProvider()` | `lib/main.dart:47` |
| `ReceiveSharingIntent.instance.…` | `lib/main.dart:94` et `:101` |
| `DifferentMethodSignInView` n'existe plus | `auth_wrapper.dart:83` : retirer ce pied de page |
| `updateEmail` devient `verifyBeforeUpdateEmail` : l'adresse ne change qu'après le clic dans le courriel reçu | `auth_profile.dart:652` |
| `FormBuilderValidators.dateString()` devient `date()` ; `match` reçoit une `RegExp` | `edition_screen.dart:446` ; `file_manager_explorer.dart:664` |
| `FormBuilderChoiceChip`, `FormBuilderFilterChip` prennent un `s` ; `resetIcon` n'existe plus | `edition_screen.dart:1660` et `:2091`, `agents_screens.dart:1862`, `users_roles_screen.dart:132` |
| `DottedBorder(options: RoundedRectDottedBorderOptions(…))` | `resource_files_screen.dart:678` |
| Font Awesome 11 | `auth_profile.dart`, `helpders.dart`, `appointment.dart`, `edition_screen.dart`, `dynamic_list_screen.dart`, `event_reminders_widget.dart`, `tasks_screen.dart`, `agenda_screen.dart` |
| `catch (_)` dont le `_` sert ensuite de variable : `catch (e)` | `convocations_screen.dart:1505`, dès que `sdk:` demande Dart 3.7 |
| types de l'ancien Material | `forms_utils.dart:620` (`date_time_picker`), `darg_and_drop_list_footer.dart:281` (`autocomplete_textfield`), `rapport_fin_periode_dossier_ecor.dart:474` (`editable`) |
| `lib/modules/auth/auth_theme.dart` : rétablir l'import `package:flutter/material.dart` | il habille la page de connexion. `event_reminders_widget.dart:242` l'emploie aussi autour d'un champ migré : posez-y un `Theme` de `material_ui` |

### Riverpod sans l'employer

DODLP, IFFD et lex déclarent `zcrud_riverpod` sans l'importer. Retirer ses lignes, overrides compris, lève l'obligation de Riverpod 3.5.

### Android et iOS

**Flutter 3.50 refuse de construire** sous Android Gradle Plugin 9.1.1, Gradle 9.3.1 ou Kotlin 2.4.10. Aucun hôte n'y est. Rester en Flutter 3.47 diffère ce chantier.

| Hôte | AGP | Gradle | Kotlin |
|---|---|---|---|
| lex_douane, DODLP | 8.11.1 | 8.14 | 2.2.20 |
| IFFD | 8.9.1 | 8.11.1 | 2.2.0 |
| DLCFTI | 7.1.2 | 7.4 | 1.8.21 ; `minSdk 23`, à passer à 24 |

`zcrud_dnd` et `zcrud_media` se construisent sous Gradle 9 grâce aux copies tierces. Vérifié sur une application d'essai de 14 paquets zcrud, APK `arm64` en debug et en release (Gradle 9.3.1, AGP 9.1.1, Kotlin 2.4.20, JDK 21), jamais lancée sur un appareil.

Minimums des plateformes : Android `minSdk` 24 (Firebase, Google Maps), iOS 15 et macOS 11 par paquets Swift (Firebase), iOS 14 (`file_picker`).

## Ruptures de résolution ou de compilation

| Rupture | Vous êtes concerné si… | Geste |
|---|---|---|
| **`material_ui ^1.14.0`** | vous montez un widget zcrud | la migration ci-dessus |
| **`ZcrudTheme`** étend la `ThemeExtension` de `material_ui`, et elle seule | vous le posez dans un `ThemeData` | rien, une fois l'application migrée. Vos propres extensions passent par `dart fix` |
| **Dart `^3.13.0`** | vous consommez un paquet zcrud, quel qu'il soit | monter le SDK, poste et CI |
| **Firebase** : `firebase_core ^5.3.0`, `cloud_firestore ^7.3.0` | `zcrud_firestore`, `zcrud_chat_firestore` | toute la famille Firebase monte ensemble |
| `cloud_firestore` exporte un enum `Type` | un fichier l'importe en entier **et** écrit le `Type` de Dart, en venant d'avant 6.3 | `hide Type` sur l'import |
| **Syncfusion `^36.1.30`** | `zcrud_list`, `zcrud_export`, `zcrud_export_pdf`, `zcrud_chat_syncfusion` | mettre **toutes** vos lignes `syncfusion_*` à cette version |
| **Riverpod** : `flutter_riverpod ^3.5.0` | `zcrud_riverpod` | `riverpod_annotation` 4.0.8 et `riverpod_generator` 4.0.10 |
| **Google Maps** : `google_maps_flutter ^2.20.1` | `zcrud_geo`, y compris tiré par `zcrud_get` | Android `minSdk` 24 |
| `file_picker ^13.6.3`, `image_cropper ^14.1.0`, `open_file ^4.0.0` | `zcrud_media` | section `file_picker` ci-dessus |
| `printing ^6.0.0` ; `pinput ^7.0.0` ; `get_it ^9.3.0` ; `geolocator ^14.2.0` | `zcrud_export_ui` ; `zcrud_field_extras` ; `zcrud_get` ; `zcrud_geo_location` | aligner vos lignes |
| `intl_phone_number_input` 0.7.6 exporte un `Country` | `zcrud_intl`, et un fichier importe ce paquet en entier à côté de votre `Country` | `hide Country` |
| **`awesome_select`** vient de `third_party/`, plus de son dépôt séparé | `zcrud_select` | remplacer votre override : pub refuse deux sources pour un même paquet |
| **`analyzer >=13.3.0 <15.0.0`** | `zcrud_generator` | rafraîchir le verrou |
| Sous-classe de `ZCurrencyFormat` qui redéfinit `textFor` | cas rare | ajouter `numberFormatter` et `localeTag`, nommés et facultatifs |
| Classe qui **implémente** `ZFormController`, `ZListController`, `ZListColumn`, `ZColumnOverride`, `ZListFormat` ou `ZListInteraction` | cas rare | ajouter les nouveaux membres ; hériter ou construire ne casse pas |

## Hôte passif : ce qui change sans rien demander

### Toute l'application, par le nouveau Material

- **Voile derrière dialogues et feuilles** : 54 % → 32 %, le défaut de `material_ui`. Les feuilles et dialogues ouverts par `ZGetFormPresenter` suivent ; vos propres `Get.dialog` et `Get.bottomSheet` gardent 54 %, sauf `barrierColor`.
- **Une feuille consulte `PopScope` au glissement**, les vôtres comme celles de `ZCrudScreen`. Avant, glisser fermait une feuille même sous `canPop: false`. Désormais elle revient en place et `onPopInvokedWithResult` reçoit `didPop: false`. Piège : une feuille à `canPop: false` dont le glissement était la seule sortie ne se ferme plus.
- **Indicateur d'onglets** : au moins 24 dp de large sous un `TabBar` primaire sans indicateur déclaré. Visible sous un libellé très court. Un indicateur à vous rend l'ancienne largeur.
- **Écran pliant** : une feuille ne retranche plus la marge de sécurité de l'autre moitié.

### Formulaires

- **Feuille d'édition gardée** : si vous fournissez une confirmation d'abandon (`onConfirmDiscard`), glisser la feuille pose maintenant la question. Le geste était coupé ; sans confirmation, il le reste. Touchés : `presentFormEdition` et `presentEdition(chrome:)` en mode feuille. Les feuilles de `ZCrudScreen` n'ont pas de garde d'abandon : inchangées.
- **Saisie affichée, pas encore écrite.** Certains champs montrent un texte que le formulaire n'a pas encore : étiquette tapée sans « Ajouter », coordonnée à moitié remplie, nombre inachevé, HTML tapé depuis moins de 400 ms, Markdown à écriture différée.
  - **Fermer** : votre confirmation d'abandon se déclenche aussi pour elles. Elles partaient sans question.
  - **Enregistrer, changer d'étape, replier une section** : elles sont écrites d'abord. Une étiquette tapée sans « Ajouter » est donc **ajoutée**.
  - **Ce qui ne peut pas s'écrire** (nombre illisible comme « 1.2.3 », latitude sans longitude, cercle sans rayon) **arrête l'enregistrement et « Suivant »**, avec un message sous le champ : « Nombre invalide », « Coordonnée incomplète ou invalide. ». Il partait vide, sans rien dire, et « Suivant » l'effaçait. Corriger ou effacer le texte libère le formulaire. Ce refus montre aussi les autres erreurs du formulaire ou de l'étape, même dans un champ jamais touché. Une section ne se replie pas dessus. « Précédent » reste libre et l'abandonne.
- **Un champ garde ce qui y est tapé** (texte, curseur, focus) quand une section ou une étape paraît ou disparaît avant lui, quand la colonne devient une grille, quand le pas-à-pas change de présentation. Il était recréé, et la saisie pas encore écrite se perdait.
- **Assistant à étapes conditionnelles** : une étape qui paraît ou disparaît **avant** l'étape courante laisse l'utilisateur où il est. Il se retrouvait sur l'étape voisine.
- **Condition sur la valeur enregistrée** (`ZValueSource.persisted`) : elle est jugée partout comme à l'écran. L'enregistrement et les étapes la lisaient vide. Un champ qu'elle affiche est donc validé à l'enregistrement et sa valeur part ; un champ qu'elle masque ne bloque plus. Aucun des quatre dépôts n'emploie cette source aujourd'hui.
- **Virgule décimale** : « 12,5 » est lu `12.5` dans les champs nombre, montant et coordonnées ; le champ affiche le point. Un champ nombre donnait `125`, les autres partaient vides. Sous une application en anglais, la virgule groupe toujours les milliers.
- **Pendant un enregistrement** : ce que l'utilisateur change entre l'envoi et la réponse reste à enregistrer, et retient la fermeture. Le formulaire se croyait enregistré en entier.
- **Valeur chargée pendant la saisie** (géo, téléphone, adresse, région, devise, HTML, Markdown différé) : elle s'affiche à la sortie du champ. Elle restait cachée, ou recouvrait la saisie.
- **Ouvrir sans rien taper ne modifie plus le formulaire.** Trois cas le rendaient « modifié » dès l'ouverture, et fermer posait la question : un texte riche stocké en Markdown ou en chaîne JSON, un numéro de téléphone stocké avec des espaces, un champ dont les options, les bornes ou la lecture seule dépendent d'un autre champ.
- **Texte riche** : un Delta sans saut de ligne final est lu en entier. Il s'ouvrait vide, et sa valeur était écrasée. Une valeur illisible reste dans le formulaire tant que rien n'est tapé.
- **`values`**, et donc ce que reçoit `onSubmit`, ne contient plus les clés internes `$zderived…` d'un champ dérivé.
- **Menu `relation`** : une option à sous-titre agrandit le menu, elle le faisait déborder.
- **Éditeur de plusieurs cartes** (`zcrud_study`) : tourner l'écran garde ce qui est tapé, et une valeur commune s'affiche dans la carte ouverte.
- **Message d'erreur et défilement** : un message qui paraît ne recrée plus le champ, et un champ dont la saisie n'est pas écrite reste en vie hors de l'écran.
- **Éditeur Markdown plein écran** : fermer un texte modifié, par le voile ou le retour système, pose la question. Libellés `z.markdown.discard`, `z.markdown.discardConfirm`, `z.markdown.keepEditing`.
- **Dialogues Quill** (lien, couleur, recherche) : ils ne lèvent plus si `FlutterQuillLocalizations.delegate` manque.

### Champ HTML (`zcrud_html`)

L'API ne change pas : `registerZHtmlFields`, `ZHtmlView`, et une valeur `String` HTML.

- L'éditeur est natif. Il marche aussi sur ordinateur.
- Un bloc que l'éditeur ne sait pas représenter (tableau, figure, filet, liste à plusieurs paragraphes) est conservé tel quel. Un tableau se modifie cellule par cellule ; les autres, par leur code HTML.
- La barre d'outils n'insère plus de fichier image, audio ou vidéo. Une image s'insère par son adresse.
- Un bloc retouché est réécrit en balises simples : `<strong>` devient `<b>`. Un bloc non touché garde son code à l'octet près.
- Un champ vidé rend `''`.
- Lecture : un tableau a une grille ; une vidéo, un `iframe` ou un SVG est une mention ; les marges et bordures CSS ne sont pas rendues.
- Un contenu collé perd ses scripts et ses gestionnaires d'événements. Un script déjà présent dans une valeur est conservé, jamais exécuté : une application qui publie ce HTML l'assainit elle-même.

### Listes et tableaux

« Tableau » désigne `ZCrudScreen` ou `DynamicList` avec `ZListDataGridLayout` et `ZSfDataGridRenderer`.

| Changement | Où | Pour revenir en arrière |
|---|---|---|
| **En-têtes triables** au clic et au clavier, là où le socle ordonne lui-même : voie `items`, `paginationMode: inMemory`, `itemFilter`, `baseFilterGroups` | `ZCrudScreen` en tableau | `headerSort: ZHeaderSortMode.never`, ou `ZColumnOverride(sortable: false)` par colonne |
| **Un vrai `bool`** s'affiche « Oui » / « Non » (« Yes » / « No » sans délégué de langue), à l'écran et dans l'export lancé de l'écran. Une chaîne n'est jamais retraduite | toutes les listes | clés de libellé `yes` / `no`, ou `ZBooleanConfig` par champ |
| **Colonne d'actions** : largeur déduite du nombre d'actions (48 dp chacune, plus 16), figée en fin de grille tant qu'elle tient dans la moitié de la largeur | tableau | `freezeActionsColumn: false` ; largeur dans `columnSizing` |
| **Actions repliées** en un bouton « plus d'actions » quand elles ne tiennent pas. En `menu`, `contextMenu` et `auto` replié, la grille montre ce bouton ; elle ne montrait aucune action | `ZCrudScreen` en tableau | `rowActionsPresentation` |
| **`rowColor` devient visible** : fond de ligne et libellé annoncé | `ZCrudScreen` en tableau | retirer `rowColor` |
| **Les lignes restent** pendant un tri, un filtre, une recherche ou une mutation ; l'indicateur ne paraît qu'au premier chargement et après une erreur | `ZListController`, `ZCrudScreen`, `ZSubListScreen` | — |
| **Une demande nouvelle ramène en haut**, et à la page 1. Une mutation ne déplace rien | `ZCrudScreen`, `ZSubListScreen` ; `DynamicList` si `queryKey` est fournie | — |
| **Écoute bornée** : chaque liste écoute `watch` sur sa propre requête, plus `watchAll()`. Cela vaut aussi pour `watchMutations: true` sur `ZListController` et `ZSubListScreen` | toutes les listes sur dépôt | `mutationScope: ZListMutationScope.collection` |
| `ZCurrencyFormat` et `formatWithRow`, déjà déclarés, **s'affichent** en grille et dans la tuile par défaut ; seuls les exports les appliquaient | tableau, tuile par défaut | retirer la déclaration |
| `legacySearch()` cherche dans le **texte affiché**. Sur la voie dépôt, le jeu filtré entier est lu tant qu'un terme est saisi | `ZListQueryPolicy` | `searchSubject: ZSearchSubject.rawValue` avec les deux autres réglages |
| `sortBy([])` rend le tri par défaut. `sortBy` et `filterBy` suivent l'onglet et la corbeille | `ZCrudScreen` | — |
| Pagination **en mémoire** : à égalité de tri, l'ordre suit l'`id`. Les booléens se trient, « Non » avant « Oui » | `ZListController` | — |
| Une exception dans `rowColor`, `formatWithRow`, `cellStyleBuilder`, `cellColorBuilder` ou les actions ne fait plus tomber la grille : elle est signalée une fois | tableau | — |
| Tab passe par les en-têtes triables et les actions avant la grille | tableau | — |

### Vos propres champs et vos propres gardes

- **Un champ à vous** qui n'écrit pas à chaque frappe le dit par `ctx.setPendingInput` ; sans cela, son texte se perd comme avant. `commit` écrit la valeur affichée, `discard` remontre celle du formulaire (`ctx.liveValue`) même si le champ a le focus, et `null` retire le signal :

  ```dart
  ctx.setPendingInput?.call(ZPendingInput(
    commit: () => ctx.onChanged(_valeurAffichee),
    discard: _relireLaValeur,
  ));
  ```

  Une saisie que votre champ ne sait pas écrire se déclare par `ZPendingInput.invalid('Heure incomplète', discard: _relireLaValeur)` : elle retient l'enregistrement et son message paraît sous le champ. Votre widget n'affiche rien lui-même.

- **Un champ à vous qui convertit sa valeur à l'ouverture** (ancien format, numéro remis en forme) l'écrit par `ctx.normalizeValue`, et non par `ctx.onChanged` : le formulaire ne se croit pas modifié.
- **Une garde de fermeture à vous** (`PopScope`, bouton « Annuler », `ZDiscardChangesGuard(isDirty: …)`) écoute `controller.hasUnsavedChanges` au lieu de `isDirty`, dont le sens ne change pas.
- **Un enregistrement à vous**, sans `ZEditionSubmitController`, `ZFormOnlyController` ni `presentEdition` :

  ```dart
  if (!controller.commitPendingInputs()) {
    controller.revealErrors(); // une saisie illisible : son message s'affiche
    return;
  }
  final ZFormSnapshot envoi = controller.snapshot();
  await service.enregistrer(envoi.values);
  // Ce qui a été tapé pendant l'envoi reste à enregistrer.
  controller.markPristine(saved: envoi);
  ```

- **Une condition sur un contexte** (`ZValueSource.context`) : donnez la même table à `DynamicEdition(conditionContext: …)` et à `ZEditionSubmitController(conditionContext: …)`, nouveau. Sans elle, le champ que ce contexte affiche n'est pas validé à l'enregistrement. `ZStepperEdition` n'a pas ce paramètre : un tel champ n'y paraît jamais.

- **La réponse du serveur** (un identifiant créé, un texte normalisé) s'écrit par `controller.reseed(…)`, dans `onSubmit`. Écrite par `setValue`, elle passe pour une saisie : le formulaire reste « modifié ». Un `reseed` déclare **tout** le formulaire non modifié, même s'il ne porte que sur un champ.

### Exports et stockage

- **PDF à police standard** (`zcrud_export_pdf`) : `€` s'écrit `EUR`, `’` devient `'`, `œ` devient `oe`, tout autre caractère absent devient `?`. Ils étaient effacés, ou faisaient échouer l'export du tableau. `fontBytes` est enfin honoré par le tableau. Le gras et l'italique du Markdown s'impriment (il sortait `$1`). Pour garder tous les caractères, fournissez une police (`fontBytes`, ou `fontProvider` pour les flashcards).
- **`ZDeferredScopedLocalStore.watchAll()`** (`zcrud_firestore`) rend une **erreur** quand le contenu est inconnu ; il se taisait. Ajoutez un `onError` à vos `listen`.
- **Fichiers choisis sur le web** (`zcrud_media`) : ils sont enfin rendus. `AppFile.localPath` porte une adresse `blob:`, valable tant que la page reste ouverte. Ne la persistez pas.

## Hôte qui compensait : à retirer

Une compensation gardée s'additionne au correctif ou le **masque**.

### Tous les hôtes

| Compensation | Pourquoi la retirer | Vu chez |
|---|---|---|
| Override `device_info_plus` | nos copies acceptent la 13 ; un override plus bas retient `win32` 5 | DODLP (`^11.2.0`), DLCFTI (`^9.0.2`), IFFD (`^12.4.0`) |
| `awesome_select` pris de son dépôt ou de l'amont | deux sources pour un même paquet | DODLP, DLCFTI, IFFD |
| Bornes hautes sur Syncfusion, `pinput` ou `html` posées pour garder l'ancien thème | sans objet une fois l'application migrée. Exception : `html`, tant que vous employez `flutter_html` | à vérifier |
| `FlutterQuillLocalizations.delegate` posé pour éviter l'exception | devenu facultatif ; le garder ne nuit pas | DODLP (`lib/main.dart:160`), IFFD |
| `Theme`, `Directionality` ou pont autour d'un champ Quill, téléphone ou `ZPdfPreview` | ils lisent le thème de l'application | à vérifier |
| `FocusScope.of(context).unfocus()` ou délai posé avant d'enregistrer, pour forcer l'écriture d'un champ | l'enregistrement écrit lui-même ce qui est affiché | aucun hôte lu |
| `markPristine()` appelé juste après l'ouverture, ou comparaison maison des valeurs, contre un formulaire « modifié » sans saisie | l'ouverture ne modifie plus rien | aucun hôte lu |
| Présentateur maison qui coupe `enableDrag` sur une feuille `material_ui` | le glissement passe par `PopScope`. Annoncez-le par `ZGuardedSheetDrag` | à vérifier |

### DODLP

| Compensation | Où | Geste |
|---|---|---|
| Dépôt au signal borné `dodlpZDepotBorne` | `lib/src/presentation/zcrud/dodlp_z_depot_borne.dart` ; appels : `demandes_depotage_screen.dart:3650`, `rapports_depotage_screen.dart:842`, `alerts_capri_screen.dart:850`, `operateurs_economiques_screen.dart:245`, `cotations_screen.dart:228` | supprimer le fichier et passer le dépôt nu. Le décorateur est devenu inerte : rien ne rougira pour vous le dire |
| Ses tests et `dodlpZDepotSousJacent` | `test/src/zcrud/dodlp_z_depot_borne_test.dart` ; `operateurs_economiques_cablage_test.dart:56-57` et `:197` | supprimer le premier ; comparer directement `ecran.source.repository` dans le second |
| Largeur fixe de la colonne d'actions | `lib/src/config/zcrud/dodlp_zcrud_scope.dart:112-114`, et son commentaire `:73-111` | retirer. À 340 dp, la colonne prend la place d'une colonne de données |
| `columnWidthMode: auto` posé parce que `fill` écrasait les données | même fichier, `:69` | facultatif : `null` rend la règle du socle |
| Surfaces d'essai de 2400 dp pour atteindre les actions | `pia_voie_depot_test.dart:467`, `agents_onglets_cablage_test.dart:466` | revenir à une largeur ordinaire : le test prouve alors le figeage |
| Garde « `inline`, seule présentation qui rende les gestes » | `demandes_depotage_cablage_test.dart:215-222` | le motif n'est plus vrai ; `menu` et `auto` sont possibles en tableau |
| `choicesResolver` choisi parce que `ZDerivation.options` rendait le formulaire « modifié » dès l'ouverture | `invitations_export_forms_migrated.dart:46-62`, `invitations_export_forms_test.dart:22` et `:277` | facultatif : les deux conviennent. Corriger au moins les commentaires |

À relire chez DODLP :

- **Abandon** : vos formulaires passent déjà `formController` et votre confirmation (`dodlp_z_legacy_form.dart:235`). Ils sont protégés sans rien changer.
- **Teintes** : elles apparaissent sur quatre écrans tableau, `demandes_depotage_screen.dart:1033`, `organigramme.dart:282`, `agents_screens.dart:1004`, `convocations_screen.dart:722`.
- **Tri** : cinq écrans tableau lisent la source sans politique et n'offrent donc pas le tri : `users_roles_screen.dart:115`, `organigramme.dart:260`, `vido/…/settings_screen.dart:105`, `capri_settings_screen.dart:97`, `convocations_screen.dart:690`. Pour l'avoir : `paginationMode: inMemory`, ou `headerSort: always` avec les index Firestore à votre charge.
- **Clé de tri** : vos colonnes sont souvent des libellés déjà mis en texte. Sans `sortField`, le tri est alphabétique. La cellule-pont existe déjà, par exemple `kCelluleTriDate` à côté de `dateString` (`agents_screens.dart:1442-1453`).
- **Montants** : ils restent affichés `1500000.0` tant que vous n'injectez pas le formateur de nombres (voir « Nouvelles API »).
- **Booléens** : `organigramme.dart:300` et `agents_screens.dart:656-659` écrivent « Oui » / « Non » dans une colonne de texte. Aucun effet cumulé ; vous pouvez rendre le booléen à la colonne.

### DLCFTI (pilote)

Relevé sur l'état local du pilote, avant la bascule de Material.

| Compensation | Où | Geste |
|---|---|---|
| Largeur fixe de 340 dp | `lib/modules/zcrud/zcrud_bootstrap.dart:59-61`, commentaire `:47-53` | retirer. Tant qu'elle reste, le test « Date de sortie » rougit : la colonne figée évince cette colonne de données |
| Surface d'essai de 2000 dp | `test/anciens_engins_z_screen_test.dart:73`, employée `:209` et `:234` | essayer 1400 |

La teinte « Engin sorti du parc » (`anciens_engins_z_view.dart:92`) devient visible. Vos onglets sont délimités par `itemFilter` (`:117`) : sans effet sur la voie `items`, mais à passer en `baseFilters` le jour où la source sera un dépôt, car un prédicat ne borne pas l'écoute. `ZCrudAction.move` est à ranger parmi vos actions.

### IFFD et lex_douane

Aucune compensation du tableau : ils n'emploient ni `ZCrudScreen`, ni `ZListController`, ni `DynamicList`, ni `zcrud_list`. IFFD garde son `IffdNumberDisplayFormatter` ; le remplacer par celui du socle ajouterait le groupement des milliers aux fiches.

## Vos paquets tiers restés sur l'ancien Material

Sous la nouvelle application, leurs widgets ne perdent pas seulement le thème : **beaucoup lèvent à l'affichage**, faute de textes Material ou d'un `Material` au-dessus d'eux. Ni l'analyse ni la compilation ne le montrent. Essayé dans l'application DODLP :

| Widget | Sans pont | Avec le pont |
|---|---|---|
| page de connexion (`SignInScreen` de `firebase_ui_auth` 4) | lève, aucun champ affiché | les deux champs, aux couleurs du thème |
| `autocomplete_textfield`, `expandable`, `table_calendar` | lèvent | aucune erreur |
| `flutter_html` | paragraphes et listes corrects ; `<details>` lève | aucune erreur nouvelle |

**Le remède se pose une fois, à la racine.** Copiez les deux fichiers Dart de [`docs/pont-ancien-material/`](pont-ancien-material/README.md), puis entourez ce que rend votre `builder` :

```dart
builder: (context, child) => PontAncienMaterial(child: child!),
```

Vos tests d'écran montent leur propre `MaterialApp` : posez-y le même `builder`.

| Hôte | Paquets importés encore sur l'ancien Material (nombre de fichiers) |
|---|---|
| lex_douane | `gpt_markdown` (19), `flutter_markdown_plus` (6), `posthog_flutter` (2), `intl_phone_field`, `table_calendar` |
| DODLP | `firebase_ui_auth` (5), `expandable` (2), `autocomplete_textfield`, `flutter_html`, `table_calendar` |
| IFFD (dépôt) | `expandable` (12), `flutter_markdown_plus` (10), `flutter_flow_chart` (6), `flutter_html` (3), `star_menu` (3), `toastification` (2), `autocomplete_textfield`, `color_picker_field`, `dots_indicator`, `drag_and_drop_lists`, `easy_stepper`, `simple_animations`, `table_calendar` |
| DLCFTI | `flutter_html` (6), `firebase_ui_auth` (4), `expandable` (4), `flutter_google_places_hoc081098` (2), `autocomplete_textfield`, `color_picker_field`, `country_picker`, `date_time_picker`, `drag_and_drop_lists`, `editable`, `flutter_tags`, `table_calendar` |

Deux cas demandent un geste de plus :

- **Un thème local** qui habille un de ces widgets reste sur l'ancien Material : rétablissez son import `package:flutter/material.dart`, que `dart fix` a changé. Sinon, chez DODLP, la page de connexion perd ses couleurs et ses bordures.
- **Un paramètre typé** (`InputDecoration`, `TimeOfDay`, `ThemeData`) ne compile pas avec le type de `material_ui`. Au point d'appel, `import 'package:flutter/material.dart' as ancien;` puis `ancien.InputDecoration(…)`, ou `MarkdownStyleSheet.fromTheme(ancien.Theme.of(context))`.

Ont une version migrée, à préférer au pont : auto_route 11.2, flutter_form_builder 11, flutter_slidable 5, google_fonts 9, cached_network_image 4, flex_color_picker 4, flutter_expandable_fab 3, printing 6, chewie 1.18.

## Contrat d'un dépôt hôte

`watch(request)` et `watchAll()` doivent tenir deux promesses, **pour chaque abonné** :

1. **la première émission est l'état courant**, liste vide comprise, dès l'abonnement ; chaque émission suivante est une mutation ;
2. **un état inconnu se dit par une erreur du flux**, jamais par le silence.

Un dépôt qui n'émet rien à l'abonnement perd sa **première** mutation : la liste ne se rafraîchit qu'à la suivante. Les dépôts Firestore, Hive et *offline-first* du socle tiennent ce contrat. À vérifier : vos dépôts maison, vos décorateurs et vos doubles de test. Un flux de diffusion se sème ainsi :

```dart
@override
Stream<List<T>> watch(ZDataRequest request) =>
    Stream<List<T>>.multi((out) {
      out.add(_select(request)); // l'état courant, pour CET abonné
      final sub = _changes.stream.listen((_) => out.add(_select(request)));
      out.onCancel = sub.cancel;
    });
```

Pour vérifier, deux abonnements successifs, sans aucune écriture entre les deux :

```dart
test('chaque abonné reçoit l\'état courant', () async {
  for (var abonne = 0; abonne < 2; abonne++) {
    await depot
        .watch(const ZDataRequest())
        .first
        .timeout(const Duration(seconds: 2));
  }
});
```

Une liste absorbe l'erreur du flux et se réabonne à la relecture suivante. **Votre propre** `listen`, lui, a besoin d'un `onError`. `ZStudyWatchController` (`zcrud_get`) range désormais cette erreur dans `error`.

## Nouvelles API, par paquet

- **`zcrud_core`**
  - Tri : `ZListColumn.sortable`, `sortField`, `sortKey` ; `ZColumnOverride.sortable`, `sortField` ; `ZListInteraction.sorts`, `onSortChanged` ; mêmes paramètres sur `DynamicList`.
  - Contrôleur : `ZListMutationScope`, `mutationScope` (aussi sur `ZSubListScreen`), `refreshing`, `displayedRequest`, `setQuery`, `sorts`, `ordersInMemory`, `autoStart`.
  - Recherche : `ZSearchSubject`, `zListDisplayText`. Nombres : `ZListFormat.numberFormatter`, `trueLabel`, `falseLabel` ; `ZFixedNumberDisplayFormatter`.
  - Saisie : `ZPendingInput`, `setPendingInput` et `liveValue` sur `ZFieldWidgetContext` ; sur `ZFormController`, `setPendingInput`, `hasUnsavedChanges`, `hasPendingInput`, `isInputPending`, `pendingInputNames`, `commitPendingInputs`, qui rend `false` s'il reste une saisie impossible à écrire, et `pendingInputErrors`, leurs messages. `ZPendingInput.invalid` pour en déclarer une. `snapshot()` et `markPristine(saved:)` pour un enregistrement qui dure. `normalizeValue`, sur le contrôleur et sur `ZFieldWidgetContext`, pour réécrire la même valeur dans un autre format. `zRunOutsideBuild` pour écrire depuis `dispose`, `zDecimalCommaFormatters` pour un champ nombre à vous.
  - Grille : `ZListActionsColumn.columnName`, `actionsTrigger`, `actionsCollapsed`, `tintFor`, `queryKey` sur `ZListInteraction`. `ZRowTint` vient du cœur ; `zcrud_screen` le réexporte.
- **`zcrud_screen`** : `ZFormOnlyController.hasUnsavedChanges`, `ZCrudScreen.headerSort` et `ZHeaderSortMode`, `ZRowActionsTrigger`, `ZListQueryPolicy.mutationScope` et `searchSubject`.
- **`zcrud_list`** : `ZSfDataGridRenderer.freezeActionsColumn`.
- **`zcrud_navigation`** : `ZGuardedSheetDrag`, `ZAdaptivePresenterDefaults.barrierOpacity`.
- **`zcrud_intl`** : `ZIntlNumberDisplayFormatter` ; égalité de valeur sur les formateurs de dates et de nombres.
- **`zcrud_get`** : `ZStudyWatchController.error`.

Extrait de la démo « Écran ERP » (`example/lib/demos/erp_demo_screen.dart`), abrégé :

```dart
ZcrudScope.derive(
  context,
  // Nombres groupés et localisés, en grille comme en fiche.
  numberDisplayFormatter: const ZIntlNumberDisplayFormatter(),
  child: ZCrudScreen<DemoOrder>(
    layout: const ZListDataGridLayout(),
    // Recherche sur le texte affiché : « oui » trouve une case cochée.
    query: const ZListQueryPolicy.legacySearch(
      sort: <ZSort>[ZSort('reference')],
      // Le jeu tient en mémoire : le tri au clic d'en-tête est offert.
      paginationMode: ZListPaginationMode.inMemory,
    ),
    // …
  ),
)
```

Une colonne qui affiche un libellé, triée sur une autre cellule ; et une liste qui doit suivre toute la collection :

```dart
columnPolicy: const ZColumnPolicy(overrides: <String, ZColumnOverride>{
  'dateString': ZColumnOverride(sortField: kCelluleTriDate),
}),
query: const ZListQueryPolicy(mutationScope: ZListMutationScope.collection),
```

Avant d'injecter le formateur de nombres : une colonne `number`, `integer` ou `float` qui porte des codes à zéros de tête, une année ou un numéro serait groupée. Déclarez-la `text`. L'export lancé de l'écran suit l'affichage.

## Limites connues et défauts reportés

- `ZCrudScreen` ne charge pas la page suivante : avec `pageSize`, la liste s'arrête à sa première page.
- Avec `pageSize` et l'écoute par défaut, une modification au-delà de la première page ne se voit qu'à la relecture suivante.
- `refreshing` n'est pas affiché par `ZCrudScreen`, et l'écran ne l'expose pas.
- L'onglet quitté pendant une recherche se relit une fois pour retrouver sa liste entière.
- Une mutation glissée entre la lecture et un état courant livré **avant** la réponse n'est vue qu'à la suivante.
- Grille avec pager et sélection multiple : sélectionner en page 2 perd la sélection de la page 1 (lu dans le code, non testé).
- PDF Markdown : une ligne plus large que la page est coupée, et un long tableau déborde au lieu de changer de page. Le tableau PDF ignore `rightToLeft`.
- `ZSubListScreen` n'offre pas la recherche sur le texte affiché.
- Dans un assistant à étapes, « Précédent » abandonne une saisie illisible, sans question.
- Le formulaire dérivé de `ZCrudScreen` enregistre malgré un champ requis vide : il n'applique pas les validateurs, comme avant. Une saisie illisible, elle, le retient.
- Un formulaire qui se ferme dès que l'enregistrement réussit, comme celui de `ZCrudScreen`, emporte ce qui a été tapé pendant l'envoi.
- Les dialogues du socle qui ne sont pas des champs (lien, image et tableau HTML, formule, ligne de sous-liste, partage, examen) n'ont pas de confirmation d'abandon.
- `Localizations.override` rend l'éditeur riche de gauche à droite sous une direction forcée.

## Tripwires recommandés

- **DODLP, avant de monter** : un test qui affirme qu'un `ZCrudScreen` sur dépôt **nu** appelle `watchAll()`. Il rougira à `v4.0.0` et désignera `dodlpZDepotBorne`.
- **DODLP** : un test qui affirme `1500000.0` peint sur `codes_cst_screen` ; il rougira le jour où le formateur sera injecté.
- **DODLP et DLCFTI** : l'action de ligne atteinte au tap sur une surface de 1400 dp ; un clic d'en-tête et l'ordre obtenu.
- **Tous** : le test de contrat du dépôt ci-dessus ; un test de contraste d'un texte de grille et d'une icône de barre d'éditeur sous thème sombre, qui rougira si un paquet retombe sur l'ancien Material ; un test qui glisse une feuille modifiée et attend la question ; un test qui tape puis enregistre aussitôt, et vérifie que la valeur envoyée est celle de l'écran.

## Vérification

Rejouée le 2026-12-24 sur le code publié, sous Flutter 3.50.4 :

- `melos run generate` : RC=0, aucun fichier généré modifié.
- `melos run analyze` : RC=0 sur tout le dépôt, sans erreur ni avertissement.
- `flutter test --no-pub` depuis le dossier de chaque paquet : 41 verts, 16 063 tests, aucun sauté. `example` : 197.
- `zcrud_generator`, par `dart test` : 214 verts. Les guides précédents le donnaient rouge : c'était l'effet de `flutter test`.
- `melos run verify` : RC=0. `scripts/ci/prove_gates.dart`, qui vérifie que chaque gate refuse une violation : 69 sur 69.

**La recette, suivie à la lettre** dans trois applications neuves, en dépendances git sur une étiquette `v4.0.0` d'essai :

- l'exemple `zcrud_flashcard` : résolu et analysé ;
- le guide de démarrage : code généré, formulaire et liste joués en test ;
- les 42 paquets ensemble : résolus, analysés, compilés pour le web. L'essai WebAssembly de Flutter passe aussi, sans exécution.

**Les applications hôtes, sur des copies** :

| Hôte | Analyse | Compilation web | Tests |
|---|---|---|---|
| DODLP | 0 erreur | réussie | 2 047 verts, 4 rouges |
| DLCFTI | 0 erreur | réussie | pas de suite à jouer |
| lex_douane | 0 erreur | pas essayée | en partie seulement |
| IFFD | code pas migré : dépendances résolues seulement | — | — |

Deux rouges de DODLP ont leur geste dans sa section (`dodlp_z_acl_test`, `agent_form_migrated_test`) ; les deux autres tiennent à des fichiers absents de la copie.

**Ce qui n'a pas été fait** : aucun écran d'hôte n'a été ouvert à la main, aucune application hôte n'a été construite pour Android ou iOS, et la suite de `lex_ui` a été arrêtée à 461 fichiers sur 730.

## Versions

Les 42 paquets et leurs contraintes internes passent à `4.0.0`. La recette `docs/private-git-consumption.md` épingle `v4.0.0`, copies tierces comprises ; son exemple et son tableau sont calculés sur les `pubspec.yaml` et gardés par `melos run verify`. Une copie tierce porte sa version d'origine, suivie de `+zcrud.1`. Les outils de `tool/` restent en `0.0.1`. Pas de publication pub.dev, aucun dépôt hôte modifié.

Le [site](https://zakarius-dev.github.io/zcrud/) est publié avec cette version : pages relues contre le code, exemples compilés, référence d'API régénérée. Les versions précédentes y restent consultables.
