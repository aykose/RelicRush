import math, random
from PIL import Image, ImageDraw, ImageFilter

OUT = "C:/Users/alexi/AppData/Local/Temp/claude/a69c52796a2786f0/dcd8f9bd-bca3-4a4a-a483-c3ee5f483d86/scratchpad/paint/"
random.seed(7)
SS = 2


def grad(w, h, top, bot):
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    for y in range(h):
        t = y / (h - 1)
        d.line([(0, y), (w, y)], fill=tuple(int(top[i] + (bot[i] - top[i]) * t) for i in range(3)))
    return im


def finish(im, name, w, h):
    # craquelures légères + vignette pour un air de vieille toile
    d = ImageDraw.Draw(im, "RGBA")
    for _ in range(w * h // 900):
        x, y = random.randrange(im.width), random.randrange(im.height)
        d.point((x, y), fill=(255, 240, 200, 18))
    v = Image.new("L", im.size, 0)
    vd = ImageDraw.Draw(v)
    vd.ellipse([-im.width * 0.15, -im.height * 0.15, im.width * 1.15, im.height * 1.15], fill=255)
    v = v.filter(ImageFilter.GaussianBlur(im.width * 0.12))
    dark = Image.new("RGB", im.size, (30, 18, 8))
    im = Image.composite(im, dark, v.point(lambda p: 130 + p * 125 // 255))
    im = im.resize((w, h), Image.LANCZOS)
    im.save(OUT + name)


def sun_sea(w, h):  # couchant sur la mer
    W, H = w * SS, h * SS
    im = grad(W, H, (60, 40, 110), (250, 170, 90))
    d = ImageDraw.Draw(im)
    hz = int(H * 0.58)
    d.rectangle([0, hz, W, H], fill=(30, 50, 90))
    for y in range(hz, H):
        t = (y - hz) / (H - hz)
        d.line([(0, y), (W, y)], fill=(int(220 - 190 * t), int(130 - 80 * t), int(70 + 20 * t)))
    d.ellipse([W * 0.5 - W * 0.09, hz - W * 0.09, W * 0.5 + W * 0.09, hz + W * 0.09], fill=(255, 230, 150))
    for i in range(40):
        y = hz + 6 + i * (H - hz) / 40
        ww = W * 0.16 * (1 + i / 14)
        d.line([(W * 0.5 - ww * random.random(), y), (W * 0.5 + ww * random.random(), y)], fill=(255, 215, 130), width=max(2, int(H * 0.004)))
    d.polygon([(W * 0.0, hz), (W * 0.18, hz - H * 0.12), (W * 0.34, hz)], fill=(40, 28, 60))
    return im


def pyramids(w, h):
    W, H = w * SS, h * SS
    im = grad(W, H, (90, 160, 220), (255, 225, 170))
    d = ImageDraw.Draw(im)
    hz = int(H * 0.66)
    d.rectangle([0, hz, W, H], fill=(224, 178, 100))
    for k, (cx, s, c) in enumerate([(0.30, 0.42, (210, 160, 80)), (0.62, 0.55, (226, 176, 96)), (0.84, 0.28, (200, 150, 76))]):
        bx, by, half = W * cx, hz, W * s * 0.5
        d.polygon([(bx - half, by), (bx, by - half * 0.95), (bx + half, by)], fill=c)
        d.polygon([(bx, by - half * 0.95), (bx + half, by), (bx + half * 0.15, by)], fill=tuple(int(x * 0.78) for x in c))
    for i in range(60):
        y = hz + random.random() * (H - hz)
        x = random.random() * W
        d.arc([x, y, x + W * 0.18, y + H * 0.04], 190, 350, fill=(196, 140, 74), width=max(2, int(H * 0.004)))
    d.ellipse([W * 0.08, H * 0.1, W * 0.08 + W * 0.1, H * 0.1 + W * 0.1], fill=(255, 245, 200))
    return im


def mountains(w, h):
    W, H = w * SS, h * SS
    im = grad(W, H, (150, 195, 235), (235, 240, 230))
    d = ImageDraw.Draw(im)
    for layer, (base, col) in enumerate([(0.55, (120, 140, 175)), (0.65, (84, 108, 140)), (0.75, (52, 82, 100))]):
        pts = [(0, H)]
        for i in range(0, 13):
            x = W * i / 12
            y = H * base - random.random() * H * 0.22 - (math.sin(i + layer) * H * 0.03)
            pts.append((x, y))
        pts.append((W, H))
        d.polygon(pts, fill=col)
    lake = int(H * 0.8)
    d.rectangle([0, lake, W, H], fill=(60, 110, 140))
    for i in range(30):
        y = lake + i * (H - lake) / 30
        d.line([(W * random.random() * 0.4, y), (W * (0.6 + random.random() * 0.4), y)], fill=(100, 150, 175), width=2)
    for i in range(18):
        x = random.random() * W
        d.polygon([(x, lake), (x - W * 0.02, lake), (x - W * 0.01, lake - H * 0.12)], fill=(24, 54, 40))
    return im


def night(w, h):
    W, H = w * SS, h * SS
    im = grad(W, H, (10, 14, 50), (40, 50, 110))
    d = ImageDraw.Draw(im)
    for _ in range(140):
        x, y, r = random.random() * W, random.random() * H * 0.8, random.random() * W * 0.004 + 1
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 240, 180))
    for k in range(7):  # tourbillons à la Van Gogh
        cx, cy, R = W * (0.2 + 0.6 * random.random()), H * (0.15 + 0.4 * random.random()), W * (0.06 + 0.06 * random.random())
        for t in range(0, 360 * 3, 6):
            a = math.radians(t)
            rr = R * t / 1080
            d.ellipse([cx + rr * math.cos(a) - 3, cy + rr * math.sin(a) - 3, cx + rr * math.cos(a) + 3, cy + rr * math.sin(a) + 3], fill=(120, 150, 220))
    d.ellipse([W * 0.72, H * 0.1, W * 0.72 + W * 0.12, H * 0.1 + W * 0.12], fill=(255, 230, 130))
    d.polygon([(0, H), (0, H * 0.82), (W * 0.35, H * 0.74), (W * 0.7, H * 0.84), (W, H * 0.78), (W, H)], fill=(14, 20, 34))
    for i in range(6):
        x = W * (0.1 + i * 0.16)
        d.rectangle([x, H * 0.78, x + W * 0.05, H * 0.9], fill=(30, 36, 60))
        d.rectangle([x + W * 0.015, H * 0.82, x + W * 0.03, H * 0.85], fill=(255, 210, 100))
    return im


def portrait_lady(w, h):
    W, H = w * SS, h * SS
    im = grad(W, H, (70, 50, 30), (30, 22, 14))
    d = ImageDraw.Draw(im)
    d.polygon([(W * 0.1, H), (W * 0.2, H * 0.62), (W * 0.8, H * 0.62), (W * 0.9, H)], fill=(120, 24, 40))
    d.rectangle([W * 0.43, H * 0.5, W * 0.57, H * 0.64], fill=(226, 190, 150))
    d.ellipse([W * 0.31, H * 0.2, W * 0.69, H * 0.58], fill=(236, 200, 160))
    d.pieslice([W * 0.27, H * 0.15, W * 0.73, H * 0.5], 180, 360, fill=(46, 28, 20))
    d.ellipse([W * 0.41, H * 0.36, W * 0.46, H * 0.39], fill=(40, 30, 24))
    d.ellipse([W * 0.54, H * 0.36, W * 0.59, H * 0.39], fill=(40, 30, 24))
    d.arc([W * 0.44, H * 0.43, W * 0.56, H * 0.5], 20, 160, fill=(150, 60, 60), width=4)
    d.polygon([(W * 0.4, H * 0.64), (W * 0.5, H * 0.74), (W * 0.6, H * 0.64)], fill=(226, 190, 150))
    d.line([(W * 0.32, H * 0.76), (W * 0.68, H * 0.76)], fill=(214, 168, 78), width=6)
    return im


def pharaoh(w, h):
    W, H = w * SS, h * SS
    im = grad(W, H, (20, 70, 100), (10, 30, 50))
    d = ImageDraw.Draw(im)
    d.ellipse([W * 0.2, H * 0.08, W * 0.8, H * 0.5], fill=(240, 200, 90))
    d.polygon([(W * 0.28, H * 0.3), (W * 0.2, H * 0.78), (W * 0.8, H * 0.78), (W * 0.72, H * 0.3), (W * 0.5, H * 0.14)], fill=(30, 60, 160))
    for i in range(8):
        d.rectangle([W * 0.23, H * 0.26 + i * H * 0.065, W * 0.77, H * 0.26 + i * H * 0.065 + H * 0.02], fill=(240, 200, 90))
    d.ellipse([W * 0.35, H * 0.28, W * 0.65, H * 0.64], fill=(190, 130, 80))
    d.rectangle([W * 0.38, H * 0.36, W * 0.62, H * 0.4], fill=(20, 20, 20))
    d.rectangle([W * 0.46, H * 0.4, W * 0.54, H * 0.52], fill=(170, 112, 66))
    d.polygon([(W * 0.2, H * 0.78), (W * 0.5, H * 1.0), (W * 0.8, H * 0.78)], fill=(240, 200, 90))
    d.ellipse([W * 0.44, H * 0.8, W * 0.56, H * 0.9], fill=(200, 50, 40))
    return im


def still_life(w, h):
    W, H = w * SS, h * SS
    im = grad(W, H, (50, 70, 60), (24, 34, 30))
    d = ImageDraw.Draw(im)
    d.rectangle([0, H * 0.72, W, H], fill=(96, 60, 36))
    d.polygon([(W * 0.38, H * 0.72), (W * 0.34, H * 0.4), (W * 0.46, H * 0.4), (W * 0.62, H * 0.72)], fill=(60, 120, 170))
    d.ellipse([W * 0.31, H * 0.34, W * 0.49, H * 0.44], fill=(80, 150, 200))
    for i, (x, y, c) in enumerate([(0.62, 0.66, (200, 40, 40)), (0.74, 0.69, (230, 170, 50)), (0.54, 0.7, (130, 170, 60))]):
        d.ellipse([W * x - W * 0.07, H * y - H * 0.05, W * x + W * 0.07, H * y + H * 0.05], fill=c)
    for i in range(5):
        a = math.radians(-60 + i * 30)
        d.line([(W * 0.4, H * 0.4), (W * 0.4 + math.sin(a) * W * 0.16, H * 0.4 - math.cos(a) * H * 0.22)], fill=(60, 140, 70), width=8)
        d.ellipse([W * 0.4 + math.sin(a) * W * 0.16 - 14, H * 0.4 - math.cos(a) * H * 0.22 - 14, W * 0.4 + math.sin(a) * W * 0.16 + 14, H * 0.4 - math.cos(a) * H * 0.22 + 14], fill=(235, 110, 140))
    return im


LAND = [("p_sea.png", sun_sea), ("p_pyr.png", pyramids), ("p_mount.png", mountains), ("p_night.png", night)]
PORT = [("p_lady.png", portrait_lady), ("p_pharaoh.png", pharaoh), ("p_still.png", still_life)]
for n, f in LAND:
    finish(f(512, 352), n, 512, 352)
for n, f in PORT:
    finish(f(320, 480), n, 320, 480)
print("ok")
