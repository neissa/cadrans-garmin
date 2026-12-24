"""Génère resources/lune.png : face visible de la Lune en gris, teintée par le cadran (demande numpy et Pillow)."""
import os
import numpy as np
from PIL import Image

SIZE, Z = 46, 16  # diamètre à l'écran, suréchantillonnage
N = SIZE * Z
y, x = np.mgrid[1:-1:N * 1j, -1:1:N * 1j]
x = x.copy()
r = np.hypot(x, y)
rng = np.random.default_rng(3)


def place(lon, lat):
    """Longitude et latitude lunaires (est et nord positifs) -> position sur le disque."""
    lon, lat = np.radians(lon), np.radians(lat)
    return np.cos(lat) * np.sin(lon), np.sin(lat)


def spot(lon, lat, w, h, soft=0.5):
    """Tache elliptique à bord doux et légèrement irrégulier, de 0 à 1."""
    cx, cy = place(lon, lat)
    a = np.arctan2(y - cy, x - cx)
    d = np.hypot((x - cx) / w, (y - cy) / h) + 0.13 * np.sin(3 * a + lon) + 0.09 * np.sin(5 * a + lat)
    return np.clip((1 + soft - d) / (2 * soft), 0, 1)


light = np.full((N, N), 0.86)
# mers : longitude, latitude, demi-largeur, demi-hauteur, profondeur
for lon, lat, w, h, depth in [(-17, 34, .32, .28, .42), (18, 27, .18, .17, .46), (31, 8, .24, .19, .48), (59, 17, .075, .115, .5),
                              (51, -6, .13, .2, .42), (35, -15, .1, .1, .4), (-17, -20, .2, .16, .38), (-39, -24, .11, .11, .44),
                              (-56, 20, .2, .38, .4), (-42, 0, .22, .2, .36), (2, 57, .42, .045, .3), (4, 13, .08, .07, .3), (26, 18, .12, .1, .4), (42, 0, .12, .12, .4), (-34, 14, .2, .12, .28), (-30, -14, .16, .1, .3),
                              (-23, -9, .14, .1, .34), (-68, -5, .03, .06, .4), (-9, 51, .04, .025, .35)]:
    light = np.minimum(light, 0.86 - depth * spot(lon, lat, w, h))
# cratères clairs et leurs traînées
for lon, lat, size, reach in [(-11, -43, .045, .75), (-20, 10, .04, .24), (-38, 8, .025, .16), (-47, 24, .03, .1), (61, -9, .025, .14), (16, -70, .02, .1)]:
    cx, cy = place(lon, lat)
    d, a = np.hypot(x - cx, y - cy), np.arctan2(y - cy, x - cx)
    rays = np.clip(np.cos(a * 5 + lon) * np.cos(a * 8 + 1), 0, 1) ** 1.5 * np.clip(1 - d / reach, 0, 1)
    light += 0.32 * rays + 0.4 * np.clip(1 - d / size, 0, 1)
# petits cratères des hauts plateaux, surtout au sud : creux sombre, bord éclairé
for _ in range(170):
    cx, cy, s = rng.uniform(-.9, .9), rng.uniform(-.95, .25), rng.uniform(.03, .075)
    d = np.hypot(x - cx, y - cy) / s
    rough = np.clip((light - 0.55) * 3, 0, 1)
    light += rough * (0.2 * np.exp(-((d - 1) * 3) ** 2) - 0.3 * np.clip(1 - d, 0, 1))
light *= 0.62 + 0.38 * np.sqrt(np.clip(1 - r**2, 0, 1)) ** 0.7  # bord assombri : donne le volume
grey = (np.clip(light * 1.06, 0, 1) * 255).astype("uint8")
alpha = ((r <= 0.985) * 255).astype("uint8")
small = lambda a: Image.fromarray(a).resize((SIZE, SIZE), Image.LANCZOS)
g = small(grey)
out = os.path.join(os.path.dirname(os.path.abspath(__file__)), "resources", "lune.png")
Image.merge("RGBA", (g, g, g, Image.fromarray(alpha).resize((SIZE, SIZE), Image.BOX))).save(out)
