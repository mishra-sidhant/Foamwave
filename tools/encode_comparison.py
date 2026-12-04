"""Encode matched Godot exposures. Requires Pillow and PyAV."""
import argparse
from pathlib import Path
import av
from PIL import Image, ImageDraw, ImageFont

NAMES = ("storm", "hiroshige")
LABELS = ("Photographic storm", "Hiroshige · late sun")
COUNT = 120


def encode(folder, preview, film):
    for name in NAMES:
        names = sorted(p.name for p in (folder / name).glob("*.png"))
        if names != [f"{i:04d}.png" for i in range(COUNT)]:
            raise ValueError(f"Incomplete Godot capture for {name}")
    try:
        font = ImageFont.truetype("segoeui.ttf", 25)
    except OSError:
        font = ImageFont.load_default(size=25)
    header = Image.new("RGB", (1920, 582), "#17222d")
    marker = ImageDraw.Draw(header)
    for j, text in enumerate(LABELS):
        marker.text((18 + j * 960, 4), text, font=font, fill="#f1ebd9")
    small = []
    with av.open(str(film), "w", options={"movflags": "+faststart"}) as container:
        stream = container.add_stream("libx264", rate=30)
        stream.width, stream.height = header.size
        stream.pix_fmt = "yuv420p"
        stream.options = {"crf": "16", "preset": "medium"}
        for i in range(COUNT):
            board = header.copy()
            for j, name in enumerate(NAMES):
                with Image.open(folder / name / f"{i:04d}.png") as image:
                    if image.size != (960, 540):
                        raise ValueError(f"Unexpected Godot capture size {image.size}")
                    board.paste(image.convert("RGB"), (j * 960, 42))
            if i % 2 == 0:
                small.append(board.resize((960, 291), Image.Resampling.LANCZOS))
            for packet in stream.encode(av.VideoFrame.from_image(board)):
                container.mux(packet)
        for packet in stream.encode():
            container.mux(packet)
    durations = [round((i + 1) * 1000 / 15) - round(i * 1000 / 15) for i in range(len(small))]
    small[0].save(preview, save_all=True, append_images=small[1:], loop=0,
                  duration=durations, quality=77, method=4)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path)
    parser.add_argument("preview", type=Path)
    parser.add_argument("film", type=Path)
    args = parser.parse_args()
    encode(args.frames, args.preview, args.film)
