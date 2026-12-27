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

# One per stage, in order: coding, algorithms, linear algebra, calculus, statistics, data, two of learning.
const STAGE_COLORS: Array[Color] = [Color("73bfff"), Color("ff9959"), Color("e3d2a0"), Color("7c80d0"), Color("ffcc59"), Color("73e699"), Color("d999ff"), Color("d999ff")]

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

static func label(text: String, size: int, color := BONE) -> Label:
	var made := Label.new()
	made.text = text
	made.add_theme_font_size_override("font_size", size)
	made.add_theme_color_override("font_color", color)
	return made

static func bold() -> Font:
	var font := FontVariation.new()
	font.base_font = ThemeDB.fallback_font
	font.variation_embolden = 0.9
	return font

# A picture from Assets/art, `width` pixels wide.
static func picture(path: String, width: float) -> TextureRect:
	var made := TextureRect.new()
	made.texture = load(path)
	made.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	made.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	made.custom_minimum_size = Vector2(width, width * made.texture.get_height() / made.texture.get_width())
	made.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return made

# Draw a picture from Assets/art centred on `at`. Call from _draw.
static func draw_art(canvas: CanvasItem, art: Texture2D, at := Vector2.ZERO, angle := 0.0) -> void:
	canvas.draw_set_transform(at, angle, Vector2.ONE * ART_SCALE)
	canvas.draw_texture(art, -art.get_size() / 2.0)
	canvas.draw_set_transform(Vector2.ZERO)
