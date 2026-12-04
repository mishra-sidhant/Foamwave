"""Encode the print studio's matched PNG captures as two films and a comparison."""
import argparse
from contextlib import ExitStack, contextmanager
from pathlib import Path

import av
from av.video.reformatter import ColorRange, Colorspace, VideoReformatter
from PIL import Image, ImageDraw, ImageFont

LOOKS = ("Celadon", "Vermilion")
SIZE = (1280, 720)
PANEL = (960, 540)
HEADER = 36
COUNT = 210
FPS = 30


@contextmanager
def movie(path, size):
    with av.open(str(path), "w", options={"movflags": "+faststart"}) as container:
        stream = container.add_stream("libx264", rate=FPS)
        stream.width, stream.height = size
        stream.pix_fmt = "yuv420p"
        stream.options = {"crf": "16", "preset": "medium"}
        stream.codec_context.colorspace = 1  # BT.709
        stream.codec_context.color_primaries = 1
        stream.codec_context.color_trc = 13  # sRGB source artwork
        stream.codec_context.color_range = ColorRange.MPEG
        converter = VideoReformatter()

        def add(image):
            frame = converter.reformat(
                av.VideoFrame.from_image(image), format="yuv420p",
                dst_colorspace=Colorspace.ITU709,
                src_color_range=ColorRange.JPEG, dst_color_range=ColorRange.MPEG,
            )
            for packet in stream.encode(frame):
                container.mux(packet)

        yield add
        for packet in stream.encode():
            container.mux(packet)


def encode(frames, output):
    sequence = [f"{i:04d}.png" for i in range(COUNT)]
    for look in LOOKS:
        if sorted(p.name for p in (frames / look).glob("*.png")) != sequence:
            raise ValueError(f"Expected {COUNT} numbered Godot frames for {look}")
    output.mkdir(parents=True, exist_ok=True)
    board = Image.new("RGB", (2 * PANEL[0], HEADER + PANEL[1]), "#17222d")
    try:
        font = ImageFont.truetype("segoeui.ttf", 22)
    except OSError:
        font = ImageFont.load_default(size=22)
    for column, name in enumerate(LOOKS):
        ImageDraw.Draw(board).text((14 + column * PANEL[0], 4), name, font=font, fill="#f1ebd9")
    with ExitStack() as stack:
        films = [stack.enter_context(movie(output / f"{look}.mp4", SIZE)) for look in LOOKS]
        comparison = stack.enter_context(movie(output / "Print-preset-comparison.mp4", board.size))
        for filename in sequence:
            for column, (look, film) in enumerate(zip(LOOKS, films)):
                with Image.open(frames / look / filename) as source:
                    if source.size != SIZE:
                        raise ValueError(f"{look}/{filename} has size {source.size}")
                    image = source.convert("RGB")
                    film(image)
                    board.paste(image.resize(PANEL, Image.Resampling.LANCZOS), (column * PANEL[0], HEADER))
            comparison(board)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("frames", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()
    encode(args.frames, args.output)
