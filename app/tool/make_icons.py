#!/usr/bin/env python3
"""Generate Pulsar's PWA icons from the bundled Lora.

Night sky, a soft signal-gold glow with two thin pulse rings, and a cream
Lora "P". Maskable variants keep everything inside the central safe zone.

Run from app/:  python3 tool/make_icons.py
"""
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
APP = os.path.dirname(HERE)
FONT = os.path.join(APP, "assets", "fonts", "Lora.ttf")
OUT = os.path.join(APP, "web")

NIGHT = (0x14, 0x16, 0x1F, 255)
PULSE = (0xD8, 0xA8, 0x5B)
PAPER = (0xF5, 0xEF, 0xE3, 255)

BASE = 1024  # render large, downscale for crispness


def glyph_layer(scale):
    """Cream Lora 'P', cropped to its ink pixels (textbbox lies for serifs)."""
    font = ImageFont.truetype(FONT, int(BASE * 0.62 * scale))
    pad = ImageDraw.Draw(Image.new("L", (1, 1)))
    # generous canvas, then crop to actual ink
    tmp = Image.new("RGBA", (BASE * 2, BASE * 2), (0, 0, 0, 0))
    ImageDraw.Draw(tmp).text((BASE // 2, BASE // 2), "P", font=font, fill=PAPER)
    del pad
    return tmp.crop(tmp.getbbox())


def render(size, safe=1.0):
    """safe < 1 shrinks the artwork into the maskable safe zone."""
    img = Image.new("RGBA", (BASE, BASE), NIGHT)
    d = ImageDraw.Draw(img)
    cx = cy = BASE // 2

    # soft radial glow behind everything
    glow = Image.new("RGBA", (BASE, BASE), (0, 0, 0, 0))
    gr = int(BASE * 0.30 * safe)
    ImageDraw.Draw(glow).ellipse(
        (cx - gr, cy - gr, cx + gr, cy + gr), fill=PULSE + (70,))
    img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(BASE // 10)))

    # two thin pulse rings, fading outward
    for r, alpha, w in ((0.33, 110, 7), (0.42, 55, 5)):
        rr = int(BASE * r * safe)
        d.ellipse((cx - rr, cy - rr, cx + rr, cy + rr),
                  outline=PULSE + (alpha,), width=max(2, int(w * safe)))

    # the letterform
    g = glyph_layer(safe)
    img.alpha_composite(g, (cx - g.width // 2, cy - g.height // 2))

    return img.resize((size, size), Image.LANCZOS)


def main():
    render(192).save(os.path.join(OUT, "icons", "Icon-192.png"))
    render(512).save(os.path.join(OUT, "icons", "Icon-512.png"))
    render(192, safe=0.70).save(
        os.path.join(OUT, "icons", "Icon-maskable-192.png"))
    render(512, safe=0.70).save(
        os.path.join(OUT, "icons", "Icon-maskable-512.png"))
    render(64).save(os.path.join(OUT, "favicon.png"))
    print("icons written to", OUT)


if __name__ == "__main__":
    main()
