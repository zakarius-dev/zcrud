---
ticket: 10
status: "done"
type: "feature"
v6_key: "chat-10-saisie-assistee"
v6_status: "done"
---

# Saisie assistee

Aucun dossier individuel v6. État repris du sprint archivé.

## Décision de suivi

 [M][∥] dictée + OCR AVEC RELECTURE OBLIGATOIRE avant envoi — capacité exclusive à lex, jugée générique. La relecture n'est pas un détail : c'est ce qui rend une transcription imparfaite acceptable ✅ LIVRÉ 2026-08-01 (v0.31.0). kernel 365 (+22), zcrud_chat 214 (+29), analyze 0 issue, -p node 291, aucune dépendance ajoutée. 🔴 L'ENVOI DIRECT EST INEXPRIMABLE PAR LE TYPE, pas par discipline : chez lex, DictationResult.text est un String PUBLIC et la relecture tient à la rigueur de l'appelant ; ici ZUnreviewedText._raw est PRIVÉ, AUCUN membre public ne rend une String, toString() n'expose que la LONGUEUR (fuite debugPrint fermée), et l'unique sortie est depositInto(sink) => void. Vérifié par l'orchestrateur. De plus acceptInto échoue en Left si RIEN N'OBSERVE le tampon : le raccourci 'dicter puis insérer sans rien montrer' ne réussit pas en silence. Le texte inséré est la valeur COURANTE du tampon, pas la sortie du moteur (l'utilisateur corrige 'article dis' -> le composer reçoit 'article 10'). LIGNE DE PARTAGE : les moteurs, la table locale et surtout le NORMALISATEUR DE NOMBRES ('huit cent cinq' -> 0805 avec padding SH — du douanier pur) restent chez l'hôte via une couture. 🟢 4 gardes retendues, dont un grep de moteurs écrit en SOUS-CHAÎNE qui accusait ZChatAttachmentSource.camera (faux positif) => ancré sur 'package:<nom>' avec témoin ET contre-témoin ; et une dérogation toString DOUBLÉE d'une garde comportementale (une dérogation sans garde jumelle est un trou). ⚠️ isObserved n'est PAS une preuve qu'un humain a lu — c'est un proxy assumé ; aucune API ne peut prouver mieux

Source — _bmad-output/initiative-zcrud/archive-v6/sprint-status.yaml · chat-10-saisie-assistee

Exigences locales — R1.

## Rapports de revue

- [code-review-epic-chat-a11y-l10n](../../../revues/code-review-epic-chat-a11y-l10n.md)
- [code-review-epic-chat-adversariale](../../../revues/code-review-epic-chat-adversariale.md)
- [code-review-epic-chat-conformite-ad](../../../revues/code-review-epic-chat-conformite-ad.md)
- [code-review-epic-chat-tests-porteurs](../../../revues/code-review-epic-chat-tests-porteurs.md)
