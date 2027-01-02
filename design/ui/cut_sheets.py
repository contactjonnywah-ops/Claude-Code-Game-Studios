"""Cuts the two drawn sheets into the pictures the game uses (assets/ui).

    python design/ui/cut_sheets.py

The grey ground becomes see-through and the soft shadows go. What the sheets got wrong is put together
from their good parts: lost strength, the shoulder button, the trigger, and the right hand of both.
"""
import os
import numpy as np
from PIL import Image, ImageChops, ImageFilter, ImageOps
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "ui")
SHEETS = [np.asarray(Image.open(os.path.join(HERE, f"sheet{k}.webp")).convert("RGB")).astype(float) for k in (1, 2)]
IVORY = np.array([237, 235, 224.0])
LOADER = '[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\nmipmaps/generate=true\nprocess/fix_alpha_border=true\n'


def cut(sheet, box, kind="solid", pad=4):
    """kind: light (ivory strokes), dark (black ink), solid (a filled thing with an outline)"""
    x0, y0, x1, y1 = box
    c = SHEETS[sheet - 1][y0:y1, x0:x1]
    ground = np.median(np.concatenate([c[0], c[-1], c[:, 0], c[:, -1]]), axis=0)
    lum = c.mean(axis=2); g = ground.mean()
    light = np.clip((lum - g - 10) / (205 - g), 0, 1); dark = np.clip((g - 38 - lum) / (g - 75), 0, 1)
    if kind == "light": a = light; c = np.broadcast_to(IVORY, c.shape)
    elif kind == "red": a = np.clip((c[..., 0] - c[..., 1] - 25) / 90, 0, 1)
    elif kind == "dark": a = np.clip((g - 12 - lum) / (g - 50), 0, 1); c = np.broadcast_to(np.array([10, 10, 10.0]), c.shape)
    else:
        a = np.maximum(light, dark); inside = nd.binary_fill_holes(nd.binary_closing(a > .5, iterations=2))
        a = np.where(nd.binary_erosion(inside, iterations=1), 1.0, a)
        c = np.clip((c - (1 - a[..., None]) * ground) / np.maximum(a[..., None], .15), 0, 255)
        c = np.clip(c.mean(axis=2, keepdims=True) / 232, 0, 1) * IVORY  # the same ivory everywhere
    lab, n = nd.label(a > .1)  # dust
    if n: small = np.isin(lab, 1 + np.flatnonzero(nd.sum(a > .1, lab, range(1, n + 1)) < 6)); a = np.where(small, 0, a)
    im = Image.fromarray(np.dstack([c, a * 255]).round().astype(np.uint8), "RGBA")
    return ImageOps.expand(im.crop(im.getchannel("A").point(lambda v: 255 * (v > 20)).getbbox()), pad, (0, 0, 0, 0))


def save(name, im):
    path = os.path.join(OUT, name + ".png"); im.save(path, optimize=True)
    if not os.path.exists(path + ".import"): open(path + ".import", "w", newline="\n").write(LOADER)


def tint(alpha, rgb): im = Image.new("RGBA", alpha.size, rgb + (0,)); im.putalpha(alpha); return im


os.makedirs(OUT, exist_ok=True)
for name, sheet, box, kind in [
    ("title", 1, (70, 50, 980, 282), "light"), ("crane", 1, (1075, 20, 1575, 310), "solid"), ("icon", 1, (1655, 48, 1920, 292), "solid"),
    ("under", 1, (560, 350, 800, 402), "light"), ("divider", 1, (800, 335, 945, 400), "solid"),
    ("arrow", 1, (1050, 338, 1128, 400), "light"), ("line", 1, (530, 505, 750, 545), "light"),
    ("handle", 1, (1620, 335, 1690, 402), "solid"),
    ("box", 1, (1712, 328, 1795, 408), "light"), ("tick", 1, (1820, 318, 1918, 408), "light"),
    ("stick", 1, (1600, 600, 1792, 792), "light"), ("thumb", 1, (1815, 650, 1908, 742), "solid"),
    ("mouse", 1, (1425, 818, 1510, 930), "solid"), ("key", 1, (1672, 836, 1756, 912), "solid"), ("key_wide", 1, (1780, 836, 1920, 912), "solid"),
    ("eye", 1, (235, 980, 350, 1060), "light"), ("hand", 1, (390, 962, 512, 1072), "light"),
    ("bell", 1, (560, 965, 655, 1070), "light"), ("flute", 1, (706, 960, 815, 1075), "solid"), ("mountain", 1, (860, 972, 985, 1066), "light"),
    ("film", 1, (1032, 972, 1138, 1066), "light"), ("drop", 1, (1190, 968, 1265, 1066), "light"), ("paper", 1, (1322, 966, 1428, 1068), "light"),
    ("gate", 1, (1474, 966, 1608, 1068), "light"), ("again", 1, (1650, 976, 1756, 1060), "light"),
    ("press", 2, (1605, 612, 1800, 920), "solid")]:
    save(name, cut(sheet, box, kind))

# the four buttons: the one that is meant is filled, for the page is as black as the ink
for name, x, (i, j) in [("north", 545, (.2, .5)), ("east", 697, (.5, .8)), ("south", 848, (.8, .5)), ("west", 998, (.5, .2))]:
    b = np.asarray(cut(1, (x, 808, x + 127, 930), "light")).copy(); a = b[..., 3]; holes, _ = nd.label(a < 120)
    a[nd.binary_dilation(holes == holes[int(i * a.shape[0]), int(j * a.shape[1])], iterations=3)] = 255; b[..., :3] = IVORY; save(name, Image.fromarray(b, "RGBA"))

# behind a spoken line it may have no hard edge
s = cut(1, (1595, 455, 1955, 582), "dark", pad=16); v = np.asarray(s.getchannel("A").filter(ImageFilter.GaussianBlur(7))).astype(float)
save("smear", tint(Image.fromarray((v * np.sin(np.linspace(0, np.pi, v.shape[0]))[:, None]).astype(np.uint8)), (0, 0, 0)))

# the marks for thumbs: one disc for all, and what stands on it
def symbol(sheet, mid, r):
    x, y = mid; c = SHEETS[sheet - 1][y - r:y + r, x - r:x + r].mean(axis=2); yy, xx = np.mgrid[-r:r, -r:r]
    a = np.clip((c - 70) / 130, 0, 1) * (np.hypot(xx, yy) < r - 1)
    return tint(Image.fromarray((a * 255).astype(np.uint8)), tuple(int(v) for v in IVORY))
save("do_cut", symbol(2, (303, 358), 108)); save("do_block", symbol(2, (653, 360), 108))
f = symbol(2, (653, 360), 108); save("fight", f.crop(f.getchannel("A").point(lambda v: 255 * (v > 90)).getbbox()))
for name, x in [("do_dodge", 531), ("do_jump", 719), ("do_sneak", 903), ("do_pause", 1085), ("do_skip", 1438)]: save(name, symbol(1, (x, 692), 48))
d = cut(2, (150, 205, 458, 512)); w = np.asarray(d).astype(float).copy(); h, k = w.shape[:2]
yy, xx = np.mgrid[:h, :k]; far = np.hypot(xx - k / 2, yy - h / 2) / (k / 2 - 4)
ink = np.clip((far - .80) / .03, 0, 1)[..., None]; w[..., :3] = w[..., :3] * ink + np.array([12, 12, 12]) * (1 - ink)
w[..., 3] *= np.clip((.905 - far) / .02, 0, 1); d = Image.fromarray(w.astype(np.uint8), "RGBA")
save("disc", d.crop(d.getchannel("A").getbbox()))

save("stroke", tint(cut(1, (530, 505, 750, 545), "light").getchannel("A"), (255, 255, 255)))  # white: the ring is given its colour in the game

# strength: the red stroke, and the same one empty
r = cut(2, (1215, 200, 1500, 515), "red", pad=14); a = r.getchannel("A"); px = np.asarray(r).astype(float)[..., 0]
shade = np.clip(px / np.percentile(px[np.asarray(a) > 200], 60), .7, 1.05)[..., None]
red = np.dstack([np.clip(np.array([242, 15, 11]) * shade, 0, 255), np.asarray(a)]).astype(np.uint8)
halo = a.filter(ImageFilter.MaxFilter(9)).filter(ImageFilter.GaussianBlur(4)).point(lambda v: int(v * .6))
save("strength", Image.alpha_composite(tint(halo, (0, 0, 0)), Image.fromarray(red, "RGBA")))
body = a.filter(ImageFilter.GaussianBlur(3)).point(lambda v: 255 * (v > 120)).filter(ImageFilter.GaussianBlur(1)); edge = ImageChops.subtract(body, body.filter(ImageFilter.MinFilter(13)))
save("strength_lost", Image.alpha_composite(tint(halo.point(lambda v: int(v * .7)), (0, 0, 0)), tint(edge.point(lambda v: int(v * .8)), (190, 186, 176))))

# the shoulder button: its right stick is made white again with the left one
p = cut(2, (838, 655, 1165, 912), pad=0); off = (917 - 848, 738 - 665)
src = Image.fromarray(np.dstack([SHEETS[1], np.full(SHEETS[1].shape[:2], 255.0)]).astype(np.uint8), "RGBA")
full = src.crop((838, 655, 1165, 912)); m = Image.new("L", (64, 64), 0); yy, xx = np.mgrid[-32:32, -32:32]
m = Image.fromarray((np.clip((27 - np.hypot(xx, yy)) / 2, 0, 1) * 255).astype(np.uint8))
SHEETS.append(np.asarray(full).astype(float)[..., :3].copy())
white = src.crop((917 - 32, 738 - 32, 917 + 32, 738 + 32)); t = full.copy(); t.paste(white, (1046 - 838 - 32, 787 - 655 - 32), m)
SHEETS[2] = np.asarray(t).astype(float)[..., :3]; shoulder = cut(3, (0, 0, 327, 257))
W, H = shoulder.size; end = (110, 34); plain = shoulder.copy(); plain.paste(ImageOps.mirror(shoulder).crop((0, 0) + end), (0, 0))
# the whole thing is dim, and what is meant is bright, as with the four buttons
TOP = 30; ivory = tuple(int(v) for v in IVORY); px = np.asarray(plain).astype(float).copy(); px[..., :3] *= .66; dim = Image.fromarray(px.astype(np.uint8), "RGBA")
blob = Image.new("L", (W, H + TOP), 0); blob.paste(shoulder.crop((36, 0) + end).getchannel("A").point(lambda v: 255 * (v > 128)), (36, TOP)); blob = blob.filter(ImageFilter.GaussianBlur(1))
tall = Image.new("L", blob.size, 0); tall.paste(blob.crop((36, TOP, 110, TOP + 34)).resize((74, 58), Image.LANCZOS), (36, 2))
def disc(x, y): yy, xx = np.mgrid[:H + TOP, :W]; return Image.fromarray((np.clip(23 - np.hypot(xx - x, yy - y - TOP), 0, 1) * 255).astype(np.uint8))
for name, mask, behind in [("left_stick", disc(63, 64), False), ("right_stick", disc(193, 113), False), ("left_shoulder", blob, False), ("right_shoulder", ImageOps.mirror(blob), False),
        ("left_trigger", tall, True), ("right_trigger", ImageOps.mirror(tall), True)]:
    im = Image.new("RGBA", blob.size, (0, 0, 0, 0)); lit = tint(mask.filter(ImageFilter.MaxFilter(7)), (0, 0, 0)); lit.alpha_composite(tint(mask, ivory))
    if behind: im.alpha_composite(lit)
    im.alpha_composite(dim, (0, TOP))
    if not behind: im.alpha_composite(lit)
    save("pad_" + name, im)
# the mouse with either button, and with none
ms = cut(1, (1425, 818, 1510, 930)); save("mouse_left", ms); save("mouse_right", ImageOps.mirror(ms))
k = ms.width // 2; rt = ms.crop((ms.width - k, 0, ms.width, ms.height)); none = ms.copy(); none.paste(ImageOps.mirror(rt), (0, 0)); save("mouse", none)

# the dark side of the settings: painted in broad strokes one under another
b = cut(1, (1595, 455, 1955, 582), "dark", pad=0); wall = Image.new("L", (900, 1080), 0); rnd = np.random.default_rng(4)
for i in range(9):
    s = b.getchannel("A"); s = ImageOps.flip(s) if i % 2 else s
    s = s.point(lambda v: min(255, int(v * 1.25))).resize((int(900 + rnd.integers(-60, 60)), 250), Image.LANCZOS); lay = Image.new("L", wall.size, 0)
    lay.paste(s, (-60 + int(rnd.integers(-30, 30)), -75 + i * 122)); wall = ImageChops.lighter(wall, lay)
solid = np.asarray(wall).astype(float); solid = np.maximum(solid, 255 * np.clip((690 - np.arange(900)) / 90, 0, 1)[None])
save("wall", tint(Image.fromarray(solid.astype(np.uint8)), (0, 0, 0)))
