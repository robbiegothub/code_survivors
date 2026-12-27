"""Draws all the game's art into Assets/art as SVG. Run: python tools/art/make_art.py
Needs only Python. Everything is original.

House rules, so everything looks like it came off the same board:
- Flat colour in three hard-edged tones (top face, front face, underside). No gradients, no gloss.
- Round shapes are friendly. Threats only use straight edges and 45-degree corners, like circuit traces.
- Threats never have legs, claws, teeth or round eyes: only one glowing slit.
- Your side is cool light; threats are hot crimson. The board stays dark.
- Everything is seen from the same angle: a top face, a front face and a flat shadow.
Units are game pixels around (0, 0); pictures are saved four times larger.
"""
import math, random, re
from pathlib import Path
from shapes import *
import cards, ui

HERE = Path(__file__).resolve().parent
OUT = HERE.parent.parent / "Assets" / "art"

def save(name, w, h, body, scale=4, folder=OUT):
    (folder / f"{name}.svg").write_text(
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{w * scale}" height="{h * scale}" viewBox="{-w / 2} {-h / 2} {w} {h}">{body}</svg>\n',
        encoding="utf-8", newline="\n")

# --- heroes: round, big low eyes, tiny legs, one odd feature each -------------
def eyes(x, y, gap, rx=2.6, ry=3.9, blink=False):
    if blink:
        return "".join(line([(x + s * gap - 3, y), (x + s * gap + 3, y)], EYE, 1.8, 'stroke-linecap="round"') for s in (-1, 1))
    return "".join(oval(x + s * gap, y, rx, ry, EYE) + oval(x + s * gap + .8, y - ry * .42, .95, 1.15, "#ffffff") for s in (-1, 1))

def led(tone=None, blink=False, look=0):
    """An LED: glowing dome, collar with one flat side, one leg longer than the other."""
    base, light, dark, deep = tone or (MINT, MINT_L, MINT_D, MINT_DD)
    s = oval(1, 28.5, 15, 3.4, "#03070a", 'fill-opacity=".5"')
    # The longer leg (the plus side) has a knee, so it stands with a tilt.
    for w, c in ((5.2, KEY), (2.5, STEEL_L)):
        s += line([(-6.5, 14), (-6.5, 26.5), (-10.5, 27.5)], c, w, 'stroke-linecap="round"')
        s += line([(6, 14), (6, 18), (9.5, 21.5), (6.5, 27.5), (10.5, 28.5)], c, w, 'stroke-linecap="round"')
    dome = "M-16,8 L-16,-9 C-16,-20 -8.6,-27 0,-27 C8.6,-27 16,-20 16,-9 L16,8 Z"
    collar = "M-19.5,7 L16.4,7 L16.4,14 C10,17 -10,17 -16.5,15.4 C-18.8,14.8 -19.5,13.6 -19.5,12 Z"
    body = path(dome, KEY, f'stroke="{KEY}" stroke-width="3.4" stroke-linejoin="round"')
    body += path(collar, KEY, f'stroke="{KEY}" stroke-width="3.4" stroke-linejoin="round"')
    body += path(dome, base)
    body += path("M9,8 C12,2 12.5,-12 7.5,-25 C13,-21.6 16,-16 16,-9 L16,8 Z", dark)          # shade side
    body += path("M-12.6,-4 L-12.6,-9.5 C-12.6,-16 -9.4,-20.4 -5.4,-22.4", "none", f'stroke="{light}" stroke-width="3" stroke-linecap="round"')
    body += path(collar, base) + path("M-19.5,10.6 C-10,13.6 8,13.6 16.4,10.6 L16.4,14 C10,17 -10,17 -16.5,15.4 C-18.8,14.8 -19.5,13.6 -19.5,12 Z", dark)
    body += line([(-19, 8), (16, 8)], light, 1.3)
    body += eyes(-1.6 + look, -2.2, 6.9, blink=blink)
    return s + g(body, "rotate(-5)")

def cap():
    """A capacitor: a fat little can on two wires, with its minus stripe worn like a sash."""
    s = oval(0, 28.5, 14, 3.4, "#03070a", 'fill-opacity=".5"')
    for w, c in ((5.2, KEY), (2.5, STEEL_L)):
        s += line([(-6, 16), (-6, 27), (-10, 28)], c, w, 'stroke-linecap="round"') + line([(6, 16), (6, 27), (10, 28)], c, w, 'stroke-linecap="round"')
    can = "M-15,-20 L-15,13 C-15,20.5 15,20.5 15,13 L15,-20 Z"
    b = path(can, KEY, f'stroke="{KEY}" stroke-width="3.4" stroke-linejoin="round"') + oval(0, -20, 16.6, 7.4, KEY)
    b += path(can, BONE) + path("M7.5,-20 L7.5,17.8 C12,17 15,15.4 15,13 L15,-20 Z", MINT_D)
    for y in (-8, 0, 8):
        b += rect(9.4, y, 3.8, 1.5, MINT_L)
    b += path("M-15,9.6 C-15,14 -2,16 7.5,14.6 L7.5,17.9 C-4,19.4 -15,17.4 -15,13 Z", BONE_D)
    b += oval(0, -20, 15, 5.9, STEEL_L) + oval(0, -19.6, 12, 4.3, "#e9eff0")
    b += line([(-7, -21.6), (7, -17.6)], STEEL, 1.2) + line([(7, -21.6), (-7, -17.6)], STEEL, 1.2)
    b += eyes(-4.2, 0.6, 5.7)
    return s + g(b, "rotate(3)")

def hero_parts():
    """Under the key: someone small and shy living under a keyboard key.
    In parts, so hero_look.gd can move them. Each part keeps its place on the same canvas."""
    inside = "M-15.6,0 L15.6,0 L14.6,19.4 C10,25 -10,25 -14.6,19.4 Z"
    skirt = "M-14,-25 C-15.6,-25 -16.6,-24 -17,-22.4 L-21,1.6 C-21.4,4.6 -20,6 -17.6,6 L17.6,6 C20,6 21.4,4.6 21,1.6 L17,-22.4 C16.6,-24 15.6,-25 14,-25 Z"
    key = path(skirt, KEY, f'stroke="{KEY}" stroke-width="3.4" stroke-linejoin="round"') + path(skirt, BONE_D)
    key += path("M-19.4,-7 L-21,1.6 C-21.4,4.6 -20,6 -17.6,6 L17.6,6 C20,6 21.4,4.6 21,1.6 L19.4,-7 L14,-4 L-14,-4 Z", BONE_DD)
    key += path("M-11.4,-26.6 L11.4,-26.6 C13.4,-26.6 14.4,-25.8 14.7,-24 L16.4,-9 C16.6,-6.4 15.6,-5 13,-5 L-13,-5 C-15.6,-5 -16.6,-6.4 -16.4,-9 L-14.7,-24 C-14.4,-25.8 -13.4,-26.6 -11.4,-26.6 Z", BONE)
    key += line([(7, -20.4), (7, -14.4), (-6, -14.4)], MINT_DD, 2.4, 'stroke-linecap="round"') + line([(-2.4, -18.2), (-6.4, -14.4), (-2.4, -10.6)], MINT_DD, 2.4, 'stroke-linecap="round"')
    return {
        "hero_key": (72, 72, key),
        "hero_body": (72, 72, path(inside, KEY, f'stroke="{KEY}" stroke-width="3" stroke-linejoin="round"') + path(inside, "#14333a")),
        "hero_foot": (16, 12, oval(0, 0, 6.2, 4.4, KEY) + oval(0, -.4, 4.7, 3, MINT)),
        "hero_eye": (12, 14, oval(0, 0, 4.5, 5.6, MINT_L)),
        "hero_pupil": (8, 10, oval(0, 0, 2.4, 3.5, EYE) + oval(.8, -1.6, .9, 1.1, "#ffffff")),
    }

def bot():
    """The first robot, simplified: only a head, no smile, mismatched eyes, a bent aerial and the plug tail."""
    s = oval(0, 28, 17, 3.4, "#03070a", 'fill-opacity=".5"')
    tail = [(13, 17), (22, 21), (25, 13), (21, 6)]
    d = "M12,17 C20,23 27,19 25,10"
    s += path(d, "none", f'stroke="{KEY}" stroke-width="5.4"') + path(d, "none", f'stroke="{MINT_D}" stroke-width="2.6"')
    s += g(line([(-2, -4), (-2, -8)], STEEL_L, 1.6) + line([(2, -4), (2, -8)], STEEL_L, 1.6) + rect(-4.6, -5, 9.2, 8, KEY, 'rx="2.6"') + rect(-3.3, -3.8, 6.6, 5.6, BONE, 'rx="1.6"'), "translate(24.6,8) rotate(-8)")
    for x in (-8, 7):
        s += rect(x - 4.4, 17, 8.8, 11, KEY, 'rx="3.6"') + rect(x - 2.9, 17, 5.8, 9.4, BONE_D, 'rx="2.4"')
    b = path("M-7,-20 C-7,-27 -12,-26 -13,-30", "none", f'stroke="{KEY}" stroke-width="5"') + path("M-7,-20 C-7,-27 -12,-26 -13,-30", "none", f'stroke="{STEEL_L}" stroke-width="2.2"')
    b += oval(-13.4, -30, 4.2, 4.2, KEY) + oval(-13.4, -30, 2.8, 2.8, MINT)
    b += rect(-21, -20.4, 41, 40, KEY, 'rx="14"') + rect(-19.2, -18.6, 37.4, 36.4, BONE, 'rx="12.4"')
    b += path("M-19.2,8 C-14,13 12,13 18.2,8 C18.2,14 13,17.8 6,17.8 L-7,17.8 C-14,17.8 -19.2,14 -19.2,8 Z", BONE_D)
    b += rect(-15, -12, 29, 21, "#12303a", 'rx="8"')
    b += rect(-9.6, -5.4, 5.6, 8.6, MINT, 'rx="1"') + rect(4, -3.2, 5.6, 5.6, MINT, 'rx="1"')
    return s + g(b, "rotate(-3)")

# --- threats: chips and boards gone wrong ------------------------------------
def box(x, y, w, top, front, c, tones=(RED_L, RED, RED_D), foot=2.4):
    """A chip seen from the shared angle: top face, front face, underside."""
    l, m, d = tones
    whole = [(x + c, y), (x + w - c, y), (x + w, y + c), (x + w, y + top + front - c * .6), (x + w - c * .6, y + top + front),
             (x + c * .6, y + top + front), (x, y + top + front - c * .6), (x, y + c)]
    lid = [(x + c, y), (x + w - c, y), (x + w, y + c), (x + w, y + top), (x, y + top), (x, y + c)]
    under = [(x, y + top + front - foot - c * .3), (x + w, y + top + front - foot - c * .3), *whole[3:7]]
    return outline([whole]) + P(whole, m) + P(lid, l) + P(under, d)

def slit(x, y, w, h=2.6, color=HOT):
    return P(cham(x - 1.6, y - 1.4, w + 3.2, h + 2.8, 1.4), RED_DD) + P(cham(x, y, w, h, .9), color)

def hover(w, y):
    """Flat shadow with a gap above it: threats float, they don't walk."""
    return P([(-w, y - 2.4), (w, y - 2.4), (w + 3, y), (w, y + 2.4), (-w, y + 2.4), (-w - 3, y)], "#03070a", 'fill-opacity=".5"')

def glitch(slip=(0, 0, 0, 0)):
    """The basic enemy: a block of memory whose slices no longer line up. `slip` moves each slice."""
    s = hover(12, 19.5)
    for (x, y, w), dx in zip(((-11, 6.6, 20), (-7, -1.2, 23), (-16, -9, 22), (-9.4, -16.8, 21)), slip):
        s += box(x + dx, y, w, 3.4, 7.2, 1.6, foot=1.6)
    s += slit(-2.6 + slip[1], 3.6, 14, 2.5)
    for x, y, w, h in ((14.4, -14.6, 4.2, 3), (-16.4, 9.6, 3.6, 3), (12.4, 12, 3.4, 2.6)):   # bits that came off
        s += P([(x - 1.3, y - 1.3), (x + w + 1.3, y - 1.3), (x + w + 1.3, y + h + 1.3), (x - 1.3, y + h + 1.3)], KEY) + rect(x, y, w, h, RED_L)
    return s

def fork_bomb():
    """One body already pulling itself into two halves, held by hot strands."""
    s = hover(16, 19)
    for x in (-18.5, 4):
        s += box(x, -12, 14.5, 9, 14, 3)
    s += P(cham(-5.4, -6, 10.8, 16, 1), RED_DD)
    for y in (-5, .4, 5.8):
        s += P([(-6, y), (0, y + 2), (6, y), (6, y + 2.2), (0, y + 4.2), (-6, y + 2.2)], HOT)
    s += slit(-15.4, 2.4, 6.6) + slit(8.8, 2.4, 6.6)
    s += line([(-11.2, -14), (-11.2, -8)], KEY, 4.6) + line([(11.2, -14), (11.2, -8)], KEY, 4.6)      # two fuses
    s += line([(-11.2, -15.6), (-11.2, -7.6)], HOT, 2) + line([(11.2, -15.6), (11.2, -7.6)], HOT, 2)
    return s

def forkling():
    """Half a Fork Bomb: what each one leaves behind, with its torn edge still hot."""
    s = hover(6.5, 14)
    s += box(-7.5, -9, 15, 8, 12, 3) + slit(-3.4, 3.4, 6.8, 2.4)
    s += line([(0, -11), (0, -5)], KEY, 4.6) + line([(0, -12.6), (0, -4.6)], HOT, 2)
    return s

def racer():
    """Race Condition: a chevron with a core. They come in pairs that never arrive together. Flies to the right."""
    s = ""
    for y in (-10, 10):
        for x, l in ((-18, 6), (-26, 4)):
            s += rect(x, y - 1, l, 2, RED_L, f'fill-opacity="{.8 if x == -18 else .4}"')
    wing = [(17, 0), (4, -13), (-10, -13), (2, 0), (-10, 13), (4, 13)]
    core = [(-1.5, 0), (-7, -5.4), (-15, -5.4), (-10, 0), (-15, 5.4), (-7, 5.4)]
    s += outline([wing, core])
    s += P(wing, RED) + P([(17, 0), (4, -13), (-10, -13), (2, 0)], RED_L) + P([(4, 13), (-10, 13), (-6.6, 9.4), (5.2, 9.4)], RED_D)
    s += P(core, HOT) + P([(9.6, 0), (2.6, -7), (-.4, -7), (6.2, 0), (-.4, 7), (2.6, 7)], RED_DD)
    return s

def firewall():
    """Slow and heavy: dark bricks with fire showing through the joints. The curved plates
    in front of it (drawn by the theme) turn to face you."""
    s = hover(25, 25.6)
    s += box(-27, -21, 54, 9, 34, 3.4, ("#d0637a", "#8d3050", "#521a38"), 3)
    s += P([(-25, -10), (25, -10), (25, 18), (-25, 18)], "#ff9b4d")
    for row, y in enumerate((-10, -.4, 9.2)):
        cuts = [-25, -9, 9, 25] if row % 2 == 0 else [-25, -17.6, 0, 17.6, 25]
        for x0, x1 in zip(cuts, cuts[1:]):
            l, rgt = x0 + (0 if x0 == -25 else .9), x1 - (0 if x1 == 25 else .9)
            s += P(cham(l, y, rgt - l, 8.6, 1.2), "#93304f") + P([(l + 1.2, y), (rgt - 1.2, y), (rgt - .3, y + 1.9), (l + .3, y + 1.9)], "#c2566e")
    s += P(cham(-13.6, .2, 27.2, 7.4, 1.8), RED_DD) + P(cham(-10.6, 2.4, 21.2, 3, 1), HOT)
    return s

# --- stage 2: Algorithms --------------------------------------------------------
def bubble():
    """Bubble sort: a value in a holder, waiting to trade places. The holder is a separate picture, because it swells."""
    return hover(9, 19.5) + box(-8.5, -10, 17, 8, 13, 2.6) + slit(-4.6, 2.6, 9.2, 2.5)

def bubble_holder():
    """Two halves of a frame with an arrow each way: one goes forward, one goes back."""
    s = ""
    for k in (1, -1):
        half = [(-15, -4), (-15, -9), (-9, -15), (9, -15), (15, -9), (15, -4), (11, -4), (11, -7.4), (7.4, -11), (-7.4, -11), (-11, -7.4), (-11, -4)]
        tip = [(6, -19.6), (6, -6.4), (14, -13)]
        s += g(outline([half, tip], 1.4) + P(half, RED_L if k == 1 else RED) + P(tip, HOT), f"rotate({0 if k == 1 else 180})")
    return s

def searcher():
    """Binary Searcher: a range cut in half. The dark half is already ruled out; the lit half faces its target (right)."""
    s = hover(15, 18.5)
    s += box(-18.5, -12, 15.5, 8, 17, 3, ("#5d2a48", "#43203a", "#2c1429"), 3)
    for y in (0, 5):
        s += line([(-15.4, y + 4), (-6.4, y - 3)], "#6e3557", 1.8)
    s += box(1, -14, 18.5, 9, 20, 3.4) + slit(5.4, 2.6, 10, 2.8)
    return s + P([(-1.8, -17), (-.2, -17), (-.2, 13), (-1.8, 13)], HOT)

def brute_force():
    """Brute Force: a safe with nine dials on top, trying every combination. The game lights the dials."""
    s = hover(29, 32.5)
    s += box(-30, -32, 60, 33, 29, 6, foot=6)
    for r in range(3):
        for c in range(3):
            s += P(cham(-22.5 + c * 16, -28.4 + r * 9.6, 13, 6.8, 1.6), RED_DD)
    for x in (-27, 21.4):                                                    # straps
        s += P([(x, 1), (x + 5.6, 1), (x + 5.6, 24), (x, 24)], RED_D)
        for y in (5, 17):
            s += P(cham(x + 1.2, y, 3.2, 3.2, .8), RED_L)
    return s + slit(-14, 8.6, 28, 4.2)

def worst_case(state="shut"):
    """Worst Case, the second boss. Bars climb out of its lid as its input grows. With a small input the
    shutter opens and its core shows."""
    broken = state == "broken"
    t = P(cham(-52, -14, 104, 68, 9), "#03070a", 'fill-opacity=".45"')
    for side in (-1, 1):
        fin = [(side * 44, -6), (side * 55, 4), (side * 55, 30), (side * 47, 38), (side * 44, 38)]
        t += outline([fin], 2) + P(fin, RED_D) + P([fin[0], fin[1], (side * 55, 10), (side * 44, 2)], RED)
    t += box(-46, -24, 92, 25, 45, 9, foot=8)
    for i in range(5):                                                       # slots the bars come out of
        t += P(cham(-40.5 + i * 17, -15, 13, 9, 1.6), RED_DD)
    if state == "open":                                                      # the front has slid apart: hit it now
        t += P(cham(-38, 4, 76, 29, 5), KEY) + P(cham(-34, 8, 68, 21, 4), MINT_DD)
        t += P(cham(-24, 10.6, 48, 15.8, 4), MINT_D) + P(cham(-17, 13.2, 34, 10.6, 3), MINT_L)
        for x in (-1, 1):
            t += P([(x * 38, 4), (x * 30, 4), (x * 26, 18.5), (x * 30, 33), (x * 38, 33)], RED_D)
    else:
        t += P(cham(-36, 8, 72, 13, 3.4), RED_DD) + P(cham(-31, 12, 62, 5, 1.6), "#5a3550" if broken else HOT)
        for x in (-34, -28, 25, 31):
            t += P(cham(x, 26.4, 3.2, 7, 1), RED_DD)
    if broken:
        t += line([(-38, -10), (-27, 2), (-32, 14), (-20, 24), (-25, 40)], KEY, 2.4)
    return t

def bar(top=RED_L, front=RED, shade=RED_D):
    """One of Worst Case's bars, full length. The game shows as much of it as it needs."""
    s = P([(-7.6, -46), (7.6, -46), (7.6, 48), (-7.6, 48)], KEY) + rect(-6, -44.4, 12, 92, front) + rect(-6, -44.4, 12, 6, top) + rect(3.4, -38.4, 2.6, 86, shade)
    return s + "".join(rect(-3.6, y, 5, 2.4, HOT) for y in range(-34, 46, 8))

def broken_loop():
    """Infinite Loop after a win: belt in pieces, front cracked."""
    s = ""
    for i in range(16):
        if i not in (1, 2):
            a, r = math.tau * i / 16, 78 + (i * 7 % 5) * 3
            s += g(belt_plate(STEEL_D, None), f"translate({r * math.cos(a):.1f},{r * math.sin(a):.1f}) rotate({math.degrees(a) + (i * 5 % 3 - 1) * 6:.1f})")
    return s + boss_head(True)

def broken_worst_case():
    """Worst Case after a win: its bars have come down."""
    grey, s = ("#7d8a91", STEEL_D, "#3b474e"), ""
    for x, y, a, k in ((-34, -58, 78, .8), (-46, 74, 84, .85), (44, 78, 97, .7)):    # lying clear of it, so they can't pass for limbs
        s += g(bar(*grey).replace(HOT, "#2a343a"), f"translate({x},{y}) rotate({a}) scale({k})")
    s += g(worst_case("broken"), "translate(0,12)")
    for i, h in enumerate((5, 7, 4, 9, 14)):                                  # stumps
        x = -34 + i * 17
        s += P([(x - 6, 4 - h), (x + 1, 1 - h), (x + 6, 5 - h), (x + 6, 6), (x - 6, 6)], STEEL_D, f'stroke="{KEY}" stroke-width="1.6"')
    return s

# --- stage 3: Linear Algebra ---------------------------------------------------
def scalar():
    """Scalar: a small block inside the outline of the same block, twice the size."""
    s = hover(12, 20) + box(-9.5, -9, 19, 8, 13, 2.8) + slit(-5, 2.8, 10, 2.6)
    for a in (0, 90, 180, 270):                                              # corners of the bigger one
        k = [(-18, -7), (-18, -14), (-14, -18), (-7, -18), (-7, -14), (-12.4, -14), (-14, -12.4), (-14, -7)]
        s += g(outline([k], 1.3) + P(k, RED_L if a in (0, 90) else RED), f"rotate({a})")
    return s

def eigenvector():
    """Eigenvector's head, pointing right. The game draws the shaft behind it, longer as it speeds up."""
    head = [(20, 0), (3, -15), (-6, -15), (-9, -11), (-9, 11), (-6, 15), (3, 15)]
    s = outline([head]) + P(head, RED) + P([(20, 0), (3, -15), (-6, -15), (-9, -11), (-9, -6), (2, -6), (9, 0)], RED_L)
    s += P([(20, 0), (9, 0), (2, 6), (-9, 6), (-9, 11), (-6, 15), (3, 15)], RED_D)
    return s + P(cham(-5.6, -6.6, 5.6, 13.2, 1.4), RED_DD) + P(cham(-4.2, -5, 2.8, 10, .9), HOT)

def rotation_corner():
    """One of Rotation Matrix's four corners, with its point to the right. Together they frame a square."""
    arm = [(17, 0), (-2, -19), (-9, -12), (3, 0), (-9, 12), (-2, 19)]
    s = outline([arm, cham(-12, -8.5, 17, 17, 4)]) + P(cham(-12, -8.5, 17, 17, 4), RED_D)
    s += P(arm, RED) + P([(17, 0), (-2, -19), (-5.5, -15.5), (10, 0), (-5.5, 15.5), (-2, 19)], RED_L)
    return s + P(cham(-9.6, -5.4, 5.6, 10.8, 1.4), RED_DD) + P(cham(-8.2, -3.8, 2.8, 7.6, .9), HOT)

def bracket(tones=(RED_L, RED, RED_D)):
    """The left bracket of a matrix, as a piece of armour."""
    l, m, d = tones
    whole = [(-46, -34), (-38, -42), (-16, -42), (-16, -26), (-28, -26), (-28, 28), (-16, 28), (-16, 44), (-38, 44), (-46, 36)]
    s = outline([whole], 2) + P(whole, m) + P([(-46, -34), (-38, -42), (-16, -42), (-16, -33), (-46, -33)], l)
    s += P([(-46, 34), (-28, 34), (-28, 35), (-16, 35), (-16, 44), (-38, 44), (-46, 36)], d) + P([(-32, -26), (-28, -26), (-28, 28), (-32, 28)], d)
    return s + "".join(P(cham(-41.5, y, 5, 5, 1.2), l) for y in (-18, 0, 18))

def matrix_core(broken=False):
    """What the brackets hold: a slit, and four cells that the game lights while the boss can be hurt."""
    plate = cham(-25, -32, 50, 66, 6)
    s = outline([plate], 2) + P(plate, "#5d2a48") + P([(-19, -32), (19, -32), (25, -26), (25, -22), (-25, -22), (-25, -26)], "#7a3a5c")
    s += P(cham(-19, -17, 38, 11, 3), RED_DD) + P(cham(-15, -13.8, 30, 4.6, 1.5), "#5a3550" if broken else HOT)
    return s + "".join(P(cham(x, y, 17, 14, 2.6), RED_DD) for x in (-19, 2) for y in (-1, 16))

def singular_matrix():
    s = P(cham(-49, -30, 98, 82, 9), "#03070a", 'fill-opacity=".45"')
    return s + matrix_core() + bracket() + g(bracket(), "scale(-1,1)")

def broken_singular_matrix():
    """Singular Matrix after a win: a bracket has come off, and its arrows lie flat on one line."""
    def fallen(x0, x1, dashed):
        k = 1 if x1 > x0 else -1
        shaft = line([(x0, 74), (x1 - k * 10, 74)], KEY, 9) + line([(x0, 74), (x1 - k * 10, 74)], STEEL, 4.6, 'stroke-dasharray="9 6"' if dashed else "")
        tip = [(x1, 74), (x1 - k * 13, 66), (x1 - k * 13, 82)]
        return shaft + outline([tip]) + P(tip, STEEL)
    s = fallen(-6, -100, False) + fallen(6, 78, True)
    s += matrix_core(True) + bracket() + g(bracket((STEEL_L, STEEL, STEEL_D)), "translate(24,8) rotate(17) scale(-1,1)")
    return s + line([(-10, -30), (-3, -18), (-9, -4), (3, 8), (-2, 32)], KEY, 2.4)

# --- stage 4: Calculus -----------------------------------------------------------
def derivative():
    """Derivative's body: a block that rides on a rail. The game draws the rail, tilted to where it's heading."""
    return hover(12, 19) + box(-11, -13, 22, 9, 16, 3) + slit(-6, 1.8, 12, 2.8) + P([(-4, -11), (4, -11), (0, -6.4)], RED_D)

def asymptote():
    """Asymptote's body: a low, wide base with a turret for the barrel. The only ordinary enemy that shoots."""
    s = hover(21, 20) + box(-21, -4, 42, 7, 12, 4) + slit(-9, 7, 18, 2.8)
    return s + box(-11, -15, 22, 12, 8, 4, foot=1.6) + P(cham(-7, -12.6, 14, 8.4, 3), RED_DD)

def asymptote_barrel():
    """Points right. It ends in the same diamond that its shots are."""
    b = [(-3, -4), (17, -4), (17, -6.4), (22, -6.4), (22, 6.4), (17, 6.4), (17, 4), (-3, 4)]
    d = [(22, -5.4), (27.4, 0), (22, 5.4), (16.6, 0)]
    return outline([b]) + P(b, RED) + P([(-3, -4), (17, -4), (17, -6.4), (22, -6.4), (22, -1), (-3, -1)], RED_L) + outline([d], 1.2) + P(d, HOT)

def plate(length, thick, tones=(RED_L, RED)):
    """A bar standing on its end, for one side of the boss. Its outer face is to the right."""
    k = cham(-thick / 2, -length / 2, thick, length, thick * .45)
    return outline([k], 1.7) + P(k, tones[1]) + P([(thick * .05, -length / 2), k[1], k[2], k[3], k[4], (thick * .05, length / 2)], tones[0])

def divergence(state="out"):
    """The boss. Plates drift away from its sides, and each is bigger and further out than the last, like a sum that
    never settles. Converged: they have closed up around it, and its core shows."""
    s = P(cham(-32, -14, 64, 56, 10), "#03070a", 'fill-opacity=".45"')
    out = state == "out"
    for a in (0, 90, 180, 270):
        for r, length, thick in (((35, 26, 5), (48, 40, 7.5), (65.5, 58, 10.5)) if out else ((32, 34, 5), (38, 40, 5), (44, 46, 5)) if state == "in" else ()):
            s += g(plate(length, thick, (RED_L, RED) if out else (RED, RED_D)), f"rotate({a}) translate({r},0)")
    s += box(-27, -28, 54, 19, 37, 9, foot=6.4)
    for x, w in ((-19, 6), (-10.5, 10), (2, 16)):                              # three terms, and growing
        s += P(cham(x, -22, w, 7.4, 1.8), RED_DD)
    if state == "in":
        return s + P(cham(-22, -5, 44, 27, 6), KEY) + P(cham(-18.6, -1.6, 37.2, 20.2, 5), MINT_D) + P(cham(-11.6, 2.4, 23.2, 12.2, 4), MINT_L)
    broken = state == "broken"
    s += P(cham(-20.6, -2.4, 41.2, 11.4, 3.2), RED_DD) + P(cham(-16.6, 1, 33.2, 4.6, 1.5), "#5a3550" if broken else HOT)
    for x in (-12, -3, 6):
        s += P(cham(x, 14, 6.4, 3.2, 1), RED_DD)
    return s

def broken_divergence():
    """After a win: its plates lie where they fell, the biggest furthest away."""
    s = "".join(g(plate(length, thick, (STEEL_L, STEEL)), f"translate({x},{y}) rotate({a})") for x, y, a, length, thick in
                ((-74, 20, 14, 58, 10.5), (-34, 68, 82, 40, 7.5), (14, 62, 100, 26, 5), (62, -46, 62, 40, 7.5), (-54, -48, -40, 26, 5)))
    return s + divergence("broken") + line([(-20, -24), (-9, -11), (-16, 2), (-5, 13), (-10, 27)], KEY, 2.4)

# --- the boss -----------------------------------------------------------------
def boss_head(broken=False):
    """Infinite Loop's machine. The belt that runs round it is made of the plates below."""
    t = P(cham(-37, -30, 74, 74, 9), "#03070a", 'fill-opacity=".45"')
    for side in (-1, 1):                                                    # shoulder plates the belt slides under
        fin = [(side * 27, -22), (side * 40, -22), (side * 50, -10), (side * 50, 10), (side * 42, 18), (side * 27, 18)]
        t += outline([fin], 2) + P(fin, RED_D) + P([fin[0], fin[1], fin[2], (side * 50, -5), (side * 39, -14), (side * 27, -14)], RED)
    t += box(-32, -36, 64, 24, 44, 10, foot=8)
    t += P([(-9, -36), (9, -36), (13, -12), (-13, -12)], RED_D) + P([(-5, -36), (5, -36), (7, -12), (-7, -12)], RED_DD)
    t += P(cham(-26, -5, 52, 22, 5), RED_DD)                                # visor with the slit
    t += P(cham(-20.5, 3.4, 41, 5.6, 1.8), HOT)
    for x in (-22, 14):
        for k in range(2):
            t += P(cham(x + k * 5, 21, 3, 7, 1), RED_DD)
    if broken:                                                              # slit gone dark, front cracked
        t += P(cham(-20.5, 3.4, 41, 5.6, 1.8), "#5a3550") + line([(-30, -20), (-18, -8), (-22, 4), (-10, 20), (-14, 30)], KEY, 2.4)
    return t

def belt_plate(fill, chevron):
    """One plate, lying on the right-hand side of the ring, moving down."""
    top = [(-14, -12), (9, -15), (14, -10), (14, 10), (9, 15), (-14, 12)]
    s = outline([top], 1.8) + P(top, fill)
    return s + (P([(-8, -4), (0, 4), (8, -4), (8, -.2), (0, 7.8), (-8, -.2)], chevron) if chevron else "")

def exit_plate():
    """The exit condition: the one plate in the belt with a way out."""
    top = [(-19, -14), (15, -17), (22, -9), (22, 9), (15, 17), (-19, 14)]
    hole = [(-13, -8.6), (11, -11), (15.6, -5.6), (15.6, 5.6), (11, 11), (-13, 8.6)]
    s = outline([top], 1.8) + P(top, STEEL_L) + P(hole, MINT_L, f'stroke="{MINT_D}" stroke-width="2"')
    return s + P([(10, 0), (2, -6), (2, -2.2), (-8, -2.2), (-8, 2.2), (2, 2.2), (2, 6)], MINT_DD)

# --- small things ------------------------------------------------------------
def enemy_shot():
    d = [(0, -9), (9, 0), (0, 9), (-9, 0)]
    return outline([d], 1.6) + P(d, RED) + P([(0, -9), (9, 0), (-9, 0)], RED_L) + P([(0, -3.6), (3.6, 0), (0, 3.6), (-3.6, 0)], HOT)

def shot():
    return (P([(13, 0), (5, -4.6), (-13, -1.4), (-13, 1.4), (5, 4.6)], MINT_D) + P([(12, 0), (5, -2.7), (-6, -.9), (-6, .9), (5, 2.7)], "#ffffff"))

def helper():
    """Background Bot: a small blue-green LED chip that works on its own."""
    s = oval(0, 12.5, 11, 2.6, "#03070a", 'fill-opacity=".5"')
    for x in (-6, 6):
        s += line([(x, 6), (x, 12)], KEY, 4.4) + line([(x, 6), (x, 11.6)], STEEL_L, 2)
    return s + rect(-12, -11, 24, 19, KEY, 'rx="7"') + rect(-10.4, -9.4, 20.8, 15.8, MINT_D, 'rx="5.6"') + rect(-10.4, -9.4, 20.8, 11.4, MINT, 'rx="5.6"') + eyes(0, -2, 4.4, 1.7, 2.5)

def mine():
    """Breakpoint: the round marker code editors put beside a line, sitting on a solder pad."""
    return (oval(0, 3, 14, 11, "#03070a", 'fill-opacity=".5"') + oval(0, 0, 13, 10.6, KEY) + oval(0, 0, 11.6, 9.2, STEEL_L) + oval(0, .8, 9.6, 7.4, STEEL_D)
            + oval(0, -1.4, 7.4, 5.8, MINT_DD) + oval(0, -2.8, 7.4, 5.6, MINT))

# --- card pictures: each shows what the card does ------------------------------
def card_linked():
    s = ""
    for i, (x, y) in enumerate(((-88, 14), (-36, -12), (16, 12), (68, -10))):
        s += P(cham(x - 17, y - 14, 34, 28, 5), "#1c2f3a", 'stroke="#73bfff" stroke-width="2"')
        s += P(cham(x - 12, y - 9, 14, 18, 3), RED) + rect(x - 10, y - 1.6, 10, 3.2, HOT) + oval(x + 10, y, 3.4, 3.4, "#73bfff")
        if i < 3:
            nx, ny = ((-36, -12), (16, 12), (68, -10))[i]
            s += line([(x + 10, y), (x + 21, y), (nx - 24, ny), (nx - 19, ny)], "#73bfff", 2.2) + P([(nx - 24, ny - 5), (nx - 16, ny), (nx - 24, ny + 5)], "#73bfff")
    s += line([(78, -10), (100, -10)], "#73bfff", 2.2) + line([(100, -18), (100, -2)], "#73bfff", 2.2) + line([(105, -14), (105, -6)], "#73bfff", 2.2)
    return s

def card_monte():
    rnd, s = random.Random(5), ""
    s += line([(-52, 36), (-52, -36), (52, -36), (52, 36), (-52, 36)], "#5b5136", 1.6)
    s += oval(0, 0, 36, 36, "none", 'stroke="#ffcc59" stroke-width="2"')
    for _ in range(64):
        x, y = rnd.uniform(-49, 49), rnd.uniform(-33, 33)
        inside = x * x + y * y < 36 * 36
        s += rect(round(x - 1.5, 1), round(y - 1.5, 1), 3, 3, "#ffcc59" if inside else "#6d6244")
    return s

def card_weights():
    left, right, s = [-28, -9, 10, 29], [-18, 18], ""
    w = {(0, 0): 5, (1, 0): 1.2, (2, 0): 3, (3, 0): .8, (0, 1): 1, (1, 1): 6.5, (2, 1): .8, (3, 1): 3.6}
    for (i, j), t in w.items():
        s += line([(-62, left[i]), (8, right[j])], "#d999ff", t, f'stroke-opacity="{.45 + t / 12:.2f}"')
    for j, t in ((0, 3), (1, 6)):
        s += line([(8, right[j]), (66, 0)], "#d999ff", t, 'stroke-opacity=".9"')
    for y in left:
        s += oval(-62, y, 6.4, 6.4, "#1d2433", 'stroke="#d999ff" stroke-width="2.4"')
    for y in right:
        s += oval(8, y, 8, 8, "#1d2433", 'stroke="#d999ff" stroke-width="2.4"')
    return s + oval(66, 0, 10, 10, "#d999ff")

# --- the board ----------------------------------------------------------------
def board(lit):
    """One big tile. `lit` is the same board with its copper showing, revealed only near your light."""
    W = 1536
    if lit:
        base, pour, trace, edge, chip, chip_l, chip_t, silk, pad = "#16343a", "#1a3c42", "#a8703f", "#d79a5c", "#1b272d", "#2c3d45", "#3b5059", "#9fc4bf", "#e0aa66"
    else:
        base, pour, trace, edge, chip, chip_l, chip_t, silk, pad = "#0f1c22", "#111f26", "#18303a", "#1d3843", "#0a1318", "#13232b", "#192c35", "#2c4650", "#28434c"
    rnd = random.Random(11)
    s = rect(0, 0, W, W, base)
    for x, y, w, h in ((60, 70, 420, 300), (820, 560, 560, 330), (180, 1010, 520, 400), (1000, 60, 430, 330)):
        s += P(cham(x, y, w, h, 40), pour)
    def trace_line(pts, w=4):
        return line(pts, trace, w, 'stroke-linejoin="miter"')
    def via(x, y, r=5):
        return oval(x, y, r, r, pad) + oval(x, y, r * .45, r * .45, base)
    # Buses: groups of traces that turn together at 45 degrees. They wrap round the tile's edges.
    for i in range(7):
        o = i * 11
        s += trace_line([(0, 470 + o), (300 - o * .41, 470 + o), (420 - o * .41, 590 + o), (980 + o * .41, 590 + o), (1100 + o * .41, 470 + o), (W, 470 + o)])
    for i in range(5):
        o = i * 11
        s += trace_line([(690 + o, 0), (690 + o, 210 - o * .41), (770 + o, 290 - o * .41), (770 + o, 590)])
        s += trace_line([(690 + o, W), (690 + o, 1180 + o * .41), (590 + o, 1080 + o * .41), (590 + o, 667)])
    for i in range(4):
        o = i * 11
        s += trace_line([(0, 940 + o), (120 - o * .41, 940 + o), (170 - o * .41, 990 + o), (440, 990 + o)])
        s += trace_line([(W, 940 + o), (1290 + o * .41, 940 + o), (1180 + o * .41, 1050 + o), (960, 1050 + o)])
    for pts in ([(90, 420), (90, 250), (150, 190)], [(1240, 667), (1240, 780), (1290, 830), (1420, 830)], [(1180, 420), (1180, 300), (1250, 230), (1320, 230)],
                [(300, 1420), (420, 1420), (480, 1360), (480, 1250)], [(900, 1400), (1100, 1400), (1160, 1340), (1330, 1340)], [(560, 90), (560, 240), (480, 320)],
                [(880, 880), (880, 770), (930, 720)], [(1420, 1180), (1420, 1290)], [(200, 700), (200, 840), (250, 890)], [(340, 720), (460, 720)]):
        s += trace_line(pts) + via(*pts[0]) + via(*pts[-1])
    def chipset(x, y, w, h, pins, name):
        t = ""
        for i in range(pins):
            px = x + w * (i + .5) / pins - 4
            t += rect(round(px, 1), y - 10, 8, 14, pad) + rect(round(px, 1), y + h - 4, 8, 14, pad)
        side = max(2, round(pins * h / w))
        for i in range(side):
            py = y + h * (i + .5) / side - 4
            t += rect(x - 10, round(py, 1), 14, 8, pad) + rect(x + w - 4, round(py, 1), 14, 8, pad)
        t += P(cham(x, y, w, h, 8), chip) + P(cham(x + 4, y + 4, w - 8, h - 8, 6), chip_l) + P(cham(x + 4, y + 4, w - 8, h - 14, 6), chip_t if lit else chip_l)
        t += oval(x + 18, y + 18, 4.5, 4.5, chip)
        t += line([(x - 18, y - 6), (x - 18, y - 18), (x - 6, y - 18)], silk, 1.6) + text(x - 16, y - 36, name, silk)
        return t
    # One landmark, a few middling parts, then crumbs: big, medium and small.
    s += chipset(1010, 730, 230, 180, 14, "U1") + P(cham(1060, 768, 130, 96, 8), chip) + line([(1080, 838), (1080, 790), (1100, 790)], silk, 1.6)
    s += chipset(200, 130, 150, 100, 9, "U2") + chipset(300, 1110, 130, 130, 8, "U3") + chipset(1130, 120, 110, 70, 7, "U4") + chipset(500, 800, 60, 100, 4, "U5")
    def smd(x, y, name, flat=True):
        w, h = (30, 14) if flat else (14, 30)
        t = rect(x, y, w, h, chip_l) + (rect(x, y, 7, h, pad) + rect(x + w - 7, y, 7, h, pad) if flat else rect(x, y, w, 7, pad) + rect(x, y + h - 7, w, 7, pad))
        return t + (text(x + 2, y - 15, name, silk, 2) if flat else text(x + 20, y + 10, name, silk, 2))
    for i, (x, y, f) in enumerate(((420, 150, 1), (420, 190, 1), (420, 230, 1), (930, 130, 0), (965, 130, 0), (1330, 620, 1), (1330, 1130, 1), (1330, 1170, 1), (120, 1180, 0), (155, 1180, 0),
                                   (820, 1180, 1), (820, 1220, 1), (90, 620, 0), (930, 960, 1), (560, 1300, 0), (1040, 1230, 0))):
        s += smd(x, y, ("R" if i % 3 else "C") + str(i + 3), bool(f))
    for x, y, r, n in ((880, 440, 0, ""), (1400, 980, 30, "C1"), (110, 800, 26, "C2"), (980, 1190, 0, ""), (640, 1420, 0, ""), (860, 330, 24, "C9")):
        if r:
            s += oval(x, y + 5, r, r, chip) + oval(x, y, r, r, chip_l) + oval(x, y, r * .74, r * .74, chip_t) + line([(x - r * .4, y - r * .4), (x + r * .4, y + r * .4)], chip, 2) + line([(x + r * .4, y - r * .4), (x - r * .4, y + r * .4)], chip, 2)
            s += text(x + r + 8, y - 6, n, silk, 2)
    for _ in range(46):
        s += via(rnd.randrange(30, W - 30), rnd.randrange(30, W - 30), rnd.choice((3, 3, 4)))
    (OUT / ("ground_lit.svg" if lit else "ground.svg")).write_text(f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{W}" viewBox="0 0 {W} {W}">{s}</svg>', encoding="utf-8", newline="\n")

OUT.mkdir(parents=True, exist_ok=True)
(OUT / "cards").mkdir(exist_ok=True)
for name, (w, h, body) in hero_parts().items():
    save(name, w, h, body)
for i, slip in enumerate(((0, 0, 0, 0), (3, -2.4, 2, -3), (-2, 2, -1.4, 4))):
    save(f"glitch_{i}", 48, 48, glitch(slip))
save("fork_bomb", 56, 48, fork_bomb()); save("fork_bomb_half", 36, 36, forkling()); save("race_condition", 64, 40, racer()); save("firewall", 72, 72, firewall())
save("boss_head", 112, 100, boss_head()); save("boss_head_broken", 112, 100, boss_head(True)); save("exit_plate", 52, 44, exit_plate())
save("bubble", 48, 48, bubble()); save("bubble_holder", 48, 48, bubble_holder()); save("binary_searcher", 48, 48, searcher()); save("brute_force", 80, 80, brute_force())
for name, state in (("worst_case", "shut"), ("worst_case_open", "open")):
    save(name, 124, 116, worst_case(state))
save("worst_case_bar", 20, 96, bar()); save("infinite_loop_broken", 220, 220, broken_loop()); save("worst_case_broken", 220, 180, broken_worst_case())
save("scalar", 48, 48, scalar()); save("eigenvector", 48, 40, eigenvector()); save("rotation_matrix", 48, 48, rotation_corner())
save("singular_matrix", 112, 116, singular_matrix()); save("singular_matrix_broken", 220, 200, g(broken_singular_matrix(), "translate(2,-12) scale(1.08)"))
save("derivative", 48, 48, derivative()); save("asymptote", 56, 48, asymptote()); save("asymptote_barrel", 60, 20, asymptote_barrel())
save("divergence", 192, 192, g(divergence(), "scale(1.2)")); save("divergence_converged", 192, 192, g(divergence("in"), "scale(1.2)")); save("divergence_broken", 220, 180, broken_divergence())
save("belt_plate", 40, 40, belt_plate("#c43e60", None)); save("belt_plate_lit", 40, 40, belt_plate("#f0607a", HOT)); save("belt_plate_broken", 40, 40, belt_plate(STEEL_D, None))
save("shot", 32, 16, shot()); save("enemy_shot", 24, 24, enemy_shot()); save("helper_bot", 36, 36, helper()); save("breakpoint", 36, 36, mine())
board(False); board(True)
# A picture for every block and upgrade that block_lessons.gd lists, in its topic's colour.
lessons = (OUT.parent.parent / "Scripts" / "block_lessons.gd").read_text(encoding="utf-8")
drawn = {topic: cards.pictures(color) for topic, color in cards.TOPIC.items()}
special = {"linked_list": card_linked(), "monte_carlo": card_monte(), "weights": card_weights()}
for name, topic in re.findall(r'&"(\w+)": \[&"(\w+)"', lessons):
    if name not in special and name not in drawn[topic]:
        print("no card picture yet:", name)  # the game shows its stage's picture instead
        continue
    save(f"cards/{name}", cards.W, cards.H, special.get(name) or drawn[topic][name])
# Menus and the block editor.
(OUT / "stages").mkdir(exist_ok=True); (OUT / "ui").mkdir(exist_ok=True)
for i, (_, body) in enumerate(ui.stages(cards.TOPIC)):
    save(f"stages/{i + 1}", cards.W, cards.H, body)
for name, body in ui.icons().items():
    save(f"ui/{name}", 20, 20, body)
for name, body in ui.ports().items():
    save(f"ui/{name}", 18, 18, body, scale=1)
for name, (w, h, body) in ui.controls().items():
    save(f"ui/{name}", w, h, body, scale=1)
save("ui/socket", 64, 64, ui.socket())
# Other characters, saved for later.
save("led", 72, 72, led(), folder=HERE / "skins"); save("capacitor", 72, 72, cap(), folder=HERE / "skins"); save("robot", 72, 72, bot(), folder=HERE / "skins")
print("drawn")
