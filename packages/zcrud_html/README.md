# zcrud_html

Champ HTML riche pour zcrud — édition visuelle et lecture natives, sans moteur
web, format persisté en `String` HTML.

## Aperçu {#apercu}

`zcrud_html` est la voie **HTML** du texte riche de zcrud, exclusive de celle de
`zcrud_markdown`. L'éditeur est natif (`flutter_quill`) : il fonctionne sur
toutes les plateformes, bureau compris, et aucun script ne s'exécute.

Sa règle : **ne jamais perdre de HTML existant**.

- Ce que l'éditeur sait présenter (gras, couleurs, tailles, listes, titres,
  alignements, liens…) se modifie comme du texte ; les classes, identifiants,
  styles et balises inconnus restent attachés au texte et ressortent.
- Un tableau s'affiche et se modifie cellule par cellule ; ses classes, styles
  et fusions restent ceux d'origine.
- Une image, une vidéo ou tout autre élément est conservé tel quel et se modifie
  par son code HTML.
- Un contenu non modifié n'est jamais réécrit ; dans un contenu modifié, seuls
  les blocs touchés le sont.

Ce paquet fournit :

- `registerZHtmlFields` — l'enrôlement des `kind` `html`/`inlineHtml` dans un
  `ZWidgetRegistry` injecté ;
- `ZHtmlView` — le rendu de lecture.

**Utilisez ce paquet** quand la valeur persistée doit rester du HTML, notamment
s'il existe déjà des contenus. **Préférez `zcrud_markdown`** si le format est
libre, ou pour les formules mathématiques, affichées ici comme du texte.

## Installation {#installation}

Ce paquet est distribué en dépendance git privée depuis le monorepo zcrud —
voir [Consommation privée des packages zcrud](../../docs/private-git-consumption.md)
pour l'épinglage par tag et la déclaration `dependency_overrides` requise par
les arêtes inter-`zcrud_*`.

Déclarez aussi les copies corrigées de `flutter_quill`, `flutter_colorpicker`
([overrides des copies tierces](../../docs/private-git-consumption.md#copies-tierces)) : sans elles, `pub get` échoue.

## Démarrage rapide {#demarrage-rapide}

```dart
import 'package:zcrud_core/zcrud_core.dart';
import 'package:zcrud_html/zcrud_html.dart';

/// Enregistre les `kind` `html` (mode bloc) et `inlineHtml` (mode inline)
/// dans le registre de widgets du cœur, une fois au bootstrap de l'app.
void bootstrap(ZWidgetRegistry registry) {
  registerZHtmlFields(registry);
}
```

Une fois enregistré, un `ZFieldSpec` de `kind: 'html'` (ou `'inlineHtml'`) est
rendu automatiquement par l'éditeur, ou par `ZHtmlView` en
lecture, au travers du dispatcher de champs du cœur — aucun câblage widget par
widget n'est nécessaire.

## Concepts clés {#concepts-cles}

- **Exclusivité avec `zcrud_markdown`** — les `kind` `html`/`inlineHtml` sont
  **mutuellement exclusifs** entre les deux paquets : une application choisit
  une seule voie au bootstrap. La collision est détectée par le contrat cœur
  `ZWidgetRegistry.register` (`throw`), jamais par une dépendance directe
  entre les deux paquets — interdite par l'invariant [AD-1](../../docs/site/concepts/invariants.md#ad-1).
- **Garde à l'ouverture** — chaque bloc est régénéré puis comparé à l'original
  dès la lecture. S'il diffère en quoi que ce soit, il devient un fragment
  conservé intact.
- **Contrôleurs stables et écriture différée (invariant [AD-2](../../docs/site/concepts/invariants.md#ad-2))** —
  les contrôleurs sont créés une fois ; la saisie est remontée après un court
  délai, à la perte du focus et à la destruction du champ.
- **Dépendances confinées (invariant [AD-1](../../docs/site/concepts/invariants.md#ad-1))** —
  aucun type de `flutter_quill` ni de `html` n'apparaît dans l'API publique.
- **Libellés** — chaque texte se remplace en déclarant sa clé `z.html.*` dans les
  libellés du `ZcrudScope` ; le français et l'anglais sont fournis.

## API principale {#api-principale}

| Type | Rôle |
|---|---|
| `ZHtmlView` | Rendu de lecture HTML natif, défensif sur un contenu malformé. |
| `registerZHtmlFields` | Enregistre les `kind` `html`/`inlineHtml` dans un `ZWidgetRegistry`. |

## Cas limites et invariants {#cas-limites}

- **Décodage défensif (invariant [AD-10](../../docs/site/concepts/invariants.md#ad-10))** —
  un contenu initial non-`String`/`null` rend un éditeur vide ; un HTML
  malformé se rend en best-effort, jamais un `throw`.
- **Re-sync guardée hors focus** — une valeur externe n'est réinjectée dans
  l'éditeur que si le champ n'a pas le focus, pour ne jamais écraser une
  saisie en cours.
- **Écriture** — les mises en forme s'écrivent en balises simples (`<b>`, `<i>`,
  `<u>`, `<span style>`) ; un bloc modifié est réécrit ainsi, `<strong>` y
  devient `<b>`.
- **Lecture** — vidéos, `iframe` et SVG sont remplacés par une mention, les liens
  ne sont pas activables, une cellule fusionnée en hauteur s'affiche sur sa
  première ligne.
- **Sécurité** — rien ne s'exécute à l'affichage, et le HTML écrit est toujours
  échappé. Le paquet **conserve** en revanche un script déjà présent dans la
  valeur : une application qui publie ce HTML sur le web doit l'assainir.
- **Collage** — le HTML d'une autre application garde ses tableaux, sans scripts
  ni gestionnaires d'événements.
- **`flutter_html`** — une application qui l'utilise par ailleurs en 3.0.0 doit
  borner `html` sous 0.15.7, contre laquelle il ne compile plus.

## Voir aussi {#voir-aussi}

- Fiche paquet : [`docs/site/paquets/zcrud_html.md`](../../docs/site/paquets/zcrud_html.md)
- [Invariants d'architecture](../../docs/site/concepts/invariants.md) — définitions canoniques AD-1 à AD-16.
- `zcrud_markdown` — voie Delta/Markdown alternative, exclusive de ce paquet.
- `zcrud_core` — `ZWidgetRegistry`, `ZFieldSpec`, dispatcher de champs.

## Licence {#licence}

MIT — voir la racine du dépôt.
