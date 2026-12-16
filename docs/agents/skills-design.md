# Skills de design installés

Installés le 2026-12-16, repris de lex_douane (`.claude/skills/`, voir son `docs/agents/skills-design.md`) pour auditer et polir les widgets de zcrud. Chaque skill est copié dans `.claude/skills/<nom>/`, à l'identique de la copie de lex. Aucun hook, aucun plugin, aucune dépendance npm ni aucun binaire ne sont installés.

## Priorité

**`CLAUDE.md` et l'architecture (AD-1 à AD-16) priment sur ces skills.** Ils ont été écrits pour des applications, pas pour une bibliothèque de paquets réutilisables. Plusieurs de leurs règles et exemples contredisent les invariants de zcrud et ne s'appliquent donc pas ici :

| Règle ou exemple du skill | Ce qui s'applique à zcrud |
|---|---|
| Vues qui observent un `Notifier`, `ref.read`, `AsyncValue.when`, invalidation de provider (`widget-composition`, `ui-states-and-feedback`) | Aucun gestionnaire d'état dans `zcrud_core` (AD-2) : `ChangeNotifier` / `ValueListenable`, un champ n'écoute que sa tranche ; un état de vue en type scellé plutôt que `AsyncValue`. Le code propre à Riverpod, GetX ou provider ne vit que dans son paquet de binding. |
| `setState` dans les exemples (`adaptive-layout`, `accessibility-as-code`) | Jamais de `setState` à l'échelle d'un formulaire (SM-1). |
| Valeurs brutes confinées à `lib/theme/**`, `ColorScheme` écrit à la main, polices embarquées (`design-system-structure`) | Un paquet zcrud ne possède pas le thème de l'application : couleurs et styles viennent de `ZcrudScope` / `ThemeExtension`, avec repli `Theme.of(context)` (FR-26). Seule exception : les fichiers de référence audités (patron `ZStudyCardReference`). |
| Gabarit ARB `app_en.arb`, `AppLocalizations` (`i18n-rtl-l10n`) | Libellés par `ZcrudLocalizations` / `ZcrudLabels`, surchargeables par l'hôte. Les règles RTL (variantes directionnelles, isolation des identifiants) s'appliquent telles quelles (AD-13). |
| Cibles tactiles de 44 px (`accessibility-as-code`) | Au moins **48 dp** (AD-13). |
| Composants Jetpack Compose et web (`material-3`) | Partie Flutter seulement. |
| Exemples CSS et web (`interface-design`) | Principes de hiérarchie, densité et états pour les écrans CRUD (`ZCrudScreen`, listes, formulaires). |
| Passe sur build de release et appareil physique, étapes destructives (`design-review-workflow`) | La matrice de captures (clair et sombre, LTR et RTL, plus grand facteur de texte, Reduce Motion) se fait sur l'application `example/` ; les étapes destructives sur appareil ne s'appliquent pas à une bibliothèque. |

Utiliser ces skills pour **auditer, critiquer et proposer**. Toute modification de code d'une épopée suit `build-epic` ; un correctif hors épopée suit les vérifications de `CLAUDE.md`.

## Inventaire et provenance

| Skill | Source et commit (relevés par lex_douane) | Licence | Usage dans zcrud |
|---|---|---|---|
| `accessibility-as-code`, `adaptive-layout`, `design-review-workflow`, `design-system-structure`, `i18n-rtl-l10n`, `motion-and-haptics`, `ui-states-and-feedback`, `widget-composition` | `zakariaf/Flutter-Skills` @ `e073e5ea10c963d2c52ab1e423bd314c28a56154` | MIT (`LICENSE` dans chaque dossier) | Sémantique et cibles tactiles, RTL, mise en page adaptative (`zcrud_responsive`), états vide, chargement et erreur des listes et formulaires, composition des widgets (SM-1), structure du thème (`zcrud_themes`), Reduce Motion, revue en clair et sombre, en LTR et RTL |
| `material-3` | `hamen/material-3-skill` @ `14385f2bf3804d8779f8b4db2604211f1e70b4c1` | MIT (`LICENSE`) | Rôles de couleur, typographie, formes et composants M3 des widgets `Z*` |
| `interface-design` | `Dammyjay93/interface-design` @ `2f9be3206855bcb2d1d0af262c8bae25cba6658d` | MIT (`LICENSE`) | Hiérarchie visuelle et densité des écrans CRUD d'administration |

## Écartés

- **`impeccable`** : son `SKILL.md` demande de lancer `scripts/impeccable context` à chaque session, ce qui télécharge et exécute un binaire depuis GitHub ; son détecteur vise aussi les fichiers web, pas le Dart. À installer seulement sur décision du product owner.
- **`apple-design`** : aucune licence publiée, et il reproduit le texte des Human Interface Guidelines d'Apple.
- **`ui-craft`, `ui-craft-dense-dashboard`** : orientés web (CSS, CLI d'installation), retenus par lex pour sa console Next.js.
- Les skills de marketing, de marque, de vidéo et d'audio de lex.

## Points d'attention

- **Scripts de Flutter-Skills** (`scripts/*.sh` de `adaptive-layout`, `design-system-structure`, `i18n-rtl-l10n`, `widget-composition`) : ils ne font que des `grep`, ne s'exécutent jamais à l'installation et ne sont pas des gates de zcrud. Ils supposent l'arborescence d'une application (`lib/theme/`, ARB) : les lancer sur un paquet zcrud produit de faux positifs. Les gardes de source de zcrud (couleurs, RTL, octets de contrôle) restent la référence.
- **Fichiers `.dart` d'exemple** : ils sont hors des paquets, donc hors de `melos run analyze`. Ce ne sont pas des modèles à copier (voir Priorité).

## Mettre à jour un skill

Recloner le dépôt source dans un dossier vide du scratchpad, sans rien exécuter. Relire le diff des fichiers copiés en cherchant toute nouvelle instruction d'exécution, de réseau ou de hook. Remplacer le dossier, puis mettre à jour le commit dans le tableau ci-dessus.
