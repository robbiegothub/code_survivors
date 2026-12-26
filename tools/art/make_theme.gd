extends SceneTree

# Writes Assets/art/theme.tres, the look of every button, menu and panel. Run from the project:
#   godot --headless --path . --script res://tools/art/make_theme.gd

const Look := preload("res://Scripts/look.gd")
const KeyStyle := preload("res://Scripts/key_style.gd")
const UI := "res://Assets/art/ui/"

var theme := Theme.new()

func _init() -> void:
	theme.default_font_size = 16
	_label()
	_buttons()
	_popups()
	_fields()
	_options()
	_graph()
	print("theme: ", error_string(ResourceSaver.save(theme, "res://Assets/art/theme.tres")))
	quit()

func _pad(style: StyleBox, x: float, top: float, bottom := top) -> StyleBox:
	style.content_margin_left = x
	style.content_margin_right = x
	style.content_margin_top = top
	style.content_margin_bottom = bottom
	return style

func _key(face: Color, side: Color, front: Color, pressed := false) -> StyleBox:
	var style := KeyStyle.new()
	style.face = face
	style.side = side
	style.front = front
	style.pressed = pressed
	return _pad(style, 16, 12 if pressed else 8, 13 if pressed else 17)

func _label() -> void:
	theme.set_color("font_color", "Label", Look.BONE)
	theme.set_stylebox("panel", "PanelContainer", _pad(Look.panel(Look.PANEL, Look.EDGE, 2, 12), 14, 10))
	theme.set_stylebox("panel", "TooltipPanel", _pad(Look.panel(Look.INK, Look.EDGE, 2, 8), 12, 8))
	theme.set_color("font_color", "TooltipLabel", Look.BONE)

# Button is a dark key. "MainKey" is the one most people want; "LightKey" is a plain one.
func _buttons() -> void:
	var focus := StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Look.MINT
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(14)
	focus.set_expand_margin_all(6)
	var kinds := {
		"Button": [Color("34505a"), Color("253c45"), Color("172830"), Look.BONE],
		"LightKey": [Color("f3efe0"), Color("c9c3b0"), Color("8b8778"), Color("16343a")],
		"MainKey": [Look.MINT, Color("5cc4b8"), Color("27766f"), Color("0d2a31")],
	}
	for kind: String in kinds:
		var c: Array = kinds[kind]
		if kind != "Button":
			theme.set_type_variation(kind, "Button")
		theme.set_stylebox("normal", kind, _key(c[0], c[1], c[2]))
		theme.set_stylebox("hover", kind, _key(c[0].lightened(0.18), c[1], c[2]))
		theme.set_stylebox("pressed", kind, _key(c[0].darkened(0.08), c[1], c[2], true))
		theme.set_stylebox("disabled", kind, _key(Color("1b2a31"), Color("16232a"), Color("101b21")))
		theme.set_stylebox("focus", kind, focus)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color",
				"icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
			theme.set_color(state, kind, c[3])
		theme.set_color("font_disabled_color", kind, Color("5d7279"))
		theme.set_color("icon_disabled_color", kind, Color("5d7279"))
		theme.set_constant("icon_max_width", kind, 20)
		theme.set_constant("h_separation", kind, 8)

	# A lower key, for lists with many rows. Everything else comes from Button.
	theme.set_type_variation("SmallKey", "Button")
	for state in ["normal", "hover", "pressed", "disabled"]:
		var low: bool = state == "pressed"
		theme.set_stylebox(state, "SmallKey", _pad(theme.get_stylebox(state, "Button").duplicate(), 12, 7 if low else 3, 7 if low else 11))

	# The board's own small tools: zoom, grid and so on.
	theme.set_type_variation("FlatButton", "Button")
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var lit: bool = state in ["pressed", "hover_pressed"]
		var small := Look.panel(Look.EDGE if lit else Color(Look.EDGE, 0.45 if state == "hover" else 0.0), Color.TRANSPARENT, 0, 5)
		theme.set_stylebox(state, "FlatButton", _pad(small, 5, 4))

	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var on: bool = state in ["hover", "pressed"]
		var tab := Look.panel(Look.EDGE if on else Color(Look.PANEL, 0.0), Look.EDGE if state != "disabled" else Color(Look.EDGE, 0.35), 2, 8)
		theme.set_stylebox(state, "MenuButton", _pad(tab, 12, 5))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		theme.set_color(state, "MenuButton", Look.BONE)
	theme.set_color("font_disabled_color", "MenuButton", Color("5d7279"))
	theme.set_color("icon_disabled_color", "MenuButton", Color("5d7279"))
	theme.set_constant("icon_max_width", "MenuButton", 18)
	theme.set_constant("h_separation", "MenuButton", 7)

func _popups() -> void:
	theme.set_stylebox("panel", "PopupMenu", _pad(Look.panel(Look.PANEL, Look.EDGE, 2, 10), 10, 10))
	theme.set_stylebox("hover", "PopupMenu", Look.panel(Color("23404a"), Look.MINT, 2, 6))
	theme.set_color("font_color", "PopupMenu", Look.BONE)
	theme.set_color("font_hover_color", "PopupMenu", Look.BONE)
	theme.set_color("font_disabled_color", "PopupMenu", Color("5d7279"))
	theme.set_constant("v_separation", "PopupMenu", 10)
	theme.set_constant("h_separation", "PopupMenu", 12)
	theme.set_constant("item_start_padding", "PopupMenu", 8)
	theme.set_constant("item_end_padding", "PopupMenu", 12)

	theme.set_stylebox("panel", "AcceptDialog", _pad(Look.panel(Look.PANEL, Look.PANEL, 0, 0), 20, 14, 16))
	theme.set_constant("buttons_separation", "AcceptDialog", 16)
	var border := Look.panel(Look.PANEL, Look.MINT, 2, 14)
	border.expand_margin_left = 8
	border.expand_margin_right = 8
	border.expand_margin_bottom = 8
	border.expand_margin_top = 40
	theme.set_stylebox("embedded_border", "Window", border)
	theme.set_stylebox("embedded_unfocused_border", "Window", border)
	theme.set_color("title_color", "Window", Look.BONE)
	theme.set_constant("title_height", "Window", 38)

func _fields() -> void:
	theme.set_stylebox("normal", "LineEdit", _pad(Look.panel(Look.INK, Look.EDGE, 2, 6), 10, 3))
	theme.set_stylebox("focus", "LineEdit", _pad(Look.panel(Color.TRANSPARENT, Look.MINT, 2, 6), 10, 3))
	theme.set_color("font_color", "LineEdit", Look.BONE)
	for kind in ["HScrollBar", "VScrollBar"]:
		theme.set_stylebox("scroll", kind, _pad(Look.panel(Color(Look.INK, 0.6), Color.TRANSPARENT, 0, 4), 5, 5))
		theme.set_stylebox("grabber", kind, Look.panel(Look.EDGE, Look.EDGE, 0, 4))
		theme.set_stylebox("grabber_highlight", kind, Look.panel(Look.DIM, Look.DIM, 0, 4))
		theme.set_stylebox("grabber_pressed", kind, Look.panel(Look.MINT, Look.MINT, 0, 4))

# Tabs, sliders, switches and drop-down lists.
func _options() -> void:
	var ring := Look.panel(Color.TRANSPARENT, Look.MINT, 3, 11)
	ring.draw_center = false
	ring.set_expand_margin_all(4)

	for kind in ["TabContainer", "TabBar"]:
		theme.set_stylebox("tab_selected", kind, _pad(Look.panel(Color("23404a"), Look.MINT, 2, 8), 16, 6))
		theme.set_stylebox("tab_unselected", kind, _pad(Look.panel(Look.PANEL, Look.EDGE, 2, 8), 16, 6))
		theme.set_stylebox("tab_hovered", kind, _pad(Look.panel(Look.EDGE, Look.EDGE, 2, 8), 16, 6))
		theme.set_stylebox("tab_disabled", kind, _pad(Look.panel(Color.TRANSPARENT, Color(Look.EDGE, 0.35), 2, 8), 16, 6))
		theme.set_stylebox("tab_focus", kind, ring)
		theme.set_color("font_selected_color", kind, Look.BONE)
		theme.set_color("font_hovered_color", kind, Look.BONE)
		theme.set_color("font_unselected_color", kind, Look.DIM)
		theme.set_color("font_disabled_color", kind, Color("5d7279"))
		theme.set_constant("tab_separation", kind, 10)
	theme.set_stylebox("panel", "TabContainer", Look.panel(Look.PANEL, Look.EDGE, 2, 12))
	theme.set_stylebox("tabbar_background", "TabContainer", _pad(StyleBoxEmpty.new(), 0, 6, 10))
	theme.set_constant("side_margin", "TabContainer", 6)

	theme.set_stylebox("slider", "HSlider", _pad(Look.panel(Look.INK, Look.EDGE, 2, 4), 4, 5))
	theme.set_stylebox("grabber_area", "HSlider", _pad(Look.panel(Color("5cc4b8"), Look.EDGE, 2, 4), 4, 5))
	theme.set_stylebox("grabber_area_highlight", "HSlider", _pad(Look.panel(Look.MINT, Look.EDGE, 2, 4), 4, 5))
	theme.set_icon("grabber", "HSlider", _icon("slider"))
	theme.set_icon("grabber_highlight", "HSlider", _icon("slider_lit"))
	theme.set_icon("grabber_disabled", "HSlider", _icon("slider_off"))

	# Without styles of its own, a switch or a list would be drawn as a key, like any button.
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
		var over: bool = state in ["hover", "hover_pressed"]
		theme.set_stylebox(state, "CheckButton", _pad(Look.panel(Color(Look.EDGE, 0.45 if over else 0.0), Color.TRANSPARENT, 0, 8), 10, 5))
		var edge := Color(Look.EDGE, 0.35) if state == "disabled" else Look.DIM if over else Look.EDGE
		theme.set_stylebox(state, "OptionButton", _pad(Look.panel(Look.INK, edge, 2, 8), 12, 6))
	for kind in ["CheckButton", "OptionButton"]:
		theme.set_stylebox("focus", kind, ring)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			theme.set_color(state, kind, Look.BONE)
		theme.set_color("font_disabled_color", kind, Color("5d7279"))
	for state in ["checked", "unchecked", "checked_disabled", "unchecked_disabled"]:
		var switch := _icon(state.replace("unchecked", "switch_off").replace("checked", "switch_on"))
		theme.set_icon(state, "CheckButton", switch)
	theme.set_constant("icon_max_width", "CheckButton", 0)  # no limit: buttons' own would shrink the switch
	theme.set_icon("arrow", "OptionButton", _icon("arrow_down"))
	theme.set_constant("arrow_margin", "OptionButton", 12)
	theme.set_constant("modulate_arrow", "OptionButton", 1)
	for state in ["checked", "unchecked"]:
		var on := "_on" if state == "checked" else "_off"
		theme.set_icon("radio_" + state, "PopupMenu", _icon("radio" + on))
		theme.set_icon(state, "PopupMenu", _icon("check" + on))

func _icon(name: String) -> Texture2D:
	return load(UI + name + ".svg")

func _graph() -> void:
	theme.set_stylebox("panel", "GraphEdit", Look.panel(Color("0f1c22"), Color.TRANSPARENT, 0, 0))
	theme.set_stylebox("menu_panel", "GraphEdit", _pad(Look.panel(Look.PANEL, Look.EDGE, 2, 8), 8, 4))
	theme.set_color("grid_minor", "GraphEdit", Color("1d323b"))
	theme.set_color("grid_major", "GraphEdit", Color("2c4a55"))
	theme.set_color("connection_rim_color", "GraphEdit", Look.INK)
	theme.set_color("activity", "GraphEdit", Look.MINT)
	theme.set_color("selection_fill", "GraphEdit", Color(Look.MINT, 0.12))
	theme.set_color("selection_stroke", "GraphEdit", Look.MINT)
	theme.set_constant("port_hotzone_inner_extent", "GraphEdit", 22)
	theme.set_constant("port_hotzone_outer_extent", "GraphEdit", 26)
	theme.set_stylebox("panel", "GraphEditMinimap", Look.panel(Color(Look.INK, 0.85), Look.EDGE, 2, 8))
	theme.set_stylebox("camera", "GraphEditMinimap", Look.panel(Color(Look.MINT, 0.08), Look.MINT, 1, 0))
	theme.set_stylebox("node", "GraphEditMinimap", Look.panel(Look.DIM, Look.DIM, 0, 2))
	theme.set_constant("separation", "GraphNode", 3)
	theme.set_font_size("font_size", "GraphNodeTitleLabel", 16)
	theme.set_color("font_color", "GraphNodeTitleLabel", Look.BONE)
