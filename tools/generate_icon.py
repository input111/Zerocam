"""生成零点相机的启动图标源文件。

只依赖 Pillow。运行后在 assets/icon/ 下生成两张 1024x1024 PNG：
- app_icon.png：奶白底，用于 iOS / Android 旧式图标。
- app_icon_foreground.png：透明底，用于 Android Adaptive Icon 前景。
"""

from pathlib import Path

from PIL import Image, ImageDraw

SIZE = 1024
SCALE = 4
BACKGROUND = (250, 250, 249, 255)
INK = (24, 24, 27, 255)
ACCENT = (37, 99, 235, 255)


def draw_mark(image: Image.Image) -> None:
    draw = ImageDraw.Draw(image)
    center = SIZE * SCALE / 2
    mark = 760 * SCALE

    circle_radius = mark * 0.30
    stroke = mark * 0.035
    tick_inner = mark * 0.275
    tick_outer = mark * 0.425
    dot_radius = mark * 0.075

    # 圆环
    draw.ellipse(
        (
            center - circle_radius,
            center - circle_radius,
            center + circle_radius,
            center + circle_radius,
        ),
        outline=INK,
        width=round(stroke),
    )

    # 四向准星
    for dx, dy in ((0, -1), (0, 1), (-1, 0), (1, 0)):
        start = (center + dx * tick_inner, center + dy * tick_inner)
        end = (center + dx * tick_outer, center + dy * tick_outer)
        draw.line((start, end), fill=INK, width=round(stroke))
        cap = stroke / 2
        draw.ellipse(
            (start[0] - cap, start[1] - cap, start[0] + cap, start[1] + cap),
            fill=INK,
        )
        draw.ellipse(
            (end[0] - cap, end[1] - cap, end[0] + cap, end[1] + cap),
            fill=INK,
        )

    # 蓝色圆心
    draw.ellipse(
        (
            center - dot_radius,
            center - dot_radius,
            center + dot_radius,
            center + dot_radius,
        ),
        fill=ACCENT,
    )


def render(background: tuple[int, int, int, int] | None) -> Image.Image:
    big = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), background or (0, 0, 0, 0))
    draw_mark(big)
    return big.resize((SIZE, SIZE), Image.LANCZOS)


def main() -> None:
    root = Path(__file__).resolve().parents[1]
    target = root / "assets" / "icon"
    target.mkdir(parents=True, exist_ok=True)
    render(BACKGROUND).save(target / "app_icon.png")
    render(None).save(target / "app_icon_foreground.png")
    print(f"icons written to {target}")


if __name__ == "__main__":
    main()
