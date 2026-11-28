"""Generate the Roku icons (and the app splash screen) for each target (requires Pillow).

  python tools/make_icons.py

Roku shows only the icon in the screensaver grid, so the name is drawn into it.
Sizes from the manifest reference: FHD 540x405, HD 290x218, splash 1920x1080.
"""
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
SS = 4  # supersampling factor for smooth edges

W, H = 540, 405  # design canvas (FHD); other sizes are downscaled
TARGETS = {
    "screensaver": ["Album", "Screensaver"],
    "app": ["Album", "Slideshow"],
}

BG_TOP = (28, 38, 74)
BG_BOTTOM = (64, 36, 94)


def font(size, bold=False):
    names = ["seguisb.ttf", "segoeuib.ttf"] if bold else ["segoeui.ttf"]
    for name in names + ["DejaVuSans-Bold.ttf", "Arial.ttf"]:
        for base in ("C:/Windows/Fonts", "/usr/share/fonts/truetype/dejavu", "/Library/Fonts"):
            path = Path(base) / name
            if path.exists():
                return ImageFont.truetype(str(path), size)
    return ImageFont.load_default(size)


def gradient(w, h):
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / (h - 1)
        c = tuple(int(BG_TOP[i] + (BG_BOTTOM[i] - BG_TOP[i]) * t) for i in range(3))
        for x in range(w):
            px[x, y] = c
    return img


def photo_card(w, h, landscape):
    """A white-bordered photo with a simple sun-and-mountains scene."""
    s = SS
    card = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(card)
    r = 10 * s
    border = 9 * s
    d.rounded_rectangle([0, 0, w * s - 1, h * s - 1], r, fill=(250, 250, 250, 255))
    x0, y0, x1, y1 = border, border, w * s - border, h * s - border
    if landscape:
        sky_top, sky_bottom = (255, 183, 94), (240, 98, 120)
        hills = [(64, 120, 170), (40, 82, 130)]
        sun = (255, 236, 160)
    else:
        sky_top, sky_bottom = (120, 200, 240), (180, 230, 250)
        hills = [(90, 170, 110), (50, 130, 90)]
        sun = (255, 250, 220)
    # sky
    sky = Image.new("RGBA", (x1 - x0, y1 - y0))
    sp = ImageDraw.Draw(sky)
    for y in range(y1 - y0):
        t = y / max(1, (y1 - y0 - 1))
        c = tuple(int(sky_top[i] + (sky_bottom[i] - sky_top[i]) * t) for i in range(3))
        sp.line([(0, y), (x1 - x0, y)], fill=c + (255,))
    mask = Image.new("L", sky.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, sky.width - 1, sky.height - 1], 4 * s, fill=255)
    card.paste(sky, (x0, y0), mask)
    iw, ih = x1 - x0, y1 - y0
    # sun
    cx, cy, rad = x0 + iw * 0.70, y0 + ih * 0.32, ih * 0.14
    d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=sun + (255,))
    # mountains
    d.polygon([(x0, y1), (x0 + iw * 0.30, y0 + ih * 0.45), (x0 + iw * 0.62, y1)], fill=hills[0] + (255,))
    d.polygon([(x0 + iw * 0.35, y1), (x0 + iw * 0.68, y0 + ih * 0.55), (x1, y0 + ih * 0.80), (x1, y1)],
              fill=hills[1] + (255,))
    return card


def shadow_of(img, blur):
    alpha = img.split()[3]
    sh = Image.new("RGBA", img.size, (0, 0, 0, 0))
    sh.putalpha(alpha.point(lambda a: a * 0.45))
    pad = blur * 3
    canvas = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
    canvas.paste(sh, (pad, pad), sh)
    return canvas.filter(ImageFilter.GaussianBlur(blur)), pad


def paste_rotated(base, card, angle, center):
    rot = card.rotate(angle, resample=Image.BICUBIC, expand=True)
    sh, pad = shadow_of(rot, 6 * SS)
    cx, cy = center
    base.alpha_composite(sh, (int(cx - sh.width / 2), int(cy - sh.height / 2 + 5 * SS)))
    base.alpha_composite(rot, (int(cx - rot.width / 2), int(cy - rot.height / 2)))


def render(title):
    s = SS
    img = gradient(W * s, H * s).convert("RGBA")
    # back card (portrait-ish, tilted left) and front card (landscape, tilted right)
    back = photo_card(150, 180, landscape=False)
    front = photo_card(230, 160, landscape=True)
    paste_rotated(img, back, 10, (W * s * 0.40, H * s * 0.36))
    paste_rotated(img, front, -6, (W * s * 0.56, H * s * 0.40))

    d = ImageDraw.Draw(img)
    f1 = font(46 * s, bold=True)
    f2 = font(40 * s)
    y = H * s * 0.70
    for text, f in ((title[0], f1), (title[1], f2)):
        tw = d.textlength(text, font=f)
        d.text(((W * s - tw) / 2, y), text, font=f, fill=(255, 255, 255, 255))
        y += f.size * 1.08
    return img.convert("RGB")


def splash(icon):
    """Icon art centered on a full-screen background matching its gradient."""
    img = gradient(1920 // 4, 1080 // 4).resize((1920, 1080), Image.BICUBIC)
    art = icon.resize((W * 2, H * 2), Image.LANCZOS)
    # Blend the icon's edges into the background by matching its gradient band.
    band = gradient(1920 // 4, H * 2 // 4).resize((1920, H * 2), Image.BICUBIC)
    top = (1080 - H * 2) // 2
    img.paste(band, (0, top))
    img.paste(art, ((1920 - W * 2) // 2, top))
    return img


def main():
    for target, title in TARGETS.items():
        out = ROOT / "targets" / target / "images"
        out.mkdir(parents=True, exist_ok=True)
        big = render(title)
        for name, size in (("icon_fhd.png", (540, 405)), ("icon_hd.png", (290, 218))):
            big.resize(size, Image.LANCZOS).save(out / name, optimize=True)
            print(out / name)
        if target == "app":
            splash(big).save(out / "splash_fhd.png", optimize=True)
            print(out / "splash_fhd.png")


if __name__ == "__main__":
    main()
