# Cadrans Garmin

Cadrans Connect IQ pour la fēnix 8 47 mm AMOLED, l'Instinct 2 (45 mm) et la Forerunner 55. Tous compilent avec le SDK 9.3.1.

| Aperçu | Dossier | Cadran |
|---|---|---|
| <img src="docs/24h.png" width="220" alt="Une seule aiguille, un tour par 24 h"> | `fenix8-24h` | Une seule aiguille, un tour par 24 h |
| <img src="docs/enfant.png" width="220" alt="Horloge pour apprendre l'heure"> | `fenix8-enfant` | Horloge pour apprendre l'heure |
| <img src="docs/terminal.png" width="220" alt="Terminal rétro"> | `fenix8-terminal` | Terminal rétro |
| <img src="docs/lune.png" width="220" alt="Phase de lune et grand quantième"> | `fenix8-lune` | Phase de lune et grand quantième |
| <img src="docs/instinct2-tesla.png" width="220" alt="Tesla pour Instinct 2"> | `instinct2-tesla` | Tesla, pour Instinct 2 (non affilié à Tesla) |
| <img src="docs/fr55-serpent.png" width="220" alt="Cobra rouge pour Forerunner 55"> | `fr55-serpent` | Cobra rouge, pour Forerunner 55 (images générées par `serpent.py`) |
| <img src="docs/fr55-lakestone.png" width="220" alt="Serpent rouge à grande heure pour Forerunner 55"> | `fr55-lakestone` | Serpent rouge à grande heure, avec jauges de pas et de batterie, pour Forerunner 55 (images générées par `images.py`) |

### Terminal rétro

- Phase de la lune et couverture nuageuse de la nuit (en journée : prévision une heure après le coucher du soleil ; du coucher au lever : prévision dans une heure), météo du jour, date, fréquence cardiaque, coucher du soleil, pas et batterie.
- Cinq images : une par minute, ou une seule en permanence. La date du prochain vol Starship s'affiche sous la fusée ; le jour J, elle laisse place à l'heure prévue (heure de Paris).
- Compte à rebours réglable dans Garmin Connect (paramètres du cadran : nom de 8 lettres et date JJ/MM/AAAA), affiché sous la batterie.
- Appui long en haut, sur la ligne de la lune : nuages heure par heure pour la nuit, sur un cadran de 24 h avec minuit en haut (segment lumineux = ciel couvert ; se ferme après 20 s ou par un nouvel appui long).
- Appui long sur le Starship : il décolle, puis le booster et le vaisseau reviennent se poser cinq secondes plus tard (au réveil suivant si l'écran s'est mis en veille).
- Appui long sur l'heure : anneau de couleurs. Puis appui long sur une couleur pour la choisir, au centre pour changer d'image, sur le texte du haut pour l'affichage en veille (grande heure ou cadran complet).

Les captures viennent du simulateur, avec des valeurs d'exemple.

## Compiler

Installer Java, le SDK Connect IQ (avec les appareils « fēnix 8 47mm », « Instinct 2 » et « Forerunner 55 ») et l'extension VS Code **Monkey C**, puis ouvrir **un dossier de cadran** (pas la racine) et appuyer sur F5.
