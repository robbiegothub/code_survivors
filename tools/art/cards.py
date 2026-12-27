"""The picture on each level-up card. Every one shows the idea, not just an icon."""
import math, random
from shapes import *

TOPIC = {"coding": "#73bfff", "algorithms": "#ff9959", "linear_algebra": "#e3d2a0", "calculus": "#7c80d0", "data": "#73e699", "statistics": "#ffcc59", "ml": "#d999ff"}
W, H = 236, 84

def pictures(C):
    """All drawings in topic colour C, by block or upgrade id."""
    M = mix(C, "#0b1418", .68)       # quiet version of the topic colour
    ink = "#0b1418"
    def L(*p, w=2.4, c=None, x=""): return line(p, c or C, w, x)
    def dash(*p, c=None, w=1.8): return line(p, c or M, w, 'stroke-dasharray="4 4"')
    def head(x, y, a, c=None, s=1.0):
        return g(P([(7 * s, 0), (-4 * s, -5.5 * s), (-4 * s, 5.5 * s)], c or C), f"translate({x},{y}) rotate({a})")
    def arrow(x0, y0, x1, y1, c=None, w=2.4):
        a = math.degrees(math.atan2(y1 - y0, x1 - x0))
        d = math.dist((x0, y0), (x1, y1)); k = (d - 6) / d
        return L((x0, y0), (x0 + (x1 - x0) * k, y0 + (y1 - y0) * k), c=c, w=w) + head(x1 - 7 * math.cos(math.radians(a)), y1 - 7 * math.sin(math.radians(a)), a, c)
    def dot(x, y, r=4, c=None): return oval(round(x, 1), round(y, 1), r, r, c or C)
    def ring(x, y, r, c=None, w=2.4, fill="none"): return oval(x, y, r, r, fill, f'stroke="{c or C}" stroke-width="{w}"')
    def panel(x, y, w, h, c=None, fill=ink): return P(cham(x, y, w, h, 5), fill, f'stroke="{c or C}" stroke-width="2.2"')
    def foe(x, y, s=1.0, dim=False):
        f = (mix(RED, ink, .6), mix(HOT, ink, .7)) if dim else (RED, HOT)
        return g(P(cham(-9, -10, 18, 20, 3), f[0]) + rect(-5.5, -1.5, 11, 3.4, f[1]), f"translate({x},{y}) scale({s})")
    def me(x, y, s=1.0):
        return g(rect(-7, 2, 14, 9, MINT_DD) + oval(-3.2, 6.6, 1.8, 2.4, MINT_L) + oval(3.2, 6.6, 1.8, 2.4, MINT_L)
                 + P([(-7.6, -12), (7.6, -12), (10.4, 1), (8.6, 3.4), (-8.6, 3.4), (-10.4, 1)], BONE) + rect(-3.4, -7, 6.8, 2.2, MINT_DD), f"translate({x},{y}) scale({s})")
    def play(x, y, c=None): return P([(x - 7, y - 10), (x + 10, y), (x - 7, y + 10)], c or C)
    def bars(hs, lit, x0=-60, step=24, w=16):
        return L((x0 - 8, 32), (x0 + step * len(hs), 32), c=M, w=2) + "".join(rect(x0 + i * step, 30 - h, w, h, C if i in lit else M) for i, h in enumerate(hs))
    def axes(): return arrow(-60, 34, 66, 34, M, 2) + arrow(-54, 38, -54, -38, M, 2)
    def loop(a0=-60, a1=235, r=28, x=0, c=None):
        p = [(x + r * math.cos(math.radians(a)), r * math.sin(math.radians(a))) for a in range(a0, a1, 6)]
        return L(*p, c=c, w=3.4) + head(p[-1][0], p[-1][1], a1 + 90, c, 1.4)
    def scatter(seed, n, cx, cy, sx, sy, c=None, r=2.8):
        rnd = random.Random(seed)
        return "".join(dot(cx + max(-1.9, min(1.9, rnd.gauss(0, 1))) * sx, cy + max(-1.9, min(1.9, rnd.gauss(0, 1))) * sy, r, c) for _ in range(n))
    def bell(x0=-90, x1=90, h=58, base=30, sd=30):
        return [(x, base - h * math.exp(-(x / sd) ** 2 / 2)) for x in range(x0, x1 + 1, 4)]
    def op(mark):   # two values in, one out
        return (L((-92, -20), (-52, -20), (-30, -8)) + L((-92, 20), (-52, 20), (-30, 8)) + dot(-92, -20) + dot(-92, 20) + arrow(28, 0, 92, 0) + ring(0, 0, 28, fill=ink) + mark)
    def word(t, x, y, s=9, c=None, w=4): return text(x, y, t, c or C, s, w)
    def venn(a, b, both):
        l, r = "M0,-22 A30,30 0 1 0 0,22 A30,30 0 0 1 0,-22 Z", "M0,-22 A30,30 0 1 1 0,22 A30,30 0 0 0 0,-22 Z"
        mid = "M0,-22 A30,30 0 0 1 0,22 A30,30 0 0 1 0,-22 Z"
        return path(l, a) + path(r, b) + path(mid, both) + ring(-20.4, 0, 30) + ring(20.4, 0, 30)
    def dice(x, y, s=1.0):
        return g(P(cham(-14, -14, 28, 28, 5), C) + "".join(dot(u, v, 2.8, ink) for u, v in ((-6, -6), (6, -6), (0, 0), (-6, 6), (6, 6))), f"translate({x},{y}) scale({s})")
    def zed(x, y, s): return L((x, y), (x + s, y), (x, y + s), (x + s, y + s), w=2.6)
    out = {}
    # --- coding
    out["on_fire_tick"] = ring(-46, 0, 26) + L((-46, -15), (-46, 0), (-34, 7), w=3) + arrow(-8, 0, 32, 0) + play(58, 0)
    out["on_kill"] = "".join(P(p, RED) for p in ([(-66, -14), (-50, -18), (-52, -2), (-64, 2)], [(-44, -12), (-32, -6), (-38, 6), (-48, 0)], [(-62, 8), (-48, 6), (-42, 18), (-58, 18)])) + arrow(-14, 0, 30, 0) + play(58, 0)
    out["on_take_damage"] = me(-46, 2, 1.7) + arrow(-96, -20, -68, -8, RED_L) + arrow(-10, 0, 32, 0) + play(58, 0)
    out["shoot_toward"] = me(-74, 0, 1.6) + arrow(-44, 0, 42, 0, w=3.4) + foe(68, 0, 1.7)
    out["heal_self"] = me(-26, 0, 2) + L((38, -14), (38, 14), w=8) + L((24, 0), (52, 0), w=8)
    out["boost_damage"] = arrow(-86, 0, -46, 0, M, 3) + L((-28, -9), (-28, 9), w=4, c=M) + L((-37, 0), (-19, 0), w=4, c=M) + L((0, 0), (72, 0), w=13) + head(80, 0, 0, s=3.2)
    out["pierce"] = foe(-42, 0, 1.6) + foe(4, 0, 1.6) + foe(50, 0, 1.6) + arrow(-96, 0, 98, 0, w=4)
    out["damage_area"] = ring(0, 0, 38, fill=mix(C, ink, .86)) + foe(-14, -12) + foe(14, -6) + foe(-6, 16) + dash((0, 0), (38, 0), c=C) + dot(0, 0, 3) + foe(78, 8, dim=True) + foe(-80, -8, dim=True)
    out["number"] = panel(-30, -32, 60, 64) + word("5", -9, -18, w=5)
    out["variable"] = panel(-10, -28, 56, 56) + word("7", 9, -16, 8) + word("X", -58, -12, 6, w=4) + L((-34, 0), (-10, 0), c=M)
    out["set_variable"] = word("X", -72, -16, 8) + word("=", -30, -16, 8) + panel(20, -28, 52, 56) + word("5", 38, -16, 8)
    out["change_variable"] = panel(-86, -24, 44, 48, M) + word("3", -72, -14, 7, M) + arrow(-32, 0, 30, 0) + word("+", -14, -31, 5, w=3) + word("1", -1, -31, 5, w=3) + panel(40, -28, 52, 56) + word("4", 58, -16, 8)
    out["add"] = op(L((-13, 0), (13, 0), w=5) + L((0, -13), (0, 13), w=5))
    out["multiply"] = op(L((-10, -10), (10, 10), w=5) + L((10, -10), (-10, 10), w=5))
    out["greater_than"] = op(L((-9, -13), (11, 0), (-9, 13), w=5))
    out["less_than"] = op(L((9, -13), (-11, 0), (9, 13), w=5))
    out["and"] = venn(ink, ink, C)
    out["or"] = venn(C, C, C)
    out["not"] = P(cham(-52, -34, 104, 68, 8), C) + ring(0, 0, 24, fill=ink)
    out["repeat"] = loop() + "".join(rect(-12 + i * 9, -8, 5, 16, C) for i in range(3))
    out["while"] = loop() + P([(0, -13), (13, 0), (0, 13), (-13, 0)], C)
    out["if"] = arrow(-96, 0, -30, 0) + P([(-6, -24), (18, 0), (-6, 24), (-30, 0)], ink, f'stroke="{C}" stroke-width="2.6"') + L((18, 0), (34, 0), (52, -22), w=3) + arrow(52, -22, 94, -22, w=3) + L((18, 0), (34, 0), (52, 22), c=M) + arrow(52, 22, 94, 22, M)
    out["break"] = loop(30, 300, x=-30, c=M) + arrow(-2, 6, 78, 6, w=4)
    out["return"] = "".join(rect(-50 + (8 if i else 0), -32 + i * 15, 70 - i * 8, 5, C if i < 2 else M) for i in range(5)) + L((36, -14), (62, -14), (62, -32), (50, -32), c=C) + arrow(50, -32, 30, -32)
    out["broadcast"] = "".join(arrow(22 * math.cos(a), 20 * math.sin(a), 74 * math.cos(a) if i % 4 == 0 else 46 * math.cos(a), 40 * math.sin(a)) for i in range(8) for a in [i * math.pi / 4]) + me(0, 0, 1.2)
    out["recursion"] = "".join(P(cham(-60 * k, -36 * k, 120 * k, 72 * k, 7 * k), mix(C, ink, .92 - i * .2), f'stroke="{C}" stroke-width="2.2"') for i, k in enumerate((1, .68, .44, .26)))
    out["background_bot"] = rect(-64, -16, 34, 30, MINT, 'rx="9"') + oval(-54, -2, 2.6, 4, EYE) + oval(-40, -2, 2.6, 4, EYE) + L((-56, 14), (-56, 24), c=STEEL_L) + L((-38, 14), (-38, 24), c=STEEL_L) + arrow(-18, -2, 30, -2) + foe(58, -2, 1.5)
    out["breakpoint"] = "".join(rect(-44 + ind, -32 + i * 15, w, 5, C if i == 2 else M) for i, (ind, w) in enumerate(((0, 80), (14, 56), (14, 92), (14, 40), (0, 30)))) + dot(-62, 0.5, 8, MINT)
    out["memory_leak"] = panel(-56, -34, 112, 26) + "".join(rect(-50 + i * 15, -28, 11, 14, C if i < 5 else M) for i in range(7)) + "".join(rect(x, y, s, s, C) for x, y, s in ((-34, 0, 9), (-10, 10, 8), (14, 2, 9), (-24, 22, 7), (18, 24, 6)))
    out["sleep"] = foe(-22, 6, 2.2, dim=True) + zed(14, -6, 14) + zed(38, -24, 18)
    out["try_catch"] = me(-20, 0, 1.7) + "".join(L(*[(-20 + 40 * math.cos(math.radians(a)), 38 * math.sin(math.radians(a))) for a in range(s, s + 34, 4)], w=5) for s in (-60, -17, 26)) + arrow(86, -26, 30, -8, RED_L) + arrow(34, 6, 82, 26, RED_L)
    out["overclock"] = "".join(rect(x, y, 5, 8, M) for x in (-30, -16, -2, 12) for y in (-34, 26)) + panel(-36, -26, 60, 52) + P([(-4, -18), (-18, 4), (-7, 4), (-10, 18), (6, -4), (-5, -4)], C) + "".join(L((-92 + i * 6, y), (-50, y), c=M) for i, y in enumerate((-14, 0, 14))) + "".join(L((38, y), (80 - i * 6, y), c=M) for i, y in enumerate((-14, 0, 14)))
    out["upgrade_complexity"] = axes() + L(*[(-54 + x, 34 - x * .28) for x in range(0, 108, 6)], c=M) + L(*[(-54 + x, 34 - (x / 12.6) ** 2) for x in range(0, 106, 5)], w=3.4)
    out["upgrade_threads"] = L((-94, 0), (-46, 0), w=4) + dot(-46, 0, 6) + "".join(L((-46, 0), (-46 + abs(y) + 4, y), (60, y), c=C if y >= 0 else C) + arrow(50, y, 90, y) for y in (-24, 0, 24))
    out["caching"] = panel(-26, -22, 52, 44) + "".join(rect(-16 + (i % 3) * 12, -12 + (i // 3) * 13, 8, 9, C) for i in range(6)) + me(-78, 0, 1.4) + arrow(-56, -8, -30, -8) + arrow(-30, 9, -56, 9) + dash((30, 0), (76, 0)) + panel(78, -16, 26, 32, M)
    out["bandwidth"] = "".join(L((-90, y), (62, y), w=5, c=C if i % 2 == 0 else M) + head(74, y, 0, C if i % 2 == 0 else M, 1.3) for i, y in enumerate((-28, -14, 0, 14, 28)))
    out["more_ram"] = panel(-78, -20, 116, 34) + "".join(rect(-70 + i * 21, -13, 15, 18, C) for i in range(5)) + "".join(rect(-72 + i * 10, 16, 6, 8, "#e0aa66") for i in range(11)) + L((66, -14), (66, 10), w=6) + L((54, -2), (78, -2), w=6)
    # --- algorithms
    out["sort"] = "".join(foe(-78 + i * 38, 12 - k * 8, k) for i, k in enumerate((.7, .95, 1.2, 1.5, 1.8))) + arrow(-92, 34, 96, 34)
    s = ""
    for r, (lo, hi) in enumerate(((0, 8), (4, 8), (4, 6))):       # each row keeps half of the one above
        for i in range(8):
            s += P(cham(-86 + i * 22, -37 + r * 19, 18, 13, 2.4), C if lo <= i < hi else "none", f'stroke="{M}" stroke-width="1.4"')
    out["binary_search"] = s + P([(26, 21), (18, 33), (34, 33)], HOT) + rect(23.6, 31, 4.8, 8, HOT)
    s = "".join(P(cham(34, -39 + i * 16, 50, 13, 2.4), "none" if i != 3 else mix(C, ink, .6), f'stroke="{C if i == 3 else M}" stroke-width="{2.4 if i == 3 else 1.4}"') for i in range(5))
    out["hash_table"] = me(-82, 0, 1.4) + L((-62, 0), (-46, 0)) + panel(-46, -17, 34, 34) + L((-34, -9), (-37, 9), w=2.4) + L((-23, -9), (-26, 9), w=2.4) + L((-40, -3.6), (-18, -3.6), w=2.4) + L((-41, 4), (-19, 4), w=2.4) + L((-12, 0), (4, 0), (19.5, 15.5), (24, 15.5)) + head(29, 15.5, 0) + s + foe(59, 15.5, .56)
    n = {"a": (-50, -26), "b": (-46, 24), "c": (-8, 2), "d": (4, -32), "e": (30, 28), "f": (44, -14)}
    at = {"s": (-86, 2), "t": (84, 4), **n}
    s = "".join(line((at[p], at[q]), M, 1.8) for p, q in ("sa", "ad", "df", "be", "cd", "ac", "et", "ce"))
    s += line([at[k] for k in "sbcft"], C, 4) + "".join(dot(*at[k], 5.6, C if k in "bcf" else M) for k in n)
    out["shortest_path"] = s + me(-88, 0, 1.2) + foe(88, 4, 1.3)
    # --- linear algebra
    out["projection"] = (L((-96, 26), (96, 26), c=M, w=2) + L((-58, 26), (38, 26), w=7) + arrow(-62, 20, 30, -22, w=3) + dash((38, -10), (38, 22), c=HOT)
                         + L((31, 22), (31, 15), (38, 15), c=HOT, w=1.8) + me(-78, 13, 1.25) + foe(42, -25, 1.25))
    def grid(turn, c, w=2):
        k = math.radians(turn)
        q = lambda u, v: (u * math.cos(k) - v * math.sin(k), u * math.sin(k) + v * math.cos(k))
        s = "".join(L(q(u, -22), q(u, 22), c=c, w=w) + L(q(-22, u), q(22, u), c=c, w=w) for u in (-22, 0, 22))
        return s + "".join(dot(*q(u, v), 3.6, C if c == M else BONE) for u in (-22, 0, 22) for v in (-22, 0, 22))
    out["transform"] = g(grid(0, M), "translate(-62,0)") + arrow(-22, 0, 20, 0, w=3) + g(grid(30, C, 2.4), "translate(62,0)")
    out["scale"] = arrow(-70, -16, -4, -16, w=4) + L((-70, 16), (46, 16), w=8) + head(50, 16, 0, s=2) + "".join(L((x, 28), (x, 36), c=M, w=2) for x in (-70, -4, 62)) + word("X2", 76, -24, 5, HOT, 2.6)
    def pair(x, a, mark):       # two vectors from one point, and their dot product above them
        t, up = math.radians(a), 7 if a == 0 else 0
        return (arrow(x, 22, x + 36, 22, M, 3.4) + arrow(x, 22 - up, x + 36 * math.cos(t), 22 - up - 36 * math.sin(t), C, 3.4) + dot(x, 22, 4, BONE) + mark)
    out["dot_product"] = (pair(-100, 0, word("1", -88, -28, 6, HOT, 3.2)) + pair(-18, 90, word("0", 0, -30, 6, HOT, 3.2)) + pair(72, 180, word("-1", 56, -28, 6, HOT, 3.2))
                          + L((-18, 11), (-7, 11), (-7, 22), c=M, w=2))
    # --- calculus
    wave = lambda x: 20 - 44 / (1 + math.exp(-(x + 6) / 15))
    crowd = "".join(P(cham(x - 4, 26 - 9 * k, 8, 7, 1.4), mix(RED, ink, .35)) for x in range(-84, 91, 14) for k in range(max(1, int((33 - wave(x)) / 9.6))))
    out["rate_of_change"] = L((-94, 35), (94, 35), c=M, w=2) + crowd + L(*[(x, wave(x)) for x in range(-90, 91, 4)], w=3) + arrow(-34, 24, 30, -32, HOT, 3.4) + dot(-6, wave(-6), 4.4, BONE)
    out["integral"] = ("".join(rect(-94 + i * 13, round(32 - h, 1), 11, round(h, 1), C if i < 6 else M) for i, h in enumerate((8, 15, 25, 36, 45, 50, 46, 36))) + L((-98, 34), (14, 34), c=M, w=2)
                       + arrow(16, 4, 40, 4, w=3) + ring(76, 2, 34, fill=mix(C, ink, .8)) + ring(76, 2, 22, c=M, w=2) + foe(76, 2, .9) + foe(60, -10, .6) + foe(90, 17, .6))
    shots = ((-34, .8, .62), (28, .86, .42), (-15, .92, .22), (0, 1, 0))       # how far off, how far it gets, how faint
    out["taylor_series"] = me(-88, 0, 1.4) + foe(84, 0, 1.6) + "".join(arrow(-66, 0, -66 + 130 * reach, dy, mix(C, ink, faint), 3 + (faint == 0)) for dy, reach, faint in shots)
    out["limit"] = (L((40, -36), (40, 36), c=HOT, w=2.4, x='stroke-dasharray="5 4"') + me(70, 0, 1.6)
                    + "".join(foe(x, 0, .95, dim=i < 3) for i, x in enumerate((-90, -34, -4, 18))) + "".join(L((a, 20), (a, 26), (b, 26), (b, 20), c=C, w=1.8) for a, b in ((-90, -36), (-32, -5), (-2, 16))))
    # --- data science
    def grid(x, holes, c): return "".join(rect(x + i % 4 * 15, -28 + i // 4 * 15, 12, 12, "none" if i in holes else c, f'stroke="{M}" stroke-width="1.4"' if i in holes else "") for i in range(16))
    out["data_cleaning"] = grid(-88, (2, 5, 11, 12), M) + arrow(-18, 0, 16, 0) + grid(30, (), C)
    out["pipeline"] = L((-100, 0), (84, 0), w=3) + "".join(panel(x, -18, 34, 36) for x in (-74, -18, 38)) + dot(-57, 0, 7) + P(cham(-8, -7, 14, 14, 3), C) + P([(55, -9), (64, 7), (46, 7)], C) + head(94, 0, 0, s=1.4)
    out["find_nearest_enemy"] = dash((-54, 6), (62, -24)) + dash((-54, 6), (76, 20)) + L((-54, 6), (4, 14), w=3.2) + me(-66, 4, 1.4) + foe(16, 16, 1.2) + foe(72, -24, 1.1, True) + foe(86, 22, 1.1, True)
    out["weakest_enemy"] = bars((44, 30, 12, 52, 36), (2,)); out["strongest_enemy"] = bars((44, 30, 12, 56, 36), (3,))
    out["enemy_count"] = "".join(foe(-86 + i * 24, 0, 1.1) for i in range(5)) + word("=", 34, -9, 5, w=3) + word("5", 62, -16, 8)
    out["player_health_percent"] = "".join(rect(-75 + i * 15, -11, 12, 22, C if i < 7 else M) for i in range(10))
    out["closest_enemy_distance"] = me(-74, 0, 1.6) + foe(74, 0, 1.5) + L((-46, 0), (50, 0)) + "".join(L((-46 + i * 12, -9 if i % 4 == 0 else -5), (-46 + i * 12, 9 if i % 4 == 0 else 5), w=2) for i in range(9))
    out["player_position"] = axes() + dash((18, 34), (18, -8), c=C) + dash((-54, -8), (18, -8), c=C) + me(18, -10, 1.3)
    out["enemy_position"] = axes() + dash((18, 34), (18, -8), c=C) + dash((-54, -8), (18, -8), c=C) + foe(18, -10, 1.2)
    out["filter_nearby"] = scatter(3, 12, -78, 0, 11, 14, M) + dot(-84, -10, 3.4) + dot(-70, 8, 3.4) + P([(-42, -32), (2, -8), (24, -8), (24, 8), (2, 8), (-42, 32)], ink, f'stroke="{C}" stroke-width="2.6"') + dot(52, 0) + dot(76, 0)
    out["group_by"] = "".join(ring(x, 0, 27, M, fill=ink) + "".join(f(x + 11 * math.cos(a), 11 * math.sin(a)) for a in (0, 2.1, 4.2)) for x, f in ((-66, lambda u, v: dot(u, v, 5)), (0, lambda u, v: rect(round(u - 4.5, 1), round(v - 4.5, 1), 9, 9, C)), (66, lambda u, v: P([(u, v - 6), (u + 5.6, v + 4), (u - 5.6, v + 4)], C))))
    out["top_three"] = bars((58, 48, 40, 24, 18, 12), (0, 1, 2), -72)
    # --- statistics
    out["sample_size"] = scatter(4, 5, -58, 0, 15, 14, M, 3.4) + arrow(-16, 0, 14, 0) + scatter(8, 60, 62, 0, 17, 15, r=2.4)
    b = bell()
    out["critical_value"] = P([p for p in b if p[0] >= 42] + [(90, 30), (42, 30)], C) + L(*b) + L((-92, 30), (92, 30), c=M) + L((42, 34), (42, -20), w=2)
    out["random_enemy"] = "".join(foe(-28 + i * 32, 4, 1.2, i != 2) for i in range(4)) + ring(36, 4, 21) + dice(-76, 2, 1.2)
    out["coin_flip"] = oval(-34, 0, 27, 27, C) + rect(-37, -14, 6, 28, ink) + oval(34, 0, 27, 27, ink, f'stroke="{C}" stroke-width="3"') + ring(34, 0, 10, w=5)
    out["one_in_n"] = "".join(oval(-72 + i * 36, 0, 13, 13, C if i == 3 else ink, f'stroke="{C if i == 3 else M}" stroke-width="2.6"') for i in range(5))
    hs = (20, 44, 32, 52, 27); mean = sum(hs) / 5
    out["average_distance"] = bars(hs, ()) + L((-76, 30 - mean), (70, 30 - mean), w=3)
    out["average_position"] = scatter(2, 16, 0, 0, 34, 15, M, 3.6) + L((0, -14), (0, 14), w=3.4) + L((-14, 0), (14, 0), w=3.4) + ring(0, 0, 8, w=3)
    out["outlier_enemy"] = scatter(6, 18, -46, 8, 15, 10, M, 3.6) + foe(70, -14, 1.2) + ring(70, -14, 21) + dash((-24, 3), (48, -10))
    out["bell_curve"] = "".join(rect(-81 + i * 18, round(30 - 58 * math.exp(-((i - 4) / 1.7) ** 2 / 2), 1), 14, round(58 * math.exp(-((i - 4) / 1.7) ** 2 / 2), 1), M) for i in range(9)) + L(*bell(sd=31), w=3)
    # --- machine learning
    steps = [(-80, 30)]
    for w in (12, 20, 30, 42): steps += [(steps[-1][0] + w, steps[-1][1]), (steps[-1][0] + w, steps[-1][1] - w * .56)]
    out["learning_rate"] = L(*steps, w=3.4) + arrow(steps[-1][0], steps[-1][1], 74, steps[-1][1], w=3.4) + "".join(dot(*p, 4.4) for p in steps[2::2])
    wig = [(x, 2 - x * .06 + 20 * math.sin(x / 9.5) * (.5 + abs(math.sin(x / 31)))) for x in range(-90, 91, 3)]
    out["regularization"] = L(*wig, c=M, w=2) + L(*[(x, 6 - 22 * math.sin(x / 58)) for x in range(-90, 91, 6)], w=4) 
    out["cluster_center"] = scatter(12, 14, -52, 6, 13, 11, M) + scatter(13, 8, 74, -14, 9, 8, mix(M, ink, .3)) + ring(-52, 6, 31) + L((-62, 6), (-42, 6), w=3.6) + L((-52, -4), (-52, 16), w=3.6)
    pts = ((-22, -12), (16, 16), (26, -14), (-70, 18), (76, 12), (72, -26), (-80, -22))
    out["shoot_k_nearest"] = ring(0, 0, 37, M) + "".join((L((0, 0), p) + foe(*p, .9)) if i < 3 else foe(*p, .9, True) for i, p in enumerate(pts)) + me(0, 0, .95)
    out["train"] = axes() + L(*[(-54 + x, 34 - 62 * (1 - math.exp(-x / 26))) for x in range(0, 112, 4)], w=3.6)
    val = lambda x: 28 - (x / 12.5) ** 2 * .98
    out["gradient_shot"] = L(*[(x, 30 - (30 - val(x)) ) for x in range(-90, 91, 5)], c=M, w=3) + "".join(dot(x, val(x) - 5, 4.6) for x in (-82, -58, -38, -21, -8, 0)) + ring(0, val(0) - 5, 10, w=2)
    out["prune"] = "".join(L(a, b, c=C if k else M, w=2.8 if k else 1.6, x="" if k else 'stroke-dasharray="4 4"') for a, b, k in (((-70, 0), (-10, -22), 1), ((-70, 0), (-10, 22), 0), ((-10, -22), (56, -32), 1), ((-10, -22), (56, -10), 1), ((-10, 22), (56, 12), 0), ((-10, 22), (56, 34), 0))) + dot(-70, 0, 8) + dot(-10, -22, 7) + dot(56, -32, 6) + dot(56, -10, 6) + ring(-10, 22, 6, M) + ring(56, 12, 5, M) + ring(56, 34, 5, M) + L((-52, 22), (-34, 2), c=RED_L, w=3.4)
    rnd = random.Random(9)
    out["regression_line"] = axes() + "".join(dot(x, 24 - (x + 50) * .46 + rnd.uniform(-11, 11), 3.6, M) for x in range(-44, 60, 8)) + L((-50, 26), (62, -28), w=3.8)
    out["perceptron"] = "".join(L((-72, y), (0, 0), w=w) + ring(-72, y, 7, fill=ink) for y, w in ((-28, 1.6), (0, 5), (28, 3))) + oval(4, 0, 22, 22, C) + L((-7, 8), (4, 8), (4, -8), (15, -8), c=ink, w=3.4) + arrow(26, 0, 88, 0, w=3.4)
    return out
