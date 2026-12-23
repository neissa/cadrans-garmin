"""Génère resources/serpent.png, chiffres.png, chiffres.fnt et icon.png (demande numpy, Pillow, matplotlib pour la police STIX)."""
import os
import matplotlib
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "resources")
S, Z = 208, 4  # taille de l'écran, suréchantillonnage
RED, WHITE = (255, 0, 0), (255, 255, 255)


def spline(points):
    """Catmull-Rom ; chaque point : x, y, demi-largeur."""
    p = np.array(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, 1, 60, endpoint=False)[:, None]
    return np.vstack([0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3)
                      for a, b, c, d in zip(p, p[1:], p[2:], p[3:])])


def body(img, points, belly):
    """Écailles en losange sur le dos, plaques pleines sur le ventre (côté belly : 1 ou -1)."""
    c = spline(points)
    step = np.hypot(*np.diff(c[:, :2], axis=0).T)
    s = np.concatenate([[0], np.cumsum(step)])
    tan = np.gradient(c[:, :2], axis=0)
    tan /= np.hypot(*tan.T)[:, None]
    g = (np.arange(S * Z) + 0.5) / Z
    for row, y in enumerate(g):
        dx, dy = g[:, None] - c[:, 0], y - c[:, 1]
        dist = np.hypot(dx, dy)
        i = dist.argmin(1)
        k = np.arange(len(g))
        w = c[i, 2]
        inside = dist[k, i] < w
        v = (tan[i, 0] * dy[i] - tan[i, 1] * dx[k, i]) / w * belly
        u = s[i] / 8
        a = np.arcsin(np.clip(v, -1, 1)) * w / 11  # les écailles se resserrent vers le bord
        dorsal = np.minimum((u + a) % 1, (u - a) % 1) < 0.2
        plate = (u * 0.95 + 0.9 * (v - 0.3) ** 2) % 1 > 0.2
        lit = np.where(v > 0.3, plate, dorsal) | (abs(v) > 1 - 1.1 / w)
        lit &= ~((v > 0.18) & (v <= 0.3))
        img[row, inside] = lit[inside]


def build():
    img = np.zeros((S * Z, S * Z), bool)
    # corps du bas : entre à gauche, passe sous l'heure, remonte à droite et finit en pointe
    body(img, [(-12, 124, 11), (14, 146, 12), (42, 172, 13), (78, 191, 13), (116, 193, 12), (150, 181, 10.5), (176, 158, 8.5),
               (192, 130, 6.5), (197, 100, 5), (190, 74, 3.6), (176, 60, 2.4), (164, 60, 1.2), (158, 66, 0.4)], -1)
    # cou : entre à gauche et rejoint le bas du capuchon
    body(img, [(-12, 73, 9), (14, 78, 9), (44, 78, 9), (64, 73, 9.5), (75, 58, 10)], -1)
    small = np.array(Image.fromarray((img * 255).astype("uint8")).resize((S, S), Image.BOX)) > 118
    out = Image.new("RGB", (S, S))
    out.paste(RED, mask=Image.fromarray((small * 255).astype("uint8")))
    big = out.resize((S * Z, S * Z), Image.NEAREST)
    d = ImageDraw.Draw(big)
    X = 73  # axe du capuchon
    q = lambda pts: [((X + x) * Z, y * Z) for x, y in pts]
    black = (0, 0, 0)
    # capuchon de 3/4 : côté gauche large, côté droit fuyant ; écailles en losange, plaques sous la gorge
    hood = [(-2, 3), (11, 3), (21, 7), (28, 14), (31, 23), (28, 32), (22, 46), (16, 57), (11, 66), (6, 70), (0, 70),
            (-7, 67), (-15, 60), (-24, 51), (-30, 41), (-32, 30), (-29, 19), (-21, 10), (-12, 5)]
    d.polygon(q(hood), fill=RED)
    mask = Image.new("L", big.size)
    ImageDraw.Draw(mask).polygon(q([(x * 0.94, 37 + (y - 37) * 0.94) for x, y in hood]), fill=255)
    x, y = np.meshgrid((np.arange(S * Z) + 0.5) / Z - X, (np.arange(S * Z) + 0.5) / Z)
    net = np.minimum((x / 9 + y / 9) % 1, (y / 9 - x / 9) % 1) < 0.17
    mid = abs(x - 8 + (y - 50) * 0.12)  # distance à l'axe de la gorge, décalé vers la droite
    scales = np.where(mid < 9, ((y - (x - 8) ** 2 / 25) / 5) % 1 > 0.3, net & (mid > 10.5))
    big.paste(Image.fromarray((scales[..., None] * np.array(RED)).astype("uint8")), mask=mask)
    # tête tournée vers la droite, avec un liseré noir pour la détacher du capuchon
    head = [(-6, 10), (3, 8), (12, 11), (19, 17), (25, 24), (31, 30), (33, 35), (30, 39), (24, 40), (23, 53), (19, 58), (11, 56),
            (2, 49), (-6, 41), (-12, 33), (-14, 24), (-12, 15)]
    d.line(q(head + head[:2]), fill=black, width=4 * Z, joint="curve")
    d.polygon(q(head), fill=RED)
    # gueule ouverte, crochets, langue
    d.polygon(q([(-2, 36), (8, 36), (18, 39), (25, 40), (31, 39), (31, 46), (23, 51), (19, 53), (11, 50), (4, 44)]), fill=black)
    d.polygon(q([(15, 38), (20, 39), (16, 50)]), fill=WHITE)
    d.polygon(q([(25, 40), (29, 39), (26, 48)]), fill=WHITE)
    for color, width in ((black, 5 * Z), (RED, 6)):
        d.line(q([(10, 47), (20, 52), (31, 50), (38, 53), (43, 52)]), fill=color, width=width, joint="curve")
        d.line(q([(38, 53), (42, 57)]), fill=color, width=width)
    # yeux obliques sous l'arcade, celui du fond presque caché ; arête du museau, narine, joue
    d.polygon(q([(-1, 18), (12, 24), (12, 29), (4, 29), (-1, 25)]), fill=black)
    d.polygon(q([(1, 21.5), (10, 26), (5, 27.5), (1, 25)]), fill=WHITE)
    d.polygon(q([(19, 23), (24, 20), (26, 25), (21, 27)]), fill=black)
    d.polygon(q([(20.5, 24.5), (23.5, 22.5), (24, 25)]), fill=WHITE)
    d.polygon(q([(24, 32), (27, 32), (26, 34)]), fill=black)
    d.line(q([(6, 9), (12, 17), (16, 25)]), fill=black, width=Z)
    d.line(q([(-7, 30), (-3, 33), (6, 33)]), fill=black, width=Z)
    a = np.array(big.resize((S, S), Image.BOX)).astype(int)
    r, g = a[..., 0] > 118, a[..., 1] > 118
    out = np.zeros((S, S, 3), "uint8")
    out[r] = RED
    out[r & g] = WHITE
    return Image.fromarray(out)


def font(size=66):
    f = ImageFont.truetype(os.path.join(matplotlib.get_data_path(), "fonts", "ttf", "STIXGeneral.ttf"), size)
    chars = "0123456789:"
    top, bottom = f.getbbox("0123456789")[1::2]
    cells = [(ch, round(f.getlength(ch))) for ch in chars]
    sheet = Image.new("L", (sum(w for _, w in cells), bottom - top))
    d = ImageDraw.Draw(sheet)
    d.fontmode = "1"
    h, x, lines = bottom - top, 0, []
    for ch, w in cells:
        d.text((x, -top), ch, 255, font=f)
        lines.append(f"char id={ord(ch)} x={x} y=0 width={w} height={h} xoffset=0 yoffset=0 xadvance={w} page=0 chnl=15")
        x += w
    sheet.save(f"{OUT}/chiffres.png")
    head = [f'info face="STIX" size={h} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0 outline=0',
            f"common lineHeight={h} base={h} scaleW={sheet.width} scaleH={h} pages=1 packed=0",
            'page id=0 file="chiffres.png"', f"chars count={len(chars)}"]
    open(f"{OUT}/chiffres.fnt", "w", newline="\n").write("\n".join(head + lines) + "\n")
    print("chiffres", sheet.size, cells)


snake = build()
snake.save(f"{OUT}/serpent.png")
snake.crop((40, 1, 110, 71)).resize((35, 35), Image.LANCZOS).save(f"{OUT}/icon.png")
font()
