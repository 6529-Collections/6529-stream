#!/usr/bin/env python3
"""Draws the SVG media of the Sepolia works files in this folder.

    python script/sepolia/works/make_art.py

writes art/<name>.svg, one per work, always the same bytes (each drawing has a fixed seed), so
the files in the repository can be re-derived. Each file is a single line of ASCII with no text
element, on a 1000 x 1000 canvas with its own background, and stays under MAX_BYTES so that
flows.ps1 can send it to the content store as one chunk in one `cast send`.
"""
import math
import random
from pathlib import Path

ART = Path(__file__).resolve().parent / "art"
# One writeChunk through `cast send` on Windows: flows.ps1 allows 30,000 characters of calldata.
MAX_BYTES = 14_500
TAU = 2 * math.pi


def even(v):
    """The nearest even integer: midpoints of even points are whole numbers."""
    return 2 * round(v / 2)


def pair(x, y):
    return f"{x}{y}" if y < 0 else f"{x} {y}"


def spline(points, closed=False):
    """A smooth path along `points` (even integers): a quadratic B-spline through the
    midpoints, written with relative `t` commands, which are exact for whole midpoints."""
    if closed:
        points = points + points[:2]
    mids = [((a[0] + b[0]) // 2, (a[1] + b[1]) // 2) for a, b in zip(points, points[1:])]
    d = f"M{pair(*mids[0])}Q{pair(*points[1])} {pair(*mids[1])}"
    for a, b in zip(mids[1:], mids[2:]):
        d += "t" + pair(b[0] - a[0], b[1] - a[1])
    return d + ("Z" if closed else "")


def waves(rng, count, low, high):
    """A smooth pseudo-random function: `count` sines with wavelengths between low and high."""
    terms = [(TAU / rng.uniform(low, high), rng.uniform(0, TAU), rng.uniform(0.5, 1)) for _ in range(count)]
    total = sum(t[2] for t in terms)
    return lambda v: sum(a * math.sin(f * v + p) for f, p, a in terms) / total


def mix(a, b, t):
    """The color between hex colors a and b at t (0 to 1)."""
    ca, cb = (int(a[i:i + 2], 16) for i in (1, 3, 5)), (int(b[i:i + 2], 16) for i in (1, 3, 5))
    return "#" + "".join(f"{round(x + (y - x) * t):02x}" for x, y in zip(ca, cb))


def svg(background, body, defs=""):
    return (
        '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1000 1000">'
        + (f"<defs>{defs}</defs>" if defs else "")
        + f'<rect width="1000" height="1000" fill="{background}"/>{body}</svg>'
    )


def tidewater(rng):
    """A layered landscape at dusk: seven ridges under a low sun."""
    defs = (
        '<linearGradient id="s" x2="0" y2="1"><stop offset="0" stop-color="#2b2f5e"/>'
        '<stop offset=".45" stop-color="#c9596b"/><stop offset=".7" stop-color="#f6a66b"/>'
        '<stop offset="1" stop-color="#fbd9a0"/></linearGradient>'
    )
    body = '<rect width="1000" height="700" fill="url(#s)"/><circle cx="660" cy="470" r="92" fill="#fff1cf"/>'
    layers = 7
    for k in range(layers):
        t = k / (layers - 1)
        base, height = 520 + 62 * k, 36 + 16 * k
        shape = waves(rng, 4, 240 - 14 * k, 900)
        ridge = [(x, even(base + height * shape(x))) for x in range(-80, 1081, 40)]
        fill = mix("#e8937c", "#1c1838", t ** 0.8)
        body += f'<path fill="{fill}" d="{spline(ridge)}V1000H0Z"/>'
    return svg("#1c1838", body, defs)


def meridian_drift(rng):
    """A plotter drawing: evenly spaced ink lines along the level curves of a slow field, so
    the lines turn around its hills and hollows and never cross."""
    terms = [(rng.uniform(0, TAU), TAU / rng.uniform(420, 900), rng.uniform(0, TAU)) for _ in range(5)]

    def direction(x, y):
        # A quarter turn from the field's gradient: along its level curve.
        gx = sum(f * math.cos(t) * math.cos(f * (x * math.cos(t) + y * math.sin(t)) + p) for t, f, p in terms)
        gy = sum(f * math.sin(t) * math.cos(f * (x * math.cos(t) + y * math.sin(t)) + p) for t, f, p in terms)
        norm = math.hypot(gx, gy) or 1
        return -gy / norm, gx / norm

    gap, taken = 26, {}

    def free(x, y, own, reach):
        cx, cy = int(x // gap), int(y // gap)
        for i in range(cx - 1, cx + 2):
            for j in range(cy - 1, cy + 2):
                for px, py, line in taken.get((i, j), ()):
                    if line != own and math.hypot(x - px, y - py) < reach:
                        return False
        return True

    def trace(x, y, sign, own):
        points = []
        for _ in range(90):
            dx, dy = direction(x, y)
            x, y = x + 12 * sign * dx, y + 12 * sign * dy
            if not (60 <= x <= 940 and 60 <= y <= 940) or not free(x, y, own, 0.6 * gap):
                break
            points.append((x, y))
        return points

    groups = {("#1d2b4f", 3): [], ("#1d2b4f", 7): [], ("#d9472f", 7): [], ("#d9a13b", 7): []}
    styles, budget = list(groups), 1850
    for own in range(4000):
        x, y = rng.uniform(60, 940), rng.uniform(60, 940)
        if not free(x, y, own, gap):
            continue
        line = trace(x, y, -1, own)[::-1] + [(x, y)] + trace(x, y, 1, own)
        for px, py in line:
            taken.setdefault((int(px // gap), int(py // gap)), []).append((px, py, own))
        knots = [(even(px), even(py)) for px, py in line[::3]]
        if len(knots) < 5 or len(knots) > budget:
            continue
        budget -= len(knots)
        groups[rng.choices(styles, (66, 16, 11, 7))[0]].append(spline(knots))
    body = '<g fill="none" stroke-linecap="round">'
    for (color, width), lines in groups.items():
        body += f'<path stroke="{color}" stroke-width="{width}" d="{"".join(lines)}"/>'
    return svg("#f1e8d5", body + "</g>")


def loom(rng):
    """A weave: one tile of banded quarter circles, one corner laid over the other, turned or
    not, over a 10 x 10 grid."""
    under = "M25 0A25 25 0 0 1 0 25M50 0A50 50 0 0 1 0 50M75 0A75 75 0 0 1 0 75"
    over = "M100 25A75 75 0 0 0 25 100M100 50A50 50 0 0 0 50 100M100 75A25 25 0 0 0 75 100"
    defs = (
        f'<g id="a" fill="none"><path stroke="currentColor" stroke-width="9" d="{under}"/>'
        '<path fill="#17352f" d="M100 14A86 86 0 0 0 14 100H100Z"/>'
        f'<path stroke="currentColor" stroke-width="9" d="{over}"/></g>'
        '<use id="b" href="#a" transform="rotate(90 50 50)"/>'
    )
    body = '<g color="#f0e2c2">'
    for row in range(10):
        for col in range(10):
            accent = ' color="#e9a63a"' if rng.random() < 0.16 else ""
            body += f'<use href="#{rng.choice("ab")}" x="{100 * col}" y="{100 * row}"{accent}/>'
    return svg("#17352f", body + "</g>", defs)


def growth_rings(rng):
    """Nested rings around an off-center heart, like the end grain of a trunk."""
    wobble = [(k, rng.uniform(0, TAU), w) for k, w in ((2, 0.5), (3, 0.3), (5, 0.14), (7, 0.06))]
    cx, cy, count = 430, 540, 30
    body = ""
    for i in range(count, 0, -1):
        radius = 16 + 26 * i + 0.22 * i * i
        depth = 0.03 + 0.13 * i / count
        ring = []
        for s in range(26):
            theta = TAU * s / 26
            r = radius * (1 + depth * sum(w * math.sin(k * theta + p) for k, p, w in wobble))
            ring.append((even(cx + r * math.cos(theta)), even(cy + r * math.sin(theta))))
        fill = mix("#b9472e", "#8f2f22", (i % 5) / 4) if i > 1 else "#f3dfc1"
        width = 7 if i % 5 == 0 else 3
        body += f'<path fill="{fill}" stroke-width="{width}" d="{spline(ring, True)}"/>'
    return svg("#8f2f22", f'<g stroke="#f3dfc1">{body}</g>')


def paper_moons(rng):
    """Packed discs in five colors on a pale sheet; some carry a smaller disc inside."""
    palette = ["#22344f", "#ee866a", "#e6b63a", "#3b8c88", "#fbf7ee"]
    placed, groups = [], {color: "" for color in palette}
    for radius in [150, 118, 96, 84] + [64] * 5 + [44] * 12 + [28] * 34 + [16] * 80 + [9] * 150:
        for _ in range(400):
            x, y = rng.uniform(50 + radius, 950 - radius), rng.uniform(50 + radius, 950 - radius)
            if all(math.hypot(x - px, y - py) >= radius + pr + 7 for px, py, pr in placed):
                break
        else:
            continue
        placed.append((x, y, radius))
        color = rng.choice(palette)
        groups[color] += f'<circle cx="{round(x)}" cy="{round(y)}" r="{radius}"/>'
        if radius >= 28 and rng.random() < 0.55:
            inner = rng.choice([c for c in palette if c != color])
            shift = radius * 0.22
            groups[inner] += (
                f'<circle cx="{round(x + rng.uniform(-shift, shift))}" '
                f'cy="{round(y + rng.uniform(-shift, shift))}" r="{round(radius * 0.5)}"/>'
            )
    body = "".join(f'<g fill="{color}">{circles}</g>' for color, circles in groups.items())
    return svg("#dfe6e6", body)


def interference(rng):
    """Two ringed discs that overlap; the rings brighten where they cross."""
    body = ""
    for color, cx, cy in (("#ff5a52", 411, 411), ("#27d3c4", 589, 589)):
        rings = "".join(f'<circle cx="{cx}" cy="{cy}" r="{r}"/>' for r in range(13, 360, 26))
        body += f'<g stroke="{color}" style="mix-blend-mode:screen">{rings}</g>'
    return svg("#0b0e1a", f'<g fill="none" stroke-width="9">{body}</g>')


def sundial(rng):
    """Four rings of unequal wedges, each ring cut at its own angles, around a small disc."""
    palette = ["#e4572e", "#f0a531", "#17324d", "#f6efe0", "#4f9d92", "#c93a4a"]
    body, last = '<circle cx="500" cy="500" r="446" fill="#17324d"/>', None
    for radius in (430, 330, 228, 130):
        angle = rng.uniform(0, TAU)
        end = angle + TAU
        while angle < end - 1e-9:
            span = min(rng.uniform(0.14, 0.62), end - angle)
            if end - angle - span < 0.14:
                span = end - angle
            color = rng.choice([c for c in palette if c != last])
            last = color
            x1, y1 = 500 + radius * math.cos(angle), 500 + radius * math.sin(angle)
            x2, y2 = 500 + radius * math.cos(angle + span), 500 + radius * math.sin(angle + span)
            body += (
                f'<path fill="{color}" d="M500 500L{x1:.1f} {y1:.1f}'
                f'A{radius} {radius} 0 0 1 {x2:.1f} {y2:.1f}Z"/>'
            )
            angle += span
    body += '<circle cx="500" cy="500" r="52" fill="#f6efe0"/><circle cx="500" cy="500" r="18" fill="#17324d"/>'
    return svg("#f6efe0", body)


def dots(points):
    """Round dots as zero-length strokes of one path, for a stroke with round caps."""
    return "".join(f"M{pair(round(x), round(y))}h0" for x, y in points)


def harbor_lights(rng):
    """A harbor at night: lights along the far shore, each above its broken reflection."""
    horizon = 540
    defs = (
        '<linearGradient id="s" x2="0" y2="1"><stop offset="0" stop-color="#060a1c"/>'
        '<stop offset="1" stop-color="#22306a"/></linearGradient>'
        '<linearGradient id="w" x2="0" y2="1"><stop offset="0" stop-color="#0a102c" stop-opacity="0"/>'
        '<stop offset="1" stop-color="#0a102c"/></linearGradient>'
    )
    body = f'<rect width="1000" height="{horizon}" fill="url(#s)"/>'
    stars = [(rng.uniform(0, 1000), rng.uniform(0, horizon - 130)) for _ in range(80)]
    body += f'<path stroke="#cdd5ff" stroke-width="3" stroke-linecap="round" opacity=".6" d="{dots(stars)}"/>'
    body += '<circle cx="770" cy="150" r="44" fill="#f4eeda"/>'
    shape = waves(rng, 3, 300, 900)
    shore = [(x, even(horizon - 30 - 18 * shape(x))) for x in range(-80, 1081, 40)]
    body += f'<path fill="#080c22" d="{spline(shore)}V{horizon}H0Z"/>'
    palette = ["#ffd27a", "#ffb35c", "#ff7a59", "#8fe6d2", "#fff3d6"]
    places = [x + rng.randint(-22, 22) for x in range(80, 921, 84)]
    reflections = ""
    for x in places + [770]:
        moon = x == 770
        color, size = ("#f4eeda", 8) if moon else (rng.choice(palette), rng.choice((6, 7, 9)))
        if not moon:
            body += f'<circle cx="{x}" cy="{horizon - rng.randint(6, 16)}" r="{size}" fill="{color}"/>'
        d = ""
        for j in range(18 if moon else rng.randint(10, 17)):
            half = (16 if moon else 5) + 2.4 * j + rng.uniform(0, 6)
            cx = x + rng.uniform(-1, 1) * (1 + 1.3 * j)
            d += f"M{round(cx - half)} {horizon + 16 + 25 * j}h{round(2 * half)}"
        reflections += f'<path stroke="{color}" stroke-width="{size}" d="{d}"/>'
    body += f'<g stroke-linecap="round">{reflections}</g>'
    body += f'<rect y="{horizon}" width="1000" height="{1000 - horizon}" fill="url(#w)"/>'
    return svg("#0a102c", body, defs)


def seed_head(rng):
    """A sunflower head: seeds one golden angle apart, larger and paler toward the rim."""
    golden = math.pi * (3 - math.sqrt(5))
    turn = rng.uniform(0, TAU)
    bands = [
        (40, "#8f3a12", 10), (110, "#b34d17", 13), (210, "#d2661b", 16), (330, "#e8851f", 19),
        (470, "#f2a61f", 22), (620, "#f7c948", 25), (760, "#fbe6a2", 27),
    ]
    body, first = "", 1
    for last, color, width in bands:
        seeds = [
            (500 + 16.4 * math.sqrt(n) * math.cos(n * golden + turn), 500 + 16.4 * math.sqrt(n) * math.sin(n * golden + turn))
            for n in range(first, last + 1)
        ]
        body += f'<path stroke="{color}" stroke-width="{width}" d="{dots(seeds)}"/>'
        first = last + 1
    return svg("#14261f", f'<g stroke-linecap="round">{body}</g>')


def quilt(rng):
    """A patchwork of half-square triangles: one quarter, mirrored left to right and top to
    bottom, with the seams left showing."""
    palette = ["#1f3a5f", "#b5472f", "#e3b23c", "#f6efdf", "#6f8f72"]
    count, size, origin = 8, 110, 60
    quarter = [
        [(rng.randint(0, 1), rng.randint(0, 1), *rng.sample(palette, 2)) for _ in range(count // 2)]
        for _ in range(count // 2)
    ]
    groups = {color: "" for color in palette}
    for row in range(count):
        for col in range(count):
            flip_x, flip_y = col >= count // 2, row >= count // 2
            sx, sy, first, second = quarter[count - 1 - row if flip_y else row][count - 1 - col if flip_x else col]
            sx, sy = sx ^ flip_x, sy ^ flip_y
            for color, cx, cy in ((first, sx, sy), (second, 1 - sx, 1 - sy)):
                # The triangle in corner (cx, cy) of the cell: along the edge, then back across.
                dx, dy = (1 - 2 * cx) * size, (1 - 2 * cy) * size
                x, y = origin + size * (col + cx), origin + size * (row + cy)
                groups[color] += f"M{x} {y}h{dx}l{pair(-dx, dy)}z"
    body = "".join(f'<path fill="{color}" d="{d}"/>' for color, d in groups.items())
    return svg("#e9dfc8", f'<g stroke="#e9dfc8" stroke-width="5" stroke-linejoin="round">{body}</g>')


def ridgeline(rng):
    """Ridgelines from back to front, each hiding the ones behind it, tallest near the middle."""
    count, body = 30, ""
    for k in range(count):
        base = 210 + 22 * k
        rough, drift = waves(rng, 5, 50, 170), rng.uniform(-70, 70)
        ridge = []
        for x in range(-52, 1053, 26):
            peak = math.exp(-(((x - 500 - drift) / 170) ** 2)) + 0.35 * math.exp(-(((x - 500 + 2 * drift) / 60) ** 2))
            ridge.append((x, even(base - 4 * rough(x + 9) - 120 * peak * (0.55 + 0.45 * abs(rough(x))))))
        stroke = mix("#f2b880", "#8fd6cf", k / (count - 1))
        body += f'<path stroke="{stroke}" d="{spline(ridge)}V1040H-40Z"/>'
    return svg("#10151c", f'<g fill="#10151c" stroke-width="4" stroke-linejoin="round">{body}</g>')


def primer(rng):
    """Thirty-six cells, each one ground and one figure: a disc, a half, a quarter or a leaf."""
    palette = ["#1f3b73", "#e4572e", "#f2b632", "#f4ecd8", "#2a9d8f", "#22223b"]
    size, origin, half = 150, 50, 75
    body, above = "", [None] * 6
    for row in range(6):
        left = None
        for col in range(6):
            x, y = origin + size * col, origin + size * row
            ground = rng.choice([c for c in palette if c not in (left, above[col])])
            figure = rng.choice([c for c in palette if c != ground])
            left = above[col] = ground
            body += f'<path fill="{ground}" d="M{x} {y}h{size}v{size}h-{size}z"/>'
            kind, sx, sy = rng.choice("dhhqqql"), rng.randint(0, 1), rng.randint(0, 1)
            if kind == "d":
                d = f"M{x + half} {y + 15}a60 60 0 0 1 0 120a60 60 0 0 1 0-120z"
            elif kind == "h" and sx:
                d = f"M{x} {y + size * sy}a{half} {half} 0 0 {sy} {size} 0z"
            elif kind == "h":
                d = f"M{x + size * sy} {y}a{half} {half} 0 0 {1 - sy} 0 {size}z"
            elif kind == "q":
                dx, dy = (1 - 2 * sx) * size, (1 - 2 * sy) * size
                d = f"M{x + size * sx} {y + size * sy}h{dx}a{size} {size} 0 0 {int(sx == sy)} {pair(-dx, dy)}z"
            else:
                d = f"M{x + size * sx} {y}a{size} {size} 0 0 {1 - sx} {pair((1 - 2 * sx) * size, size)}a{size} {size} 0 0 {1 - sx} {pair((2 * sx - 1) * size, -size)}z"
            body += f'<path fill="{figure}" d="{d}"/>'
    return svg("#f4ecd8", body)


def murmuration(rng):
    """A flock at dusk: about a thousand birds as dots along one turning ribbon of air."""
    defs = (
        '<linearGradient id="s" x2="0" y2="1"><stop offset="0" stop-color="#5d5f9c"/>'
        '<stop offset=".55" stop-color="#f1a98b"/><stop offset="1" stop-color="#fde2ae"/></linearGradient>'
    )
    sizes = {4: [], 6: [], 9: []}
    while sum(len(birds) for birds in sizes.values()) < 1240:
        u = rng.gauss(0.6, 0.23)
        if not 0 <= u <= 1:
            continue
        a = TAU * (0.95 * u + 0.08)
        cx, cy = 90 + 820 * u, 440 + 190 * math.sin(a) - 110 * u
        slope = 190 * math.cos(a) * TAU * 0.95 - 110
        nx, ny = -slope / math.hypot(820, slope), 820 / math.hypot(820, slope)
        width = 14 + 230 * math.exp(-(((u - 0.66) / 0.2) ** 2)) + 40 * math.sin(math.pi * u)
        off = rng.gauss(0, 0.42) * width
        sizes[rng.choices((4, 6, 9), (5, 4, 1))[0]].append((cx + off * nx + rng.gauss(0, 5), cy + off * ny + rng.gauss(0, 5)))
    body = '<rect width="1000" height="1000" fill="url(#s)"/><g stroke="#1b1a38" stroke-linecap="round">'
    for width, birds in sizes.items():
        body += f'<path stroke-width="{width}" d="{dots(birds)}"/>'
    shape = waves(rng, 4, 90, 420)
    trees = [(x, even(905 - 26 * shape(x))) for x in range(-80, 1081, 40)]
    body += f'</g><path fill="#1b1a38" d="{spline(trees)}V1000H0Z"/>'
    return svg("#fde2ae", body, defs)


def plaid(rng):
    """A tartan: one run of bands, mirrored, then woven across itself at a right angle."""
    green, navy, red, gold, cream = "#1f5a41", "#14223d", "#a8322a", "#e8b93c", "#f1e7d0"
    run = [(green, 120), (navy, 40), (green, 16), (red, 24), (navy, 90), (gold, 8), (navy, 30), (cream, 10), (red, 110), (navy, 12), (red, 40)]
    if rng.random() < 0.5:
        run.reverse()
    bands, x = "", 0
    for color, width in run + run[::-1]:
        bands += f'<path fill="{color}" d="M{x} 0h{width}v1000h-{width}z"/>'
        x += width
    defs = f'<g id="a" opacity=".62">{bands}</g>'
    return svg(cream, '<use href="#a"/><use href="#a" transform="matrix(0 1 1 0 0 0)"/>', defs)


def seigaiha(rng):
    """The wave pattern of overlapping scales, row over row, with a few scales in other colors."""
    rings = "".join(f'<circle r="{r}" fill="{"currentColor" if r == 98 else "none"}"/>' for r in (98, 78, 58, 38, 18))
    defs = f'<g id="a" stroke="#f1e6d0" stroke-width="7">{rings}</g>'
    body = '<g color="#22305c">'
    for row in range(22):
        for col in range(7):
            pick = rng.random()
            accent = ' color="#e07a5f"' if pick < 0.07 else ' color="#3d5a80"' if pick < 0.2 else ""
            body += f'<use href="#a" x="{200 * col - 100 * (row % 2)}" y="{50 * row}"{accent}/>'
    return svg("#22305c", body + "</g>", defs)


def tumbling_blocks(rng):
    """The quilt pattern of stacked cubes, lit from above, with a few lids in another color."""
    sides = '<path fill="#28435a" d="M-60-35l60 35v70l-60-35z"/><path fill="#7fb7b2" d="M60-35l-60 35v70l60-35z"/>'
    defs = f'<g id="a"><path fill="currentColor" d="M0-70l60 35-60 35-60-35z"/>{sides}</g>'
    body = '<g color="#f4e9cd">'
    for row in range(11):
        for col in range(10):
            accent = ' color="#f2762e"' if rng.random() < 0.1 else ""
            body += f'<use href="#a" x="{120 * col - 60 * (row % 2)}" y="{105 * row}"{accent}/>'
    return svg("#28435a", body + "</g>", defs)


def night_shift(rng):
    """Three buildings after dark, with some of the windows lit."""
    lit = ["#ffd166", "#ffe8b0", "#f4a261", "#8ecae6"]
    groups = {color: "" for color in ["#232b4d"] + lit}
    walls = ""
    for left, top, cols, wall in ((0, 360, 3, "#161c36"), (270, 130, 6, "#1a2140"), (760, 250, 3, "#141930")):
        width = 240 if cols == 3 else 470
        walls += f'<path fill="{wall}" d="M{left} {top}h{width}v{1000 - top}h-{width}z"/>'
        for row in range((1000 - top - 30) // 66):
            for col in range(cols):
                color = rng.choices(["#232b4d"] + lit, (60, 16, 9, 9, 6))[0]
                groups[color] += f"M{left + 30 + 72 * col} {top + 34 + 66 * row}h44v40h-44z"
    stars = [(rng.uniform(0, 1000), rng.uniform(0, 330)) for _ in range(46)]
    body = f'<path stroke="#cdd5ff" stroke-width="3" stroke-linecap="round" opacity=".6" d="{dots(stars)}"/>'
    body += '<circle cx="150" cy="170" r="40" fill="#f4eeda"/>' + walls
    body += "".join(f'<path fill="{color}" d="{d}"/>' for color, d in groups.items())
    return svg("#0b1024", body)


def guilloche(rng):
    """An engraver's rosette: three wavy rings, each drawn again and again a few degrees on."""

    def ring(radius, depth, lobes):
        knots = []
        for s in range(12 * lobes):
            theta = TAU * s / (12 * lobes)
            r = radius * (1 + depth * math.cos(lobes * theta))
            knots.append((even(500 + r * math.cos(theta)), even(500 + r * math.sin(theta))))
        return spline(knots, True)

    turn = rng.choice((1, 2, 3))
    defs = f'<path id="a" d="{ring(330, 0.3, 8)}"/><path id="b" d="{ring(170, 0.42, 5)}"/><path id="c" d="{ring(452, 0.03, 16)}"/>'
    body = ""
    for name, color, lobes, copies in (("c", "#7fb8a4", 16, 6), ("a", "#e6cf8b", 8, 15), ("b", "#f6efdc", 5, 12)):
        uses = "".join(
            f'<use href="#{name}" transform="rotate({360 / lobes / copies * k + turn:g} 500 500)"/>'
            for k in range(copies)
        )
        body += f'<g stroke="{color}">{uses}</g>'
    return svg("#0f2e2a", f'<g fill="none" stroke-width="2.5">{body}</g>', defs)


def small_constellations(rng):
    """Six invented constellations over a field of faint stars."""
    defs = (
        '<linearGradient id="s" x2="0" y2="1"><stop offset="0" stop-color="#070a1d"/>'
        '<stop offset="1" stop-color="#1d2258"/></linearGradient>'
    )
    body = '<rect width="1000" height="1000" fill="url(#s)"/><g stroke-linecap="round">'
    for width, count, opacity in ((3, 170, 0.45), (5, 60, 0.6)):
        faint = [(rng.uniform(10, 990), rng.uniform(10, 990)) for _ in range(count)]
        body += f'<path stroke="#aab6f2" stroke-width="{width}" opacity="{opacity}" d="{dots(faint)}"/>'
    lines, stars = "", {12: [], 18: []}
    for k in range(6):
        x, y = 190 + 310 * (k % 3) + rng.uniform(-50, 50), 280 + 440 * (k // 3) + rng.uniform(-60, 60)
        heading, figure = rng.uniform(0, TAU), []
        for _ in range(rng.randint(4, 7)):
            figure.append((round(x), round(y)))
            heading += rng.uniform(-1.3, 1.3)
            step = rng.uniform(60, 120)
            x, y = min(950, max(50, x + step * math.cos(heading))), min(950, max(50, y + step * math.sin(heading)))
        lines += "M" + "L".join(pair(*p) for p in figure)
        for p in figure:
            stars[rng.choices((12, 18), (3, 1))[0]].append(p)
    body += f'<path fill="none" stroke="#aab6f2" stroke-width="2" opacity=".7" d="{lines}"/>'
    for width, group in stars.items():
        body += f'<path stroke="#fff4cf" stroke-width="{width}" d="{dots(group)}"/>'
    return svg("#070a1d", body + "</g>", defs)


def monsoon(rng):
    """Rain in three weights, all falling the same way, with a few warm drops among it."""
    defs = (
        '<linearGradient id="s" x2="0" y2="1"><stop offset="0" stop-color="#17454e"/>'
        '<stop offset="1" stop-color="#0a1f26"/></linearGradient>'
    )
    body = '<rect width="1000" height="1000" fill="url(#s)"/><g stroke-linecap="round">'
    for color, width, count, length in (("#2f7f9a", 3, 250, 44), ("#86c9d9", 5, 150, 70), ("#eaf5f1", 7, 60, 96), ("#f28f3b", 7, 9, 96)):
        d = ""
        for _ in range(count):
            fall = round(length * rng.uniform(0.7, 1.2))
            d += f"M{rng.randint(-20, 1060)} {rng.randint(-60, 1000)}l{pair(-round(0.3 * fall), fall)}"
        body += f'<path stroke="{color}" stroke-width="{width}" d="{d}"/>'
    return svg("#0a1f26", body + "</g>", defs)


def nine_rooms(rng):
    """Nine squares within squares, each set low in the one around it, each room in four colors."""
    rooms = [
        ("#f6bd60", "#f28482", "#c8553d", "#5e2b24"), ("#cfe1d5", "#84a59d", "#3f6f69", "#17363a"),
        ("#f7ede2", "#f5cac3", "#e0937f", "#a8483a"), ("#22223b", "#4a4e69", "#9a8c98", "#f2e9e4"),
        ("#264653", "#2a9d8f", "#8ecfb3", "#f1f0cc"), ("#e9c46a", "#f4a261", "#e76f51", "#7d2e2a"),
        ("#3d348b", "#7678ed", "#f7b801", "#f35b04"), ("#f1faee", "#a8dadc", "#457b9d", "#1d3557"),
        ("#582f0e", "#936639", "#c2c5aa", "#f3efe0"),
    ]
    rng.shuffle(rooms)
    body = ""
    for k, room in enumerate(rooms):
        x, y = 40 + 320 * (k % 3), 40 + 320 * (k // 3)
        if rng.random() < 0.5:
            room = room[::-1]
        for step, color in enumerate(room):
            side = 280 - 68 * step
            body += f'<path fill="{color}" d="M{x + 34 * step} {y + 48 * step}h{side}v{side}h-{side}z"/>'
    return svg("#efe9dc", body)


WORKS = {
    # The seven drawings of the r11 works files.
    "tidewater": (tidewater, 11),
    "meridian-drift": (meridian_drift, 4),
    "loom": (loom, 7),
    "growth-rings": (growth_rings, 3),
    "paper-moons": (paper_moons, 5),
    "interference": (interference, 1),
    "sundial": (sundial, 2),
    # The fourteen drawings of the r12 works files.
    "harbor-lights": (harbor_lights, 6),
    "seed-head": (seed_head, 1),
    "quilt": (quilt, 12),
    "ridgeline": (ridgeline, 8),
    "primer": (primer, 5),
    "murmuration": (murmuration, 3),
    "plaid": (plaid, 2),
    "seigaiha": (seigaiha, 9),
    "tumbling-blocks": (tumbling_blocks, 4),
    "night-shift": (night_shift, 7),
    "guilloche": (guilloche, 1),
    "small-constellations": (small_constellations, 10),
    "monsoon": (monsoon, 13),
    "nine-rooms": (nine_rooms, 2),
}


def main():
    ART.mkdir(exist_ok=True)
    for name, (draw, seed) in WORKS.items():
        data = draw(random.Random(seed)).encode("ascii")
        if len(data) > MAX_BYTES:
            raise SystemExit(f"{name}: {len(data)} bytes, over {MAX_BYTES}")
        (ART / f"{name}.svg").write_bytes(data)
        print(f"{name}.svg {len(data):,} bytes")


if __name__ == "__main__":
    main()
