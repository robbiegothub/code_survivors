extends RefCounted

# Colours and drawing helpers shared by everything in the circuit-board look. The pictures
# in Assets/art come from tools/art. Cool light is the player's side, hot red is a threat.

const INK := Color("0a0f14")
const PANEL := Color("101b21")
const EDGE := Color("35505a")
const BONE := Color("f3efe0")
const DIM := Color("8fa6ab")
const MINT := Color("a9f0df")
const MINT_LIGHT := Color("e4fff6")
const THREAT := Color("dc4365")
const HOT := Color("ffd58a")

const ART_SCALE := 0.25  # pictures are stored four times larger than they're shown

# A box with 45-degree corners, like the traces on the board.
static func panel(bg: Color, border: Color, width := 2, corner := 9) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = border
	style.set_border_width_all(width)
	style.set_corner_radius_all(corner)
	style.corner_detail = 1
	return style

# Draw a picture from Assets/art centred on `at`. Call from _draw.
static func draw_art(canvas: CanvasItem, art: Texture2D, at := Vector2.ZERO, angle := 0.0) -> void:
	canvas.draw_set_transform(at, angle, Vector2.ONE * ART_SCALE)
	canvas.draw_texture(art, -art.get_size() / 2.0)
	canvas.draw_set_transform(Vector2.ZERO)
