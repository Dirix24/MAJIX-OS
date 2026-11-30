"""Render one MAJIX emblem from a split orb and traced lines."""
from itertools import pairwise
import math
from pathlib import Path
import sys

from PIL import Image, ImageChops, ImageDraw, ImageEnhance, ImageFilter

SIZE = 224
FRAMES = 64
CYAN = (32, 236, 249)
VIOLET = (139, 100, 255)
CENTER = (112, 112)
NODES = ((112, 60), (61, 134), (163, 134))
OUTLINE = (NODES[0], (61, 89), NODES[1], (112, 164), NODES[2], (163, 89), NODES[0])
LETTER = ((85, 136), (85, 96), (113, 116), (140, 96), (140, 136))


def ease(value):
    value = max(0, min(1, value))
    return value * value * (3 - 2 * value)


def trace(draw, path, progress, width):
    length = sum(math.dist(start, end) for start, end in pairwise(path))
    remaining = progress * length
    for start, end in pairwise(path):
        if remaining <= 0:
            break
        segment = math.dist(start, end)
        fraction = min(1, remaining / segment)
        point = tuple(a + (b - a) * fraction for a, b in zip(start, end))
        draw.line((start, point), fill=255, width=width)
        remaining -= segment


def render(destination):
    logo_path = Path(__file__).with_name("watermark.png")
    with Image.open(logo_path) as source:
        logo = Image.new("RGBA", (SIZE, SIZE))
        logo.paste(source.convert("RGBA"), tuple((SIZE - value) // 2 for value in source.size))
    alpha = logo.getchannel("A")

    for index in range(FRAMES):
        frame = Image.new("RGBA", (SIZE, SIZE))
        dots = ImageDraw.Draw(frame)
        if index < 9:
            radius = 5 + 4 * ease(index / 8)
            x, y = CENTER
            dots.ellipse((x - radius, y - radius, x + radius, y + radius), fill=CYAN + (255,))
        elif index < 24:
            split = ease((index - 9) / 10)
            opacity = round(255 * (1 - ease((index - 19) / 5)))
            radius = 5 + 3 * (1 - split)
            for node, color in zip(NODES, (CYAN, CYAN, VIOLET)):
                x, y = (a + (b - a) * split for a, b in zip(CENTER, node))
                dots.ellipse((x - radius, y - radius, x + radius, y + radius), fill=color + (opacity,))

        glow = frame.filter(ImageFilter.GaussianBlur(5))
        frame = Image.alpha_composite(glow, frame)
        if index >= 18:
            reveal = Image.new("L", (SIZE, SIZE))
            pen = ImageDraw.Draw(reveal)
            trace(pen, OUTLINE, ease((index - 18) / 16), 22)
            trace(pen, LETTER, ease((index - 23) / 16), 27)
            finish = ease((index - 34) / 10)
            reveal = Image.blend(reveal.filter(ImageFilter.GaussianBlur(2)),
                                 Image.new("L", (SIZE, SIZE), 255), finish)
            light = 1 + 0.08 * math.sin(math.pi * ease((index - 45) / 18))
            emblem = ImageEnhance.Brightness(logo).enhance(light)
            emblem.putalpha(ImageChops.multiply(alpha, reveal))
            frame = Image.alpha_composite(frame, emblem)
        frame.save(destination / f"throbber-{index + 1:04d}.png")

    # two-step expects a watermark file. A transparent pixel keeps its separate
    # watermark layer empty while preserving the native recovery dialogs.
    Image.new("RGBA", (1, 1)).save(destination / "watermark.png")


if __name__ == "__main__":
    render(Path(sys.argv[1]))
