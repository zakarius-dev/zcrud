# Changelog

All notable changes to `zcrud_intl` are documented in this file.

## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `phone_numbers_parser` passe à `^9.2.6` et `intl` à `^0.20.3`.
- Le paquet se dessine avec `package:material_ui` : l'application doit y être passée aussi. Sous l'ancien `MaterialApp`, ses widgets ne trouvent ni thème, ni `Material`, ni localisations.
- `intl_phone_number_input` vient de la copie corrigée du dépôt (`third_party/`) : l'application pose son override (`docs/private-git-consumption.md`), sinon `pub get` échoue. Elle suit la 0.7.6, qui exporte un type `Country` : un fichier qui l'importe en entier à côté d'un autre `Country` ajoute `hide Country`.

### Ajouté

- `ZIntlNumberDisplayFormatter` : groupement des milliers et séparateur décimal selon la locale, à déclarer par `ZcrudScope(numberDisplayFormatter: const ZIntlNumberDisplayFormatter())`. Les décimales déclarées par `ZCurrencyFormat` y sont rendues exactement, zéros de fin compris, jusqu'à 15.

### Modifié

- `ZIntlDateDisplayFormatter` a une égalité de valeur : une instance recréée à chaque `build` ne passe plus pour un changement de format.
- Devise : une valeur vidée de l'extérieur ramène la devise par défaut.

### Corrigé

- Devise : le montant accepte la virgule décimale (« 12,5 »), sauf dans les langues où elle groupe les milliers. Il partait vide.
- Devise : un montant illisible retient la fermeture et arrête l'enregistrement, avec « Nombre invalide » sous le champ. Il partait vide, sans rien dire. Une reconstruction ne l'efface plus ; `reset()` le remplace aussitôt.
- Téléphone, adresse et région : une valeur chargée pendant la saisie est relue à la sortie du champ. `reset()` rend aussi le pays d'origine de l'adresse et la devise d'origine.
- Téléphone : l'indicatif suit la valeur chargée ou réinitialisée, et un numéro stocké avec des espaces ne rend plus le formulaire modifié à l'ouverture.

## 0.1.0

Initial public release.

- International fields for zcrud: phone, country and address.
- Part of the [zcrud](https://github.com/zakarius-dev/zcrud) monorepo (14 packages, one declarative CRUD engine).
- Published under the MIT license.
