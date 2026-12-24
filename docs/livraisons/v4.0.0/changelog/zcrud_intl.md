## 4.0.0 — 2026-12-24

### Rupture

- Dart 3.13 (Flutter 3.47) devient le minimum. `intl_phone_number_input` passe à `^0.7.6`, qui exporte un type `Country` : un fichier qui l'importe en entier à côté d'un autre `Country` ajoute `hide Country`. `phone_numbers_parser` passe à `^9.2.6` et `intl` à `^0.20.3`.

### Ajouté

- `ZIntlNumberDisplayFormatter` : groupement des milliers et séparateur décimal selon la locale, à déclarer par `ZcrudScope(numberDisplayFormatter: const ZIntlNumberDisplayFormatter())`. Les décimales déclarées par `ZCurrencyFormat` y sont rendues exactement, zéros de fin compris, jusqu'à 15.

### Modifié

- `ZIntlDateDisplayFormatter` a une égalité de valeur : une instance recréée à chaque `build` ne passe plus pour un changement de format.
