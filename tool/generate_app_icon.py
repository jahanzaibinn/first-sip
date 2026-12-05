"""Renders the Coffee Compass launcher icon.

Run from the repository root:

    python3 tool/generate_app_icon.py

Outputs:
  assets/icon/app_icon.png             1024x1024 full icon (espresso tile)
  assets/icon/app_icon_foreground.png  1024x1024 transparent adaptive foreground

The mark is a top-down coffee cup — cream rim, deep espresso crema and a warm
gold compass needle — so the same emblem reads on both icon layers.
"""

import math
import os

from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
SS = 2  # supersample for smooth edges
S = SIZE * SS

ESPRESSO = (30, 16, 10, 255)
DARK_ROAST = (59, 34, 25, 255)
CARAMEL = (200, 150, 62, 255)
CARAMEL_DEEP = (156, 113, 39, 255)
CREAM = (253, 251, 247, 255)
ALMOND = (244, 236, 225, 255)

OUT_DIR = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "assets", "icon")


def px(value):
    return int(round(value * SS))


def vertical_gradient(size, top, bottom):
    image = Image.new("RGBA", (size, size), top)
    draw = ImageDraw.Draw(image)
    for y in range(size):
        t = y / (size - 1)
        color = tuple(int(round(top[i] + (bottom[i] - top[i]) * t)) for i in range(4))
        draw.line([(0, y), (size, y)], fill=color)
    return image


def rounded_mask(size, radius):
    mask = Image.new("L", (size, size), 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        [0, 0, size - 1, size - 1], radius=radius, fill=255
    )
    return mask


def soft_glow(layer, blur):
    glow = layer.filter(ImageFilter.GaussianBlur(blur))
    return glow


def draw_steam(draw, cx, top, color):
    """Three soft curling wisps of steam above the cup."""
    for index, offset in enumerate((-78, 0, 78)):
        x = px(cx + offset)
        height = px((92, 118, 84)[index])
        width = px(15)
        bottom = px(top)
        steps = 24
        points = []
        for step in range(steps + 1):
            t = step / steps
            y = bottom - height * t
            swing = math.sin(t * math.pi * 1.9) * px(7)
            points.append((x + swing, y))
        draw.line(points, fill=color, width=width, joint="curve")
        cap = width // 2
        for point in (points[0], points[-1]):
            draw.ellipse(
                [point[0] - cap, point[1] - cap, point[0] + cap, point[1] + cap],
                fill=color,
            )


def draw_mark(image, cup_cx, cup_cy, cup_radius, ring_width, handle, needle_scale):
    """Draws the cup + compass needle centred on (cup_cx, cup_cy) in 1024 space."""
    draw = ImageDraw.Draw(image)
    cx, cy = px(cup_cx), px(cup_cy)
    r = px(cup_radius)
    ring = px(ring_width)

    # Handle first so the cup body covers its join: a D-shaped loop whose
    # left edge tucks underneath the cup.
    hx, hy, hw2, hh = (
        px(handle[0]),
        px(handle[1]),
        px(handle[2]),
        px(handle[3]),
    )
    hw = px(handle[4])
    draw.rounded_rectangle(
        [hx, hy - hh, hx + hw2, hy + hh],
        radius=hh,
        outline=CREAM,
        width=hw,
    )

    # Cream cup rim.
    draw.ellipse(
        [cx - r, cy - r, cx + r, cy + r],
        fill=CREAM,
    )
    # Espresso inside the rim.
    inner = r - ring
    draw.ellipse(
        [cx - inner, cy - inner, cx + inner, cy + inner],
        fill=DARK_ROAST,
    )

    # Crema ring hugging the rim.
    crema_r = inner - px(6)
    draw.ellipse(
        [cx - crema_r, cy - crema_r, cx + crema_r, cy + crema_r],
        outline=(200, 150, 62, 210),
        width=px(5),
    )

    # Compass needle: gold heading north-east, almond tail, cream pin.
    angle = math.radians(-52)
    length = inner * 0.72 * needle_scale
    tail = inner * 0.42 * needle_scale
    half = inner * 0.17 * needle_scale
    dx, dy = math.cos(angle), math.sin(angle)
    nx, ny = -dy, dx

    tip = (cx + dx * length, cy + dy * length)
    back = (cx - dx * tail, cy - dy * tail)
    left = (cx + nx * half, cy + ny * half)
    right = (cx - nx * half, cy - ny * half)

    draw.polygon([tip, left, back, right], fill=CARAMEL)
    # Darker facet on the trailing half for depth.
    draw.polygon([back, left, (cx, cy)], fill=CARAMEL_DEEP)
    draw.polygon([back, right, (cx, cy)], fill=(170, 122, 36, 255))

    pin = px(15)
    draw.ellipse([cx - pin, cy - pin, cx + pin, cy + pin], fill=CREAM)
    dot = px(6)
    draw.ellipse([cx - dot, cy - dot, cx + dot, cy + dot], fill=ESPRESSO)


def render_full_icon():
    background = vertical_gradient(S, ESPRESSO, (44, 24, 16, 255))

    # Warm caramel bloom behind the cup.
    bloom = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    bdraw = ImageDraw.Draw(bloom)
    bcx, bcy, br = px(512), px(470), px(430)
    bdraw.ellipse([bcx - br, bcy - br, bcx + br, bcy + br], fill=(200, 150, 62, 64))
    background = Image.alpha_composite(background, soft_glow(bloom, px(90)))

    mark = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw_steam(
        ImageDraw.Draw(mark), 500, 312, (253, 251, 247, 165)
    )
    draw_mark(mark, 500, 566, 246, 40, (672, 566, 210, 96, 42), 1.0)
    background = Image.alpha_composite(background, mark)

    background.putalpha(rounded_mask(S, px(212)))
    return background.resize((SIZE, SIZE), Image.LANCZOS)


def render_foreground():
    layer = Image.new("RGBA", (S, S), (0, 0, 0, 0))
    draw_steam(
        ImageDraw.Draw(layer), 512, 322, (253, 251, 247, 240)
    )
    draw_mark(layer, 512, 566, 196, 32, (650, 566, 150, 76, 34), 1.0)
    return layer.resize((SIZE, SIZE), Image.LANCZOS)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    full = render_full_icon()
    full.save(os.path.join(OUT_DIR, "app_icon.png"))

    foreground = render_foreground()
    foreground.save(os.path.join(OUT_DIR, "app_icon_foreground.png"))

    # A cream-on-transparent variant is handy for dark UI and docs.
    print("wrote", os.path.join(OUT_DIR, "app_icon.png"))
    print("wrote", os.path.join(OUT_DIR, "app_icon_foreground.png"))


if __name__ == "__main__":
    main()
