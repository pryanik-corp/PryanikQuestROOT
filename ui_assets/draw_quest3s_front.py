# -*- coding: utf-8 -*-
"""Рисует стилизованную переднюю часть Meta Quest 3S (quest3s_front.png).

Запуск:  python draw_quest3s_front.py
Требуется Pillow. Результат кладётся рядом со скриптом: quest3s_front.png (520x430, RGBA).
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 3                      # суперсэмплинг
W, H = 520, 430            # итоговый размер
CW, CH = W * S, H * S

# геометрия лицевой панели (в единицах итогового изображения)
FX0, FY0, FX1, FY1 = 42, 64, 478, 346
FR = 92                    # радиус скругления
CX, CY = 260, 205          # центр панели


def sc(v):
    return int(round(v * S))


def v_gradient(w, h, top, bottom):
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(1, h - 1)
        r = int(round(top[0] + (bottom[0] - top[0]) * t))
        g = int(round(top[1] + (bottom[1] - top[1]) * t))
        b = int(round(top[2] + (bottom[2] - top[2]) * t))
        for x in range(w):
            px[x, y] = (r, g, b)
    return img


def radial_alpha(size, cx, cy, rx, ry, peak):
    """Круглый/эллиптический градиент прозрачности (L)."""
    w, h = size
    img = Image.new("L", (w, h), 0)
    px = img.load()
    for y in range(h):
        dy = (y - cy) / max(1e-6, ry)
        for x in range(w):
            dx = (x - cx) / max(1e-6, rx)
            d = (dx * dx + dy * dy) ** 0.5
            if d < 1.0:
                v = int(peak * (1.0 - d) ** 2)
                if v > 0:
                    px[x, y] = v
    return img


def paste_layer(base, layer, mask, xy):
    tmp = Image.new("RGBA", base.size, (0, 0, 0, 0))
    tmp.paste(layer, xy)
    a = Image.new("L", base.size, 0)
    a.paste(mask, xy)
    base.paste(tmp, (0, 0), Image.composite(a, Image.new("L", base.size, 0), tmp.getchannel("A")) if False else a)


def rounded_mask(w, h, r, ss=S):
    m = Image.new("L", (w * ss, h * ss), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle([0, 0, w * ss - 1, h * ss - 1], radius=r * ss, fill=255)
    return m.resize((w, h), Image.LANCZOS)


def draw_lens(base, cx, cy, r):
    """Камера/линза: тёмное кольцо + стекло с бликом."""
    d = ImageDraw.Draw(base, "RGBA")
    # мягкая тень вокруг
    sh = Image.new("RGBA", base.size, (0, 0, 0, 0))
    ds = ImageDraw.Draw(sh)
    ds.ellipse([sc(cx - r - 6), sc(cy - r - 6), sc(cx + r + 6), sc(cy + r + 6)], fill=(5, 8, 14, 90))
    sh = sh.filter(ImageFilter.GaussianBlur(sc(5)))
    base.alpha_composite(sh)
    # тёмный опорный обод
    d.ellipse([sc(cx - r - 3), sc(cy - r - 3), sc(cx + r + 3), sc(cy + r + 3)], fill=(17, 19, 25, 255))
    # стекло: радиальный градиент
    rr = sc(r)
    glass = Image.new("RGBA", (rr * 2, rr * 2), (0, 0, 0, 0))
    gpx = glass.load()
    for y in range(rr * 2):
        for x in range(rr * 2):
            dx = (x - rr) / rr
            dy = (y - rr) / rr
            dist = (dx * dx + dy * dy) ** 0.5
            if dist <= 1.0:
                if dist < 0.18:
                    c = (46, 70, 96)
                elif dist < 0.55:
                    t = (dist - 0.18) / 0.37
                    c = (int(46 + (17 - 46) * t), int(70 + (27 - 70) * t), int(96 + (42 - 96) * t))
                else:
                    t = (dist - 0.55) / 0.45
                    c = (int(17 + (3 - 17) * t), int(27 + (5 - 27) * t), int(42 + (9 - 42) * t))
                gpx[x, y] = (c[0], c[1], c[2], 255)
    base.alpha_composite(glass, (sc(cx) - rr, sc(cy) - rr))
    # фиолетово-синий отблеск покрытия
    d.arc([sc(cx - r + 2), sc(cy - r + 2), sc(cx + r - 2), sc(cy + r - 2)], 200, 320,
          fill=(130, 140, 230, 70), width=sc(1.6))
    # блик сверху-слева
    hx = cx - r * 0.30
    hy = cy - r * 0.34
    d.ellipse([sc(hx - r * 0.30), sc(hy - r * 0.17), sc(hx + r * 0.30), sc(hy + r * 0.17)],
              fill=(255, 255, 255, 120))
    # тонкое светлое кольцо
    d.ellipse([sc(cx - r), sc(cy - r), sc(cx + r), sc(cy + r)], outline=(70, 92, 120, 110), width=sc(1))


def build():
    base = Image.new("RGBA", (CW, CH), (0, 0, 0, 0))
    dr = ImageDraw.Draw(base, "RGBA")

    # 1. мягкая тень под шлемом (в исходных пикселях, с блюром)
    sh = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    dsh = ImageDraw.Draw(sh)
    dsh.rounded_rectangle([FX0 + 10, FY0 + 34, FX1 + 10, FY1 + 48], radius=FR + 6, fill=(2, 6, 14, 150))
    sh = sh.filter(ImageFilter.GaussianBlur(16))
    base.alpha_composite(sh.resize((CW, CH), Image.BICUBIC))

    # 2. тёмный ободок-кромка (виден снизу и по бокам)
    dr.rounded_rectangle([sc(FX0 - 8), sc(FY0 - 6), sc(FX1 + 8), sc(FY1 + 14)],
                         radius=sc(FR + 6), fill=(20, 22, 30, 255))
    # нижняя «резинка» ещё темнее
    dr.rounded_rectangle([sc(FX0 + 8), sc(FY1 - 12), sc(FX1 - 8), sc(FY1 + 16)],
                         radius=sc(FR - 6), fill=(13, 15, 21, 255))

    # 3. лицевая панель с градиентом
    fw, fh = FX1 - FX0, FY1 - FY0
    face = v_gradient(fw * S, fh * S, (250, 251, 254), (216, 221, 231)).convert("RGBA")
    # блик-подсветка сверху-слева
    hl = Image.new("RGBA", face.size, (255, 255, 255, 0))
    a = radial_alpha(face.size, face.size[0] * 0.28, face.size[1] * 0.12,
                     face.size[0] * 0.75, face.size[1] * 0.85, 110)
    hl.putalpha(a)
    face.alpha_composite(hl)
    # лёгкое затемнение к низу
    shd = Image.new("RGBA", face.size, (30, 42, 64, 0))
    a2 = radial_alpha(face.size, face.size[0] * 0.5, face.size[1] * 1.25,
                      face.size[0] * 0.75, face.size[1] * 0.65, 60)
    shd.putalpha(a2)
    face.alpha_composite(shd)
    fmask = rounded_mask(fw * S, fh * S, FR * S)
    base.paste(face, (sc(FX0), sc(FY0)), fmask)

    # 4. тонкая обводка панели
    dr = ImageDraw.Draw(base, "RGBA")
    dr.rounded_rectangle([sc(FX0) + 2, sc(FY0) + 2, sc(FX1) - 2, sc(FY1) - 2],
                         radius=sc(FR - 2), outline=(188, 194, 208, 210), width=sc(1.4))

    # 5. логотип Meta (∞) сверху по центру
    ly = 126
    font = None
    for fname in ("segoeuib.ttf", "segoeui.ttf", "arialbd.ttf", "arial.ttf"):
        try:
            font = ImageFont.truetype(fname, sc(40))
            break
        except OSError:
            continue
    if font is not None:
        dr.text((sc(CX), sc(ly)), "\u221e", font=font, fill=(197, 202, 213, 230), anchor="mm")
    else:
        lr = 13
        lw = sc(4.2)
        for lx in (CX - 14, CX + 14):
            dr.ellipse([sc(lx - lr), sc(ly - lr), sc(lx + lr), sc(ly + lr)],
                       outline=(196, 201, 212, 235), width=lw)

    # 6. камеры: слева и справа по три линзы
    clusters = [
        # левый кластер
        (182, 198, 17.0), (189, 233, 17.0), (155, 219, 13.5),
        # правый кластер (зеркально)
        (338, 198, 17.0), (331, 233, 17.0), (365, 219, 13.5),
    ]
    for (cx, cy, r) in clusters:
        draw_lens(base, cx, cy, r)

    # маленькое отверстие-датчик слева над кластером
    dr = ImageDraw.Draw(base, "RGBA")
    dr.ellipse([sc(169 - 2.3), sc(174 - 2.3), sc(169 + 2.3), sc(174 + 2.3)], fill=(96, 102, 116, 220))
    dr.ellipse([sc(351 - 2.3), sc(174 - 2.3), sc(351 + 2.3), sc(174 + 2.3)], fill=(96, 102, 116, 220))

    out = base.resize((W, H), Image.LANCZOS)
    return out


if __name__ == "__main__":
    img = build()
    dst = Path(__file__).with_name("quest3s_front.png")
    img.save(dst)
    print("saved", dst, img.size)
