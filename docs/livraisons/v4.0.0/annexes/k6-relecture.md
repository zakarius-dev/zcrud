# Relecture K6 (lecture seule, e4d923b86..6381dd381)

1. HIGH - present_edition.dart:263 : le glissement rouvert ferme en silence quand la saisie n'est pas encore dans la tranche (canPop = !isDirty, z_discard_guard.dart:54). Cas : Markdown deferWrites, HTML (debounce 400 ms), geo incomplet.
2. MEDIUM - handoff.md:68 : retirer device_info_plus sans monter file_picker >= 13 fait echouer pub get (iffd, dodlp, dlcfti).
3. MEDIUM - handoff.md:54 : le voile GetX reste a 54 % (get : extension_navigation.dart:98, bottomsheet.dart:54).
4. MEDIUM - handoff, section "Hote passif" : manquent PopScope honore par toutes les feuilles, relation desactivee, onglets >= 24 dp.
5. MEDIUM - handoff.md:110 : flutter_quill_extensions n'est plus importe par iffd (imports commentes).

Verifie sans ecart : 29 arbres, dart fix et ordre des imports (0 ligne perdue), tests modifies, purs-Dart, copies tierces.
Rien execute : constats par lecture seule.
