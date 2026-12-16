---
ticket: "0r"
status: "done"
type: "feature"
v6_key: "chat-0r-relocalisation-kernel"
v6_status: "done"
---

# Relocalisation kernel

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [L] ✅ LIVRÉ le 2026-08-01. 18 fichiers / 3863 lignes sortis de zcrud_core vers packages/zcrud_chat_kernel (dép. UNIQUE : zcrud_core — la (dé)sérialisation du chat étant écrite à la main, ni annotations ni generator). domain/ du cœur redevient 100% transverse. Vérifié par l'orchestrateur sur disque : domain.dart du cœur = 0 référence chat, CORE OUT=0, 13 fichiers + 6 dans action/ côté kernel. Tests 1110 (core) + 134 (kernel) = 1244 — EXACTEMENT le total d'avant, aucune perte. melos analyze RC=0, melos verify RC=0 (ACYCLIQUE + CORE OUT=0, 32 packages). 🔴 PIÈGE RÉVÉLÉ PAR LE DÉMÉNAGEMENT, à retenir : le kernel étant pur-Dart, le gate web-determinism y joue `dart test -p node` où dart:io n'existe pas — toute garde lisant les sources exige @TestOn('vm'). Ce piège N'EXISTAIT PAS tant que le chat vivait dans zcrud_core (package Flutter, hors périmètre du gate)

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-0r-relocalisation-kernel

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
