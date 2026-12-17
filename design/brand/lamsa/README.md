# Lamsa — brand kit

**Lamsa** (لمسة, « le toucher ») est l'identité de l'app salon & beauté.
Le symbole **La Caresse** est un **L** tracé d'un seul geste : la queue s'enroule
en une caresse. Le mot-symbole est composé en **Playfair Display SemiBold**.

## Couleurs
| Rôle | Valeur |
|---|---|
| Encre | `#151515` |
| Or Lamsa | `#B8934A` |
| Crème (fond clair) | `#FAF9F6` |
| Blanc | `#FFFFFF` |

Le symbole est **or** ; le mot-symbole est **encre** sur fond clair et **blanc**
sur fond sombre. Le noir et blanc fonctionne aussi (voir `variants/`).

## Fichiers
- `lamsa-symbol-gold.svg` / `-ink` / `-white` — symbole seul (or, encre, blanc).
- `lamsa-symbol-small-gold.svg` / `-ink` — **petite taille** (16–24 px) : le
  curl est remplacé par un point, sinon il se referme.
- `lamsa-wordmark-ink.svg` / `-white` / `-gold` — mot-symbole **en paths**
  (Playfair Display SemiBold, interlettrage −0,024 em).
- `lockup-horizontal.svg` / `-white`, `lockup-stacked.svg` / `-white`.
- `lamsa-icon.svg` (fond encre, symbole or) et `lamsa-icon-maskable.svg`.
- `lamsa-android-foreground.svg` — avant-plan adaptatif Android (calque 108 dp).
- `lamsa-favicon.svg` — petite taille or sur encre.

Les PNG livrés dans `assets/brand/` et les icônes Android/iOS/web de l'app sont
générés depuis ces sources.

## Règles d'usage
- **Espace de respiration** : 1/4 de la hauteur du symbole sur les quatre côtés.
- **Tailles minimales** : symbole 24 px ; petite taille 16 px ; lockup
  horizontal 140 px de large.
- Ne pas déformer, incliner, ajouter d'ombre ou de dégradé, ni changer la
  couleur du curl séparément.
- Sur fond photographique, utiliser la version blanche ou poser le symbole sur
  une tuile encre.
- Le symbole est un SVG **en trait** : pour l'impression, vectoriser le trait en
  contour (`Path > Stroke to Path`) ou utiliser les PNG 1024 px.

## Intégration app
- `AppLogo` : symbole `assets/brand/lamsa-symbol-colour-138.png` + mot-symbole
  Playfair en texte.
- Icônes : `android/app/src/main/res/mipmap-*`, `ios/.../AppIcon.appiconset`,
  `web/icons/` et `web/favicon.*`.
- Tests : audit SVG 99/100 ; test 16/32/48 px et fonds clair/sombre dans
  `preview.png` ; planche de directions dans `concepts.png`.

Police : Playfair Display, SIL Open Font License — les paths du mot-symbole
sont fournis, aucune police n'est embarquée dans le logo.
