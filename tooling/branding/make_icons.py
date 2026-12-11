"""Draws the AURIX app icon and splash images.

The mark matches lib/core/widgets/aurix_logo.dart: a purple-to-cyan ring
around a neon "A", with an orbit dot. Run from the repo root:

    python3 tooling/branding/make_icons.py

Needs: pip install cairocffi pillow numpy
"""

import math
from pathlib import Path

import cairocffi as cairo
import numpy as np
from PIL import Image, ImageFilter

OUT = Path(__file__).resolve().parents[2] / "assets" / "branding"

BACKGROUND = (0x05, 0x03, 0x0A)
PURPLE = (0x7B, 0x2F, 0xF7)
PURPLE_DEEP = (0x3A, 0x0C, 0xA3)
CYAN = (0x00, 0xE5, 0xFF)
WHITE = (0xFF, 0xFF, 0xFF)

# Ring rotation for the still icon: puts the orbit dot at the top right.
ROTATION = 0.125


def _rgb(c, a=1.0):
    return (c[0] / 255, c[1] / 255, c[2] / 255, a)


def _mix(c1, c2, t):
    return tuple(round(c1[i] + (c2[i] - c1[i]) * t) for i in range(3))


def _sweep_color(angle_fraction):
    """Purple -> cyan -> purple around the ring, like Flutter's SweepGradient."""
    f = (angle_fraction - ROTATION) % 1.0
    return _mix(PURPLE, CYAN, f * 2) if f < 0.5 else _mix(CYAN, PURPLE, (f - 0.5) * 2)


def _surface_to_image(surface):
    surface.flush()
    w, h = surface.get_width(), surface.get_height()
    data = bytes(surface.get_data())
    return Image.frombuffer("RGBA", (w, h), data, "raw", "BGRa", 0, 1).copy()


def _ring(ctx, cx, cy, radius, width, alpha=1.0):
    steps = 360
    ctx.set_line_width(width)
    ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    for i in range(steps):
        a0 = 2 * math.pi * i / steps
        a1 = 2 * math.pi * (i + 1.6) / steps  # small overlap hides seams
        ctx.set_source_rgba(*_rgb(_sweep_color(i / steps), alpha))
        ctx.new_path()
        ctx.arc(cx, cy, radius, a0, a1)
        ctx.stroke()


def _letter_path(ctx, cx, cy, r):
    ctx.new_path()
    ctx.move_to(cx - r * 0.32, cy + r * 0.38)
    ctx.line_to(cx, cy - r * 0.42)
    ctx.line_to(cx + r * 0.32, cy + r * 0.38)


def _dot_center(cx, cy, r):
    angle = ROTATION * 2 * math.pi - math.pi / 2
    return cx + math.cos(angle) * r * 0.78, cy + math.sin(angle) * r * 0.78


def draw_mark(size, r, glow=1.0):
    """Returns an RGBA image of the mark centred in a size x size square."""
    cx = cy = size / 2

    # Glow layer, blurred afterwards.
    glow_surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    g = cairo.Context(glow_surface)
    _ring(g, cx, cy, r * 0.78, r * 0.14, alpha=0.9)
    g.set_line_cap(cairo.LINE_CAP_ROUND)
    g.set_line_join(cairo.LINE_JOIN_ROUND)
    g.set_line_width(r * 0.17)
    g.set_source_rgba(*_rgb(CYAN, 0.55))
    _letter_path(g, cx, cy, r)
    g.stroke()
    dx, dy = _dot_center(cx, cy, r)
    g.set_source_rgba(*_rgb(CYAN, 0.7))
    g.arc(dx, dy, r * 0.13, 0, 2 * math.pi)
    g.fill()
    glow_img = _surface_to_image(glow_surface).filter(
        ImageFilter.GaussianBlur(radius=max(1.0, r * 0.15 * glow))
    )

    # Crisp layer.
    crisp_surface = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size)
    c = cairo.Context(crisp_surface)
    _ring(c, cx, cy, r * 0.78, r * 0.065)
    c.set_line_cap(cairo.LINE_CAP_ROUND)
    c.set_line_join(cairo.LINE_JOIN_ROUND)
    c.set_line_width(r * 0.10)
    c.set_source_rgba(*_rgb(CYAN))
    _letter_path(c, cx, cy, r)
    c.stroke()
    c.set_line_width(r * 0.085)
    c.set_source_rgba(*_rgb(PURPLE))
    c.new_path()
    c.move_to(cx - r * 0.13, cy + r * 0.10)
    c.line_to(cx + r * 0.13, cy + r * 0.10)
    c.stroke()
    c.set_source_rgba(*_rgb(WHITE))
    c.arc(dx, dy, r * 0.055, 0, 2 * math.pi)
    c.fill()
    crisp_img = _surface_to_image(crisp_surface)

    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    out = Image.alpha_composite(out, glow_img)
    out = Image.alpha_composite(out, crisp_img)
    return out


def background(size):
    """Black with a deep-purple glow behind the mark and faint cyan light."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32) / size
    img = np.zeros((size, size, 3), np.float32)
    img[:] = BACKGROUND

    def glow(cx, cy, radius, color, strength):
        d = np.sqrt((x - cx) ** 2 + (y - cy) ** 2) / radius
        w = np.clip(1 - d, 0, 1) ** 2 * strength
        return w[..., None] * (np.array(color, np.float32) - img)

    img += glow(0.5, 0.5, 0.62, PURPLE_DEEP, 0.55)
    img += glow(0.05, 0.0, 0.9, PURPLE_DEEP, 0.35)
    img += glow(1.0, 1.0, 0.8, CYAN, 0.10)
    return Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGB").convert("RGBA")


def main():
    OUT.mkdir(parents=True, exist_ok=True)

    # Full icon (iOS, older Android): opaque, mark fills most of the square.
    icon = background(1024)
    icon = Image.alpha_composite(icon, draw_mark(1024, 430))
    icon.convert("RGB").save(OUT / "icon_1024.png")

    # Android adaptive icon foreground: transparent, inside the safe zone.
    draw_mark(1024, 360).save(OUT / "icon_foreground.png")

    # Native splash logo (treated as 4x by flutter_native_splash).
    draw_mark(600, 288).save(OUT / "splash_logo.png")

    # Android 12+ splash icon: 1152 square, content inside a 768 circle.
    draw_mark(1152, 400).save(OUT / "splash_android12.png")

    print("Wrote icons to", OUT)


if __name__ == "__main__":
    main()
