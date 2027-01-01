#!/usr/bin/env python3
"""高考3500词图标：深蓝底 + 白色 3500 + WORDS 小字。各尺寸 PNG + .b64。"""
import base64
import pathlib

from PIL import Image, ImageDraw, ImageFont

HERE = pathlib.Path(__file__).parent
SIZES = [120, 152, 167, 180, 1024]
FONT_CANDIDATES = [
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
]


def font(size):
    for path in FONT_CANDIDATES:
        if pathlib.Path(path).exists():
            return ImageFont.truetype(path, size)
    return ImageFont.load_default()


def draw(size):
    img = Image.new("RGB", (size, size), (18, 38, 84))  # 深蓝
    d = ImageDraw.Draw(img)
    # 底部金色横线
    d.rectangle([0, int(size * 0.86), size, int(size * 0.90)], fill=(232, 184, 75))
    main = font(int(size * 0.34))
    d.text((size / 2, size * 0.42), "3500", font=main, fill=(255, 255, 255), anchor="mm")
    sub = font(int(size * 0.11))
    d.text((size / 2, size * 0.68), "WORDS", font=sub, fill=(170, 195, 240), anchor="mm")
    return img


for size in SIZES:
    out = HERE / f"icon-{size}.png"
    draw(size).save(out)
    (HERE / f"icon-{size}.png.b64").write_text(base64.b64encode(out.read_bytes()).decode())
    print(out, size)
