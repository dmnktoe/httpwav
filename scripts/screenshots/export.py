import argparse
from pathlib import Path

from PIL import Image

MAC_CANVAS = (3392, 2014)
MAC_CORNER = (96, 62)
MAC_PICTURE = (2400, 1425)
MAC_WEB_PICTURE = (3200, 1900)
SIZES = {"ios": (540, 1174), "ipad": (1600, 1200), "watch": (416, 496)}
DUO_HEIGHT = 1002
WEBP_QUALITY = 82


def scaled(image, size):
    return image if image.size == size else image.resize(size, Image.Resampling.LANCZOS)


def on_mac_canvas(capture):
    left, top, _, _ = capture.getchannel("A").point(lambda value: 255 if value > 250 else 0).getbbox()
    canvas = Image.new("RGBA", MAC_CANVAS)
    canvas.paste(capture, (MAC_CORNER[0] - left, MAC_CORNER[1] - top))
    return canvas


def save(image, docs, name):
    image.save(docs / f"{name}.png", optimize=True)


def save_web(image, docs, name):
    target = docs / "media" / f"{name}.webp"
    if target.exists():
        image.save(target, quality=WEBP_QUALITY, method=6)


def export_picture(source, docs):
    name = source.stem
    kind = name.split("-")[0]
    image = Image.open(source).convert("RGBA")
    if kind == "mac":
        image = on_mac_canvas(image)
        save(scaled(image, MAC_PICTURE), docs, name)
        image = scaled(image, MAC_WEB_PICTURE)
    else:
        if kind in {"ipad", "duo"} and image.height > image.width:
            image = image.transpose(Image.Transpose.ROTATE_90)
        if kind == "duo":
            size = (round(image.width * DUO_HEIGHT / image.height), DUO_HEIGHT)
        else:
            size = SIZES[kind]
        image = scaled(image, size)
        if kind == "watch":
            image = image.convert("RGB")
        save(image, docs, name)
    save_web(image, docs, name)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("raw", type=Path)
    arguments = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    for source in sorted(arguments.raw.rglob("*.png")):
        if source.stem.startswith("failed-"):
            continue
        export_picture(source, root / "docs")
        print(source.stem)


if __name__ == "__main__":
    main()
