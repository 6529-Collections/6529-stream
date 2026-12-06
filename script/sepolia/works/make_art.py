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


WORKS = {
    "tidewater": (tidewater, 11),
    "meridian-drift": (meridian_drift, 4),
    "loom": (loom, 7),
    "growth-rings": (growth_rings, 3),
    "paper-moons": (paper_moons, 5),
    "interference": (interference, 1),
    "sundial": (sundial, 2),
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
