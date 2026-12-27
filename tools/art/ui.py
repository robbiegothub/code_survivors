"""Small pictures for the menus and the block editor: stages, icons and wire ends."""
import math
from shapes import *

def stages(topic):
    """One picture per stage, in the order of Scripts/stages.gd: (colour, drawing)."""
    code, data, stats, ml, maths = topic["coding"], topic["data"], topic["statistics"], topic["ml"], "#e3d2a0"
    ink = "#0b1418"
    def dim(c): return mix(c, ink, .68)
    def L(c, *p, w=2.6, x=""): return line(p, c, w, x)
    def dot(c, x, y, r=4): return oval(round(x, 1), round(y, 1), r, r, c)
    out = []
    # Coding: a small program with a loop running back round it
    s = "".join(rect(-40 + ind, -30 + i * 14, w, 6, code if lit else dim(code)) for i, (ind, w, lit) in enumerate(((0, 56, 0), (16, 62, 1), (16, 40, 1), (16, 54, 1), (0, 30, 0))))
    s += L(code, (52, 15), (70, 15), (70, -13), (56, -13), w=3) + P([(48, -13), (58, -19), (58, -7)], code)
    out.append((code, s))
    # Algorithms: bars being sorted, two of them swapping
    hs = (12, 22, 46, 34, 58)
    code = topic["algorithms"]
    s = "".join(rect(-60 + i * 25, 32 - h, 17, h, code if i in (2, 3) else dim(code)) for i, h in enumerate(hs))
    s += L(code, (-1.5, -22), (-1.5, -31), (23.5, -31), (23.5, -14)) + P([(23.5, -6), (18, -15), (29, -15)], code)
    out.append((code, s))
    # Linear Algebra: a matrix in brackets
    s = L(maths, (-40, -34), (-52, -34), (-52, 34), (-40, 34), w=3.4) + L(maths, (40, -34), (52, -34), (52, 34), (40, 34), w=3.4)
    s += "".join(P(cham(-35 + c * 25, -30 + r * 22, 20, 16, 3), maths if r == c else dim(maths)) for r in range(3) for c in range(3))
    out.append((maths, s))
    # Calculus: a curve and its slope at one point
    maths = topic["calculus"]
    f = lambda x: 26 - 50 / (1 + math.exp(-x / 17))
    s = L(dim(maths), (-86, 34), (86, 34), w=2) + L(dim(maths), *[(x, f(x)) for x in range(-86, 87, 4)], w=3)
    s += L(maths, (-34, 26), (34, -24), w=3.4) + dot(maths, 0, 1, 5.5)
    out.append((maths, s))
    # Probability & Statistics: a bell curve over its bars
    b = lambda x: 58 * math.exp(-(x / 31) ** 2 / 2)
    s = "".join(rect(-79 + i * 18, round(32 - b(-72 + i * 18), 1), 14, round(b(-72 + i * 18), 1), dim(stats)) for i in range(9))
    out.append((stats, s + L(stats, *[(x, 32 - b(x)) for x in range(-88, 89, 4)], w=3)))
    # Data Science: a table turning into a chart
    s = "".join(rect(-84 + c * 19, -28 + r * 15, 16, 12, data if r == 0 else dim(data)) for r in range(4) for c in range(3))
    s += L(data, (-16, 0), (4, 0)) + P([(12, 0), (2, -6), (2, 6)], data)
    s += "".join(rect(28 + i * 16, 30 - h, 11, h, data) for i, h in enumerate((22, 38, 30, 56)))
    out.append((data, s))
    # Machine Learning: two groups and the line it learned between them
    s = "".join(dot(ml, x, y, 4.4) for x, y in ((-62, -4), (-46, -22), (-30, -10), (-52, 12), (-22, -28), (-70, 24)))
    s += "".join(P(cham(x - 4, y - 4, 8, 8, 1), dim(ml)) for x, y in ((24, 20), (46, 6), (62, 22), (40, 28), (70, -6), (4, 30)))
    out.append((ml, s + L(ml, (-34, 36), (36, -34), w=3.4)))
    # Deep Learning: layers
    cols = [(-66, (-20, 0, 20)), (-22, (-30, -10, 10, 30)), (22, (-30, -10, 10, 30)), (66, (-12, 12))]
    s = "".join(L(dim(ml), (x0, a), (x1, c), w=1.3) for (x0, p), (x1, q) in zip(cols, cols[1:]) for a in p for c in q)
    s += L(ml, (-66, 0), (-22, -10), (22, 10), (66, -12), w=3)
    s += "".join(oval(x, y, 6, 6, ml if (x, y) in ((-66, 0), (-22, -10), (22, 10), (66, -12)) else ink, f'stroke="{ml}" stroke-width="2"') for x, p in cols for y in p)
    out.append((ml, s))
    return out

W = "#ffffff"
# Wire ends in the block editor. Each kind of value has its own shape, so colour is never the
# only clue. White, because the editor colours them. Units are pixels on an 18 pixel square.
def ports():
    def k(shape): return shape.replace("FILL", KEY).replace("GROW", "3.4"), shape.replace("FILL", W).replace("GROW", "0")
    def poly(p): return "".join(k(P(p, "FILL", 'stroke="FILL" stroke-width="GROW" stroke-linejoin="round"')))
    return {
        "port_run": poly([(-5, -6), (6, 0), (-5, 6)]),
        "port_enemy": poly(cham(-5, -5, 10, 10, 2.6)) + rect(-3, -1, 6, 2, KEY),
        "port_number": oval(0, 0, 6.8, 6.8, KEY) + oval(0, 0, 5.2, 5.2, W),
        "port_bool": poly([(0, -6.6), (6.6, 0), (0, 6.6), (-6.6, 0)]),
        "port_position": poly([(-2, -6), (2, -6), (2, -2), (6, -2), (6, 2), (2, 2), (2, 6), (-2, 6), (-2, 2), (-6, 2), (-6, -2), (-2, -2)]),
    }

def controls():
    """Parts of sliders, switches and lists: name -> (width, height, drawing), in screen pixels."""
    keys = {"": ("#f3efe0", "#c9c3b0", "#8b8778"), "_lit": ("#ffffff", "#a9f0df", "#5cc4b8"), "_off": ("#35505a", "#253c45", "#172830")}
    def key(x, look):                                       # a tiny key, seen from the front
        face, side, front = keys[look]
        return (P(cham(x - 9, -11, 18, 22, 4), KEY) + P(cham(x - 7.5, -9.5, 15, 19, 3), front)
                + P(cham(x - 7.5, -9.5, 15, 15, 3), side) + P(cham(x - 5.5, -8.5, 11, 11, 2), face))
    def switch(on, look, fill, edge):
        return (48, 26, P(cham(-22, -8, 44, 16, 4), edge) + P(cham(-20, -6, 40, 12, 3), fill) + key(13 if on else -13, look))
    def tick(on, square):
        shape = cham(-7, -7, 14, 14, 1.6 if square else 4.4)
        return (18, 18, P(shape, KEY, 'stroke="#8fa6ab" stroke-width="1.8"') + (P(cham(-3.8, -3.8, 7.6, 7.6, 1 if square else 2.4), "#a9f0df") if on else ""))
    out = {"slider" + look: (20, 24, key(0, look)) for look in keys}
    out["switch_on"] = switch(True, "", "#5cc4b8", "#a9f0df")
    out["switch_off"] = switch(False, "", KEY, "#35505a")
    out["switch_on_disabled"] = switch(True, "_off", "#1f4a4a", "#27393f")
    out["switch_off_disabled"] = switch(False, "_off", KEY, "#27393f")
    for name, square in (("radio", False), ("check", True)):
        out[name + "_on"], out[name + "_off"] = tick(True, square), tick(False, square)
    out["arrow_down"] = (16, 16, line([(-5, -2.5), (0, 2.5), (5, -2.5)], W, 2.4))
    return out

def icons():
    """20 pixel icons, white."""
    def L(*p, w=2.2, x=""): return line(p, W, w, x)
    return {
        "icon_lock": path("M-4,-1 L-4,-4 C-4,-9.4 4,-9.4 4,-4 L4,-1", "none", f'stroke="{W}" stroke-width="2.2"') + P(cham(-7, -1, 14, 10, 2), W) + rect(-1.1, 2, 2.2, 4, KEY),
        "icon_play": P([(-5, -7), (7, 0), (-5, 7)], W),
        "icon_soon": L((-7, 0), (-4, 0), w=3) + L((-1.5, 0), (1.5, 0), w=3) + L((4, 0), (7, 0), w=3),
        "icon_enter": L((7, -6), (7, 2), (-6, 2), x='stroke-linecap="round"') + L((-1.6, -2.6), (-6.4, 2), (-1.6, 6.6), x='stroke-linecap="round"'),
        "icon_close": L((-4, -4), (4, 4), x='stroke-linecap="round"') + L((4, -4), (-4, 4), x='stroke-linecap="round"'),
        "icon_warning": P([(0, -8), (9, 8), (-9, 8)], W) + rect(-1.2, -2.6, 2.4, 5.4, "#5a1730") + rect(-1.2, 4, 2.4, 2.4, "#5a1730"),
        "icon_event": P([(2, -9), (-6, 2), (-1, 2), (-2, 9), (6, -2), (1, -2)], W),
        "icon_control": L((-8, 0), (-2, 0)) + L((-2, 0), (2, -5), (8, -5)) + L((-2, 0), (2, 5), (8, 5)),
        "icon_value": P([(-5, -8), (-2.6, -8), (-4, 8), (-6.4, 8)], W) + P([(3.6, -8), (6, -8), (4.6, 8), (2.2, 8)], W) + rect(-8, -4, 16, 2.2, W) + rect(-8.6, 2, 16, 2.2, W),
        "icon_operator": rect(-8, -4, 7, 2.2, W) + rect(-5.6, -6.4, 2.2, 7, W) + rect(1, 3.4, 7, 2.2, W) + L((-6, 8), (6, -8), w=1.8),
        "icon_sensor": oval(-1.5, -1.5, 5.4, 5.4, "none", f'stroke="{W}" stroke-width="2.2"') + L((2.6, 2.6), (7.4, 7.4), w=2.8),
        "icon_verb": L((-8, 0), (2, 0), w=2.6) + P([(8, 0), (0, -6), (0, 6)], W),
    }

def socket():
    """Where a key is missing: the switch underneath, with its cross-shaped stem."""
    return (rect(-29, -29, 58, 58, "#060a0d", 'rx="9"') + rect(-21, -21, 42, 42, "#1b2a31", 'rx="5"') + rect(-14, -14, 28, 28, "#27393f", 'rx="4"')
            + rect(-9, -3, 18, 6, MINT_D, 'rx="1.5"') + rect(-3, -9, 6, 18, MINT_D, 'rx="1.5"'))
