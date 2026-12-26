"""Colours and basic shapes shared by the art scripts."""

KEY = "#0a0f14"          # thin dark line round every sprite
SHADOW = 'fill="#03070a" fill-opacity=".5"'
STEEL, STEEL_D, STEEL_L = "#8d9ba3", "#53616a", "#c9d3d6"
RED, RED_L, RED_D, RED_DD = "#dc4365", "#ff8c9a", "#93264f", "#3d1230"
HOT = "#ffd58a"
MINT, MINT_L, MINT_D, MINT_DD = "#a9f0df", "#e4fff6", "#5cc4b8", "#27766f"
EYE = "#0d2a31"
BONE, BONE_D, BONE_DD = "#f3efe0", "#c9c3b0", "#8b8778"

def P(pts, fill, extra=""):
    return f'<polygon points="{" ".join(f"{x:.2f},{y:.2f}" for x, y in pts)}" fill="{fill}" {extra}/>'
def path(d, fill="none", extra=""): return f'<path d="{d}" fill="{fill}" {extra}/>'
def rect(x, y, w, h, fill, extra=""): return f'<rect x="{x}" y="{y}" width="{w}" height="{h}" fill="{fill}" {extra}/>'
def oval(x, y, rx, ry, fill, extra=""): return f'<ellipse cx="{x}" cy="{y}" rx="{rx}" ry="{ry}" fill="{fill}" {extra}/>'
def line(pts, color, w, extra=""):
    return f'<polyline points="{" ".join(f"{x:.2f},{y:.2f}" for x, y in pts)}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linejoin="round" {extra}/>'
def g(body, tf): return f'<g transform="{tf}">{body}</g>'
def outline(shapes, w=1.5):
    """The same silhouette, fattened: a thin dark line behind a group of polygons."""
    return "".join(P(s, KEY, f'stroke="{KEY}" stroke-width="{w * 2}" stroke-linejoin="miter"') for s in shapes)

def cham(x, y, w, h, c):
    """Box with 45-degree corners."""
    return [(x + c, y), (x + w - c, y), (x + w, y + c), (x + w, y + h - c), (x + w - c, y + h), (x + c, y + h), (x, y + h - c), (x, y + c)]

def mix(a, b, t):
    """Colour a moved towards colour b by t."""
    return "#" + "".join(f"{round(int(a[i:i+2], 16) * (1 - t) + int(b[i:i+2], 16) * t):02x}" for i in (1, 3, 5))

GLYPH = {"0": "00 20 24 04 00", "1": "01 10 14|04 24", "2": "00 20 22 02 04 24", "3": "00 20 24 04|02 22", "4": "00 02 22|20 24", "5": "20 00 02 22 24 04",
         "6": "20 00 04 24 22 02", "7": "00 20 14", "8": "00 20 24 04 00|02 22", "9": "22 02 00 20 24 04", "R": "04 00 20 22 02|12 24", "C": "20 00 04 24",
         "U": "00 04 24 20", "D": "00 10 21 23 14 04 00", "J": "20 24 04 03", "Y": "00 12 20|12 14", "+": "02 22|11 13", "-": "02 22", "X": "00 24|20 04", "=": "01 21|03 23"}
def text(x, y, t, color, s=2.4, w=1.3):
    out = ""
    for ch in t:
        for stroke in GLYPH[ch].split("|"):
            out += line([(x + int(p[0]) * s, y + int(p[1]) * s) for p in stroke.split()], color, w)
        x += 3.4 * s
    return out
