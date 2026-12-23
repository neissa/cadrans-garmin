"""Génère les images et les chiffres du cadran (demande numpy, Pillow, matplotlib pour la police DejaVu)."""
import os
import matplotlib
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "resources")
FONTS = os.path.join(matplotlib.get_data_path(), "fonts", "ttf")
S, Z = 208, 4  # taille de l'écran, suréchantillonnage
BLACK, RED, WHITE = (0, 0, 0), (255, 0, 0), (255, 255, 255)


def spline(points):
    """Catmull-Rom ; chaque point : x, y, demi-largeur."""
    p = np.array(points, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, 1, 60, endpoint=False)[:, None]
    return np.vstack([0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t**2 + (3 * b - a - 3 * c + d) * t**3)
                      for a, b, c, d in zip(p, p[1:], p[2:], p[3:])])


def body(img, points, belly):
    """Dos en aplat rouge, plaques du ventre en damier (rouge foncé) du côté belly : 1 ou -1."""
    c = spline(points)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(c[:, :2], axis=0).T))])
    tan = np.gradient(c[:, :2], axis=0)
    tan /= np.hypot(*tan.T)[:, None]
    k = np.arange(S)
    for y in range(S):
        dx, dy = k[:, None] - c[:, 0], y - c[:, 1]
        dist = np.hypot(dx, dy)
        i = dist.argmin(1)
        w, near = c[i, 2], dist[k, i]
        v = (tan[i, 0] * dy[i] - tan[i, 1] * dx[k, i]) / w * belly
        plate = (s[i] % 7 > 1.2) & ((k + y) % 2 == 0)
        lit = np.where(v > 0.3, plate & (v > 0.42), True) | ((v > 0.42) & (near > w - 1.1))
        img[y, near < w + 1.5] = False  # liseré noir quand la queue passe devant le corps
        img[y, near < w] = lit[near < w]


def build():
    img = np.zeros((S, S), bool)
    body(img, [(62, 31, 9), (48, 29, 10), (32, 34, 11), (25, 49, 11), (35, 68, 11), (53, 86, 11.5), (61, 105, 12), (50, 123, 12),
               (28, 130, 11.5), (-8, 122, 11)], -1)
    body(img, [(-6, 172, 11), (17, 162, 11), (39, 163, 11.5), (59, 174, 12), (75, 192, 12), (92, 216, 12)], 1)
    body(img, [(176, 204, 7), (170, 180, 7.5), (159, 158, 7.5), (142, 150, 7.5), (127, 160, 7.5), (126, 172, 7.5)], -1)
    body(img, [(126, 166, 7.5), (131, 180, 7.5), (147, 186, 7), (162, 177, 6), (171, 160, 4.2), (171, 145, 2.4), (166, 131, 0.4)], -1)
    out = Image.new("RGB", (S, S))
    out.paste(RED, mask=Image.fromarray((img * 255).astype("uint8")))

    big = Image.new("RGB", (S * Z, S * Z), (0, 0, 255))  # bleu : transparent
    d = ImageDraw.Draw(big)
    q = lambda pts: [(x * Z, y * Z) for x, y in pts]
    upper = [(48, 22), (57, 20), (68, 23), (76, 27), (83, 34), (88, 40), (87, 45), (83, 47), (76, 45), (68, 42), (63, 42),
             (62, 47), (65, 54), (71, 61), (73, 66), (67, 66), (59, 60), (52, 51), (48, 41), (44, 34)]
    d.line(q(upper + upper[:2]), fill=BLACK, width=3 * Z, joint="curve")
    d.polygon(q(upper), fill=RED)
    d.polygon(q([(67, 30), (74, 33), (73, 36), (68, 35)]), fill=BLACK)
    d.polygon(q([(69, 32), (72, 33.5), (71, 35)]), fill=WHITE)
    d.line(q([(64, 28), (70, 28), (77, 33)]), fill=BLACK, width=Z)
    d.polygon(q([(81, 38), (84, 39), (82, 41)]), fill=BLACK)
    d.polygon(q([(74, 44), (78, 45.5), (75, 54)]), fill=WHITE)
    d.polygon(q([(82, 46), (86, 45), (84, 53)]), fill=WHITE)
    for line in ([(66, 55), (72, 58), (79, 58), (85, 63)], [(79, 58), (87, 57)]):
        d.line(q(line), fill=RED, width=6, joint="curve")
    small = np.array(big.resize((S, S), Image.BOX)).astype(int)
    keep = small[..., 2] - small[..., 1] < 118
    a = np.array(out)
    a[keep] = (small[keep] > 118) * 255
    a[keep & (a[..., 1] != a[..., 2])] = BLACK
    return Image.fromarray(a)


def font():
    """Deux polices superposées : le contour (rouge) puis le chiffre (blanc), même encombrement."""
    f = ImageFont.truetype(f"{FONTS}/DejaVuSans-Bold.ttf", 300)
    h, b = 38, 2  # hauteur des chiffres, épaisseur du contour
    cells, x = [], 0
    for ch in "0123456789:":
        glyph = Image.new("L", (400, 400))
        ImageDraw.Draw(glyph).text((60, 20), ch, 255, font=f)
        l, t, r, bot = glyph.getbbox()
        top0, bot0 = 20 + f.getbbox("0")[1], 20 + f.getbbox("0")[3]
        w = 9 if ch == ":" else 18 if ch == "1" else 25
        cell_w = 13 if ch == ":" else 29
        fit = glyph.crop((l, top0, r, bot0)).resize((w, h), Image.LANCZOS).point(lambda p: 255 * (p > 127))
        cell = Image.new("L", (cell_w, h + 2 * b))
        cell.paste(fit, ((cell_w - w) // 2, b))
        cells.append((ch, x, cell))
        x += cell_w
    for name, grow in (("contour", True), ("chiffres", False)):
        sheet = Image.new("L", (x, h + 2 * b))
        lines = []
        for ch, cx, cell in cells:
            sheet.paste(cell.filter(ImageFilter.MaxFilter(2 * b + 1)) if grow else cell, (cx, 0))
            lines.append(f"char id={ord(ch)} x={cx} y=0 width={cell.width} height={cell.height} xoffset=0 yoffset=0 xadvance={cell.width} page=0 chnl=15")
        sheet.save(f"{OUT}/{name}.png")
        head = [f'info face="{name}" size={sheet.height} bold=1 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=0,0 outline=0',
                f"common lineHeight={sheet.height} base={sheet.height} scaleW={sheet.width} scaleH={sheet.height} pages=1 packed=0",
                f'page id=0 file="{name}.png"', f"chars count={len(lines)}"]
        with open(f"{OUT}/{name}.fnt", "w", newline="\n") as out:
            out.write("\n".join(head + lines) + "\n")


face = build()
face.save(f"{OUT}/fond.png")
face.crop((20, 14, 90, 84)).resize((35, 35), Image.LANCZOS).save(f"{OUT}/icon.png")
font()
