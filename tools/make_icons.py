import argparse
import io
import os

from PIL import Image, ImageDraw

try:
    import oxipng
except ImportError:
    oxipng = None

DESKTOP_SIZES = [16, 24, 32, 48, 64, 128, 256, 512]
ANDROID_DENSITIES = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}
LAYER_DP = 108
IMAGE_DP = 80
LEGACY_DP = 48
SUPERSAMPLE = 4

ADAPTIVE_XML = """<?xml version="1.0" encoding="utf-8"?>
<adaptive-icon xmlns:android="http://schemas.android.com/apk/res/android">
    <background android:drawable="@mipmap/ic_launcher_background" />
    <foreground android:drawable="@mipmap/ic_launcher_foreground" />
</adaptive-icon>
"""


def save_png(image, path):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    buffer = io.BytesIO()
    image.save(buffer, "PNG", optimize=True)
    data = buffer.getvalue()
    if oxipng is not None:
        try:
            data = oxipng.optimize_from_memory(data, level=4, strip=oxipng.StripChunks.safe())
        except Exception:
            pass
    with open(path, "wb") as file:
        file.write(data)


def save_webp(image, path, quality):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    image.save(path, "WEBP", quality=quality, method=6)


def resize(image, size):
    return image.resize((size, size), Image.LANCZOS)


def mask(size, radius):
    big = size * SUPERSAMPLE
    shape = Image.new("L", (big, big), 0)
    draw = ImageDraw.Draw(shape)
    if radius is None:
        draw.ellipse((0, 0, big - 1, big - 1), fill=255)
    else:
        draw.rounded_rectangle((0, 0, big - 1, big - 1), radius=radius * SUPERSAMPLE, fill=255)
    return shape.resize((size, size), Image.LANCZOS)


def masked(image, size, radius):
    result = resize(image, size).convert("RGBA")
    result.putalpha(mask(size, radius))
    return result


def gradient(image, size):
    column = image.convert("RGB").resize((1, image.height), Image.BOX)
    edge = column.resize((1, size), Image.LANCZOS)
    return edge.resize((size, size), Image.NEAREST)


def build_desktop(source, output):
    folder = os.path.join(output, "desktop")
    for size in DESKTOP_SIZES:
        save_png(resize(source, size), os.path.join(folder, f"icon{size}.png"))
    save_png(resize(source, 1024), os.path.join(folder, "iconOG.png"))


def build_android(source, output, quality):
    folder = os.path.join(output, "android")
    anydpi = os.path.join(folder, "mipmap-anydpi-v26")
    os.makedirs(anydpi, exist_ok=True)
    for name in ("ic_launcher.xml", "ic_launcher_round.xml"):
        with open(os.path.join(anydpi, name), "w", encoding="utf-8", newline="\n") as file:
            file.write(ADAPTIVE_XML)

    for density, scale in ANDROID_DENSITIES.items():
        mipmap = os.path.join(folder, f"mipmap-{density}")
        layer = round(LAYER_DP * scale)
        inner = round(IMAGE_DP * scale)
        legacy = round(LEGACY_DP * scale)

        foreground = Image.new("RGBA", (layer, layer), (0, 0, 0, 0))
        offset = (layer - inner) // 2
        foreground.paste(resize(source, inner).convert("RGBA"), (offset, offset))
        save_webp(foreground, os.path.join(mipmap, "ic_launcher_foreground.webp"), quality)

        background = gradient(source, inner)
        background = background.resize((layer, layer), Image.LANCZOS)
        save_webp(background, os.path.join(mipmap, "ic_launcher_background.webp"), quality)

        save_webp(masked(source, legacy, legacy * 0.18), os.path.join(mipmap, "ic_launcher.webp"), quality)
        save_webp(masked(source, legacy, None), os.path.join(mipmap, "ic_launcher_round.webp"), quality)


def folder_size(path):
    total = 0
    for root, _, files in os.walk(path):
        for name in files:
            total += os.path.getsize(os.path.join(root, name))
    return total


def main():
    parser = argparse.ArgumentParser(description="Generate every game icon from one square image")
    parser.add_argument("image", help="Square source image, 1024x1024 or bigger is best")
    parser.add_argument("--output", default="icons", help="Folder that receives the icons")
    parser.add_argument("--quality", type=int, default=92, help="WebP quality of the Android icons")
    options = parser.parse_args()

    source = Image.open(options.image)
    source.load()
    if source.width != source.height:
        side = min(source.width, source.height)
        left = (source.width - side) // 2
        top = (source.height - side) // 2
        source = source.crop((left, top, left + side, top + side))
    if source.mode == "RGBA" and source.getchannel("A").getextrema()[0] == 255:
        source = source.convert("RGB")
    elif source.mode not in ("RGB", "RGBA"):
        source = source.convert("RGBA")

    build_desktop(source, options.output)
    build_android(source, options.output, options.quality)

    print(f"Icons written to {options.output} ({folder_size(options.output) / 1024:.1f} KB)")


if __name__ == "__main__":
    main()
