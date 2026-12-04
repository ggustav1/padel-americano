"""Draws the app icon sources in assets/icon/. Re-run, then:
    dart run flutter_launcher_icons
"""
from PIL import Image, ImageDraw, ImageFilter

S = 1024
SS = 4  # supersampling
N = S * SS
TOP, BOTTOM = (30, 116, 214), (13, 71, 161)
LIME, LIME_DARK = (204, 232, 72), (168, 204, 44)


def background():
    img = Image.new("RGB", (N, N))
    d = ImageDraw.Draw(img)
    for y in range(N):
        t = y / (N - 1)
        d.line([(0, y), (N, y)], fill=tuple(round(a + (b - a) * t) for a, b in zip(TOP, BOTTOM)))
    return img


def ball(radius):
    """Lime ball with two white seams on a transparent NxN canvas."""
    c = N // 2
    r = radius * SS
    layer = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([c - r, c - r, c + r, c + r], fill=LIME_DARK)
    # Soft highlight, offset up-left.
    hi = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    hr = int(r * 0.93)
    off = int(r * 0.07)
    ImageDraw.Draw(hi).ellipse([c - hr - off, c - hr - off, c + hr - off, c + hr - off], fill=LIME)
    hi = hi.filter(ImageFilter.GaussianBlur(r * 0.05))
    layer.alpha_composite(hi)

    seams = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    sd = ImageDraw.Draw(seams)
    sr = int(r * 1.05)
    dist = int(r * 1.45)
    width = int(r * 0.085)
    for sx in (c - dist, c + dist):
        sd.ellipse([sx - sr, c - sr, sx + sr, c + sr], outline=(255, 255, 255, 255), width=width)

    mask = Image.new("L", (N, N), 0)
    ImageDraw.Draw(mask).ellipse([c - r, c - r, c + r, c + r], fill=255)
    layer.paste(seams, (0, 0), Image.composite(seams.getchannel("A"), Image.new("L", (N, N), 0), mask))
    out = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    out.paste(layer, (0, 0), mask)
    return out.rotate(-25, resample=Image.BICUBIC)


def shadow(radius):
    c = N // 2
    r = radius * SS
    sh = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    ImageDraw.Draw(sh).ellipse([c - r, c - r + r * 0.10, c + r, c + r + r * 0.10], fill=(0, 20, 60, 110))
    return sh.filter(ImageFilter.GaussianBlur(r * 0.10))


def save(img, path, mode):
    img.resize((S, S), Image.LANCZOS).convert(mode).save(path)


# Full icon (iOS, web, legacy Android): no transparency.
full = background().convert("RGBA")
full.alpha_composite(shadow(300))
full.alpha_composite(ball(300))
save(full, "assets/icon/icon.png", "RGB")

# Android adaptive foreground: content inside the central safe zone.
fg = Image.new("RGBA", (N, N), (0, 0, 0, 0))
fg.alpha_composite(shadow(215))
fg.alpha_composite(ball(215))
save(fg, "assets/icon/foreground.png", "RGBA")
print("wrote assets/icon/icon.png and foreground.png")
