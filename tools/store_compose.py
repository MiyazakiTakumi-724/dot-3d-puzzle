"""store_images.sh が撮った絵から、Steam のストアの画像（下書き）とアイコンを作る。
大きさは https://partner.steamgames.com/doc/store/assets/standard （2026-10 時点）。"""
import glob
import os
import sys

from PIL import Image, ImageDraw, ImageFont

out, font_path = sys.argv[1], sys.argv[2]
raw = os.path.join(out, "raw")
GOLD, CREAM, INK = (255, 210, 63), (255, 243, 210), (10, 10, 18)


def art(name):
    return Image.open(os.path.join(raw, name + ".png")).convert("RGB")


def cover(img, w, h, cx, cy, span):
    """img の (cx, cy) を真ん中に、横 span px ぶんを w×h に引き伸ばす（ドットはぼかさない）。"""
    span = min(span, img.width, img.height * w / h)
    sw, sh = span, span * h / w
    x = min(max(cx - sw / 2, 0), img.width - sw)
    y = min(max(cy - sh / 2, 0), img.height - sh)
    return img.resize((w, h), Image.NEAREST, box=(x, y, x + sw, y + sh))


def text(img, s, size, x, y, color):
    """12px のドットの字を整数倍にして、ふちを付けて描く。x は真ん中、y は上。"""
    k = max(1, round(size / 12))
    f = ImageFont.truetype(font_path, 12)
    w = int(f.getlength(s))
    m = Image.new("1", (w + 4, 18), 0)
    d = ImageDraw.Draw(m)
    d.fontmode = "1"
    d.text((2, 2), s, fill=1, font=f)
    edge = Image.new("1", m.size, 0)
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            edge.paste(1, (dx, dy), m)
    big = (m.width * k, m.height * k)
    at = (int(x - big[0] / 2), int(y))
    img.paste(INK, at, edge.resize(big, Image.NEAREST).convert("L"))
    img.paste(color, at, m.resize(big, Image.NEAREST).convert("L"))
    return big


def logo(img, x, y, size):
    text(img, "灯りの瞳", size, x, y, GOLD)
    text(img, "箱庭外伝", size * 0.5, x, y + size * 1.2, CREAM)


def save(img, name):
    img.save(os.path.join(out, name))


tower, mountain, hill = art("art_tower"), art("art_mountain"), art("art_hill")
# 横長は箱庭を右、ロゴを左に。縦長はロゴを上に
c = cover(tower, 920, 430, 250, 185, 440)
logo(c, 235, 120, 96)
save(c, "header_capsule_920x430.png")
c = cover(tower, 462, 174, 250, 185, 440)
logo(c, 130, 32, 60)
save(c, "small_capsule_462x174.png")
c = cover(tower, 1232, 706, 250, 180, 520)
logo(c, 300, 190, 120)
save(c, "main_capsule_1232x706.png")
c = cover(tower, 748, 896, 325, 180, 300)
logo(c, 374, 26, 144)
save(c, "vertical_capsule_748x896.png")
save(cover(hill, 1438, 810, 320, 180, 640), "page_background_1438x810.png")
# アイコン：主人公のまわりを切り取る（icon.png と icon.ico。できたらプロジェクトの一番上に置く）
icon = cover(mountain, 256, 256, 340, 165, 86)
save(icon, "icon.png")
icon.save(os.path.join(out, "icon.ico"), sizes=[(n, n) for n in (16, 24, 32, 48, 64, 128, 256)])
for p in sorted(glob.glob(os.path.join(raw, "0*.png"))):
    save(Image.open(p).convert("RGB").resize((1920, 1080), Image.NEAREST), "screenshot_" + os.path.basename(p))
